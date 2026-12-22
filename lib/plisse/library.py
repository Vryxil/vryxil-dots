"""Biblioteca de fondos: descubre imágenes, crea miniaturas y mide su color.

El resultado es un índice JSON que lee la interfaz. Es incremental: solo se
trabaja con las imágenes nuevas o modificadas.
"""

from __future__ import annotations

import json
import os
import re
from pathlib import Path
from typing import Any

from . import paths, settings
from .color import palette
from .color.extract import Seed, from_image
from .color.oklch import lch_from_hex

EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".avif", ".bmp", ".tif", ".tiff", ".gif",
              ".heic", ".heif", ".jxl", ".svg", ".tga", ".jp2"}
# Qt los abre siempre; el resto se convierte una vez para no depender de complementos.
NATIVE = {"JPEG", "PNG", "WEBP"}
PREVIEW = 1280
INDEX_VERSION = 5
MAX_PIXELS = 200_000_000


def index_file() -> Path:
    return paths.cache() / "library.json"


def _read(path: Path, default: Any) -> Any:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return default


def pretty(path: Path) -> str:
    """«sunset_over-the.sea (4K)» → «Sunset over the sea»."""
    name = re.sub(r"[_\-.]+", " ", re.sub(r"[\(\[].*?[\)\]]", " ", path.stem))
    name = re.sub(r"\b(\d{3,5}x\d{3,5}|[248]k)\b", " ", name, flags=re.I)
    name = re.sub(r"\s+", " ", name).strip() or path.stem
    return name[0].upper() + name[1:]


