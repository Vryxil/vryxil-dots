"""Selector de archivos de las aplicaciones (org.freedesktop.impl.portal.FileChooser).

Lo arranca D-Bus cuando una aplicación pide abrir o guardar, y se va solo tras un rato sin trabajo. Aquí se leen
las carpetas y se decide; la interfaz solo dibuja. Hablan por un socket, una línea JSON por mensaje:

    → {"ask": …} {"folder": …} {"found": …} {"about": …} {"thumb": [ruta, imagen]} {"confirm": nombre} {"oops": texto}
    ← {"ready": true} {"go": ruta} {"accept": [rutas], "name": …} {"cancel": true} …   (los demás, en `Dialog.heard`)

Sin la interfaz en marcha, o si se cae a mitad, la petición pasa al selector de GTK: nadie se queda sin elegir.
"""

from __future__ import annotations

import json
import os
import socket
import sys
import threading
from pathlib import Path
from typing import Any, Callable

from . import files, paths, settings

NAME = "org.freedesktop.impl.portal.desktop.plisse"
SPARE = "org.freedesktop.impl.portal.desktop.gtk"
PATH = "/org/freedesktop/portal/desktop"
FACE = "org.freedesktop.impl.portal.FileChooser"
XML = "<node><interface name='%s'>%s</interface></node>" % (FACE, "".join(
    f"<method name='{name}'><arg type='o' direction='in'/><arg type='s' direction='in'/><arg type='s' direction='in'/>"
    "<arg type='s' direction='in'/><arg type='a{sv}' direction='in'/><arg type='u' direction='out'/><arg type='a{sv}' direction='out'/></method>"
    for name in ("OpenFile", "SaveFile", "SaveFiles")))
REQUEST = "<node><interface name='org.freedesktop.impl.portal.Request'><method name='Close'/></interface></node>"
LINGER = 120                            # segundos sin trabajo antes de irse
PATIENCE = 2500                         # milisegundos que se espera a que la interfaz conteste
TITLES = {"open": "Abrir", "save": "Guardar", "folder": "Elegir una carpeta", "files": "Guardar en"}
LABELS = {"open": "Abrir", "save": "Guardar", "folder": "Elegir", "files": "Guardar aquí"}


def door() -> str:
    """Donde escucha la interfaz."""
    return os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/nonexistent"), "plisse-files.sock")


class Memory:
    """Lo que se recuerda de una vez para otra: la vista, el orden y la última carpeta."""

    DEFAULTS: dict[str, Any] = {"tiles": False, "pictures": True, "hidden": False, "sort": "name", "down": False, "last": {}}

    def __init__(self) -> None:
        self.file = paths.state() / "files.json"
        self.data = dict(self.DEFAULTS)
        try:
            given = json.loads(self.file.read_text(encoding="utf-8"))
            self.data.update({k: v for k, v in given.items() if type(v) is type(self.DEFAULTS.get(k))})
        except (OSError, ValueError, AttributeError):
            pass
        if self.data["sort"] not in files.SORTS:
            self.data["sort"] = "name"

    def keep(self, **more: Any) -> None:
        if all(self.data.get(k) == v for k, v in more.items()):
            return
        self.data.update(more)
        try:
            paths.write(self.file, json.dumps(self.data, ensure_ascii=True) + "\n")
        except OSError:
            pass


class Thumbs:
    """Miniaturas en segundo plano. Se atiende antes lo último que se ha pedido, que es lo que se está viendo."""

    def __init__(self, ready: Callable[[str, str, str, int], None]) -> None:
        self.ready, self.todo, self.gate, self.over = ready, [], threading.Condition(), False
        self.hands = 0

    def want(self, path: str, size: int) -> None:
        with self.gate:
            if (path, size) in self.todo:
                self.todo.remove((path, size))
            self.todo.append((path, size))
            if self.hands < 2:
                self.hands += 1
                threading.Thread(target=self._work, daemon=True).start()
            self.gate.notify()

    def drop(self) -> None:
        with self.gate:
            self.todo.clear()

    def end(self) -> None:
        with self.gate:
            self.todo.clear()
            self.over = True
            self.gate.notify_all()

    def _work(self) -> None:
        while True:
            with self.gate:
                while not self.todo and not self.over:
                    self.gate.wait()
                if self.over:
                    return
                path, size = self.todo.pop()
            self.ready(path, *files.thumb(path, size), size)


