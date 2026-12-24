"""Preferencia claro/oscuro para GTK, navegadores y portales (org.freedesktop.appearance), tema de iconos y de sonido.

El tema de iconos solo se cambia si se ha elegido uno: las carpetas de Plissé se tiñen con el esquema
de KDE, cosa que GTK no sabe hacer, así que con ellas GTK conserva los iconos que tuviera.
"""

from __future__ import annotations

import shutil
import subprocess
from typing import Any

from .. import icons, paths

SCHEMA = ["org.gnome.desktop.interface", "color-scheme"]
ICONS = ["org.gnome.desktop.interface", "icon-theme"]
SOUNDS = ["org.gnome.desktop.sound", "theme-name"]


def _gsettings(*args: str) -> str:
    done = subprocess.run(["gsettings", *args], capture_output=True, text=True, timeout=4, check=False)
    if done.returncode:
        raise RuntimeError(done.stderr.strip().splitlines()[0] if done.stderr.strip() else "gsettings falló")
    return done.stdout.strip()


def heard() -> str:
    """Qué modo ven los navegadores. No miran gsettings: preguntan al portal, y en Hyprland solo
    responde si está xdg-desktop-portal-gtk. Devuelve "dark", "light" o "" si nadie contesta."""
    if not shutil.which("gdbus"):
        return ""
    try:
        said = subprocess.run(["gdbus", "call", "--session", "--timeout", "5", "--dest", "org.freedesktop.portal.Desktop",
                               "--object-path", "/org/freedesktop/portal/desktop", "--method", "org.freedesktop.portal.Settings.ReadOne",
                               "org.freedesktop.appearance", "color-scheme"], capture_output=True, text=True, timeout=8, check=False).stdout
    except subprocess.TimeoutExpired:
        return ""
    return "dark" if "uint32 1" in said else "light" if "uint32 2" in said else ""


def _memory():
    return paths.state() / "gtk-before"


def _icons_memory():
    return paths.state() / "gtk-icons-before"


def _sounds_memory():
    return paths.state() / "gtk-sounds-before"


def _sounds(cfg: dict[str, Any]) -> None:
    if not cfg["sounds"]["programs"]:
        _restore(_sounds_memory(), SOUNDS)
        return
    if not _sounds_memory().exists():
        paths.write(_sounds_memory(), _gsettings("get", *SOUNDS))
        _gsettings("set", *SOUNDS, "Plisse")


def _icons(cfg: dict[str, Any], mode: str) -> str:
    theme = icons.chosen(cfg, mode) if cfg["appearance"]["syncApps"] else None
    if not theme:
        _restore(_icons_memory(), ICONS)
        return ""
    if not _icons_memory().exists():
        paths.write(_icons_memory(), _gsettings("get", *ICONS))
    _gsettings("set", *ICONS, theme.id)
    return f"; iconos {theme.id}"


def _restore(memory, key: list[str]) -> None:
    if memory.exists():
        _gsettings("set", *key, memory.read_text(encoding="utf-8").strip())
        memory.unlink()


def apply(theme: dict[str, Any], cfg: dict[str, Any]) -> str:
    if not shutil.which("gsettings"):
        return "omitido: gsettings no está instalado"
    _sounds(cfg)
    if not cfg["appearance"]["syncApps"]:
        _icons(cfg, theme["mode"])
        return "desactivado en Ajustes"
    if not _memory().exists():
        paths.write(_memory(), _gsettings("get", *SCHEMA))
    _gsettings("set", *SCHEMA, "prefer-dark" if theme["mode"] == "dark" else "prefer-light")
    return "modo claro/oscuro comunicado" + _icons(cfg, theme["mode"])


def detach() -> None:
    for memory, key in ((_memory(), SCHEMA), (_icons_memory(), ICONS), (_sounds_memory(), SOUNDS)):
        if shutil.which("gsettings"):
            _restore(memory, key)
        memory.unlink(missing_ok=True)
