"""Revisión del entorno: qué está bien, qué falta y cómo arreglarlo."""

from __future__ import annotations

import importlib.util
import json
import os
import re
import shutil
import subprocess
from dataclasses import dataclass
from pathlib import Path

from . import apps, ddc, display, energy, greeter_root, hypr, icons, library, link, paths, settings, shell, theme
from .targets import gtk

TOOLS = {
    "Hyprland": ("hyprland", "compositor"), "quickshell": ("quickshell", "interfaz"), "kitty": ("kitty", "terminal"),
    "dolphin": ("dolphin", "gestor de archivos"), "wl-paste": ("wl-clipboard", "portapapeles"), "cliphist": ("cliphist", "historial"),
    "hyprlock": ("hyprlock", "pantalla de bloqueo"), "hypridle": ("hypridle", "bloqueo por inactividad"),
    "grim": ("grim", "capturas"), "slurp": ("slurp", "elegir la zona a capturar"),
    "wpctl": ("wireplumber", "volumen"), "brightnessctl": ("brightnessctl", "brillo"),
    "notify-send": ("libnotify", "aviso de un error en user.lua"),
    "dbus-send": ("dbus", "aviso a aplicaciones KDE"), "gsettings": ("glib2", "modo claro/oscuro en GTK"),
}


@dataclass
class Check:
    ok: bool
    title: str
    detail: str = ""
    fix: str = ""


def _version(command: list[str]) -> tuple[int, ...]:
    try:
        out = subprocess.run(command, capture_output=True, text=True, timeout=6, check=False).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ()
    found = re.search(r"(\d+)\.(\d+)(?:\.(\d+))?", out)
    return tuple(int(v or 0) for v in found.groups()) if found else ()


def _programs() -> list[Check]:
    """Aplicaciones predeterminadas que ya no están: el archivo no se abre y nadie dice por qué."""
    book = apps.catalogue()
    gone = [Check(False, f"Aplicación predeterminada · {r['name']}", f"«{r['missing']}» no está instalada", "Elige otra en Ajustes › Aplicaciones") for r in book if r["missing"]]
    chosen = [f"{r['name']}: {next(i['name'] for i in r['items'] if i['id'] == r['current'])}" for r in book if r["current"]]
    return gone or [Check(True, "Aplicaciones predeterminadas", " · ".join(chosen) or "sin elegir")]


def _links() -> list[Check]:
    """Red y Bluetooth. Que otro programa lleve la red, o que una radio esté apagada, es una elección: se cuenta, no se suspende."""
    now, out = link.status(), []
    net, blue = now["network"], now["bluetooth"]
    out.append(Check(True, "Red", "NetworkManager" if net["ready"] else f"la lleva {net['other']}; Ajustes no puede elegir redes" if net["other"]
                     else "NetworkManager no está en marcha; Ajustes no puede elegir redes"))
    if blue["card"]:
        lost = "" if blue["installed"] else "falta el paquete bluez"
        out.append(Check(not lost, "Bluetooth", lost or ("en marcha" if blue["ready"] else "servicio parado; se activa al encenderlo")
                         + {"hard": " · apagado con una tecla o interruptor", "soft": " · bloqueado; se desbloquea al encenderlo"}.get(blue["blocked"], "")
                         + ("" if blue["agent"] else " · sin python-gobject no se puede emparejar con código"), "sudo pacman -S --needed bluez python-gobject"))
    return out


def _energy() -> Check:
    """Que los lleve otro programa, o nadie, es una elección. Que no arranque lo que está instalado, no."""
    now = energy.status()
    title = "Perfiles de energía"
    if now["ready"]:
        return Check(True, title, " · ".join(filter(None, (energy.NAMES.get(now["profile"], now["profile"]), now["service"], now["driver"],
                                                           "" if "performance" in now["profiles"] else "este equipo no ofrece Rendimiento"))))
    return Check(bool(now["rival"]) or not now["service"], title, energy.excuse(now), "systemctl status " + now["service"])


def _chooser(cfg: dict) -> Check:
    """Con qué se eligen archivos en las aplicaciones. Quedarse con el de GTK es una elección; que falte una pieza, no."""
    title, again = "Selector de archivos", "vuelve a ejecutar install.sh"
    if not cfg["files"]["picker"]:
        return Check(True, title, "el de GTK, elegido en Ajustes")
    # El portal usa solo el primero que encuentra, y en cada carpeta manda el del escritorio.
    for folder in (paths.config_home(), Path("/etc/xdg"), paths.data_home(), Path("/usr/local/share"), Path("/usr/share")):
        for name in ("hyprland-portals.conf", "portals.conf"):
            path = folder / "xdg-desktop-portal" / name
            try:
                text = path.read_text(encoding="utf-8")
            except (OSError, UnicodeDecodeError):
                continue
            found = re.search(r"^\s*org\.freedesktop\.impl\.portal\.FileChooser\s*=\s*([\w-]+)", text, re.M)
            if not found or found[1] != "plisse":
                return Check(folder != paths.data_home() and not str(folder).startswith("/usr"), title, f"lo decide {paths.tilde(path)}", again)
            if not importlib.util.find_spec("gi"):
                return Check(False, title, "falta el módulo gi", "sudo pacman -S --needed python-gobject")
            files = (paths.data_home() / "xdg-desktop-portal/portals/plisse.portal", paths.data_home() / "dbus-1/services/org.freedesktop.impl.portal.desktop.plisse.service")
            lost = [paths.tilde(p) for p in files if not p.is_file()]
            return Check(not lost, title, "falta " + " y ".join(lost) if lost else "el de Plissé", again)
    return Check(False, title, "no está anunciado al sistema", again)