class Dialog:
    """Una petición. No sabe nada de D-Bus: recibe lo pedido y termina llamando a `done(código, resultado)`."""

    def __init__(self, ask: dict[str, Any], tell: Callable[[dict[str, Any]], None], post: Callable[..., None],
                 done: Callable[[int, dict[str, Any]], None], watch: Callable[[str], None] = lambda path: None) -> None:
        self.mode, self.multiple = ask["mode"], ask.get("multiple", False)
        self.filters: list[files.Filter] = ask.get("filters", [])
        self.filter = ask.get("filter", 0)
        self.names: list[str] = ask.get("names", [])
        self.choices = {c["id"]: c["value"] for c in ask.get("choices", [])}
        self.tell, self.post, self.done, self.watch = tell, post, done, watch
        self.memory = Memory()
        self.serial = {"list": 0, "find": 0, "look": 0}
        self.thumbs = Thumbs(lambda *seen: post(self._thumbed, *seen))
        self.folder, self.over = "", False
        self.dirs = self.mode in ("folder", "files")
        self.view = "pictures" if self.mode == "open" and self.filters and self.filters[self.filter].pictures else "tiles"
        start, name = self._start(ask)
        memory = self.memory.data
        tell({"ask": {
            "mode": self.mode, "app": ask.get("app", ""), "title": ask.get("title") or TITLES[self.mode],
            "accept": ask.get("accept") or LABELS[self.mode], "multiple": self.multiple, "name": files.shown(name),
            "names": [files.shown(n) for n in self.names], "filters": [f.label for f in self.filters], "filter": self.filter,
            "choices": ask.get("choices", []), "tiles": memory[self.view], "hidden": memory["hidden"], "sort": memory["sort"], "down": memory["down"],
            "places": files.places(self.mode == "open"),
        }})
        self.go(start, pick=ask.get("pick", ""))

    def _start(self, ask: dict[str, Any]) -> tuple[str, str]:
        """La carpeta que pide la aplicación; si no dice ninguna, la última que se usó para lo mismo."""
        for path in (ask.get("folder"), self.memory.data["last"].get(self.mode), files.user_folder("DOWNLOAD")):
            if path and os.path.isdir(path):
                return path, ask.get("name", "")
        return str(Path.home()), ask.get("name", "")

    # ------------------------------------------------ carpetas
    def job(self, kind: str, work: Callable[[Callable[[], bool]], Any], then: Callable[[Any], None]) -> None:
        """Hace algo lento sin parar el servicio. Lo que llega cuando ya se ha pedido otra cosa se tira."""
        self.serial[kind] += 1
        mine = self.serial[kind]
        late = lambda: self.over or self.serial[kind] != mine  # noqa: E731

        def run() -> None:
            result = work(late)
            self.post(lambda: None if late() else then(result))
        threading.Thread(target=run, daemon=True).start()

    def go(self, folder: str, pick: str = "", again: bool = False) -> None:
        folder = folder if folder == files.RECENT else os.path.normpath(files.real(folder))
        memory, only = self.memory.data, None if self.dirs or not self.filters else self.filters[self.filter]
        self.serial["find"] += 1

        def look(_late: Callable[[], bool]) -> dict[str, Any]:
            if folder == files.RECENT:
                return files.recent(only)
            return files.listing(folder, dirs=self.dirs, hidden=memory["hidden"], only=only, sort=memory["sort"], down=memory["down"])

        def show(found: dict[str, Any]) -> None:
            if not again:
                self.thumbs.drop()
            self.folder = folder
            self.watch("" if folder == files.RECENT else folder)
            self.tell({"folder": {**found, "path": files.shown(folder), "crumbs": files.crumbs(folder), "pick": pick, "again": again,
                                  "fixed": folder == files.RECENT or not os.access(folder, os.W_OK)}})
        self.job("list", look, show)

    def changed(self) -> None:
        """Algo ha cambiado en la carpeta que se está viendo."""
        if self.folder and not self.over:
            self.go(self.folder, again=True)

    def find(self, query: str) -> None:
        folder, memory, only = self.folder, self.memory.data, None if self.dirs or not self.filters else self.filters[self.filter]
        if not query.strip() or folder == files.RECENT:
            self.serial["find"] += 1
            return
        self.job("find", lambda late: list(files.find(folder, query, dirs=self.dirs, hidden=memory["hidden"], only=only, stop=late)),
                 lambda rows: self.tell({"found": {"query": query, "entries": rows}}))

    def _thumbed(self, path: str, file: str, measures: str, size: int) -> None:
        if not self.over and file:
            self.tell({"thumb": [files.shown(path), file]})

    def look(self, path: str) -> None:
        """Lo que se cuenta del elemento elegido."""
        path = files.real(path)

        def about(_late: Callable[[], bool]) -> dict[str, Any]:
            if os.path.isdir(path):
                try:
                    inside = sum(1 for name in os.listdir(path) if name[0] != ".")
                    return {"what": "Carpeta", "detail": "Vacía" if not inside else "1 elemento" if inside == 1 else f"{inside} elementos", "file": ""}
                except OSError:
                    return {"what": "Carpeta", "detail": "Sin permiso para verla", "file": ""}
            file, measures = files.thumb(path, 512)
            return {"what": describe(files.mime(os.path.basename(path)) or files.sniff(path)), "detail": measures, "file": file}
        self.job("look", about, lambda found: self.tell({"about": {**found, "path": files.shown(path)}}))

    def create(self, name: str) -> None:
        name = name.strip()
        if problem := self._bad(name):
            self.tell({"oops": problem})
            return
        path = os.path.join(self.folder, name)
        try:
            os.mkdir(path)
        except FileExistsError:
            self.tell({"oops": f"Ya hay algo llamado «{files.shown(name)}» aquí."})
        except OSError as error:
            self.tell({"oops": "No tienes permiso para crear carpetas aquí." if isinstance(error, PermissionError) else f"No se pudo crear: {error.strerror}."})
        else:
            self.go(path)

    @staticmethod
    def _bad(name: str) -> str:
        if not name or name in (".", ".."):
            return "Escribe un nombre."
        if "/" in name:
            return "El nombre no puede llevar «/»."
        return "Ese nombre es demasiado largo." if len(os.fsencode(name)) > 255 else ""

    # ------------------------------------------------ la interfaz habla
    def heard(self, order: dict[str, Any]) -> None:
        if self.over:
            return
        if "go" in order:
            self.go(str(order["go"]), str(order.get("pick", "")))
        elif "accept" in order:
            self.choices.update({k: str(v) for k, v in order.get("choices", {}).items() if k in self.choices})
            self.accept([files.real(str(p)) for p in order["accept"]], str(order.get("name", "")), bool(order.get("sure")))
        elif "cancel" in order:
            self.finish(1, {})
        elif "look" in order:
            self.look(str(order["look"]))
        elif "thumb" in order:
            self.thumbs.want(files.real(str(order["thumb"])), 256)
        elif "find" in order:
            self.find(str(order["find"]))
        elif "sort" in order and order["sort"] in files.SORTS:
            self.memory.keep(sort=order["sort"], down=bool(order.get("down")))
            self.go(self.folder, again=True)
        elif "hidden" in order:
            self.memory.keep(hidden=bool(order["hidden"]))
            self.go(self.folder, again=True)
        elif "tiles" in order:
            self.memory.keep(**{self.view: bool(order["tiles"])})
        elif "filter" in order and 0 <= int(order["filter"]) < len(self.filters):
            self.filter = int(order["filter"])
            if order.get("name"):
                self.tell({"name": self.filters[self.filter].rename(str(order["name"]))})
            self.go(self.folder, again=True)
        elif "type" in order:
            self.tell({"fill": files.shown(files.complete(str(order["type"]), "/" if self.folder == files.RECENT else self.folder, self.dirs)), "for": order["type"]})
        elif "mkdir" in order:
            self.create(str(order["mkdir"]))

    def accept(self, chosen: list[str], name: str, sure: bool) -> None:
        if self.mode == "save":
            self._save(name, sure)
            return
        if self.dirs:
            folder = chosen or [self.folder]
            if folder == [files.RECENT] or not all(map(os.path.isdir, folder)):
                self.tell({"oops": "Elige una carpeta."})
            elif self.mode == "folder":
                self.finish(0, {"paths": folder if self.multiple else folder[:1]})
            elif not os.access(folder[0], os.W_OK):
                self.tell({"oops": "No tienes permiso para guardar en esta carpeta."})
            else:
                given: list[str] = []
                for one in self.names:
                    given.append(files.free(folder[0], os.path.basename(one) or "archivo", set(given)))
                self.finish(0, {"paths": [os.path.join(folder[0], one) for one in given]})
            return
        chosen = [os.path.join(self.folder, os.path.expanduser(p)) for p in chosen]
        if len(chosen) == 1 and os.path.isdir(chosen[0]):
            self.go(chosen[0])
        elif lost := next((p for p in chosen if not os.path.isfile(p)), None):
            self.tell({"oops": f"No encuentro «{files.shown(os.path.basename(lost.rstrip('/')) or lost)}»."})
        elif chosen:
            self.finish(0, {"paths": chosen if self.multiple else chosen[:1]})

    def _save(self, name: str, sure: bool) -> None:
        name = name.strip()
        if "/" in name or name.startswith("~"):         # una ruta entera en lugar de un nombre
            path = os.path.join("/" if self.folder == files.RECENT else self.folder, os.path.expanduser(name))
            if os.path.isdir(path):
                self.go(path)
                return
            folder, name = os.path.split(os.path.normpath(path))
        else:
            folder = self.folder
        if problem := self._bad(name):
            self.tell({"oops": problem})
            return
        path = os.path.join(folder, name)
        if not os.path.isdir(folder):
            self.tell({"oops": "Esa carpeta no existe."})
        elif os.path.isdir(path):
            self.go(path)
        elif not os.access(path if os.path.exists(path) else folder, os.W_OK):
            self.tell({"oops": "No tienes permiso para guardar aquí."})
        elif os.path.exists(path) and not sure:
            self.tell({"confirm": files.shown(name)})
        else:
            self.finish(0, {"paths": [path]})

    def finish(self, code: int, result: dict[str, Any]) -> None:
        if self.over:
            return
        self.over = True
        self.thumbs.end()
        self.watch("")
        self.done(code, {**result, "filter": self.filter, "choices": self.choices} if code == 0 else {})
        if code == 0:
            first = result["paths"][0]
            self.memory.keep(last={**self.memory.data["last"], self.mode: files.shown(first if self.mode == "folder" else os.path.dirname(first))})


