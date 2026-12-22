"""Brillo de los monitores externos, hablando con ellos por el propio cable de vídeo (DDC/CI).

  plisse ddc list                   qué monitores responden
  plisse ddc up | down              un paso en la pantalla con el foco, si la interfaz no está en marcha
  plisse ddc serve SALIDA[=VALOR]…  lo que usa la interfaz: lee valores por la entrada y contesta en JSON

`serve` atiende cada monitor en un hilo y se queda solo con el último valor pedido: al arrastrar el
deslizador el monitor va tan rápido como puede y nunca se forma cola. Se cierra solo al poco de no
usarse, así que en reposo no hay ningún proceso.
"""

from __future__ import annotations

import fcntl
import json
import os
import select
import sys
import threading
import time
from pathlib import Path

from . import drm

IDLE = 20.0             # segundos sin órdenes antes de cerrarse
GAP = .05               # pausa que la norma exige entre una orden y la siguiente
STEP = 5
_BRIGHTNESS = 0x10
WHY = {
    "setup": "Falta el permiso para hablar con el monitor. Vuelve a ejecutar install.sh y, si sigue igual, reinicia el equipo.",
    "silent": "El monitor no responde. Activa DDC/CI en su propio menú; algunos adaptadores y bases tampoco lo dejan pasar.",
    "unsupported": "El monitor responde, pero no deja cambiar el brillo desde el equipo.",
    "nobus": "Esta conexión no permite hablar con el monitor.",
}


class Fault(Exception):
    """El motivo es una clave de WHY."""


def _sum(first: int, data: bytes) -> int:
    for byte in data:
        first ^= byte
    return first


def buses(output: str) -> list[int]:
    """Buses por los que se puede llegar al monitor, el más probable primero."""
    found: list[int] = []
    for port in drm.ports(output)[:1]:
        # En DisplayPort el canal auxiliar cuelga de la propia salida; en HDMI y DVI es un enlace llamado «ddc».
        for path in (*sorted(port.glob("i2c-*")), *sorted(port.glob("drm_dp_aux*/i2c-*")), port / "ddc"):
            name = path.resolve().name if path.exists() else ""
            if name.startswith("i2c-") and int(name[4:]) not in found:
                found.append(int(name[4:]))
    if not found:       # NVIDIA no enlaza sus buses con las salidas: se reconoce el monitor por su ficha
        for path in (drm.root() / "sys/bus/i2c/devices").glob("i2c-*"):
            if "nvidia" in drm.text(path / "name").lower():
                found.append(int(path.name[4:]))
        found.sort()
    return found


class Monitor:
    def __init__(self, output: str) -> None:
        self.output = output
        self.fd = -1
        self.max = 100
        self.ready = 0.0

    def open(self) -> None:
        found, wanted = buses(self.output), drm.edid(self.output)[:128]
        if not found:
            raise Fault("nobus")
        locked = False
        for number in found:
            try:
                fd = os.open(drm.root() / f"dev/i2c-{number}", os.O_RDWR | os.O_CLOEXEC)
            except OSError:
                locked = True
                continue
            if len(found) == 1 or not wanted or self._sheet(fd) == wanted:
                fcntl.ioctl(fd, 0x0703, 0x37)                     # I2C_SLAVE: dirección de DDC/CI
                self.fd = fd
                return
            os.close(fd)
        raise Fault("setup" if locked else "silent")

    @staticmethod
    def _sheet(fd: int) -> bytes:
        try:
            fcntl.ioctl(fd, 0x0703, 0x50)
            os.write(fd, b"\0")
            return os.read(fd, 128)
        except OSError:
            return b""

    def close(self) -> None:
        if self.fd >= 0:
            os.close(self.fd)
            self.fd = -1

    def _send(self, *body: int) -> None:
        data = bytes([0x51, 0x80 | len(body), *body])
        time.sleep(max(0.0, self.ready - time.monotonic()))
        try:
            os.write(self.fd, data + bytes([_sum(0x6E, data)]))
        finally:
            self.ready = time.monotonic() + GAP

    def read(self) -> int:
        """Brillo actual. Los monitores fallan a menudo una vez: se insiste dando cada vez más tiempo."""
        heard = False
        for wait in (.04, .06, .09, .14):
            try:
                self._send(0x01, _BRIGHTNESS)
                time.sleep(wait)
                data = os.read(self.fd, 11)
            except OSError:
                continue
            finally:
                self.ready = time.monotonic() + GAP
            if len(data) == 11 and data[1:3] == b"\x88\x02" and data[4] == _BRIGHTNESS and _sum(0x50, data[:10]) == data[10]:
                if data[3]:
                    raise Fault("unsupported")
                self.max = max(1, data[6] << 8 | data[7])
                return data[8] << 8 | data[9]
            heard = heard or data[:1] == b"\x6e"
        raise Fault("silent")

    def write(self, value: int) -> None:
        for _ in range(3):
            try:
                self._send(0x03, _BRIGHTNESS, value >> 8, value & 255)
                return
            except OSError:
                continue
        raise Fault("silent")


# ---------------------------------------------------------------- servicio para la interfaz


