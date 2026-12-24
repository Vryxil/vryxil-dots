"""Lo que el selector de archivos sabe de las carpetas: qué hay, qué encaja con lo pedido y a dónde se puede ir."""

from __future__ import annotations

import fnmatch
import os
import re
import stat as modes
import time
import unicodedata
from functools import lru_cache
from pathlib import Path
from typing import Any, Callable, Iterator
from urllib.parse import quote_from_bytes, unquote_to_bytes, urlsplit

from . import paths

RECENT = "recent:"                      # carpeta que no existe: lo último que se ha abierto
MIME = Path("/usr/share/mime")
SORTS = ("name", "size", "time")
FOLDERS = (("DESKTOP", "Escritorio", "display"), ("DOWNLOAD", "Descargas", "download"), ("DOCUMENTS", "Documentos", "page"),
           ("PICTURES", "Imágenes", "image"), ("MUSIC", "Música", "music"), ("VIDEOS", "Vídeos", "film"))
CODE = re.compile(r"text/(x-|css|html|javascript|xml|rust)|application/(json|xml|javascript|toml|yaml|sql|x-(shellscript|php|ruby|perl|yaml|desktop))|.*\+(xml|json)$")
PACKED = re.compile(r"application/(zip|gzip|zstd|vnd\.rar|java-archive|vnd\.debian|x-(.*(tar|zip|compress|rar|rpm|deb|xz|lzma|lz4|zstd|archive|package).*))")
DISKS = re.compile(r"application/(vnd\.efi|x-(cd-image|raw-disk|iso9660|qemu|virtualbox))")
PROGRAMS = re.compile(r"application/(x-(executable|pie-executable|sharedlib|ms-dos|msdownload|appimage)|vnd\.(appimage|microsoft\.portable))")


# ---------------------------------------------------------------- nombres
def fold(text: str) -> str:
    """Sin tildes ni mayúsculas, para buscar y ordenar."""
    if not text.isascii():
        text = "".join(c for c in unicodedata.normalize("NFKD", text) if not unicodedata.combining(c))
    return text.casefold()


def natural(name: str) -> list[Any]:
    """«foto 9» va antes que «foto 10»."""
    parts = re.split(r"(\d+)", fold(name))
    parts[1::2] = [int(n) for n in parts[1::2]]
    return parts


def shown(path: str) -> str:
    """Un nombre con bytes sueltos no es texto válido: se enseña con � y `real` lo vuelve a encontrar."""
    try:
        path.encode()
        return path
    except UnicodeEncodeError:
        return os.fsencode(path).decode("utf-8", "replace")


def real(path: str) -> str:
    if "\ufffd" not in path or os.path.lexists(path):
        return path
    done = "/"
    for part in Path(path).parts[1:]:
        if "\ufffd" in part:
            try:
                part = next((n for n in os.listdir(done) if shown(n) == part), part)
            except OSError:
                pass
        done = os.path.join(done, part)
    return done


def uri(path: str) -> str:
    return "file://" + quote_from_bytes(os.fsencode(path))


def local(address: str) -> str:
    """La ruta de una dirección file://, o nada si no es de este equipo."""
    parts = urlsplit(address)
    return os.fsdecode(unquote_to_bytes(parts.path)) if parts.scheme == "file" and parts.netloc in ("", "localhost") else ""


def free(folder: str, name: str, taken: set[str] = frozenset()) -> str:
    """Un nombre que no pise nada: «foto.jpg», «foto (1).jpg»…"""
    stem, ext = split(name)
    n, given = 0, name
    while given in taken or os.path.lexists(os.path.join(folder, given)):
        n += 1
        given = f"{stem} ({n}){ext}"
    return given


def split(name: str) -> tuple[str, str]:
    stem, ext = os.path.splitext(name)
    if stem.endswith(".tar"):
        stem, ext = stem[:-4], ".tar" + ext
    return stem, ext


# ---------------------------------------------------------------- tipos
@lru_cache(1)
def _globs() -> tuple[dict[str, str], list[tuple[re.Pattern[str], str]]]:
    """La base de tipos del sistema: por extensión, que es casi todo, y los pocos nombres especiales."""
    ends: dict[str, tuple[int, str]] = {}
    odd = []
    try:
        lines = (MIME / "globs2").read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError:
        lines = []
    for line in lines:
        parts = line.split(":")
        if line.startswith("#") or len(parts) < 3 or parts[2] == "__NOGLOBS__":
            continue
        weight, mime, glob = int(parts[0]), parts[1], parts[2]
        if re.fullmatch(r"\*\.[^*?\[]+", glob):
            low = glob[2:].lower()
            if weight > ends.get(low, (-1, ""))[0]:
                ends[low] = (weight, mime)
        else:
            odd.append((re.compile(fnmatch.translate(glob), re.I), mime))
    return {end: mime for end, (_, mime) in ends.items()}, odd


