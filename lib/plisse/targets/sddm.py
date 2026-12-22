"""Tu fondo, tu paleta y tu retrato para la pantalla de entrada.

El tema de SDDM es del administrador; esta carpeta es tuya y solo contiene datos.
"""

from __future__ import annotations

import os
from pathlib import Path
from typing import Any
from zlib import crc32

from .. import library, paths

WIDTH = 2560


def _picture(source: Path, target: Path, width: int, square: bool = False) -> None:
    """Copia ligera, ya girada según su EXIF, que se sustituye de una vez."""
    from PIL import Image, ImageOps

    Image.MAX_IMAGE_PIXELS = library.MAX_PIXELS
    with Image.open(source) as image:
        image.draft("RGB", (width, width))
        picture = ImageOps.exif_transpose(image).convert("RGB")
        if square:
            picture = ImageOps.fit(picture, (width, width))
        picture.thumbnail((width, width), Image.Resampling.LANCZOS)
        temp = target.with_name(f".{target.name}.nuevo")
        picture.save(temp, "JPEG", quality=92, subsampling=0)
        temp.chmod(0o644)
        os.replace(temp, target)


def _stamp(path: Path | None) -> str:
    try:
        stat = path.stat()          # type: ignore[union-attr]
        return f"{crc32(str(path).encode()):x}-{stat.st_mtime_ns:x}-{stat.st_size:x}"
    except (OSError, AttributeError):
        return ""


def portrait() -> Path | None:
    home = Path.home()
    places = (home / ".face.icon", home / ".face", Path("/var/lib/AccountsService/icons") / paths.greeter().name)
    return next((p for p in places if p.is_file()), None)


def apply(theme: dict[str, Any], cfg: dict[str, Any]) -> str:
    folder = paths.greeter()
    if not folder.is_dir():
        return "sin instalar; se añade con el instalador"
    look, conf = cfg["appearance"], folder / "theme.conf"
    try:
        before = dict(line.split("=", 1) for line in conf.read_text(encoding="utf-8").splitlines() if "=" in line)
    except OSError:
        before = {}
    render = library.current().get("render", "")
    stamps = {}
    for name, source, width, square in (("wallpaper", Path(render) if render else None, WIDTH, False), ("portrait", portrait(), 320, True)):
        stamps[name], target = _stamp(source), folder / f"{name}.jpg"
        if not stamps[name]:
            target.unlink(missing_ok=True)
        elif before.get(name) != stamps[name] or not target.exists():
            try:
                _picture(source, target, width, square)
            except (OSError, ValueError, SyntaxError):
                stamps[name] = ""   # una imagen ilegible no impide que lleguen los colores
    colors = " ".join(f"{key}:{value}" for key, value in theme["colors"].items() if not key.startswith("ansi"))
    rows = {"mode": theme["mode"], "motion": look["motion"], "grain": str(look["grain"]).lower(), "clock24": str(look["clock24"]).lower(),
            "fit": cfg["wallpapers"]["fit"], **stamps, "colors": f'"{colors}"'}
    paths.write(conf, "[General]\n" + "".join(f"{key}={value}\n" for key, value in rows.items()))
    return "preparado para la próxima entrada"
