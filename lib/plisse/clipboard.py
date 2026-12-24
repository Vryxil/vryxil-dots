"""Historial del portapapeles sobre wl-clipboard + cliphist, con privacidad primero.

* Lo marcado como sensible por la aplicación de origen nunca se guarda.
* El historial vive en memoria (XDG_RUNTIME_DIR) salvo que se pida lo contrario.
* Se pueden excluir aplicaciones, filtrar secretos evidentes y pausar la captura.
"""

from __future__ import annotations

import fcntl
import json
import os
import re
import signal
import subprocess
import sys
import time
from pathlib import Path
from typing import Any

from . import hypr, paths, settings

MAX_TEXT = 2_000_000
MAX_IMAGE = 24_000_000
ALL_IMAGES = {"session": 256_000_000, "disk": 1_000_000_000}     # lo que pueden sumar las imágenes guardadas
BINARY = re.compile(r"^\[\[ binary data (\S+ \S+) (\w+) (\d+)x(\d+) \]\]$")
UNITS = {"B": 1, "KiB": 1 << 10, "MiB": 1 << 20}
SECRETS = [re.compile(p) for p in (
    r"-----BEGIN [A-Z ]*PRIVATE KEY-----",
    r"^(gh[pousr]_|github_pat_|glpat-|xox[abprs]-|sk-|rk_live_|sk_live_|AKIA|ASIA|AIza|ya29\.)[\w\-.]{12,}$",
    r"^eyJ[\w-]{10,}\.[\w-]{10,}\.[\w-]{10,}$",
    r"^otpauth://",
)]


def database(cfg: dict[str, Any] | None = None) -> Path:
    cfg = cfg or settings.load()
    return paths.state() / "clipboard" / "history.db" if cfg["clipboard"]["persist"] == "disk" else paths.runtime() / "clipboard.db"


def _pause_file() -> Path:
    return paths.runtime() / "clipboard-paused"


def _thumbs() -> Path:
    path = paths.runtime() / "clipboard-previews"
    path.mkdir(mode=0o700, exist_ok=True)
    return path


def _sweep(age: float) -> None:
    """Retira las vistas previas que nadie ha mirado en `age` segundos. Son copias: si hacen falta, se vuelven a sacar."""
    limit = time.time() - age
    for file in _thumbs().iterdir():
        try:
            if file.stat().st_mtime < limit:
                file.unlink()
        except FileNotFoundError:
            pass


def _cliphist(*args: str, data: bytes | None = None, cfg: dict[str, Any] | None = None) -> bytes:
    cfg = cfg or settings.load()
    db = database(cfg)
    db.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    try:
        done = subprocess.run(["cliphist", "-db-path", str(db), "-max-items", str(cfg["clipboard"]["maxItems"]), "-preview-width", "400", *args],
                              input=data if data is not None else b"", capture_output=True, timeout=10, check=False)
    except FileNotFoundError:
        raise RuntimeError("cliphist no está instalado") from None
    if db.exists():
        os.chmod(db, 0o600)
    if done.returncode:
        raise RuntimeError(done.stderr.decode(errors="replace").strip() or "cliphist falló")
    return done.stdout


# ---------------------------------------------------------------- captura

def _luhn(digits: str) -> bool:
    total = 0
    for i, ch in enumerate(reversed(digits)):
        n = int(ch) * (2 if i % 2 else 1)
        total += n - 9 if n > 9 else n
    return total % 10 == 0


def secret(text: str) -> bool:
    """Secretos evidentes: claves privadas, tokens con prefijo conocido y tarjetas."""
    text = text.strip()
    if any(p.search(text) for p in SECRETS):
        return True
    card = re.sub(r"[ -]", "", text)
    return card.isdigit() and 13 <= len(card) <= 19 and card[0] in "23456" and _luhn(card)


def _excluded(cfg: dict[str, Any]) -> bool:
    names = {a.casefold() for a in cfg["clipboard"]["excludeApps"] if a}
    if not names or not hypr.available():
        return False
    try:
        window = hypr.query("activewindow")
    except hypr.HyprError:
        return False
    return bool(isinstance(window, dict) and names & {str(window.get("class", "")).casefold(), str(window.get("initialClass", "")).casefold()})