@lru_cache(4096)
def _by_end(end: str) -> str:
    known = _globs()[0]
    while end:                          # «tar.gz» antes que «gz»
        if end in known:
            return known[end]
        end = end.partition(".")[2]
    return ""


def mime(name: str) -> str:
    found = _by_end(name.lower().partition(".")[2]) if "." in name else ""
    return found or next((kind for pattern, kind in _globs()[1] if pattern.match(name)), "")


@lru_cache(1)
def _parents() -> dict[str, set[str]]:
    out: dict[str, set[str]] = {}
    for file in ("subclasses", "aliases"):
        try:
            for line in (MIME / file).read_text(encoding="utf-8").splitlines():
                child, _, parent = line.partition(" ")
                out.setdefault(child, set()).add(parent)
        except (OSError, UnicodeDecodeError):
            pass
    return out


@lru_cache(512)
def lineage(kind: str) -> frozenset[str]:
    """Un tipo y todos los que también es: el código en Python también es texto."""
    seen, todo = set(), [kind]
    while todo:
        if (now := todo.pop()) not in seen:
            seen.add(now)
            todo += _parents().get(now, ())
    if kind.startswith("text/"):
        seen.add("text/plain")
    return frozenset(seen)


@lru_cache(512)
def glyph(kind: str) -> str:
    """El dibujo de Plissé que le toca a cada tipo."""
    for start, name in (("image/", "image"), ("video/", "film"), ("audio/", "music"), ("inode/directory", "folder")):
        if kind.startswith(start):
            return name
    for pattern, name in ((CODE, "code"), (PACKED, "box"), (DISKS, "disk"), (PROGRAMS, "terminal")):
        if pattern.match(kind):
            return name
    return "text" if kind.startswith(("text/", "font/")) else "page"


class Filter:
    """Un filtro del portal: patrones (0) y tipos (1)."""

    def __init__(self, label: str, rules: list[tuple[int, str]]) -> None:
        self.label = label
        globs = [rule for kind, rule in rules if kind == 0]
        self.plain = [g[2:] for g in globs if re.fullmatch(r"\*\.[\w.]+", g)]       # extensiones tal cual
        self.any = any(g in ("*", "*.*") for g in globs) or any(kind == 1 and rule in ("*/*", "application/octet-stream") for kind, rule in rules)
        self.glob = re.compile("|".join(map(fnmatch.translate, globs)), re.I) if globs else None
        self.kinds = [t for rule in rules if rule[0] == 1 for t in lineage_of_filter(rule[1])]
        self.pictures = bool(rules) and not self.any and all(self._picture(*rule) for rule in rules)

    @staticmethod
    def _picture(kind: int, rule: str) -> bool:
        return (rule if kind else mime("x" + re.sub(r"\[(.).*?\]", r"\1", rule.lstrip("*")))).startswith("image/")

    def fits(self, name: str, path: str = "") -> bool:
        if self.any or self.glob and self.glob.match(name):
            return True
        if not self.kinds:
            return False
        kind = mime(name) or (sniff(path) if path else "")
        family = lineage(kind)
        return any(k in family or k.endswith("/*") and any(f.startswith(k[:-1]) for f in family) for k in self.kinds)

    def rename(self, name: str) -> str:
        """El nombre con la extensión de este filtro, si solo admite una clara y la que lleva es de otro tipo."""
        stem, ext = split(name)
        if not self.plain or not ext or not mime(name) or self.fits(name):
            return name
        return f"{stem}.{self.plain[0]}"


def lineage_of_filter(kind: str) -> list[str]:
    """Un filtro puede pedir un alias («image/jpg»): vale también el nombre de verdad."""
    return [kind, *(parent for parent in _parents().get(kind, ()) if parent.partition("/")[0] == kind.partition("/")[0])]


