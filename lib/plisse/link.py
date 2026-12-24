"""Conectividad: lo que la interfaz no puede hacer sola.

Las redes y los dispositivos los maneja Quickshell hablando con NetworkManager y BlueZ. Aquí queda lo que está
fuera de su alcance: saber por qué no hay radio (bloqueada, sin servicio, sin paquete) y ponerle remedio, los
detalles de una conexión, las redes ocultas y las VPN.
"""

from __future__ import annotations

import importlib.util
import os
import re
import shutil
import subprocess
import time
from pathlib import Path
from typing import Any, Callable

from . import paths

MANAGER, BLUEZ = "org.freedesktop.NetworkManager", "org.bluez"
# Quién puede estar llevando la red si no es NetworkManager, por su nombre en el bus del sistema.
OTHERS = {"net.connman.iwd": "iwd", "net.connman": "ConnMan", "org.freedesktop.network1": "systemd-networkd"}
SWITCH = "El {what} está apagado con un interruptor o una tecla del equipo (suele ser Fn y un avión)."


def sysfs() -> Path:
    return Path(os.environ.get("PLISSE_SYSROOT", "/")) / "sys/class"


def _run(*args: str, timeout: float = 15, text: str | None = None) -> subprocess.CompletedProcess:
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=timeout, check=False, input=text, env={**os.environ, "LC_ALL": "C.UTF-8"})
    except FileNotFoundError:
        return subprocess.CompletedProcess(args, 127, "", f"falta {args[0]}")
    except subprocess.TimeoutExpired:
        return subprocess.CompletedProcess(args, 124, "", "no responde")


def _wait(probe: Callable[[], Any], seconds: float) -> Any:
    limit = time.monotonic() + seconds
    while not (found := probe()) and time.monotonic() < limit:
        time.sleep(0.15)
    return found


# ---------------------------------------------------------------- estado
def radios(kind: str = "") -> list[dict[str, Any]]:
    """Interruptores del kernel (rfkill): por programa o físicos."""
    out = []
    for path in sorted(sysfs().glob("rfkill/rfkill*")):
        try:
            row = {name: (path / name).read_text().strip() for name in ("type", "soft", "hard")}
        except OSError:
            continue
        if kind in ("", row["type"]):
            out.append({"type": row["type"], "soft": row["soft"] == "1", "hard": row["hard"] == "1"})
    return out


def _blocked(kind: str) -> str:
    found = radios(kind)
    return "hard" if any(r["hard"] for r in found) else "soft" if any(r["soft"] for r in found) else ""


def _adapters() -> list[str]:
    return [p.name for p in sorted(sysfs().glob("bluetooth/hci*")) if ":" not in p.name]


