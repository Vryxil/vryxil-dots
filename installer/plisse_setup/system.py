"""Qué hay en este equipo: versiones, paquetes, teclado y configuraciones previas."""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

MIN_HYPRLAND = (0, 55)          # primera versión con configuración en Lua

# Imprescindibles: sin ellos falta una pieza de lo que se promete.
REQUIRED = {
    "hyprland": "compositor", "quickshell": "interfaz", "kitty": "terminal", "dolphin": "archivos",
    "python-pillow": "lectura de los fondos", "wl-clipboard": "portapapeles", "cliphist": "historial del portapapeles",
    "hyprlock": "pantalla de bloqueo", "hypridle": "bloqueo por inactividad", "grim": "capturas", "slurp": "capturas",
    "plasma-integration": "tema de Dolphin", "breeze": "estilo de Dolphin", "breeze-icons": "iconos base",
    "archlinux-xdg-menu": "«Abrir con» en Dolphin", "qt6-wayland": "Qt en Wayland", "qt6-svg": "iconos",
    "qt6-imageformats": "fondos WEBP", "wireplumber": "volumen", "hyprpolkitagent": "permisos de administrador",
    "xdg-desktop-portal-hyprland": "compartir pantalla", "xdg-desktop-portal-gtk": "modo claro/oscuro en Firefox y otros navegadores",
    "python-gobject": "selector de archivos y códigos al emparejar por Bluetooth",
    "xdg-user-dirs": "carpetas personales", "xdg-utils": "abrir enlaces", "libnotify": "aviso de un error en user.lua",
}
# Recomendados: cada uno añade algo concreto y se pueden rechazar en bloque.
OPTIONAL = {
    "kimageformats": "fondos AVIF, HEIC y JXL", "ffmpegthumbs": "miniaturas de vídeo en Dolphin", "pipewire-audio": "sonido de los avisos",
}
# Los que instaló alguna versión anterior y ya no usa nada de Plissé.
RETIRED = ("playerctl",)            # la 1.0.0; ahora la música va por MPRIS


def run(*args: str, timeout: float = 20) -> str:
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=timeout, check=False,
                              env={**os.environ, "LC_ALL": "C"}).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def distro() -> str:
    try:
        found = re.search(r'^PRETTY_NAME="?(.+?)"?$', Path("/etc/os-release").read_text(), re.M)
        return found[1] if found else "Arch Linux"
    except OSError:
        return "Arch Linux"


def version(text: str) -> tuple[int, ...]:
    found = re.search(r"(\d+)\.(\d+)(?:\.(\d+))?", text)
    return tuple(int(v or 0) for v in found.groups()) if found else ()


def hyprland() -> tuple[int, ...]:
    return version(run("Hyprland", "--version")) if shutil.which("Hyprland") else ()


def hyprland_available() -> tuple[int, ...]:
    """Versión que instalaría pacman ahora, según su base de datos local."""
    found = re.search(r"^Version\s*:\s*(\S+)", run("pacman", "-Si", "hyprland"), re.M)
    return version(found[1]) if found else ()


def missing(packages) -> list[str]:
    """`pacman -T` tiene en cuenta lo que otros paquetes proveen (quickshell-git, hyprland-git…)."""
    return run("pacman", "-T", *packages).split()


def retired(ours: list[str], config: Path) -> list[str]:
    """De los que instaló Plissé, los que ya no hacen falta: ni a él, ni a otro programa, ni a tus atajos."""
    try:
        yours = (config / "hypr/user.lua").read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        yours = ""
    return [p for p in RETIRED if p in ours and p not in yours and re.search(r"^Required By\s*: None$", run("pacman", "-Qi", p), re.M)]


def removable(packages: list[str]) -> tuple[list[str], list[str]]:
    """(Todo lo que pacman quitaría, dependencias incluidas; lo de la lista que se queda porque otro programa lo necesita)."""
    if not packages:
        return [], []
    installed = set(run("pacman", "-Qq").split())
    ask, needed = [p for p in packages if p in installed], []
    while ask:
        # Un ensayo de pacman: no cambia nada ni pide permisos.
        done = subprocess.run(["pacman", "-Rs", "--print", "--print-format", "%n", *ask], capture_output=True, text=True, check=False,
                              env={**os.environ, "LC_ALL": "C"})
        if done.returncode == 0:
            return sorted(done.stdout.split()), needed
        blocked = set(re.findall(r"removing (\S+) breaks dependency", done.stdout + done.stderr))
        if not blocked & set(ask):
            raise RuntimeError(f"pacman no puede calcular qué quitar ({done.stderr.strip()}). Con --no-packages se desinstala sin tocar los paquetes.")
        needed += [p for p in ask if p in blocked]
        ask = [p for p in ask if p not in blocked]
    return [], needed


# Servicios que pueden haber quedado activados y cuyo paquete se va.
SERVICES = {"sddm": "sddm.service", "bluez": "bluetooth.service", "power-profiles-daemon": "power-profiles-daemon.service"}