def tones(image: Any) -> list[str]:
    """Cinco tonos de la imagen, de oscuro a claro: su carta de color en la galería."""
    small = image.resize((64, 40))
    raw = small.tobytes()
    pixels = sorted(zip(raw[0::3], raw[1::3], raw[2::3]), key=lambda p: p[0] * 299 + p[1] * 587 + p[2] * 114)
    size = len(pixels) // 5
    bands = (pixels[i * size + size // 4:(i + 1) * size - size // 4] for i in range(5))
    return ["#%02x%02x%02x" % tuple(round(sum(p[k] for p in band) / len(band)) for k in range(3)) for band in bands]


def discover(cfg: dict[str, Any]) -> tuple[list[tuple[Path, str]], list[dict[str, str]]]:
    """Archivos candidatos con su colección, más las carpetas que no se pudieron leer."""
    found: dict[str, tuple[Path, str]] = {}
    problems: list[dict[str, str]] = []
    roots = [(d, None) for d in settings.wallpaper_dirs(cfg)]
    if cfg["wallpapers"]["bundled"]:
        roots.append((paths.bundled_wallpapers(), "Plissé"))
    for root, label in roots:
        if not root.is_dir():
            if label is None:
                problems.append({"path": paths.tilde(root), "reason": "La carpeta no existe"})
            continue
        for folder, dirs, files in os.walk(root, followlinks=False, onerror=lambda e: problems.append(
                {"path": paths.tilde(e.filename), "reason": e.strerror or "No se puede leer"})):
            dirs[:] = sorted(d for d in dirs if not d.startswith(".")) if cfg["wallpapers"]["recursive"] else []
            relative = Path(folder).relative_to(root)
            group = label or (pretty(Path(relative.parts[0])) if relative.parts else "")
            for name in files:
                if not name.startswith(".") and Path(name).suffix.lower() in EXTENSIONS:
                    full = Path(folder) / name
                    found.setdefault(str(full.resolve()), (full, group))
    return list(found.values()), problems


class Passing(ValueError):
    """Fallo del sistema y no de la imagen (permisos, disco lleno): se reintenta en la próxima revisión."""


def measure(path: Path, group: str) -> dict[str, Any]:
    """Abre la imagen, guarda su vista previa y calcula su semilla. Lanza ValueError si no sirve."""
    from hashlib import sha1

    from PIL import Image, ImageOps, UnidentifiedImageError

    Image.MAX_IMAGE_PIXELS = MAX_PIXELS
    stat = path.stat()
    key = sha1(f"{path}|{stat.st_mtime_ns}|{stat.st_size}".encode()).hexdigest()[:20]
    folder = paths.cache() / "previews"
    folder.mkdir(parents=True, exist_ok=True)
    preview, full = folder / f"{key}.jpg", folder / f"{key}.full.jpg"
    try:
        with Image.open(path) as image:
            kind = image.format or ""
            width, height = image.size
            if width < 320 or height < 200:
                raise ValueError(f"Demasiado pequeña ({width} × {height})")
            if image.getexif().get(0x0112, 1) in (5, 6, 7, 8):
                width, height = height, width
            render = path
            if kind not in NATIVE:
                ImageOps.exif_transpose(image).convert("RGB").save(full, quality=94, subsampling=0)
                render = full
            else:
                image.draft("RGB", (PREVIEW, PREVIEW))
            small = ImageOps.exif_transpose(image).convert("RGB")
            small.thumbnail((PREVIEW, PREVIEW), Image.Resampling.LANCZOS)
            small.save(preview, quality=88, optimize=True)
            seed = from_image(small)
    except UnidentifiedImageError:
        raise ValueError(f"No es una imagen {path.suffix.lstrip('.').upper()} que se pueda leer") from None
    except Image.DecompressionBombError:
        raise ValueError("La imagen es demasiado grande") from None
    except (OSError, SyntaxError) as error:
        if getattr(error, "errno", None):
            raise Passing(f"{error.strerror}: {paths.tilde(error.filename or path)}") from None
        raise ValueError(f"Archivo dañado o incompleto ({error})") from None
    return {
        "path": str(path), "render": str(render), "preview": str(preview), "name": pretty(path), "collection": group,
        "width": width, "height": height, "bytes": stat.st_size, "mtime": stat.st_mtime_ns,
        "seed": seed.to_dict(), "swatches": seed.swatches(), "tones": tones(small),
        "stage": {mode: palette.build(seed, mode)["stage"] for mode in palette.MODES},
    }


def scan(cfg: dict[str, Any] | None = None, force: bool = False) -> dict[str, Any]:
    cfg = cfg or settings.load()
    old = _read(index_file(), {})
    known = {} if force or old.get("version") != INDEX_VERSION else {i["path"]: i for i in old.get("items", [])}
    refused = {} if force or old.get("version") != INDEX_VERSION else {r["path"]: r for r in old.get("rejected", []) if "mtime" in r}
    files, rejected = discover(cfg)
    items, todo = [], []
    for path, group in files:
        try:
            stamp = path.stat().st_mtime_ns
        except OSError:
            continue
        item, no = known.get(str(path)), refused.get(paths.tilde(path))
        if item and item["mtime"] == stamp and Path(item["preview"]).exists() and Path(item["render"]).exists():
            items.append({**item, "collection": group})
        elif no and no["mtime"] == stamp:
            rejected.append(no)
        else:
            todo.append((path, group, stamp))

    def job(entry):
        path, group, stamp = entry
        try:
            return measure(path, group), None
        except Passing as error:
            return None, {"path": paths.tilde(path), "reason": str(error)}
        except ValueError as error:
            return None, {"path": paths.tilde(path), "reason": str(error), "mtime": stamp}

    if todo:
        from concurrent.futures import ThreadPoolExecutor

        with ThreadPoolExecutor(max_workers=min(6, os.cpu_count() or 2)) as pool:
            for good, no in pool.map(job, todo):
                if good:
                    items.append(good)
                else:
                    rejected.append(no)
    items = order(items, cfg["wallpapers"]["sort"])
    index = {
        "version": INDEX_VERSION,
        "directories": [paths.tilde(d) for d in settings.wallpaper_dirs(cfg)],
        "collections": sorted({i["collection"] for i in items if i["collection"]}, key=str.casefold),
        "items": items, "rejected": rejected, "fresh": len(todo),
    }
    paths.write(index_file(), json.dumps(index, ensure_ascii=False))
    _prune([*items, current()])         # el fondo en uso puede venir de fuera de la biblioteca
    return index


def order(items: list[dict[str, Any]], how: str) -> list[dict[str, Any]]:
    if how == "recent":
        return sorted(items, key=lambda i: -i["mtime"])
    if how == "tone":
        # Del más claro al más oscuro y, a igual luz, por tono: la galería se lee como un degradado.
        return sorted(items, key=lambda i: (-round(i["seed"]["light"] * 6), lch_from_hex(i["swatches"][0]).h))
    return sorted(items, key=lambda i: (i["name"].casefold(), i["path"]))


def _prune(items: list[dict[str, Any]]) -> None:
    """Borra de nuestra caché las vistas previas que ya no usa nadie."""
    used = {Path(i[k]).name for i in items for k in ("preview", "render") if k in i}
    folder = paths.cache() / "previews"
    if folder.is_dir():
        for file in folder.glob("*.jpg"):
            if file.name not in used:
                file.unlink(missing_ok=True)


def load() -> dict[str, Any]:
    index = _read(index_file(), None)
    return index if index and index.get("version") == INDEX_VERSION else scan()


# ---------------------------------------------------------------- fondo actual

def current_file() -> Path:
    return paths.state() / "wallpaper.json"


def current() -> dict[str, Any]:
    return _read(current_file(), {})


def select(path: Path) -> dict[str, Any]:
    """Valida un fondo y lo guarda como actual. No toca nada si la imagen no sirve."""
    path = Path(os.path.abspath(path))
    if not path.is_file():
        raise ValueError(f"No existe {paths.tilde(path)}")
    item = next((i for i in _read(index_file(), {}).get("items", []) if i["path"] == str(path)
                 and i["mtime"] == path.stat().st_mtime_ns and Path(i["render"]).exists()), None)
    item = item or measure(path, "")
    chosen = {k: item[k] for k in ("path", "render", "preview", "name", "seed", "swatches")}
    paths.write(current_file(), json.dumps(chosen, ensure_ascii=False))
    return chosen


def step(where: str) -> Path:
    """next | prev | random respecto al fondo actual."""
    items = load()["items"]
    if not items:
        raise ValueError("La biblioteca está vacía")
    names = [i["path"] for i in items]
    here = current().get("path")
    if where == "random":
        import random

        return Path(random.choice([n for n in names if n != here] or names))
    if here not in names:
        return Path(names[0])
    return Path(names[(names.index(here) + (1 if where == "next" else -1)) % len(names)])


def seed_of_current() -> Seed | None:
    try:
        return Seed.from_dict(current()["seed"])
    except (KeyError, TypeError, ValueError):
        return None
