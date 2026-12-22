"""Aplicaciones predeterminadas: qué programa abre cada cosa.

La elección se guarda donde la leen todos, `mimeapps.list` (freedesktop), así que vale para Dolphin,
el navegador, xdg-open y las aplicaciones GTK. La terminal no corresponde a ningún tipo de archivo:
vive en los ajustes de Plissé y desde ahí se anuncia a Hyprland y a KDE.
"""

from __future__ import annotations

import json
import os
import re
import shlex
import shutil
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path
from typing import Any

from . import hypr, paths, settings
from .targets import ini

DEFAULTS, REMOVED = "[Default Applications]", "[Removed Associations]"
HOUSE = {"terminal": "kitty.desktop", "files": "org.kde.dolphin.desktop"}


@dataclass(frozen=True)
class Role:
    id: str
    name: str
    types: dict[str, str]               # tipo → cómo se le llama en la interfaz
    hint: str                           # paquete que se propone si no hay ninguna
    category: str = ""                  # además del tipo, la aplicación debe ser de esta clase
    main: int = 1                       # cuántos de los primeros tipos bastan para aparecer en la lista


def _types(prefix: str, rows: str) -> dict[str, str]:
    return {f"{prefix}/{kind}": label for kind, label in (row.split(":") for row in rows.split())}


ROLES = {r.id: r for r in (
    Role("browser", "Navegador", {**_types("x-scheme-handler", "https:enlaces http:enlaces"), "text/html": "HTML", "application/xhtml+xml": "XHTML"}, "firefox"),
    Role("mail", "Correo", {"x-scheme-handler/mailto": "direcciones", "message/rfc822": "EML"}, "thunderbird"),
    Role("files", "Archivos", {"inode/directory": "carpetas"}, "dolphin", category="FileManager"),
    Role("terminal", "Terminal", {}, "kitty", category="TerminalEmulator"),
    Role("text", "Texto", {**_types("text", "plain:TXT markdown:Markdown x-log:registros css:CSS csv:CSV x-python:Python x-csrc:C x-readme:README"),
                           **_types("application", "json:JSON xml:XML x-shellscript:guiones toml:TOML yaml:YAML javascript:JavaScript")}, "kwrite"),
    Role("images", "Imágenes", _types("image", "png:PNG jpeg:JPEG gif:GIF webp:WebP bmp:BMP tiff:TIFF svg+xml:SVG avif:AVIF heif:HEIC jxl:JXL"), "gwenview", main=2),
    Role("video", "Vídeo", _types("video", "mp4:MP4 x-matroska:MKV webm:WebM quicktime:MOV x-msvideo:AVI mpeg:MPEG ogg:OGV mp2t:TS x-flv:FLV"), "mpv", main=2),
    Role("music", "Música", _types("audio", "mpeg:MP3 flac:FLAC ogg:OGG x-vorbis+ogg:Vorbis x-opus+ogg:Opus mp4:M4A aac:AAC x-wav:WAV"), "elisa", main=2),
    Role("pdf", "PDF", {"application/pdf": "PDF"}, "okular"),
    Role("archives", "Comprimidos", _types("application", "zip:ZIP x-tar:TAR x-compressed-tar:TGZ x-xz-compressed-tar:TXZ x-zstd-compressed-tar:TZST x-7z-compressed:7Z vnd.rar:RAR gzip:GZ"), "ark"),
)}


# ---------------------------------------------------------------- aplicaciones instaladas
@dataclass(frozen=True)
class App:
    id: str
    name: str
    icon: str
    command: tuple[str, ...]
    types: frozenset[str]
    categories: frozenset[str]
    shown: bool
    flag: str | None                    # X-TerminalArgExec: cómo pide esta terminal que se le pase un programa


def data_dirs() -> list[Path]:
    system = os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"
    return list(dict.fromkeys([paths.data_home(), *(Path(d) for d in system.split(":") if d.startswith("/"))]))


def _head(path: Path) -> dict[str, str]:
    out: dict[str, str] = {}
    inside = False
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith("["):
            if inside:
                break                   # las acciones van detrás y repiten nombres de clave
            inside = line.strip() == "[Desktop Entry]"
        elif inside and "=" in line and not line.startswith("#"):
            key, _, value = line.partition("=")
            out[key.strip()] = value.strip()
    return out


