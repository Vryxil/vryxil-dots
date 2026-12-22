#!/usr/bin/python3 -I
"""Lo que el núcleo sabe de cada salida de vídeo: qué declara el monitor y qué opciones tiene el controlador.

El mismo archivo se instala como /usr/lib/plisse/screen-range, propiedad del administrador, para lo
único que no puede hacer la sesión: cambiar el rango RGB. El núcleo solo acepta ese cambio de quien
controla la pantalla, que es Hyprland, y Hyprland no lo ofrece. La orden toma prestado su permiso un
instante (`pidfd_getfd`), cambia esa propiedad y nada más. Por eso no importa nada del proyecto.
"""

from __future__ import annotations

import array
import fcntl
import os
import re
import struct
import sys
from pathlib import Path

RANGES = {"auto": "Automatic", "full": "Full", "limited": "Limited 16:235"}
HELPER = "/usr/lib/plisse/screen-range"
PROPERTY = "Broadcast RGB"
_CONNECTOR = 0xC0C0C0C0
_NAME = re.compile(r"[A-Za-z]+(-[A-Z])?-\d{1,3}")


def root() -> Path:
    return Path(os.environ.get("PLISSE_SYSROOT", "/"))


def ports(output: str) -> list[Path]:
    """Carpetas del núcleo para una salida. Con dos gráficas puede haber dos con el mismo nombre: primero la conectada."""
    if not _NAME.fullmatch(output):
        return []
    found = sorted((root() / "sys/class/drm").glob(f"card*-{output}"))
    return sorted(found, key=lambda p: text(p / "status") != "connected")


def text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="replace").strip()
    except OSError:
        return ""


def card(port: Path) -> str:
    return port.name.split("-", 1)[0]


def vendor(output: str) -> str:
    """Fabricante de la gráfica que alimenta la salida: intel, nvidia, amd o vacío."""
    names = {"0x8086": "intel", "0x10de": "nvidia", "0x1002": "amd"}
    return next((names.get(text(p.parent / card(p) / "device/vendor"), "") for p in ports(output)), "")


def edid(output: str) -> bytes:
    for port in ports(output):
        try:
            if data := (port / "edid").read_bytes():
                return data
        except OSError:
            continue
    return b""


def deep_colour(data: bytes) -> bool | None:
    """¿Declara el monitor 10 bits por color o más? None si no lo dice."""
    if len(data) < 128 or not data[20] & 0x80:
        return None
    depth = {1: 6, 2: 8, 3: 10, 4: 12, 5: 14, 6: 16}.get(data[20] >> 4 & 7) if data[19] >= 4 else None
    hdmi = deep = False
    for start in range(128, len(data) - 127, 128):
        block = data[start:start + 128]
        if block[0] != 2:
            continue
        at, end = 4, block[2]
        while at < min(end, 127):
            kind, size = block[at] >> 5, block[at] & 31
            body = block[at + 1:at + 1 + size]
            if kind == 3 and body[:3] == b"\x03\x0c\x00":       # bloque HDMI: sus bits 4 y 5 son 10 y 12 bits
                hdmi, deep = True, len(body) > 5 and bool(body[5] & 0x30)
            at += 1 + size
    if deep or (depth or 0) >= 10:
        return True
    return False if depth or hdmi else None


# ---------------------------------------------------------------- propiedades


def _ioctl(fd: int, number: int, layout: str, *values: int | bytes) -> tuple:
    data = bytearray(struct.pack(layout, *values))
    fcntl.ioctl(fd, 3 << 30 | len(data) << 16 | ord("d") << 8 | number, data)
    return struct.unpack(layout, data)


