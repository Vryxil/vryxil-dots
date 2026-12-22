"""Capturas: toda la pantalla, la ventana activa o una zona. Guarda, copia y avisa a la interfaz.

`bin/plisse` llama aquí directamente, sin cargar el resto: entre la tecla y la foto debe pasar lo mínimo.
"""

from __future__ import annotations

import fcntl
import json
import shutil
import struct
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

from . import hypr, paths, shell

KINDS = ("screen", "window", "area")


class CaptureError(RuntimeError):
    pass


def folder() -> Path:
    return paths.pictures() / "Capturas"


def target(now: datetime) -> Path:
    """Un nombre libre: dos capturas en el mismo segundo no se pisan."""
    base = folder()
    base.mkdir(parents=True, exist_ok=True)
    stem = now.strftime("%Y-%m-%d_%H-%M-%S")
    path, n = base / f"{stem}.png", 2
    while path.exists():
        path, n = base / f"{stem}_{n}.png", n + 1
    return path


def screens() -> dict[int, tuple[int, int, int, int]]:
    """Rectángulo de cada monitor en coordenadas del escritorio (escala y giro incluidos)."""
    out = {}
    for m in hypr.query("monitors"):
        w, h = (m["height"], m["width"]) if m.get("transform", 0) % 2 else (m["width"], m["height"])
        out[m["id"]] = (m["x"], m["y"], round(w / m["scale"]), round(h / m["scale"]))
    return out


def clip(box: tuple[int, int, int, int], frame: tuple[int, int, int, int]) -> tuple[int, int, int, int] | None:
    """La parte de una ventana que cae dentro de su monitor."""
    x, y = max(box[0], frame[0]), max(box[1], frame[1])
    w, h = min(box[0] + box[2], frame[0] + frame[2]) - x, min(box[1] + box[3], frame[1] + frame[3]) - y
    return (x, y, w, h) if w > 0 and h > 0 else None


def geometry(box: tuple[int, int, int, int]) -> str:
    return "{},{} {}x{}".format(*box)


def window() -> str:
    active = hypr.query("activewindow")
    frame = screens().get(active.get("monitor")) if active else None
    box = clip((*active["at"], *active["size"]), frame) if frame else None
    if not box:
        raise CaptureError("No hay ninguna ventana activa")
    return geometry(box)


def choices() -> str:
    """Ventanas a la vista y monitores: con un clic se elige lo que haya debajo, sin arrastrar."""
    frames = screens()
    shown = {m[key]["id"] for m in hypr.query("monitors") for key in ("activeWorkspace", "specialWorkspace") if m.get(key, {}).get("id")}
    boxes = [clip((*c["at"], *c["size"]), frames[c["monitor"]]) for c in hypr.query("clients")
             if c["mapped"] and not c["hidden"] and c["workspace"]["id"] in shown and c["monitor"] in frames]
    return "\n".join(geometry(b) for b in [*frames.values(), *boxes] if b)


def look() -> list[str]:
    """Los colores del tema para el recuadro de selección."""
    try:
        colors = json.loads((paths.state() / "palette.json").read_text(encoding="utf-8"))["colors"]
        ground, accent = colors["shadow"], colors["accent"]
    except (OSError, ValueError, KeyError):
        ground, accent = "#1b1419", "#cfb2c8"
    return ["-d", "-w", "2", "-b", ground + "80", "-c", accent + "ff", "-s", "#00000000", "-B", accent + "26", "-F", "Hanken Grotesk"]


def area() -> str | None:
    """La zona elegida, o None si se cancela con Esc."""
    try:
        options = choices()
    except hypr.HyprError:
        options = ""
    done = subprocess.run([need("slurp"), *look()], input=options, capture_output=True, text=True, check=False)
    if done.returncode == 0:
        return done.stdout.strip()
    if "cancel" in done.stderr.lower():
        return None
    raise CaptureError(done.stderr.strip() or "No se ha podido elegir la zona")


def need(tool: str) -> str:
    found = shutil.which(tool)
    if not found:
        raise CaptureError(f"Falta {tool}: sudo pacman -S --needed {'wl-clipboard' if tool == 'wl-copy' else tool}")
    return found


def size(path: Path) -> tuple[int, int]:
    """Medidas de un PNG, leídas de su cabecera."""
    with path.open("rb") as file:
        head = file.read(24)
    return struct.unpack(">II", head[16:24]) if head[:4] == b"\x89PNG" and len(head) == 24 else (0, 0)


def copy(path: Path) -> bool:
    # wl-copy se queda sirviendo el portapapeles: sin tuberías, para no esperar a que termine.
    tool = shutil.which("wl-copy")
    if not tool:
        return False
    with path.open("rb") as file:
        return subprocess.run([tool, "-t", "image/png"], stdin=file, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False).returncode == 0


def take(kind: str) -> Path | None:
    grim = need("grim")
    region = {"screen": lambda: "", "window": window, "area": area}[kind]()
    if region is None:
        return None
    time.sleep(0.07)                # que se retiren el recuadro y la tarjeta de la captura anterior
    path = target(datetime.now())
    # Nivel 3: la mitad de espera que el normal, por un archivo algo mayor.
    done = subprocess.run([grim, "-l", "3", *(["-g", region] if region else []), str(path)], capture_output=True, text=True, timeout=30, check=False)
    if done.returncode or not path.exists():
        raise CaptureError(done.stderr.strip() or "grim no ha podido leer la pantalla")
    return path


def main(argv: list[str]) -> int:
    if len(argv) != 1 or argv[0] not in KINDS:
        print(f"uso: plisse capture {' | '.join(KINDS)}", file=sys.stderr)
        return 2
    with (paths.runtime() / "capture.lock").open("w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:
            return 0                # ya se está eligiendo una zona
        try:
            path = take(argv[0])
            if path is None:
                return 0
            copied = copy(path)
            message = ("done", str(path), "{} × {}".format(*size(path)), paths.tilde(path.parent), "1" if copied else "")
            print(path)
            code = 0
        except (CaptureError, hypr.HyprError, OSError, subprocess.SubprocessError) as error:
            message, code = ("failed", str(error)), 1
            print(f"plisse: {error}", file=sys.stderr)
    try:
        shell.call("capture", *message)
    except (RuntimeError, subprocess.SubprocessError):
        pass                        # sin interfaz, la captura ya está hecha
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