def sniff(path: str) -> str:
    """Tipo por el contenido, solo para lo que no se sabe por el nombre."""
    try:
        with open(path, "rb") as file:
            head = file.read(4096)
    except OSError:
        return ""
    for magic, kind in ((b"\x89PNG", "image/png"), (b"\xff\xd8\xff", "image/jpeg"), (b"GIF8", "image/gif"), (b"%PDF", "application/pdf"),
                        (b"PK\x03\x04", "application/zip"), (b"\x7fELF", "application/x-executable"), (b"OggS", "audio/ogg"), (b"ID3", "audio/mpeg")):
        if head.startswith(magic):
            return kind
    if head[:4] == b"RIFF" and head[8:12] == b"WEBP":
        return "image/webp"
    try:
        head.decode()
    except UnicodeDecodeError as error:
        if error.start < len(head) - 4:
            return "application/octet-stream"
    return "application/octet-stream" if b"\0" in head else "text/plain"


# ---------------------------------------------------------------- carpetas
def _row(name: str, folder: bool, info: os.stat_result, path: str = "") -> dict[str, Any]:
    row = {"n": shown(name), "k": "folder" if folder else glyph(mime(name)), "s": -1 if folder else info.st_size, "t": int(info.st_mtime)}
    if path:
        row["p"] = shown(path)
    return row


def order(rows: list[dict[str, Any]], sort: str = "name", down: bool = False) -> list[dict[str, Any]]:
    """Las carpetas siempre delante."""
    rows.sort(key=lambda r: natural(r["n"]))
    if sort == "size":
        rows.sort(key=lambda r: r["s"])
    elif sort == "time":
        rows.sort(key=lambda r: r["t"])
    if down:
        rows.reverse()
    rows.sort(key=lambda r: r["s"] >= 0)
    return rows


def listing(folder: str, *, dirs: bool = False, hidden: bool = False, only: Filter | None = None,
            sort: str = "name", down: bool = False) -> dict[str, Any]:
    """Lo que hay en una carpeta. `rest` cuenta lo que no se enseña por no encajar."""
    rows, rest = [], 0
    try:
        with os.scandir(folder) as found:
            for entry in found:
                name = entry.name
                if not hidden and name[0] == ".":
                    continue
                try:
                    info = entry.stat()
                except OSError:             # enlace roto, o se ha ido entretanto
                    continue
                inside = modes.S_ISDIR(info.st_mode)
                if not inside and (dirs or not modes.S_ISREG(info.st_mode) or only and not only.fits(name, entry.path)):
                    rest += 1
                    continue
                rows.append(_row(name, inside, info))
    except OSError as error:
        return {"entries": [], "rest": 0, "error": why(error)}
    return {"entries": order(rows, sort, down), "rest": rest, "error": ""}


def why(error: OSError) -> str:
    if isinstance(error, PermissionError):
        return "No tienes permiso para ver esta carpeta."
    if isinstance(error, FileNotFoundError):
        return "Esta carpeta ya no existe."
    if isinstance(error, NotADirectoryError):
        return "Esto no es una carpeta."
    return f"No se puede leer: {(error.strerror or str(error)).lower()}."


def recent(only: Filter | None = None, limit: int = 60) -> dict[str, Any]:
    """Lo último que han abierto las aplicaciones, según la lista que comparten."""
    try:
        text = (paths.data_home() / "recently-used.xbel").read_text(encoding="utf-8", errors="replace")
    except OSError:
        text = ""
    from html import unescape

    rows, rest = [], 0
    for tag in reversed(re.findall(r"<bookmark ([^>]*)>", text)):
        given = dict(re.findall(r'(\w+)="([^"]*)"', tag))
        path = local(unescape(given.get("href", "")))
        name = os.path.basename(path)
        try:
            info = os.stat(path) if path else None
        except OSError:
            continue
        if not info or not modes.S_ISREG(info.st_mode):
            continue
        if only and not only.fits(name, path):
            rest += 1
            continue
        row = _row(name, False, info, path)
        row["t"] = _when(given.get("visited") or given.get("modified", "")) or row["t"]
        rows.append(row)
    rows.sort(key=lambda r: -r["t"])
    return {"entries": rows[:limit], "rest": rest, "error": ""}


def _when(text: str) -> int:
    from datetime import datetime

    try:
        return int(datetime.fromisoformat(text.replace("Z", "+00:00")).timestamp())
    except ValueError:
        return 0


