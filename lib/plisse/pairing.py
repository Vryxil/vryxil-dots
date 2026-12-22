"""Agente de emparejamiento Bluetooth: quien contesta cuando un dispositivo pide un código.

BlueZ no pregunta nada al usuario; se lo encarga a un agente. Este vive mientras está abierta la sección
Conectividad. Habla con la interfaz por la entrada y la salida, una línea JSON por mensaje:

    → {"pair": ruta}  {"device": ruta, "answer": true | false | "0000"}  {"cancel": ruta}
    ← {"event": "ask" | "show" | "done" | "error" | "end", "device": ruta, …}
"""

from __future__ import annotations

import json
import os
import sys
from typing import Any

from gi.repository import Gio, GLib

PATH = "/org/plisse/agent"
XML = """<node><interface name="org.bluez.Agent1">
<method name="Release"/><method name="Cancel"/>
<method name="RequestPinCode"><arg type="o" direction="in"/><arg type="s" direction="out"/></method>
<method name="RequestPasskey"><arg type="o" direction="in"/><arg type="u" direction="out"/></method>
<method name="DisplayPinCode"><arg type="o" direction="in"/><arg type="s" direction="in"/></method>
<method name="DisplayPasskey"><arg type="o" direction="in"/><arg type="u" direction="in"/><arg type="q" direction="in"/></method>
<method name="RequestConfirmation"><arg type="o" direction="in"/><arg type="u" direction="in"/></method>
<method name="RequestAuthorization"><arg type="o" direction="in"/></method>
<method name="AuthorizeService"><arg type="o" direction="in"/><arg type="s" direction="in"/></method>
</interface></node>"""
REASONS = {
    "AuthenticationFailed": "El código no coincide o el dispositivo no lo ha aceptado.",
    "AuthenticationCanceled": "Se ha cancelado.",
    "AuthenticationRejected": "El dispositivo ha rechazado la petición.",
    "AuthenticationTimeout": "Se ha agotado el tiempo.",
    "ConnectionAttemptFailed": "No responde. Ponlo en modo de emparejamiento y acércalo.",
}


class Agent:
    def __init__(self) -> None:
        self.loop = GLib.MainLoop()
        self.bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)
        self.pending: dict[str, tuple[str, Gio.DBusMethodInvocation]] = {}      # dispositivo → lo que espera respuesta
        self.inbox = b""
        self.bus.register_object(PATH, Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0], self.asked, None, None)
        self.call("/org/bluez", "org.bluez.AgentManager1", "RegisterAgent", GLib.Variant("(os)", (PATH, "KeyboardDisplay")))
        self.call("/org/bluez", "org.bluez.AgentManager1", "RequestDefaultAgent", GLib.Variant("(o)", (PATH,)))
        GLib.io_add_watch(sys.stdin.fileno(), GLib.PRIORITY_DEFAULT, GLib.IOCondition.IN | GLib.IOCondition.HUP, self.heard)

    def call(self, path: str, interface: str, method: str, args: GLib.Variant | None = None) -> GLib.Variant:
        return self.bus.call_sync("org.bluez", path, interface, method, args, None, Gio.DBusCallFlags.NONE, 5000, None)

    def tell(self, event: str, device: str, **more: Any) -> None:
        print(json.dumps({"event": event, "device": device, **more}, ensure_ascii=False), flush=True)

    def read(self, device: str, name: str) -> Any:
        try:
            return self.call(device, "org.freedesktop.DBus.Properties", "Get", GLib.Variant("(ss)", ("org.bluez.Device1", name)))[0]
        except GLib.Error:              # se ha ido entretanto
            return None

    # ------------------------------------------------ BlueZ pregunta
    def asked(self, _bus, _sender, _path, _interface, method, args, invocation) -> None:
        values = args.unpack()
        device = values[0] if values else ""
        if method in ("RequestConfirmation", "RequestAuthorization", "RequestPinCode", "RequestPasskey"):
            self.pending[device] = (method, invocation)
            kind = {"RequestConfirmation": "confirm", "RequestAuthorization": "allow"}.get(method, "type")
            self.tell("ask", device, name=self.read(device, "Alias") or "", kind=kind, code=f"{values[1]:06d}" if method == "RequestConfirmation" else "")
            return
        if method in ("DisplayPinCode", "DisplayPasskey"):
            self.tell("show", device, code=values[1] if method == "DisplayPinCode" else f"{values[1]:06d}")
        elif method == "AuthorizeService" and not self.read(device, "Paired"):
            invocation.return_dbus_error("org.bluez.Error.Rejected", "sin emparejar")
            return
        elif method == "Cancel":
            self.pending.clear()        # BlueZ no dice cuál
            self.tell("end", device)
        invocation.return_value(None)

    # ------------------------------------------------ la interfaz contesta
    def heard(self, _source, _condition) -> bool:
        data = os.read(sys.stdin.fileno(), 65536)
        if not data:                    # la interfaz se ha cerrado
            self.loop.quit()
            return False
        *lines, self.inbox = (self.inbox + data).split(b"\n")
        for line in lines:
            try:
                self.obey(json.loads(line))
            except ValueError:
                continue
        return True

    def obey(self, order: dict[str, Any]) -> None:
        if "pair" in order:
            self.pair(order["pair"])
        elif "cancel" in order:
            self.bus.call("org.bluez", order["cancel"], "org.bluez.Device1", "CancelPairing", None, None, Gio.DBusCallFlags.NONE, 5000, None, None)
        elif order.get("device") in self.pending:
            method, invocation = self.pending.pop(order["device"])
            answer = order.get("answer")
            if answer in (False, None, ""):
                invocation.return_dbus_error("org.bluez.Error.Rejected", "rechazado")
            elif method == "RequestPinCode":
                invocation.return_value(GLib.Variant("(s)", (str(answer)[:16],)))
            elif method == "RequestPasskey":
                digits = "".join(filter(str.isdigit, str(answer)))[:6]
                invocation.return_value(GLib.Variant("(u)", (int(digits or 0),)))
            else:
                invocation.return_value(None)

    def pair(self, device: str) -> None:
        def paired(bus, result) -> None:
            try:
                bus.call_finish(result)
            except GLib.Error as error:
                name = (Gio.DBusError.get_remote_error(error) or "").rsplit(".", 1)[-1]
                if name != "AlreadyExists":
                    self.tell("error", device, text=REASONS.get(name, "No se ha podido emparejar."))
                    return
            # De confianza: podrá reconectarse solo.
            self.call(device, "org.freedesktop.DBus.Properties", "Set", GLib.Variant("(ssv)", ("org.bluez.Device1", "Trusted", GLib.Variant("b", True))))
            bus.call("org.bluez", device, "org.bluez.Device1", "Connect", None, None, Gio.DBusCallFlags.NONE, 30000, None, connected)

        def connected(bus, result) -> None:
            try:
                bus.call_finish(result)
                self.tell("done", device, connected=True)
            except GLib.Error:          # un teléfono, por ejemplo, no ofrece nada a lo que conectarse
                self.tell("done", device, connected=False)

        self.bus.call("org.bluez", device, "org.bluez.Device1", "Pair", None, None, Gio.DBusCallFlags.NONE, 90000, None, paired)


def run() -> None:
    try:
        Agent().loop.run()
    except GLib.Error as error:
        raise RuntimeError(f"El Bluetooth no responde: {error.message}") from error
