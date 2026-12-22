"""Temas de iconos: cuáles hay, qué variante toca en cada modo y cómo se ven.

Muchos temas vienen partidos en «Papirus», «Papirus-Dark» y «Papirus-Light». Aquí se tratan como
una sola familia: se elige una vez y la variante acompaña al modo claro u oscuro.
"""

from __future__ import annotations

import os
import re
from functools import lru_cache
from pathlib import Path
from typing import Any, NamedTuple

from . import paths

OWN = "Plisse"                          # el tema de la casa
SKIP = {"hicolor", "locolor", "default"}
VARIANT = re.compile(r"[-_ ](dark|light)$", re.I)
MARK = "X-Plisse-Generado=true"
# Lo que enseña cada muestra: carpeta, archivos, terminal, navegador y documento.
SAMPLES = (("folder",), ("system-file-manager", "file-manager"), ("utilities-terminal", "terminal"),
           ("internet-web-browser", "web-browser", "firefox"), ("text-x-generic", "text-plain", "x-office-document"))


class Theme(NamedTuple):
    id: str
    name: str
    bases: tuple[Path, ...]             # un tema puede repartirse entre varias carpetas
    inherits: tuple[str, ...]
    folders: tuple[tuple[str, int, int, int], ...]      # subcarpeta, tamaño, mínimo y máximo
    tinted: bool                        # sus SVG toman los colores del esquema de KDE


class Family:
    def __init__(self, ident: str, name: str) -> None:
        self.id = ident
        self.name = name
        self.members: dict[str, Theme] = {}     # «», «dark» y «light»

    def pick(self, mode: str) -> Theme:
        return self.members.get(mode) or self.members.get("") or next(iter(self.members.values()))


def roots() -> list[Path]:
    system = os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"
    out = [Path.home() / ".icons", paths.data_home() / "icons", *(Path(d) / "icons" for d in system.split(":") if d.startswith("/"))]
    return list(dict.fromkeys(out))


def _parse(index: Path) -> dict[str, dict[str, str]]:
    groups: dict[str, dict[str, str]] = {}
    here: dict[str, str] = {}
    for line in index.read_text(encoding="utf-8", errors="replace").splitlines():
        line = line.strip()
        if line.startswith("[") and line.endswith("]"):
            here = groups.setdefault(line[1:-1], {})
        elif "=" in line and not line.startswith("#"):
            key, _, value = line.partition("=")
            here[key.strip()] = value.strip()
    return groups


def _number(value: str | None, fallback: int) -> int:
    return int(value) if value and value.isdigit() else fallback


def _split(value: str) -> tuple[str, ...]:
    return tuple(part.strip() for part in value.split(",") if part.strip())


def _load(name: str, bases: tuple[Path, ...]) -> Theme | None:
    index = next((b / "index.theme" for b in bases if (b / "index.theme").is_file()), None)
    if not index:
        return None
    try:
        groups = _parse(index)
    except OSError:
        return None
    head = groups.get("Icon Theme", {})
    folders = []
    for folder in _split(head.get("Directories", "")):
        row = groups.get(folder, {})
        size = _number(row.get("Size"), 48)
        slack = _number(row.get("Threshold"), 2)
        scalable = row.get("Type") == "Scalable"
        folders.append((folder, size, _number(row.get("MinSize"), size) if scalable else size - slack,
                        _number(row.get("MaxSize"), size) if scalable else size + slack))
    if not folders or head.get("Hidden", "").lower() == "true":
        return None                     # solo cursores, o un tema interno
    return Theme(name, head.get("Name") or name, bases, _split(head.get("Inherits", "")), tuple(folders), head.get("FollowsColorScheme", "").lower() == "true")


@lru_cache(maxsize=1)
def installed() -> dict[str, Theme]:
    places: dict[str, list[Path]] = {}
    for root in roots():
        try:
            entries = sorted(e.name for e in os.scandir(root) if e.is_dir())
        except OSError:
            continue
        for name in entries:
            places.setdefault(name, []).append(root / name)
    found = {name: _load(name, tuple(bases)) for name, bases in places.items() if name.lower() not in SKIP}
    return {name: theme for name, theme in found.items() if theme}


def families() -> dict[str, Family]:
    """Familias por identificador; la de la casa va primero."""
    out: dict[str, Family] = {}
    for name, theme in sorted(installed().items(), key=lambda item: item[0].lower()):
        cut = VARIANT.search(name)
        stem = name[:cut.start()] if cut else name
        family = out.setdefault(stem.lower(), Family(name, VARIANT.sub("", theme.name)))
        family.members[cut[1].lower() if cut else ""] = theme
        if not cut:                     # manda la que no lleva apellido
            family.id, family.name = name, theme.name
    rows = sorted(out.values(), key=lambda f: (f.id != OWN, f.name.lower()))
    return {f.id: f for f in rows}


def family(name: str) -> Family | None:
    """Admite el nombre de la familia o el de cualquiera de sus variantes, sin distinguir mayúsculas."""
    wanted = name.lower()
    return next((f for f in families().values() if wanted == f.id.lower() or wanted in (t.id.lower() for t in f.members.values())), None)