def find(folder: str, query: str, *, dirs: bool = False, hidden: bool = False, only: Filter | None = None,
         limit: int = 80, seconds: float = 1.5, stop: Callable[[], bool] = lambda: False) -> Iterator[dict[str, Any]]:
    """Busca en las subcarpetas, de fuera adentro. Lo de la propia carpeta ya lo tiene la interfaz."""
    words, until, found = fold(query).split(), time.monotonic() + seconds, 0
    level = [folder]
    while level and words:
        below = []
        for here in level:
            if stop() or time.monotonic() > until:
                return
            try:
                with os.scandir(here) as entries:
                    for entry in entries:
                        name = entry.name
                        if not hidden and name[0] == ".":
                            continue
                        inside = entry.is_dir(follow_symlinks=False)
                        if inside:
                            below.append(entry.path)
                        elif dirs:
                            continue
                        if here == folder:
                            continue
                        low = fold(name)
                        if not all(word in low for word in words) or not inside and only and not only.fits(name, entry.path):
                            continue
                        try:
                            yield _row(name, inside, entry.stat(), entry.path)
                        except OSError:
                            continue
                        found += 1
                        if found >= limit:
                            return
            except OSError:
                continue
        level = below


def complete(text: str, base: str, dirs: bool = False) -> str:
    """Lo que falta de una ruta a medio escribir, si solo hay una forma de seguir."""
    full = os.path.join(base, os.path.expanduser(text))
    folder, start = os.path.split(full)
    if not start:
        return ""
    try:
        with os.scandir(folder) as found:
            names = [e.name + ("/" if e.is_dir() else "") for e in found
                     if fold(e.name).startswith(fold(start)) and (e.is_dir() or not dirs) and (start[0] == "." or e.name[0] != ".")]
    except OSError:
        return ""
    common = os.path.commonprefix([fold(n) for n in names])
    if not names or len(common) <= len(start) and len(names) > 1:
        return ""
    return text[:len(text) - len(start)] + (names[0] if len(names) == 1 else names[0][:len(common)])


def crumbs(folder: str) -> list[dict[str, str]]:
    """Las carpetas que llevan hasta aquí. Dentro de la personal se empieza por ella."""
    if folder == RECENT:
        return [{"label": "Recientes", "path": RECENT}]
    home, path = Path.home(), Path(folder)
    trail = [path, *path.parents]
    if home in trail:
        trail = trail[:trail.index(home) + 1]
    return [{"label": "Inicio" if p == home else "Sistema" if p == Path("/") else shown(p.name), "path": shown(str(p))} for p in reversed(trail)]


# ---------------------------------------------------------------- sitios
def user_folder(name: str) -> str:
    """Una carpeta de xdg-user-dirs. Vacío si no está o es la personal, que es como se desactivan."""
    try:
        text = (paths.config_home() / "user-dirs.dirs").read_text(encoding="utf-8")
    except OSError:
        return ""
    found = re.search(rf'^XDG_{name}_DIR="(.+?)"', text, re.M)
    path = found[1].replace("$HOME", str(Path.home())).rstrip("/") if found else ""
    return path if path and path != str(Path.home()) and os.path.isdir(path) else ""


def _saved() -> Iterator[tuple[str, str]]:
    """Las carpetas que se han fijado en Dolphin y en los programas de GTK."""
    from html import unescape

    try:
        text = (paths.data_home() / "user-places.xbel").read_text(encoding="utf-8", errors="replace")
        for tag, body in re.findall(r"<bookmark ([^>]*)>(.*?)</bookmark>", text, re.S):
            link, title = re.search(r'href="([^"]*)"', tag), re.search(r"<title>(.*?)</title>", body, re.S)
            if link and "<isSystemItem>true" not in body and "<IsHidden>true" not in body:
                yield local(unescape(link[1])), unescape(title[1]) if title else ""
    except OSError:
        pass
    try:
        for line in (paths.config_home() / "gtk-3.0/bookmarks").read_text(encoding="utf-8", errors="replace").splitlines():
            link, _, title = line.partition(" ")
            yield local(link), title
    except OSError:
        pass


def _drives() -> Iterator[tuple[str, str]]:
    try:
        lines = Path("/proc/self/mountinfo").read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError:
        return
    for line in lines:
        where = re.sub(r"\\(\d{3})", lambda m: chr(int(m[1], 8)), line.split()[4])
        if re.match(r"/(run/media/[^/]+|media(/[^/]+)?|mnt)/[^/]+$", where) or where == "/mnt":
            yield where, os.path.basename(where)