def as_root(command: list[str]) -> list[str]:
    return command if os.environ.get("PLISSE_SYSROOT") or os.getuid() == 0 else ["sudo", *command]


def uninstall_packages(names: list[str]) -> bool:
    """Quita exactamente lo que se ha enseñado, con sus archivos de configuración del sistema."""
    for package, unit in SERVICES.items():
        if package in names and run("systemctl", "is-enabled", unit).strip() == "enabled":
            subprocess.run(as_root(["systemctl", "disable", unit]), check=False)
    return subprocess.run(as_root(["pacman", "-Rns", "--noconfirm", *names]), check=False).returncode == 0


def stop_background() -> None:
    """Lo que arranca con la sesión y seguiría vivo sin sus archivos."""
    if os.environ.get("PLISSE_SYSROOT"):
        return                      # en las pruebas no se toca la sesión de quien las ejecuta
    conf = re.escape(str(Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "hypr/plisse/hypridle.conf"))
    for pattern in (r"-m plisse\.clipboard watch", r"-m plisse\.portal", f"hypridle -c {conf}"):
        run("pkill", "-u", str(os.getuid()), "-f", "--", pattern)


def chooser() -> bool:
    """Si el selector de archivos de Plissé puede funcionar: habla por D-Bus con python-gobject."""
    return run("/usr/bin/env", "python3", "-c", "from gi.repository import Gio; print('sí')").strip() == "sí"


def doorbell() -> None:
    """D-Bus y el portal solo miran sus archivos al arrancar: se les avisa de que han cambiado."""
    if not os.environ.get("DBUS_SESSION_BUS_ADDRESS") and not Path(os.environ.get("XDG_RUNTIME_DIR", "/nada"), "bus").exists():
        return
    run("busctl", "--user", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "ReloadConfig", timeout=5)
    run("systemctl", "--user", "try-restart", "xdg-desktop-portal.service", timeout=15)


def helper() -> str:
    return next((h for h in ("paru", "yay") if shutil.which(h)), "")


def optional() -> dict[str, str]:
    extra = dict(OPTIONAL)
    if any(Path("/sys/class/backlight").glob("*")):
        extra["brightnessctl"] = "brillo de la pantalla"
    if any(Path("/sys/class/bluetooth").glob("hci*")) or any(p.read_text().strip() == "bluetooth" for p in Path("/sys/class/rfkill").glob("*/type")):
        extra["bluez"] = "Bluetooth"
    # Al arrancar detendría a cualquiera de estos: a quien ya use uno no se le ofrece. tuned-ppd y tlp-pd cuentan como instalado.
    if not any(map(shutil.which, ("tlp", "auto-cpufreq", "tuned-adm", "system76-power"))):
        extra["power-profiles-daemon"] = "perfiles de energía"
    return extra


def keyboard(config: Path) -> tuple[str, str, str]:
    """Distribución de teclado (código, variante, de dónde sale)."""
    for name in ("hyprland.conf", "hyprland.lua"):
        try:
            text = (config / "hypr" / name).read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        layout = re.search(r'^[^#\n]*?\bkb_layout\s*=\s*"?([\w,]+)', text, re.M)
        if layout:
            variant = re.search(r'^[^#\n]*?\bkb_variant\s*=\s*"?([\w,\-]*)', text, re.M)
            return layout[1], variant[1] if variant else "", f"tu {name}"
    status = run("localectl", "status")
    found = re.search(r"X11 Layout:\s*([\w,]+)", status)
    if found and found[1] != "n/a":
        variant = re.search(r"X11 Variant:\s*([\w,\-]+)", status)
        return found[1], variant[1] if variant else "", "la configuración del sistema"
    try:
        console = re.search(r"^KEYMAP=[\"']?([\w\-]+)", Path("/etc/vconsole.conf").read_text(), re.M)
    except OSError:
        console = None
    if console:
        table = {"es": "es", "la-latin1": "latam", "us": "us", "uk": "gb", "fr": "fr", "de": "de", "it": "it", "pt": "pt", "br": "br"}
        for prefix, code in table.items():
            if console[1].startswith(prefix):
                return code, "", "la consola"
    language = os.environ.get("LANG", "")
    if language.startswith("es"):
        return ("es" if language.startswith("es_ES") else "latam"), "", "tu idioma"
    return "us", "", ""


def session() -> str:
    return "hyprland" if os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") else os.environ.get("XDG_CURRENT_DESKTOP", "").lower()


def elevated(script: str, *args: str) -> None:
    """Ejecuta un paso de administrador: un archivo suelto de lib/plisse, que no importa nada del resto."""
    command = as_root([sys.executable, "-I", str(Path(script).resolve()), *args])
    done = subprocess.run(command, stderr=subprocess.PIPE, text=True, check=False)
    if done.returncode:
        lines = [line for line in (done.stderr or "").strip().splitlines() if line]
        raise RuntimeError(lines[-1] if lines else "no se pudo obtener permiso de administrador")