def _languages() -> list[str]:
    raw = next((v for v in map(os.environ.get, ("LC_ALL", "LC_MESSAGES", "LANG")) if v), "")
    code = raw.split(".")[0].split("@")[0]
    return [c for c in (code, code.split("_")[0]) if c and c != "C"]


def _command(line: str) -> tuple[str, ...]:
    """Orden sin los códigos de campo (%u, %F…), que aquí no llevan archivo."""
    try:
        words = shlex.split(line)
    except ValueError:
        return ()
    return tuple(w.replace("%%", "%") for w in words if not re.fullmatch(r"%[a-zA-Z]", w))


def _list(value: str | None) -> list[str]:
    return [part.strip() for part in (value or "").split(";") if part.strip()]


@lru_cache(maxsize=1)
def installed() -> dict[str, App]:
    out: dict[str, App | None] = {}
    languages = _languages()
    for base in data_dirs():
        root = base / "applications"
        for path in sorted(root.rglob("*.desktop")) if root.is_dir() else ():
            name = str(path.relative_to(root)).replace("/", "-")
            if name in out:
                continue                # manda la primera carpeta: así se corrige o se oculta una del sistema
            try:
                row = _head(path)
            except OSError:
                continue
            command = _command(row.get("Exec", ""))
            probe = row.get("TryExec") or (command[0] if command else "")
            usable = row.get("Type", "Application") == "Application" and row.get("Hidden", "").lower() != "true" and command and shutil.which(probe)
            out[name] = App(name, next((row[k] for k in (f"Name[{c}]" for c in languages) if k in row), row.get("Name") or name), row.get("Icon", ""), command,
                            frozenset(_list(row.get("MimeType"))), frozenset(_list(row.get("Categories"))), row.get("NoDisplay", "").lower() != "true",
                            row.get("X-TerminalArgExec", row.get("TerminalArgExec"))) if usable else None
    return {name: app for name, app in out.items() if app}


def handles(app: App, role: Role) -> list[str]:
    """Tipos del papel que esta aplicación sabe abrir."""
    # Todo el texto deriva de text/plain: un editor no suele enumerar cada variante.
    plain = role.id == "text" and "text/plain" in app.types
    return [t for t in role.types if t in app.types or plain]


def candidates(role: Role) -> list[App]:
    # Que una aplicación no salga en los menús (Okular, Zathura, feh) no quita que abra archivos: solo cuenta
    # para la terminal. Lo que declara comodines como «image/*» no es un visor, sino un lanzador genérico.
    first = set(list(role.types)[:role.main])
    rows = [a for a in installed().values() if (not role.category or role.category in a.categories)
            and (first & a.types if first else a.shown and "--server" not in a.command)]
    return sorted(rows, key=lambda a: a.name.lower())


def find(name: str, role: Role) -> App | None:
    """Por identificador, o por nombre: «okular» es distinto archivo para PDF que para imágenes."""
    wanted = name.lower().removesuffix(".desktop")

    def called(app: App) -> bool:
        stem = app.id.lower().removesuffix(".desktop")
        return wanted in (stem, stem.rsplit(".", 1)[-1], app.name.lower())

    return installed().get(name) or next(filter(called, [*candidates(role), *installed().values()]), None)


# ---------------------------------------------------------------- mimeapps.list
def lists() -> list[Path]:
    """Archivos donde puede haber una elección, del que más manda al que menos."""
    system = os.environ.get("XDG_CONFIG_DIRS") or "/etc/xdg"
    bases = [paths.config_home(), *(Path(d) for d in system.split(":") if d.startswith("/")), *(d / "applications" for d in data_dirs())]
    names = [f"{d.lower()}-mimeapps.list" for d in os.environ.get("XDG_CURRENT_DESKTOP", "").split(":") if d] + ["mimeapps.list"]
    return [base / name for base in dict.fromkeys(bases) for name in names]