def places(recents: bool = True) -> list[dict[str, str]]:
    home = str(Path.home())
    out = [{"icon": "clock", "label": "Recientes", "path": RECENT, "group": "home"}] if recents else []
    out.append({"icon": "home", "label": "Inicio", "path": home, "group": "home"})
    seen = {home}
    for name, label, icon in FOLDERS:
        if (path := user_folder(name)) and path not in seen:
            seen.add(path)
            out.append({"icon": icon, "label": label if name == "DESKTOP" else os.path.basename(path), "path": path, "group": "home"})
    for path, title in _saved():
        path = path.rstrip("/")
        if path and path not in seen and os.path.isdir(path):
            seen.add(path)
            out.append({"icon": "folder", "label": title or os.path.basename(path), "path": path, "group": "saved"})
    for path, title in _drives():
        if path not in seen:
            seen.add(path)
            out.append({"icon": "disk", "label": title, "path": path, "group": "disks"})
    out.append({"icon": "chip", "label": "Sistema", "path": "/", "group": "disks"})
    return [{**p, "label": shown(p["label"]), "path": shown(p["path"])} for p in out]


# ---------------------------------------------------------------- miniaturas
SIZES = {"normal": 128, "large": 256, "x-large": 512, "xx-large": 1024}


def cached(path: str, info: os.stat_result, size: int) -> str:
    """La miniatura que ya hizo Dolphin, otra aplicación o Plissé: la caché es la misma para todos."""
    from hashlib import md5

    name = md5(uri(path).encode(), usedforsecurity=False).hexdigest() + ".png"
    for folder, px in SIZES.items():
        file = cache_folder() / folder / name
        if px >= size and file.exists() and _made(file) == int(info.st_mtime):
            return str(file)
    return ""


def cache_folder() -> Path:
    return paths.cache().parent / "thumbnails"


def _made(file: Path) -> int:
    """La fecha del original, que va escrita al principio de la miniatura."""
    try:
        with open(file, "rb") as data:
            head = data.read(2048)
        # Detrás va la suma de comprobación, que puede empezar por otra cifra: manda la longitud del bloque.
        mark = head.index(b"tEXtThumb::MTime\0")
        size = int.from_bytes(head[mark - 4:mark], "big") + 4
        return int(head[mark:mark + size].partition(b"\0")[2].partition(b".")[0])
    except (OSError, ValueError):
        return -1


def thumb(path: str, size: int = 256) -> tuple[str, str]:
    """(miniatura, medidas). Se hace si falta y es una imagen; si no se puede, vacío."""
    try:
        info = os.stat(path)
    except OSError:
        return "", ""
    if path.startswith(str(cache_folder()) + "/"):
        return path, ""
    ready = cached(path, info, size)
    kind = mime(os.path.basename(path)) or sniff(path)
    if kind == "image/svg+xml" and info.st_size < 2_000_000:
        return path, ""                 # la interfaz los dibuja tal cual
    if not kind.startswith("image/"):
        return ready, ""
    from hashlib import md5

    from PIL import Image, ImageOps, PngImagePlugin

    try:
        with Image.open(path) as image:
            width, height = image.size
            if image.getexif().get(0x0112, 1) in (5, 6, 7, 8):
                width, height = height, width
            measures = f"{width} × {height}"
            if ready:
                return ready, measures
            image.draft("RGB", (size, size))
            small = ImageOps.exif_transpose(image)
            small = small.convert("RGBA" if "A" in small.getbands() or "transparency" in small.info else "RGB")
            small.thumbnail((size, size), Image.Resampling.BILINEAR, reducing_gap=2.0)
    except Exception:  # noqa: BLE001 - una imagen rota puede fallar de cualquier forma: se queda sin miniatura
        return ready, ""
    note = PngImagePlugin.PngInfo()
    note.add_text("Thumb::URI", uri(path))
    note.add_text("Thumb::MTime", str(int(info.st_mtime)))
    note.add_text("Software", "Plisse")
    folder = cache_folder() / next(name for name, px in SIZES.items() if px >= size)
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    file = folder / (md5(uri(path).encode(), usedforsecurity=False).hexdigest() + ".png")
    half = folder / f".{file.stem}.{os.getpid()}.tmp"
    try:
        small.save(half, "PNG", pnginfo=note, compress_level=1)
        half.chmod(0o600)
        half.replace(file)
    except OSError:
        half.unlink(missing_ok=True)
        return "", measures
    return str(file), measures