BUS = ("busctl", "--system", "--timeout=4", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus")


def _services() -> set[str]:
    """Servicios en marcha, según el bus del sistema: es justo lo que ve la interfaz."""
    return {name for name in re.findall(r'"([^"]*)"', _run(*BUS, "ListNames").stdout) if not name.startswith(":")}


def status() -> dict[str, Any]:
    running = _services()
    switches = radios()
    memory = _memory()
    if memory.exists() and radios("bluetooth") and not _blocked("bluetooth"):
        memory.unlink(missing_ok=True)      # lo ha encendido otro programa
    off = memory.exists()
    return {
        "network": {"ready": MANAGER in running, "installed": bool(shutil.which("nmcli")), "other": next((name for bus, name in OTHERS.items() if bus in running), "")},
        "wifi": {"card": any(sysfs().glob("net/*/phy80211")) or bool(radios("wlan")), "blocked": _blocked("wlan")},
        # Algunos portátiles desconectan la radio al bloquearla: queda el interruptor, pero no el adaptador.
        "bluetooth": {"card": bool(_adapters() or radios("bluetooth")), "blocked": _blocked("bluetooth"), "off": off, "ready": BLUEZ in running,
                      "installed": Path("/usr/lib/bluetooth/bluetoothd").exists(), "agent": importlib.util.find_spec("gi") is not None},
        # Tener apagados a la vez el Bluetooth y el Wi-Fi no es el modo avión, si no se ha pedido.
        "airplane": bool(switches) and all(r["soft"] or r["hard"] for r in switches) and (not off or memory.read_text(encoding="utf-8") == PLANE),
        **(profiles() if MANAGER in running else {"vpn": [], "saved": []}),
    }


# ---------------------------------------------------------------- radios
PLANE = "avión"


def _memory() -> Path:
    """Existe mientras el Bluetooth esté apagado a propósito. Dice «avión» si además se ha puesto el modo avión."""
    return paths.state() / "bluetooth-off"


def _switch(action: str, *kinds: str) -> None:
    done = _run("rfkill", action, *kinds)
    if done.returncode:
        raise RuntimeError(f"No se ha podido cambiar la radio: {done.stderr.strip() or 'rfkill ha fallado'}")


def airplane(on: bool) -> None:
    """Al salir del modo avión, el Bluetooth que ya estaba apagado sigue apagado."""
    off = _memory().exists()
    if on or not off:
        _switch("block" if on else "unblock", "all")
    elif kinds := sorted({r["type"] for r in radios()} - {"bluetooth"}):
        _switch("unblock", *kinds)
    if off:
        paths.write(_memory(), PLANE if on else "")


def bluetooth(on: bool) -> None:
    """Enciende de verdad: quita el bloqueo, arranca el servicio si hace falta y da corriente al adaptador.

    Al apagar, bloquea la radio: BlueZ enciende todos los adaptadores cada vez que arranca, pero el bloqueo lo guarda el
    sistema (systemd-rfkill) y lo repone al encender el equipo, antes incluso de la pantalla de entrada.
    """
    if on:
        blocked = _blocked("bluetooth")
        if blocked == "hard":
            raise RuntimeError(SWITCH.format(what="Bluetooth"))
        if blocked:
            _switch("unblock", "bluetooth")
        _memory().unlink(missing_ok=True)
        if BLUEZ not in _services():
            if not Path("/usr/lib/bluetooth/bluetoothd").exists():
                raise RuntimeError("Falta el paquete bluez: sudo pacman -S bluez")
            # Pide la contraseña de administrador con la ventana del escritorio.
            done = _run("systemctl", "enable", "--now", "bluetooth.service", timeout=120)
            if done.returncode:
                raise RuntimeError("No se ha podido activar el servicio de Bluetooth: no se ha dado permiso o ha fallado al arrancar.")
    if not _wait(_adapters, 5 if on else 0) and (on or not radios("bluetooth")):
        raise RuntimeError("No aparece ningún adaptador de Bluetooth.")
    for name in _adapters():
        order = ("busctl", "--system", "set-property", BLUEZ, f"/org/bluez/{name}", "org.bluez.Adapter1", "Powered", "b", str(on).lower())
        if not on:
            _run(*order, timeout=3)     # se despide de lo conectado; si no contesta, basta el bloqueo
        # Recién desbloqueado, el adaptador tarda un instante en aceptar órdenes.
        elif not _wait(lambda: _run(*order).returncode == 0, 6):
            raise RuntimeError(f"El adaptador no responde: {_run(*order).stderr.strip()[-160:]}")
    if not on:
        _switch("block", "bluetooth")
        paths.write(_memory(), "")


def wake_bluetooth() -> None:
    """Quickshell solo ve el Bluetooth si el servicio ya está en marcha cuando arranca. Si no está activado, no hace nada."""
    if _memory().exists() and not _blocked("bluetooth"):
        # Apagado a propósito y el sistema no lo ha repuesto: con TLP, por ejemplo, se desactiva systemd-rfkill.
        _run("rfkill", "block", "bluetooth")
    if (sysfs() / "bluetooth").is_dir():
        _run(*BUS, "StartServiceByName", "su", BLUEZ, "0", timeout=6)


# ---------------------------------------------------------------- NetworkManager
def fields(line: str) -> list[str]:
    """Una línea de `nmcli -t`: los dos puntos dentro de un valor van con barra."""
    out, word, escaped = [], "", False
    for char in line:
        if escaped or char not in "\\:":
            word, escaped = word + char, False
        elif char == "\\":
            escaped = True
        else:
            out.append(word)
            word = ""
    return [*out, word]


def details(device: str) -> dict[str, Any]:
    out: dict[str, Any] = {"address": "", "gateway": "", "dns": [], "ipv6": "", "mac": "", "speed": "", "band": ""}
    for line in _run("nmcli", "-t", "-e", "no", "-f", "GENERAL,CAPABILITIES,IP4,IP6", "device", "show", device).stdout.splitlines():
        key, _, value = line.partition(":")
        if key == "GENERAL.HWADDR":
            out["mac"] = value
        elif key == "CAPABILITIES.SPEED" and value != "unknown":
            out["speed"] = value
        elif key == "IP4.ADDRESS[1]":
            out["address"] = value.split("/")[0]
        elif key == "IP4.GATEWAY":
            out["gateway"] = value
        elif key.startswith("IP4.DNS"):
            out["dns"].append(value)
        elif key.startswith("IP6.ADDRESS") and not value.startswith("fe80") and not out["ipv6"]:
            out["ipv6"] = value.split("/")[0]
    for line in _run("nmcli", "-t", "-f", "IN-USE,FREQ,RATE", "device", "wifi", "list", "ifname", device, "--rescan", "no").stdout.splitlines():
        used, frequency, rate = fields(line)
        if used == "*":
            mhz = int("".join(filter(str.isdigit, frequency)) or 0)
            out["band"], out["speed"] = "6 GHz" if mhz > 5925 else "5 GHz" if mhz > 4000 else "2,4 GHz", rate
    return out


def hidden(name: str, password: str) -> None:
    """Conecta con una red que no anuncia su nombre. La contraseña no pasa por la línea de órdenes, que cualquiera puede leer."""
    base = ["nmcli", "connection", "add", "type", "wifi", "con-name", name, "ssid", name, "802-11-wireless.hidden", "yes"]
    reason = ""
    # Como no se anuncia, no se sabe qué protección usa: primero WPA2 y, si no, WPA3.
    for kind in ("wpa-psk", "sae") if password else ("",):
        made = _run(*base, *(["wifi-sec.key-mgmt", kind] if kind else []))
        uuid = made.stdout.partition("(")[2].partition(")")[0]
        if made.returncode or not uuid:
            raise RuntimeError(f"No se ha podido guardar la red: {made.stderr.strip()}")
        done = _run("nmcli", "--wait", "25", "connection", "up", uuid, *(["passwd-file", "/proc/self/fd/0"] if kind else []), timeout=40,
                    text=f"802-11-wireless-security.psk:{password}\n" if kind else None)
        if done.returncode == 0:
            return
        reason = done.stderr
        _run("nmcli", "connection", "delete", uuid)
    raise RuntimeError("No se ha encontrado una red con ese nombre." if "not be found" in reason or "SSID" in reason
                       else "No se ha podido conectar. Revisa el nombre y la contraseña.")


def profiles() -> dict[str, list[dict[str, Any]]]:
    """Las VPN y las redes Wi-Fi guardadas. De estas, Quickshell solo conoce las que están al alcance."""
    rows = [fields(line) for line in _run("nmcli", "-t", "-f", "UUID,TYPE,ACTIVE,NAME", "connection", "show").stdout.splitlines()]
    rows = [r for r in rows if len(r) == 4]
    return {"vpn": [{"id": r[0], "name": r[3], "on": r[2] == "yes"} for r in rows if r[1] in ("vpn", "wireguard")],
            "saved": [{"id": r[0], "name": r[3]} for r in rows if r[1] == "802-11-wireless"]}


def forget(uuid: str) -> None:
    if not any(row["id"] == uuid for row in profiles()["saved"]):
        raise ValueError("No hay ninguna red Wi-Fi guardada con ese identificador.")
    done = _run("nmcli", "connection", "delete", uuid)
    if done.returncode:
        raise RuntimeError(f"No se ha podido olvidar la red: {done.stderr.strip()[-160:]}")


def tunnel(uuid: str, on: bool) -> None:
    done = _run("nmcli", "--wait", "30", "connection", "up" if on else "down", uuid, timeout=40)
    if done.returncode:
        raise RuntimeError("Esta VPN pide una contraseña que no está guardada." if "ecrets" in done.stderr else "No se ha podido " + ("conectar" if on else "desconectar") + " la VPN.")