def _screens() -> list[Check]:
    """Lo que da de sí cada pantalla y, si le falta algo, por qué. Que el monitor no lo ofrezca no es un fallo."""
    modes = ("no", "siempre", "a pantalla completa", "a pantalla completa, en juegos y vídeo")
    spans = {"auto": "automático", "full": "completo", "limited": "limitado", "": "sin elegir"}
    out, screens = [], [m for m in display.layout() if m["enabled"]]
    lamps = {row["output"]: row for row in ddc.survey([m["output"] for m in screens if ddc.external(m["output"])])}
    for m in screens:
        name = m["output"]
        out.append(Check(True, f"Frecuencia variable · {name}", " · ".join(filter(None, (
            modes[m["vrr"]], "encendida ahora" if m["vrrLive"] else "apagada ahora", m["vrrRefusal"])))))
        out.append(Check(True, f"Color · {name}", " · ".join(filter(None, (
            f"{m['bitdepthLive']} bits", f"rango RGB {spans[m['rangeLive']]}", m["rangeRefusal"])))))
        if lamp := lamps.get(name):
            out.append(Check(lamp.get("error") != "setup", f"Brillo por el cable · {name}",
                             lamp.get("why") or f"{round(100 * lamp['value'] / lamp['max'])} %", "Vuelve a ejecutar install.sh"))
    return out


def _browsers(cfg: dict) -> list[Check]:
    """Firefox y los demás preguntan el modo al portal del escritorio, no a los ajustes de GTK."""
    if not cfg["appearance"]["syncApps"] or not os.environ.get("WAYLAND_DISPLAY"):
        return []
    wanted, seen = theme.resolve(cfg)[1], gtk.heard()
    names = {"dark": "oscuro", "light": "claro", "": "nadie les responde"}
    return [Check(seen == wanted, "Modo claro/oscuro en navegadores", names[seen],
                  "sudo pacman -S --needed xdg-desktop-portal-gtk, y vuelve a entrar en la sesión" if not seen else "plisse theme apply")]


def run() -> list[Check]:
    out = []
    for tool, (package, role) in TOOLS.items():
        path = shutil.which(tool)
        out.append(Check(bool(path), f"{tool} · {role}", path or "no encontrado", f"sudo pacman -S --needed {package}"))
    if shutil.which("spectacle"):
        out.append(Check(True, "Spectacle", "solo captura en Plasma; aquí usa ImprPant o Super+C"))
    out += _programs()
    version = _version(["Hyprland", "--version"])
    if version:
        out.append(Check(version >= (0, 55), "Hyprland con configuración en Lua", ".".join(map(str, version)), "Actualiza el sistema: sudo pacman -Syu"))
    try:
        import PIL
        out.append(Check(True, "Pillow · lectura de imágenes", PIL.__version__))
    except ImportError:
        out.append(Check(False, "Pillow · lectura de imágenes", "falta el módulo", "sudo pacman -S --needed python-pillow"))
    have = subprocess.run(["fc-list", ":", "family"], capture_output=True, text=True, check=False).stdout if shutil.which("fc-list") else ""
    for font in ("Newsreader", "Hanken Grotesk", "DM Mono"):
        out.append(Check(font in have, f"Tipografía {font}", "instalada" if font in have else "no aparece en fontconfig", "fc-cache -f"))
    cfg = settings.load()
    if cfg["sounds"]["enabled"]:
        player = shutil.which("pw-cat")
        out.append(Check(bool(player), "Sonido de los avisos", player or "falta pw-cat", "sudo pacman -S --needed pipewire-audio"))
    for folder in settings.wallpaper_dirs(cfg):
        out.append(Check(folder.is_dir(), f"Carpeta de fondos {paths.tilde(folder)}", "existe" if folder.is_dir() else "no existe",
                         f"mkdir -p '{folder}'"))
    wanted = cfg["appearance"]["icons"]
    found = icons.family(wanted)
    out.append(Check(bool(found), "Tema de iconos", found.name if found else f"«{wanted}» ya no está instalado; se usan los de Plissé",
                     f"plisse icons set {icons.OWN}"))
    current = library.current()
    ok = bool(current) and os.path.exists(current.get("render", ""))
    out.append(Check(ok, "Fondo actual", current.get("name", "ninguno"), "plisse wallpaper next"))
    try:
        for name, row in json.loads(theme.report_file().read_text(encoding="utf-8")).items():
            out.append(Check(row["ok"], f"Tema · {name}", row["detail"], "plisse theme apply"))
    except (OSError, ValueError):
        out.append(Check(False, "Tema", "aún no se ha aplicado", "plisse theme apply"))
    out += _browsers(cfg)
    if paths.greeter().is_dir():
        used, manager = greeter_root.current(), greeter_root.manager()
        out.append(Check(used == "plisse", "SDDM usa el tema de Plissé", used or "ninguno elegido", "vuelve a ejecutar install.sh"))
        # Entrar desde la consola es una elección, no un fallo.
        out.append(Check(manager in ("sddm", ""), "SDDM al encender", {"sddm": "activado", "": "sin activar (sudo systemctl enable sddm.service)"}.get(manager, f"arranca {manager}"),
                         "sudo systemctl enable --force sddm.service"))
    out += _links()
    out.append(_energy())
    out.append(_chooser(cfg))
    if hypr.available():
        errors = [e for e in hypr.query("configerrors") if e]
        out.append(Check(not errors, "Configuración de Hyprland", "sin errores" if not errors else " · ".join(map(str, errors))[:300], "hyprctl configerrors"))
        out += _screens()
        up = shell.running()
        out.append(Check(up, "Interfaz en marcha", "sí" if up else "no", "plisse shell start"))
    for check in out:
        if check.ok:
            check.fix = ""
    return out