def find(theme: Theme, names: tuple[str, ...], size: int = 48) -> str:
    """Archivo que usaría el escritorio para ese icono, siguiendo la herencia del tema."""
    seen, queue = set(), [theme]
    while queue:
        now = queue.pop(0)
        if now.id in seen:
            continue
        seen.add(now.id)
        near = sorted(now.folders, key=lambda f: (0 if f[2] <= size <= f[3] else min(abs(size - f[2]), abs(size - f[3])), -f[1]))
        for name in names:
            for folder, *_ in near:
                for base in now.bases:
                    for kind in (".svg", ".png"):
                        path = f"{base}/{folder}/{name}{kind}"
                        if os.path.exists(path):
                            return path
        queue += [t for t in map(installed().get, now.inherits) if t]
    return ""


def catalogue(cfg: dict[str, Any], palette: dict[str, Any]) -> dict[str, Any]:
    """Todo lo que necesita el selector de Ajustes, con las muestras ya teñidas."""
    mode, own, items, used = palette["mode"], installed().get(OWN), [], set()
    for each in families().values():
        theme = each.pick(mode)
        samples = []
        for names in SAMPLES:
            pleated = own and cfg["appearance"]["pleatedFolders"] and names[0] == "folder"
            path = find(own if pleated else theme, names)
            if path:
                samples.append(_tint(path, palette["colors"]))
        used |= set(samples)
        items.append({"id": each.id, "name": each.name, "variant": theme.id, "adapts": bool({"dark", "light"} & set(each.members)), "samples": samples})
    for old in _tints().glob("*.svg"):
        if str(old) not in used:
            old.unlink(missing_ok=True)
    picked = family(cfg["appearance"]["icons"])
    return {"current": picked.id if picked else OWN, "missing": "" if picked else cfg["appearance"]["icons"], "items": items}


def _tints() -> Path:
    return paths.cache() / "icons"


def _tint(path: str, colors: dict[str, str]) -> str:
    """KDE pinta algunos SVG con los colores del esquema. Aquí se hace lo mismo para que la muestra no mienta."""
    if not path.endswith(".svg") or not any(t.tinted for t in installed().values() if any(path.startswith(f"{b}/") for b in t.bases)):
        return path
    try:
        text = Path(path).read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return path
    if "current-color-scheme" not in text:
        return path
    # En KDE, «Accent» es el color de selección de la paleta.
    sheet = "".join(f".ColorScheme-{name}{{color:{colors[key]};}}" for name, key in (
        ("Text", "ink"), ("Background", "ground"), ("Highlight", "bloom"), ("HighlightedText", "onBloom"), ("Accent", "bloom"),
        ("ButtonFocus", "accent"), ("ActiveText", "accent"), ("PositiveText", "good"), ("NeutralText", "warn"), ("NegativeText", "bad")))
    text = re.sub(r'(<style[^>]*id="current-color-scheme"[^>]*>).*?(</style>)', lambda m: m[1] + sheet + m[2], text, count=1, flags=re.S)
    from hashlib import sha1

    out = _tints() / (sha1(f"{path}{sheet}".encode()).hexdigest()[:16] + ".svg")
    paths.write(out, text)
    return str(out)


def chosen(cfg: dict[str, Any], mode: str) -> Theme | None:
    """El tema concreto que toca ahora, o None si es el de la casa o el elegido ya no está."""
    picked = family(cfg["appearance"]["icons"])
    return None if picked is None or picked.id == OWN else picked.pick(mode)


def generated() -> list[Path]:
    """Mezclas creadas por Plissé: sus carpetas plisadas sobre los iconos de otro tema."""
    out = []
    for folder in (paths.data_home() / "icons").glob(f"{OWN}-*"):
        try:
            if MARK in (folder / "index.theme").read_text(encoding="utf-8"):
                out.append(folder)
        except OSError:
            continue
    return out


def _discard(folder: Path) -> None:
    (folder / "places").unlink(missing_ok=True)         # es un enlace; las carpetas originales no se tocan
    (folder / "index.theme").unlink(missing_ok=True)
    try:
        folder.rmdir()
    except OSError:
        pass


def active(cfg: dict[str, Any], mode: str, before: str = "") -> str:
    """Nombre del tema para KDE. Si se piden carpetas plisadas, prepara la mezcla.

    `before` es el tema en uso: su mezcla se conserva hasta el siguiente cambio, porque las
    aplicaciones abiertas la siguen leyendo hasta que atienden el aviso.
    """
    theme, home = chosen(cfg, mode), paths.data_home() / "icons"
    name = theme.id if theme else OWN
    if theme and cfg["appearance"]["pleatedFolders"] and (home / OWN / "index.theme").is_file():
        # El nombre incluye la variante: así KDE nota el cambio y no reutiliza iconos en caché.
        name = f"{OWN}-{theme.id}"
        folder = home / name
        index = (home / OWN / "index.theme").read_text(encoding="utf-8")
        index = re.sub(r"^Name=.*$", lambda _: f"Name=Plissé y {theme.name}", index, count=1, flags=re.M)
        index = re.sub(r"^Inherits=.*$", lambda _: f"Inherits={theme.id},breeze,hicolor\nHidden=true\n{MARK}", index, count=1, flags=re.M)
        index = re.sub(r"^Comment=.*\n", "", index, count=1, flags=re.M)
        folder.mkdir(parents=True, exist_ok=True)
        if not (folder / "places").is_symlink():
            (folder / "places").symlink_to(f"../{OWN}/places")
        paths.write(folder / "index.theme", index)
    for old in generated():
        if old.name not in (name, before):
            _discard(old)
    return name


def detach() -> None:
    for folder in generated():
        _discard(folder)