def _read(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return ""


def defaults(types) -> dict[str, tuple[App | None, str]]:
    """Para cada tipo, la aplicación elegida y el nombre que consta, por si ya no está instalada."""
    out: dict[str, tuple[App | None, str]] = {}
    for path in lists():
        text = _read(path)
        if not text:
            continue
        for kind, value in ini.read(text, {DEFAULTS: dict.fromkeys(types)})[DEFAULTS].items():
            for name in _list(value):
                app = installed().get(name)
                if app and not (kind in out and out[kind][0]):
                    out[kind] = (app, name)
                out.setdefault(kind, (app, name))
    return out


def _where(kind: str) -> Path:
    """El archivo personal que decide para ese tipo: el propio del escritorio, si ya lo menciona."""
    own = [p for p in lists() if p.parent == paths.config_home()]
    return next((p for p in own[:-1] if ini.read(_read(p), {DEFAULTS: {kind: None}})[DEFAULTS][kind] is not None), own[-1])


# ---------------------------------------------------------------- cambios que se pueden deshacer
def _memory() -> Path:
    return paths.state() / "apps-before.json"


def _edit(path: Path, changes: ini.Groups) -> None:
    """Escribe y recuerda qué había antes y qué se ha puesto."""
    text = _read(path)
    try:
        memory = json.loads(_memory().read_text(encoding="utf-8"))
    except (OSError, ValueError):
        memory = {}
    book = memory.setdefault(str(path), {"existed": path.exists(), "groups": {}})["groups"]
    before = ini.read(text, changes)
    for group, keys in changes.items():
        for key, value in keys.items():
            row = book.setdefault(group, {}).setdefault(key, {"before": before[group][key]})
            row["ours"] = value
    paths.write(_memory(), json.dumps(memory, ensure_ascii=False, indent=1))
    paths.write(path, ini.merge(text, changes))


def detach() -> None:
    """Devuelve lo que había. Lo que se haya cambiado después desde otro sitio se respeta."""
    if not _memory().exists():
        return
    for name, book in json.loads(_memory().read_text(encoding="utf-8")).items():
        path, groups = Path(name), book["groups"]
        if not path.exists():
            continue
        text = _read(path)
        now = ini.read(text, groups)
        back = {g: {k: row["before"] for k, row in keys.items() if now[g][k] == row["ours"]} for g, keys in groups.items()}
        text = ini.merge(text, {g: keys for g, keys in back.items() if keys})
        if text.strip() or book["existed"]:
            paths.write(path, text)
        else:
            path.unlink()               # lo creó Plissé y ya no dice nada
    _memory().unlink()


# ---------------------------------------------------------------- estado y elección
def current(role: Role) -> tuple[App | None, str]:
    if role.id == "terminal":
        name = settings.load()["apps"]["terminal"]
        return installed().get(name), name
    rows = defaults(role.types)
    return next((rows[k] for k in role.types if k in rows), (None, ""))


def choose(role_id: str, name: str) -> App:
    role = ROLES.get(role_id)
    if not role:
        raise ValueError(f"no existe «{role_id}» (opciones: {', '.join(ROLES)})")
    app = find(name, role)
    if not app:
        raise ValueError(f"no hay ninguna aplicación «{name}» (plisse apps list)")
    if role.id == "terminal":
        if role.category not in app.categories:
            raise ValueError(f"{app.name} no es una terminal")
        settings.put("apps.terminal", app.id)
        _edit(paths.config_home() / "kdeglobals", _kde(app))
    else:
        kinds = handles(app, role)
        if not kinds:
            raise ValueError(f"{app.name} no abre {role.name.lower()}")
        changes: dict[Path, ini.Groups] = {}
        for kind in kinds:
            path = _where(kind)
            groups = changes.setdefault(path, {})
            groups.setdefault(DEFAULTS, {})[kind] = app.id
            # Una aplicación descartada para ese tipo seguiría descartada aunque se elija.
            refused = _list(ini.read(_read(path), {REMOVED: {kind: None}})[REMOVED][kind])
            if app.id in refused:
                groups.setdefault(REMOVED, {})[kind] = ";".join(r for r in refused if r != app.id) or None
        for path, groups in changes.items():
            _edit(path, groups)
    sync()
    return app


def _kde(app: App) -> ini.Groups:
    return {"[General]": {"TerminalApplication": shlex.join(app.command), "TerminalService": app.id}}


def pinned() -> dict[str, str]:
    """Lo que fija user.lua, que se carga al final y siempre manda."""
    text = _read(paths.config_home() / "hypr" / "user.lua")
    rows = re.findall(r"^[ \t]*plisse\.(terminal|files)\s*=\s*[\"'](.+?)[\"']", text, re.M)
    return dict(rows)


def _keys() -> dict[str, str]:
    """Órdenes para SUPER + Intro y SUPER + E."""
    known = installed()
    terminal = current(ROLES["terminal"])[0] or known.get(HOUSE["terminal"])
    files = current(ROLES["files"])[0] or known.get(HOUSE["files"])
    return {key: shlex.join(app.command) for key, app in (("terminal", terminal), ("files", files)) if app}


def sync() -> str:
    """Pone Hyprland al día. También se llama al iniciar la sesión, por si algo se cambió desde otro programa."""
    # Kitty se ofrece para abrir carpetas y, si nadie ha elegido, gana a Dolphin. Solo se rellena el hueco.
    if not current(ROLES["files"])[1] and HOUSE["files"] in installed():
        _edit(_where("inode/directory"), {DEFAULTS: {"inode/directory": HOUSE["files"]}})
    keys = _keys()
    lines = {key: f"plisse.{key} = {hypr.lua(value)}" for key, value in keys.items()}
    paths.write(paths.config_home() / "hypr" / "plisse" / "generated" / "apps.lua",
                "-- Generado por Plissé desde Ajustes › Aplicaciones. user.lua se carga después y manda.\n" + "\n".join(lines.values()) + "\n")
    # En KDE solo se rellena si estaba vacío: quien tenga ya una terminal elegida la conserva.
    target, app = paths.config_home() / "kdeglobals", current(ROLES["terminal"])[0]
    if app and not any(ini.read(_read(target), _kde(app))["[General]"].values()):
        _edit(target, _kde(app))
    fixed = pinned()
    live = [line for key, line in lines.items() if key not in fixed]
    if hypr.available() and live:
        hypr.run("\n".join(live))
    return " · ".join(keys.values())


def catalogue() -> list[dict[str, Any]]:
    """Todo lo que enseña Ajustes › Aplicaciones."""
    fixed, out = pinned(), []
    for role in ROLES.values():
        rows = candidates(role)
        app, name = current(role)
        if app and app not in rows:
            rows.insert(0, app)
        apart: dict[str, list[str]] = {}
        for kind, (other, _) in defaults(role.types).items() if app else ():
            label = role.types[kind]
            if other and other != app and label not in apart.setdefault(other.name, []):
                apart[other.name].append(label)
        out.append({"id": role.id, "name": role.name, "hint": role.hint, "current": app.id if app else "", "missing": "" if app else name,
                    "pinned": fixed.get(role.id, ""), "apart": [{"app": who, "types": kinds} for who, kinds in apart.items()],
                    "items": [{"id": a.id, "name": a.name, "icon": a.icon} for a in rows]})
    return out


# ---------------------------------------------------------------- usar lo elegido
# Terminales que no declaran X-TerminalArgExec y no usan «-e».
FLAGS = {"foot": "", "footclient": "", "gnome-terminal": "--", "kgx": "--", "ptyxis": "--", "wezterm": "start --", "xfce4-terminal": "-x", "terminator": "-x"}


def in_terminal(command: list[str]) -> list[str]:
    app = current(ROLES["terminal"])[0] or installed().get(HOUSE["terminal"])
    if not app:
        raise RuntimeError("no hay ninguna terminal instalada")
    flag = FLAGS.get(Path(app.command[0]).name, "-e") if app.flag is None else app.flag
    start = list(app.command)
    if flag.startswith("start") and "start" in start:       # «wezterm start --cwd .»
        flag = "--"
    return [*start, *flag.split(), *command]


def reveal(path: str) -> list[str]:
    """Orden que enseña un archivo en su carpeta, con el gestor elegido."""
    app = current(ROLES["files"])[0] or installed().get(HOUSE["files"])
    if not app:
        return ["xdg-open", str(Path(path).parent)]
    tool = Path(app.command[0]).name
    if tool in ("dolphin", "nautilus"):
        return [*app.command, "--select", path]
    return [*app.command, path if tool == "nemo" else str(Path(path).parent)]