def describe(kind: str) -> str:
    """El nombre del tipo en el idioma del sistema: «imagen JPEG»."""
    try:
        from gi.repository import Gio

        text = Gio.content_type_get_description(kind) if kind else ""
    except ImportError:
        text = ""
    return text[:1].upper() + text[1:] if text and text != kind else "Archivo"


# ================================================================ D-Bus
def serve() -> int:
    from gi.repository import Gio, GLib

    def plain(method: str, app: str, title: str, options: Any) -> dict[str, Any]:
        """Lo que pide la aplicación, sin tipos de D-Bus."""
        def value(key: str, kind: str, default: Any) -> Any:
            found = options.lookup_value(key, GLib.VariantType(kind))
            return default if found is None else found

        def text(key: str) -> str:
            found = options.lookup_value(key, GLib.VariantType("ay"))
            return os.fsdecode(bytes(found.unpack()).split(b"\0")[0]) if found is not None else ""

        given = options.unpack()
        rules = given.get("filters") or ([given["current_filter"]] if "current_filter" in given else [])
        now = given.get("current_filter")
        ask: dict[str, Any] = {
            "mode": {"SaveFile": "save", "SaveFiles": "files"}.get(method, "folder" if given.get("directory") else "open"),
            "app": app, "title": title, "accept": label(given.get("accept_label", "")), "multiple": bool(given.get("multiple")),
            "filters": [files.Filter(name, rules_) for name, rules_ in rules],
            "filter": next((i for i, f in enumerate(rules) if f == now), 0),
            "folder": text("current_folder"), "name": given.get("current_name", ""),
            "choices": [{"id": i, "label": label(name), "options": [{"value": a, "label": label(b)} for a, b in these],
                         "value": first or (these[0][0] if these else "false")} for i, name, these, first in given.get("choices", [])],
            "names": [os.fsdecode(bytes(n).split(b"\0")[0]) for n in given.get("files", [])],
        }
        if ask["mode"] == "save" and (file := text("current_file")):
            ask.update(folder=os.path.dirname(file), name=ask["name"] or os.path.basename(file), pick=os.path.basename(file))
        return ask

    def label(text: str) -> str:
        """Sin la raya que marca la letra de acceso: «_Guardar»."""
        return text.replace("__", "\0").replace("_", "").replace("\0", "_")

    class Call:
        """Una llamada de principio a fin, la atienda quien la atienda."""

        def __init__(self, service: "Service", method: str, args: Any, invocation: Any) -> None:
            self.service, self.method, self.args, self.invocation = service, method, args, invocation
            self.handle, self.app, _, self.title, _ = args.unpack()
            self.options = args.get_child_value(4)
            self.dialog: Dialog | None = None
            self.line: socket.socket | None = None
            self.inbox, self.sources, self.monitor, self.settling = b"", [], None, 0
            self.ready = self.lent = False
            self.request = service.bus.register_object(self.handle, Gio.DBusNodeInfo.new_for_xml(REQUEST).interfaces[0], self.close, None, None)
            if settings.load()["files"]["picker"] and self.dial():
                self.dialog = Dialog(plain(method, self.app, self.title, self.options), self.tell, self.post, self.done, self.watch)
                self.sources.append(GLib.timeout_add(PATIENCE, self.impatient))
            else:
                self.lend()

        # -------------------------------------------- la interfaz
        def dial(self) -> bool:
            line = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            line.settimeout(3)
            try:
                line.connect(door())
            except OSError:
                line.close()
                return False
            self.line = line
            self.sources.append(GLib.io_add_watch(line.fileno(), GLib.PRIORITY_DEFAULT, GLib.IOCondition.IN | GLib.IOCondition.HUP, self.read))
            return True

        def tell(self, message: dict[str, Any]) -> None:
            if self.line:
                try:
                    self.line.sendall(json.dumps(message, separators=(",", ":")).encode() + b"\n")
                except OSError:
                    self.post(self.lost)

        def post(self, work: Callable[..., None], *args: Any) -> None:
            def once() -> bool:
                work(*args)
                return False
            GLib.idle_add(once)

        def read(self, _source: Any, _condition: Any) -> bool:
            try:
                data = self.line.recv(65536) if self.line else b""
            except OSError:
                data = b""
            if not data:
                self.lost(gone=True)
                return False
            *lines, self.inbox = (self.inbox + data).split(b"\n")
            for line in lines:
                try:
                    order = json.loads(line)
                except ValueError:
                    continue
                self.ready = True
                if self.dialog and isinstance(order, dict):
                    self.dialog.heard(order)
                if not self.line:           # esa orden era la última
                    return False
            return True

        def impatient(self) -> bool:
            self.sources.pop()
            if not self.ready:
                self.lost()
            return False

        def lost(self, gone: bool = False) -> None:
            """La interfaz se ha ido o no contesta."""
            if self.dialog and not self.dialog.over:
                self.dialog.over = True
                self.dialog.thumbs.end()
                self.hang(gone)
                self.lend()

        def hang(self, gone: bool = False) -> None:
            for source in self.sources[1 if gone else 0:]:      # si ha sido `read` quien lo ha visto, su aviso ya se quita solo
                GLib.source_remove(source)
            self.sources.clear()
            self.watch("")
            if self.line:
                self.line.close()
                self.line = None

        def watch(self, folder: str) -> None:
            if self.monitor:
                if folder == self.monitor[0]:
                    return
                self.monitor[1].cancel()
                self.monitor = None
            if self.settling:
                GLib.source_remove(self.settling)
                self.settling = 0
            if folder:
                try:
                    monitor = Gio.File.new_for_path(folder).monitor_directory(Gio.FileMonitorFlags.WATCH_MOVES, None)
                except GLib.Error:
                    return
                monitor.connect("changed", self.stirred)
                self.monitor = (folder, monitor)

        def stirred(self, *_: Any) -> None:
            """Una descarga en marcha avisa sin parar: se mira como mucho dos veces por segundo."""
            if not self.settling:
                self.settling = GLib.timeout_add(500, self.settled)

        def settled(self) -> bool:
            self.settling = 0
            if self.dialog:
                self.dialog.changed()
            return False

        # -------------------------------------------- el de GTK
        def lend(self) -> None:
            self.lent = True
            self.service.bus.call(SPARE, PATH, FACE, self.method, self.args, GLib.VariantType("(ua{sv})"), Gio.DBusCallFlags.NONE, 2**31 - 1, None, self.lender)

        def lender(self, bus: Any, result: Any) -> None:
            try:
                answer = bus.call_finish(result)
            except GLib.Error as error:
                print(f"plisse portal: {error.message}", file=sys.stderr)
                answer = GLib.Variant("(ua{sv})", (2, {}))
            self.answer(answer)

        # -------------------------------------------- respuesta
        def done(self, code: int, result: dict[str, Any]) -> None:
            out: dict[str, Any] = {}
            if code == 0:
                out["uris"] = GLib.Variant("as", [files.uri(p) for p in result["paths"]])
                if self.dialog and self.dialog.filters:
                    given = self.options.lookup_value("filters", GLib.VariantType("a(sa(us))"))
                    out["current_filter"] = given.get_child_value(result["filter"]) if given is not None and given.n_children() \
                        else self.options.lookup_value("current_filter", GLib.VariantType("(sa(us))"))
                if result["choices"]:
                    out["choices"] = GLib.Variant("a(ss)", list(result["choices"].items()))
                if self.method == "OpenFile":
                    out["writable"] = GLib.Variant("b", True)
            self.answer(GLib.Variant("(ua{sv})", (code, out)))
            self.hang()

        def answer(self, value: Any) -> None:
            if self.invocation:
                self.invocation.return_value(value)
                self.invocation = None
                self.service.bus.unregister_object(self.request)
                self.service.over(self)

        def close(self, _bus: Any, _sender: str, _path: str, _face: str, _method: str, _args: Any, invocation: Any) -> None:
            """La aplicación ya no lo necesita."""
            invocation.return_value(None)
            if self.lent:
                self.service.bus.call(SPARE, self.handle, "org.freedesktop.impl.portal.Request", "Close", None, None, Gio.DBusCallFlags.NONE, 5000, None, None)
            elif self.dialog:
                self.dialog.finish(2, {})

    class Service:
        def __init__(self) -> None:
            self.loop, self.calls, self.idle = GLib.MainLoop(), set(), 0
            self.bus = Gio.bus_get_sync(Gio.BusType.SESSION)
            self.bus.register_object(PATH, Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0], self.asked, None, None)
            self.own()
            self.rest()

        def own(self) -> None:
            self.name = Gio.bus_own_name_on_connection(self.bus, NAME, Gio.BusNameOwnerFlags.DO_NOT_QUEUE, None, lambda *_: self.loop.quit())

        def asked(self, _bus: Any, _sender: str, _path: str, _face: str, method: str, args: Any, invocation: Any) -> None:
            if self.idle:
                GLib.source_remove(self.idle)
                self.idle = 0
            self.calls.add(Call(self, method, args, invocation))

        def over(self, call: Call) -> None:
            self.calls.discard(call)
            self.rest()

        def rest(self) -> None:
            if not self.calls and not self.idle:
                self.idle = GLib.timeout_add_seconds(LINGER, self.leave)

        def leave(self) -> bool:
            self.idle = 0
            Gio.bus_unown_name(self.name)
            # Lo que haya llegado mientras se soltaba el nombre todavía se atiende.
            self.bus.flush_sync(None)
            while GLib.MainContext.default().iteration(False):
                pass
            if self.calls:
                self.own()
            else:
                self.loop.quit()
            return False

    Service().loop.run()
    return 0


if __name__ == "__main__":
    try:
        sys.exit(serve())
    except ImportError:
        sys.exit("Falta python-gobject: sudo pacman -S python-gobject")
