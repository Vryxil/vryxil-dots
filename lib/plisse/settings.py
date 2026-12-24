"""Preferencias del usuario: un JSON validado en ~/.config/plisse/settings.json."""

from __future__ import annotations

import copy
import json
import time
from pathlib import Path
from typing import Any

from . import paths
from .color import presets

DEFAULTS: dict[str, Any] = {
    "wallpapers": {
        "directories": [],              # vacío = <Imágenes>/Wallpapers
        "recursive": True,
        "bundled": True,                # incluir los fondos de Plissé
        "sort": "name",                 # name | recent | tone
        "transition": "pleat",          # pleat | veil | none
        "fit": "cover",                 # cover | contain
        "parallax": True,
        "onLogin": "last",              # last | random
    },
    "appearance": {
        "mode": "dark",                 # dark | light | wallpaper (según la luz del fondo)
        "source": "wallpaper",          # wallpaper | preset
        "preset": presets.DEFAULT,
        "accent": "auto",               # auto | "0".."4" | "#rrggbb"
        "icons": "Plisse",              # familia de iconos; la variante clara u oscura se elige sola
        "pleatedFolders": False,        # con otro tema, conservar las carpetas de Plissé
        "motion": "full",               # full | calm | none
        "grain": True,
        "fabric": True,                 # las ventanas se mecen como tela al moverlas
        "clock24": True,
        "windowTitle": True,
        "mediaInBar": True,             # lo que suena, junto al reloj
        "syncApps": True,               # avisar a GTK/portales del modo y de los iconos
    },
    "apps": {
        "terminal": "kitty.desktop",    # el resto de aplicaciones vive en mimeapps.list, donde lo leen todos
    },
    "touchpad": {
        "scroll": "fingers",            # fingers (dos dedos) | edge (un dedo por el borde)
        "natural": True,                # el contenido sigue a los dedos
    },
    "files": {
        "picker": True,                 # el selector de archivos de Plissé; si no, el de GTK
    },
    "sounds": {
        "enabled": True,                # los avisos suenan
        "volume": 80,                   # de 1 a 100
        "programs": True,               # y los programas que piden sus sonidos al escritorio usan los mismos
        "always": [],                   # aplicaciones por las que siempre suena Plissé, aunque pidan silencio
        "never": [],                    # y por las que nunca
    },
    "clipboard": {
        "enabled": True,
        "persist": "session",           # session (memoria) | disk
        "maxItems": 200,
        "images": True,
        "autoPaste": True,
        "filterSecrets": True,
        "excludeApps": ["KeePassXC", "Bitwarden", "1Password", "org.gnome.seahorse", "kwalletmanager"],
    },
}

CHOICES = {
    "wallpapers.sort": ("name", "recent", "tone"),
    "wallpapers.transition": ("pleat", "veil", "none"),
    "wallpapers.fit": ("cover", "contain"),
    "wallpapers.onLogin": ("last", "random"),
    "appearance.mode": ("dark", "light", "wallpaper"),
    "appearance.source": ("wallpaper", "preset"),
    "appearance.preset": tuple(presets.PRESETS),
    "appearance.motion": ("full", "calm", "none"),
    "touchpad.scroll": ("fingers", "edge"),
    "clipboard.persist": ("session", "disk"),
}


def file() -> Path:
    return paths.config() / "settings.json"


def _valid(key: str, value: Any, default: Any) -> bool:
    if key in CHOICES:
        return value in CHOICES[key]
    if isinstance(default, bool):
        return isinstance(value, bool)
    if key == "sounds.volume":
        return isinstance(value, int) and not isinstance(value, bool) and 1 <= value <= 100
    if isinstance(default, int):
        return isinstance(value, int) and not isinstance(value, bool) and 1 <= value <= 5000
    if isinstance(default, list):
        return isinstance(value, list) and all(isinstance(v, str) for v in value)
    return isinstance(value, str)


def _merge(raw: Any) -> dict[str, Any]:
    """Valores por defecto + lo que haya de válido en el archivo. Nunca falla."""
    out = copy.deepcopy(DEFAULTS)
    if isinstance(raw, dict):
        for section, values in out.items():
            given = raw.get(section)
            if isinstance(given, dict):
                for key, default in values.items():
                    if key in given and _valid(f"{section}.{key}", given[key], DEFAULTS[section][key]):
                        values[key] = given[key]
    return out


def load() -> dict[str, Any]:
    path = file()
    try:
        return _merge(json.loads(path.read_text(encoding="utf-8")))
    except FileNotFoundError:
        return copy.deepcopy(DEFAULTS)
    except (json.JSONDecodeError, UnicodeDecodeError):
        # Un JSON roto no debe perderse en silencio: se aparta y se sigue con los valores por defecto.
        path.replace(path.with_suffix(f".roto-{int(time.time())}.json"))
        return copy.deepcopy(DEFAULTS)


def save(data: dict[str, Any]) -> None:
    paths.write(file(), json.dumps(_merge(data), ensure_ascii=False, indent=2) + "\n")


def get(key: str) -> Any:
    """Un ajuste («appearance.mode») o una sección entera («appearance»)."""
    section, _, name = key.partition(".")
    if section not in DEFAULTS or name and name not in DEFAULTS[section]:
        raise KeyError(f"no existe el ajuste «{key}»")
    return load()[section][name] if name else load()[section]


def put(key: str, value: Any) -> dict[str, Any]:
    section, _, name = key.partition(".")
    if section not in DEFAULTS or name not in DEFAULTS[section]:
        raise KeyError(f"no existe el ajuste «{key}»")
    if not _valid(key, value, DEFAULTS[section][name]):
        hint = f" (opciones: {', '.join(CHOICES[key])})" if key in CHOICES else ""
        raise ValueError(f"valor no válido para «{key}»: {value!r}{hint}")
    data = load()
    data[section][name] = value
    save(data)
    return data


def wallpaper_dirs(data: dict[str, Any] | None = None) -> list[Path]:
    """Carpetas propias del usuario, ya expandidas."""
    given = (data or load())["wallpapers"]["directories"]
    return [paths.expand(d) for d in given] or [paths.pictures() / "Wallpapers"]