class _Worker(threading.Thread):
    """Un monitor. `wanted` guarda solo lo último que se ha pedido."""

    def __init__(self, output: str, say, first: int | None = None) -> None:
        super().__init__(daemon=True)
        self.monitor, self.say = Monitor(output), say
        self.wake = threading.Condition()
        self.wanted = first             # con una orden por delante no se pierde tiempo en leer antes
        self.ask = first is None
        self.busy = True

    def put(self, value: int | None) -> None:
        with self.wake:
            if value is None:
                self.ask = True
            else:
                self.wanted = value
            self.busy = True
            self.wake.notify()

    def run(self) -> None:
        sent: int | None = None
        while True:
            with self.wake:
                # Tras una orden se espera a que no lleguen más y se comprueba que el monitor obedeció: la norma no las confirma.
                while self.wanted is None and (sent is not None or not self.ask):
                    self.busy = sent is not None
                    if not self.wake.wait(.15 if sent is not None else None):
                        break
                value, self.wanted, self.ask, self.busy = self.wanted, None, self.wanted is not None and self.ask, True
            try:
                if self.monitor.fd < 0:
                    self.monitor.open()
                if value is not None:
                    self.monitor.write(value)
                    sent = value
                    continue
                now = self.monitor.read()
                if sent is not None and now != sent:
                    self.monitor.write(sent)
                    now = self.monitor.read()
                self.say({"output": self.monitor.output, "value": now, "max": self.monitor.max, "asked": sent})
                sent = None
            except Fault as fault:
                sent = None
                self.monitor.close()
                self.say({"output": self.monitor.output, "error": str(fault), "why": WHY[str(fault)]})
            except OSError:
                sent = None
                self.monitor.close()
                self.say({"output": self.monitor.output, "error": "silent", "why": WHY["silent"]})


def serve(outputs: list[str]) -> int:
    lock = threading.Lock()

    def say(message: dict) -> None:
        with lock:
            os.write(1, (json.dumps(message) + "\n").encode())

    workers: dict[str, _Worker] = {}
    for spec in outputs:
        name, _, value = spec.partition("=")
        workers[name] = _Worker(name, say, int(value) if value.isdigit() else None)
        workers[name].start()
    pending, last = b"", time.monotonic()
    while True:
        busy = any(w.busy for w in workers.values())
        left = last + IDLE - time.monotonic()
        if left <= 0 and not busy:
            return 0
        if not select.select([0], [], [], max(left, .5))[0]:
            continue
        chunk = os.read(0, 4096)
        if not chunk:
            break
        *lines, pending = (pending + chunk).split(b"\n")
        for line in lines:
            name, _, value = line.decode(errors="replace").strip().partition(" ")
            if name in workers and (value == "?" or value.isdigit()):
                workers[name].put(None if value == "?" else min(int(value), 0xFFFF))
        last = time.monotonic()
    # La interfaz ha cerrado la entrada: se termina lo que estuviera a medias.
    limit = time.monotonic() + 1.5
    while any(w.busy for w in workers.values()) and time.monotonic() < limit:
        time.sleep(.02)
    return 0


# ---------------------------------------------------------------- órdenes sueltas


def external(output: str) -> bool:
    """Los nombres que no son de un monitor de verdad son los mismos que descarta shell/core/Brightness.qml."""
    return not output.startswith(("eDP", "LVDS", "DSI", "HEADLESS", "WAYLAND", "X11"))


def survey(outputs: list[str]) -> list[dict]:
    """Estado de varios monitores a la vez: tarda lo que el más lento."""
    out: dict[str, dict] = {}

    def look(name: str) -> None:
        monitor = Monitor(name)
        try:
            monitor.open()
            out[name] = {"output": name, "value": monitor.read(), "max": monitor.max}
        except Fault as fault:
            out[name] = {"output": name, "error": str(fault), "why": WHY[str(fault)]}
        except OSError:
            out[name] = {"output": name, "error": "silent", "why": WHY["silent"]}
        finally:
            monitor.close()

    threads = [threading.Thread(target=look, args=(name,)) for name in outputs]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join()
    return [out[name] for name in outputs]


def main(args: list[str]) -> int:
    what = args[0] if args else "list"
    if what == "serve":
        return serve(args[1:])
    from . import hypr

    try:
        monitors = [m for m in hypr.query("monitors") if external(m["name"])]
        if what == "list":
            print(json.dumps(survey([m["name"] for m in monitors]), ensure_ascii=False, indent=1))
            return 0
        if what not in ("up", "down"):
            print("uso: plisse ddc list | up | down", file=sys.stderr)
            return 2
        name = next((m["name"] for m in monitors if m.get("focused")), "")
        if not name:
            raise RuntimeError("esta pantalla no permite cambiar el brillo")
        monitor = Monitor(name)
        monitor.open()
        now = monitor.read()
        step = max(1, round(monitor.max * STEP / 100))
        monitor.write(max(max(1, monitor.max // 100), min(monitor.max, now + (step if what == "up" else -step))))
    except Fault as fault:
        print(f"plisse: {WHY[str(fault)]}", file=sys.stderr)
        return 1
    except (RuntimeError, OSError) as error:
        print(f"plisse: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