def store(kind: str) -> None:
    """La invoca wl-paste en cada copia; el contenido llega por la entrada estándar."""
    cfg = settings.load()
    limit = MAX_IMAGE if kind == "image" else MAX_TEXT
    data = sys.stdin.buffer.read(limit + 1)
    clip = cfg["clipboard"]
    # wl-paste informa: data, nil, clear o sensitive (pista x-kde-passwordManagerHint).
    if os.environ.get("CLIPBOARD_STATE", "data") != "data":
        return
    if not data.strip() or len(data) > limit or not clip["enabled"] or _pause_file().exists():
        return
    if kind == "image" and not clip["images"]:
        return
    if kind == "text" and clip["filterSecrets"] and secret(data.decode(errors="replace")):
        return
    if _excluded(cfg):
        return
    _cliphist("store", data=data, cfg=cfg)
    _sweep(600)
    if kind == "image":
        _trim(cfg)


def _trim(cfg: dict[str, Any]) -> None:
    """Olvida las imágenes más antiguas cuando pesan demasiado. `cliphist` solo cuenta elementos, y doscientas capturas
    grandes son un giga: llenarían la carpeta de la sesión, que es memoria y la comparten Wayland y el sonido."""
    db = database(cfg)
    if not db.exists():                 # `cliphist` no guarda imágenes de más de 5 MB: puede no haber nada todavía
        return
    disk = os.statvfs(db.parent)
    room = min(ALL_IMAGES[cfg["clipboard"]["persist"]], disk.f_blocks * disk.f_frsize // 4)
    if db.stat().st_size <= room:       # lo normal: no hay nada que mirar
        return
    total, old = 0, []
    for number, preview in _lines(cfg):
        image = BINARY.match(preview)
        if image:
            amount, unit = image[1].split()
            first, total = total == 0, total + int(float(amount) * UNITS.get(unit, 1))
            if total > room and not first:      # la última copiada se queda siempre
                old.append(number)
    if old:
        _cliphist("delete", data="".join(f"{n}\t\n" for n in old).encode(), cfg=cfg)


def watch() -> int:
    """Vigila el portapapeles. Un único proceso por sesión; sus hijos mueren con él."""
    lock = open(paths.runtime() / "clipboard.lock", "w")  # noqa: SIM115 - debe seguir abierto
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        print("El portapapeles ya está en marcha", file=sys.stderr)
        return 0
    from .process import tie            # aquí y no arriba: `store` se ejecuta con cada copia y no lo necesita

    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    me = [sys.executable, "-m", "plisse.clipboard", "store"]
    try:
        children = [subprocess.Popen(["wl-paste", "--type", kind, "--watch", *me, kind], preexec_fn=tie, stdin=subprocess.DEVNULL)
                    for kind in ("text", "image")]
    except FileNotFoundError:
        print("wl-paste no está instalado", file=sys.stderr)
        return 1
    try:
        os.wait()           # si uno termina (se cerró la sesión), no tiene sentido seguir
    finally:
        for child in children:
            child.terminate()
    return 0


# ---------------------------------------------------------------- consulta y uso

def _classify(text: str) -> str:
    text = text.strip()
    if re.fullmatch(r"#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})", text):
        return "color"
    if re.fullmatch(r"(https?|ftp)://\S+", text):
        return "link"
    if re.fullmatch(r"(file://|~?/)\S.*", text) and "\n" not in text:
        return "path"
    if re.search(r"[{};]\s*$|^\s*(def|class|import|from|const|let|function|#include|<\w+|\$ )", text, re.M):
        return "code"
    return "text"


def _lines(cfg: dict[str, Any] | None = None) -> list[tuple[str, str]]:
    """(número, resumen) de cada elemento, del más nuevo al más antiguo."""
    rows = (line.partition("\t") for line in _cliphist("list", cfg=cfg).decode(errors="replace").splitlines())
    return [(number, preview) for number, _, preview in rows]


def entries(limit: int = 200) -> list[dict[str, Any]]:
    _sweep(10)                          # al abrir el historial, la interfaz olvida lo que miró la vez anterior
    db = database()
    if not db.exists():
        return []
    out = []
    for number, preview in _lines()[:limit]:
        image = BINARY.match(preview)
        if image:
            out.append({"id": number, "kind": "image", "text": f"{image[3]} × {image[4]}", "size": image[1].replace("KiB", "KB"),
                        "format": image[2].upper(), "width": int(image[3]), "height": int(image[4])})
        else:
            out.append({"id": number, "kind": _classify(preview), "text": preview})
    return out


def _line(number: str) -> bytes:
    if not number.isdigit():
        raise ValueError("identificador no válido")
    return f"{number}\t".encode()


def show(number: str) -> dict[str, Any]:
    """Contenido de una entrada, recortado para la vista previa."""
    data = _cliphist("decode", data=_line(number))
    if data[:4] in (b"\x89PNG", b"\xff\xd8\xff\xe0", b"\xff\xd8\xff\xe1", b"GIF8", b"RIFF") or data[:2] in (b"BM", b"\xff\xd8"):
        file = _thumbs() / number
        try:
            os.utime(file)              # se está mirando: que no la retire `_sweep`
        except FileNotFoundError:
            file.write_bytes(data)
            file.chmod(0o600)
        return {"id": number, "image": str(file)}
    text = data.decode(errors="replace")
    return {"id": number, "text": text[:6000], "length": len(text), "lines": text.count("\n") + 1}


def copy(number: str, paste: bool = False) -> None:
    data = _cliphist("decode", data=_line(number))
    # wl-copy queda sirviendo el contenido en segundo plano; no se le puede dejar la salida heredada.
    subprocess.run(["wl-copy"], input=data, check=True, timeout=5, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if paste and hypr.available():
        window = hypr.query("activewindow")
        if window:
            terminal = re.search(r"kitty|foot|alacritty|konsole|wezterm|ghostty|terminal", str(window.get("class", "")), re.I)
            mods = "CTRL SHIFT" if terminal else "CTRL"
            hypr.run(f'hl.dispatch(hl.dsp.send_shortcut({{ mods = "{mods}", key = "V", window = "activewindow" }}))')


def delete(number: str) -> None:
    _cliphist("delete", data=_line(number))
    (_thumbs() / number).unlink(missing_ok=True)


def _erase(db: Path) -> None:
    if db.exists():
        # Se sobrescribe antes de borrar: en un SSD no es una garantía absoluta, pero no cuesta nada.
        size = db.stat().st_size
        with open(db, "r+b") as handle:
            handle.write(b"\0" * size)
            handle.flush()
            os.fsync(handle.fileno())
        db.unlink()


def wipe() -> None:
    """Olvida todo: historial, vistas previas y lo que haya ahora mismo en el portapapeles."""
    _erase(database())
    for file in _thumbs().iterdir():
        file.unlink(missing_ok=True)
    if os.environ.get("WAYLAND_DISPLAY"):
        try:
            subprocess.run(["wl-copy", "--clear"], check=False, timeout=5, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except FileNotFoundError:
            pass


def pause(on: bool | None = None) -> bool:
    """Modo privado: mientras dure, no se guarda nada. Se levanta al cerrar sesión."""
    path = _pause_file()
    on = not path.exists() if on is None else on
    if on:
        path.touch(mode=0o600)
    else:
        path.unlink(missing_ok=True)
    return on


def persist(where: str) -> None:
    """Cambia dónde vive el historial. Al pasar a «session» se borra la copia en disco."""
    old = database()
    data = old.read_bytes() if old.exists() else None
    new = database(settings.put("clipboard.persist", where))
    if new != old and data is not None:
        new.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
        new.write_bytes(data)
        new.chmod(0o600)
        _erase(old)


def status() -> dict[str, Any]:
    return {"paused": _pause_file().exists(), "persist": settings.get("clipboard.persist"), "entries": entries()}


# ---------------------------------------------------------------- orden

VERBS = ("watch", "store", "list", "show", "copy", "paste", "delete", "wipe", "pause", "persist")


def run(what: str, value: str = "") -> int:
    match what:
        case "watch":
            return watch()
        case "store":
            store(value or "text")
        case "list":
            print(json.dumps(status(), ensure_ascii=False))
        case "show":
            print(json.dumps(show(value), ensure_ascii=False))
        case "copy" | "paste":
            copy(value, paste=what == "paste")
        case "delete":
            delete(value)
        case "wipe":
            wipe()
            print("Portapapeles vacío")
        case "pause":
            on = pause({"on": True, "off": False}.get(value))
            print("Modo privado activado" if on else "Modo privado desactivado")
        case "persist":
            persist(value or "session")
    return 0


def main(args: list[str]) -> int:
    """Entrada directa, sin pasar por el resto de `plisse`: esto se ejecuta con cada cosa que copias."""
    if len(args) not in (1, 2) or args[0] not in VERBS:
        from .cli import main as full

        return full(["clip", *args])
    try:
        return run(*args)
    except (ValueError, RuntimeError, OSError, subprocess.SubprocessError) as error:
        print(f"plisse: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
