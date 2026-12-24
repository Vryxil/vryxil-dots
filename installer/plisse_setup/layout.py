"""Qué archivo del repositorio va a cada sitio."""

from __future__ import annotations

import json
from pathlib import Path

from plisse import paths, settings

from .files import Block, Copy, Plan

CHOOSER = "Selector de archivos"

# Los nombres con los que los programas piden un sonido. Si falta uno, se busca acortándolo («battery-low», «battery»), pero
# antes en el tema freedesktop, que es el de reserva: por eso están escritos los que él también tiene.
SOUNDS = {
    "aviso": ("message", "message-new-instant", "dialog-information", "complete", "completion", "outcome"),
    "urgente": ("dialog-warning", "dialog-error", "completion-fail", "outcome-failure", "battery"),
    "toque": ("bell", "button", "dialog-question", "message-sent", "audio-volume-change", "device-added", "device-removed", "power-plug",
              "power-unplug", "network-connectivity-established", "network-connectivity-lost", "trash-empty", "window-attention", "window-question"),
}


def _tree(source: Path, target: Path, group: str, skip: tuple[str, ...] = ()) -> list[Copy]:
    return [Copy(target / f.relative_to(source), f, group=group) for f in sorted(source.rglob("*"))
            if f.is_file() and "__pycache__" not in f.parts and f.suffix != ".pyc" and f.suffix not in skip and not f.name.startswith(".")]


def wallpapers_folder() -> Path:
    return paths.pictures() / "Wallpapers"


def sounds(repo: Path) -> list[Copy]:
    """El tema de sonido: los mismos cuatro sonidos de la interfaz, con los nombres que buscan los programas."""
    home = paths.data_home() / "sounds/Plisse"
    return [Copy(home / "index.theme", repo / "share/sounds/index.theme", group="Sonidos"),
            *(Copy(home / f"stereo/{name}.oga", repo / f"shell/sounds/{sound}.oga", group="Sonidos") for sound, names in SOUNDS.items() for name in names)]


def portal(repo: Path) -> list[Copy]:
    """Lo que presenta el selector de archivos a las aplicaciones. D-Bus exige la ruta entera de la orden, así que se escribe aquí."""
    home, group = paths.data_home(), CHOOSER
    service = f"[D-BUS Service]\nName=org.freedesktop.impl.portal.desktop.plisse\nExec={Path.home() / '.local/bin/plisse'} portal\n"
    return [
        Copy(home / "xdg-desktop-portal/portals/plisse.portal", repo / "config/portal/plisse.portal", group=group),
        Copy(home / "xdg-desktop-portal/hyprland-portals.conf", repo / "config/portal/hyprland-portals.conf", group=group),
        Copy(home / "dbus-1/services/org.freedesktop.impl.portal.desktop.plisse.service", data=service.encode(), group=group),
    ]


def build(repo: Path, layout: str, variant: str, chooser: bool = True) -> Plan:
    data, config = paths.data(), paths.config_home()
    hypr, kitty = config / "hypr", config / "kitty"
    user = (repo / "config/hypr/user.lua").read_text(encoding="utf-8").replace("@KB_LAYOUT@", layout).replace("@KB_VARIANT@", variant)

    copies = [
        *_tree(repo / "shell", data / "shell", "Interfaz", skip=(".frag", ".vert", ".glsl")),
        *_tree(repo / "lib", data / "lib", "Motor"),
        *_tree(repo / "installer", data / "installer", "Motor"),
        Copy(data / "LICENSE", repo / "LICENSE", group="Motor"),
        Copy(data / "installer/uninstall.sh", repo / "uninstall.sh", executable=True, group="Motor"),
        Copy(Path.home() / ".local/bin/plisse", repo / "bin/plisse", executable=True, group="Orden plisse"),
        *_tree(repo / "share/wallpapers", data / "wallpapers", "Fondos"),
        *_tree(repo / "share/fonts", paths.data_home() / "fonts/plisse", "Tipografías"),
        *_tree(repo / "share/icons/Plisse", paths.data_home() / "icons/Plisse", "Iconos"),
        *sounds(repo),
        Copy(hypr / "hyprland.lua", repo / "config/hypr/hyprland.lua", group="Hyprland"),
        *_tree(repo / "config/hypr/plisse", hypr / "plisse", "Hyprland"),
        Copy(hypr / "user.lua", data=user.encode(), once=True, group="Hyprland"),
        *(portal(repo) if chooser else ()),
        Copy(kitty / "plisse/kitty.conf", repo / "config/kitty/kitty.conf", group="Kitty"),
        Copy(config / "dolphinrc", repo / "config/dolphin/dolphinrc", once=True, group="Dolphin"),
        Copy(settings.file(), data=(json.dumps(settings.DEFAULTS, ensure_ascii=False, indent=2) + "\n").encode(), once=True, group="Ajustes"),
    ]
    # En kitty.conf solo se añaden dos `include`: la base al principio, para que tus opciones
    # sigan mandando, y los colores al final, para que el tema se vea.
    blocks = [Block(kitty / "kitty.conf", head="include plisse/kitty.conf", tail="include plisse/colors.conf",
                    fresh="# Tus ajustes de Kitty. Van entre los dos bloques de Plissé.\n\n")]
    return Plan(copies, blocks, [wallpapers_folder()], code=[data / "shell", data / "lib", data / "installer"])


def generated() -> list[Path]:
    """Lo que Plissé escribe mientras funciona; no está en el registro."""
    config = paths.config_home()
    folder = config / "hypr/plisse/generated"
    return [*(folder.glob("*") if folder.is_dir() else []), config / "kitty/plisse/colors.conf"]