def properties(fd: int, connector: int) -> dict[str, tuple[int, int, dict[str, int]]]:
    """Nombre → (identificador, valor, opciones) de todo lo que el controlador ofrece en una salida."""
    listing = "=QQIIII"
    count = _ioctl(fd, 0xB9, listing, 0, 0, 0, connector, _CONNECTOR, 0)[2]
    ids, values = array.array("I", [0] * count), array.array("Q", [0] * count)
    count = min(count, _ioctl(fd, 0xB9, listing, ids.buffer_info()[0], values.buffer_info()[0], count, connector, _CONNECTOR, 0)[2])
    out, shape = {}, "=QQII32sII"
    for number, value in zip(ids[:count], values[:count]):
        head = _ioctl(fd, 0xAA, shape, 0, 0, number, 0, b"", 0, 0)
        options: dict[str, int] = {}
        if head[3] & 8 and head[6]:                              # lista de opciones con nombre
            slots = array.array("B", bytes(40 * head[6]))
            _ioctl(fd, 0xAA, shape, 0, slots.buffer_info()[0], number, 0, b"", 0, head[6])
            for at in range(0, len(slots), 40):
                key, label = struct.unpack("=Q32s", slots[at:at + 40].tobytes())
                options[label.split(b"\0")[0].decode()] = key
        out[head[4].split(b"\0")[0].decode()] = (number, value, options)
    return out


def colour_range(output: str) -> str | None:
    """Rango RGB en uso (auto, full, limited), o None si el controlador no lo ofrece."""
    for port in ports(output):
        connector = text(port / "connector_id")
        if not connector:
            continue
        try:
            fd = os.open(root() / "dev/dri" / card(port), os.O_RDWR | os.O_CLOEXEC)
        except OSError:
            continue
        try:
            found = properties(fd, int(connector)).get(PROPERTY)
        except OSError:
            continue
        finally:
            os.close(fd)
        if found:
            return next((k for k, label in RANGES.items() if found[2].get(label) == found[1]), "auto")
    return None


# ---------------------------------------------------------------- orden de administrador


def _borrowed(device: str, user: int):
    """Descriptores de la pantalla que tienen abiertos los programas de esa persona; uno de ellos es el que manda."""
    import ctypes                   # solo hace falta aquí, y tarda en cargarse

    libc = ctypes.CDLL(None, use_errno=True)
    for folder in Path("/proc").iterdir():
        try:
            if not folder.name.isdigit() or folder.stat().st_uid != user:
                continue
            mine = [int(f.name) for f in (folder / "fd").iterdir() if os.readlink(f) == device]
            if not mine:
                continue
            process = os.pidfd_open(int(folder.name))
        except OSError:
            continue
        # Con el proceso ya sujeto se vuelve a mirar de quién es: el número podría haberse reutilizado.
        if folder.stat().st_uid != user:
            mine = []
        for number in mine:
            fd = libc.syscall(438, process, number, 0)           # pidfd_getfd
            if fd >= 0:
                if os.fstat(fd).st_rdev == os.stat(device).st_rdev:      # la pantalla de verdad, no algo con su nombre
                    yield fd
                os.close(fd)
        os.close(process)


def set_range(output: str, what: str, user: int) -> None:
    offered = False
    for port in ports(output):
        connector = int(text(port / "connector_id") or 0)
        for fd in _borrowed(f"/dev/dri/{card(port)}", user):
            found = properties(fd, connector).get(PROPERTY)
            if not found or RANGES[what] not in found[2]:
                break
            offered = True
            try:
                _ioctl(fd, 0xBA, "=QIIII", found[2][RANGES[what]], found[0], connector, _CONNECTOR, 0)
                return
            except PermissionError:
                continue                                          # este no es quien controla la pantalla
    raise RuntimeError(f"Hyprland no tiene el control de {output} en este momento" if offered else f"el controlador no ofrece el rango RGB en {output}")


def main() -> int:
    args = sys.argv[1:]
    os.environ.pop("PLISSE_SYSROOT", None)
    user = os.environ.get("PKEXEC_UID", "")
    if len(args) != 2 or not _NAME.fullmatch(args[0]) or args[1] not in RANGES or not user.isdigit():
        print("uso: pkexec screen-range SALIDA auto|full|limited", file=sys.stderr)
        return 2
    try:
        set_range(args[0], args[1], int(user))
    except (OSError, RuntimeError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
