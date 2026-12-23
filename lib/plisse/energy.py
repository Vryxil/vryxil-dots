"""Perfiles de energía: quién los lleva, cuál está puesto y cambiarlo.

Los pone power-profiles-daemon o quien ofrezca lo mismo por D-Bus (tuned-ppd, tlp-pd). La interfaz los sigue por su
cuenta en cuanto sabe que hay alguien al otro lado; aquí se averigua eso, y qué falta cuando no lo hay.
"""

from __future__ import annotations

import json
import os
import re
from pathlib import Path
from typing import Any

from .link import BUS, _run, _services

NAME, WHERE = "org.freedesktop.UPower.PowerProfiles", "/org/freedesktop/UPower/PowerProfiles"
KINDS = {"saver": "power-saver", "balanced": "balanced", "performance": "performance"}
NAMES = {"saver": "Ahorro", "balanced": "Equilibrado", "performance": "Rendimiento"}
# Programas que ya gobiernan la energía. Al arrancar, power-profiles-daemon los detiene: con uno en marcha no se le llama.
RIVALS = {"tlp": "TLP", "auto-cpufreq": "auto-cpufreq", "tuned": "TuneD", "system76-power": "system76-power"}
REASONS = {"lap-detected": "el equipo está sobre las piernas", "high-operating-temperature": "el equipo está caliente"}


def _provider() -> str:
    """El servicio que D-Bus arrancaría para atender los perfiles, si hay alguno instalado."""
    path = Path(os.environ.get("PLISSE_SYSROOT", "/")) / "usr/share/dbus-1/system-services" / f"{NAME}.service"
    try:
        found = re.search(r"^SystemdService=(.+?)(?:\.service)?$", path.read_text(encoding="utf-8"), re.M)
    except OSError:
        return ""
    return found[1] if found else "power-profiles-daemon"


def _rival() -> str:
    said = _run("systemctl", "is-active", *(f"{unit}.service" for unit in RIVALS)).stdout.split()
    return next((name for name, state in zip(RIVALS.values(), said) if state == "active"), "")


def status() -> dict[str, Any]:
    """Si el servicio está instalado pero dormido, lo despierta: así el perfil elegido vuelve a estar puesto tras reiniciar."""
    unit, ready, rival = _provider(), NAME in _services(), ""
    if not ready:
        rival = _rival() if unit in ("", "power-profiles-daemon") else ""
        ready = bool(unit) and not rival and _run(*BUS, "StartServiceByName", "su", NAME, "0", timeout=8).returncode == 0
    out: dict[str, Any] = {"ready": ready, "service": unit, "rival": rival, "profile": "", "profiles": [], "driver": "", "slowed": "", "held": []}
    if not ready:
        return out
    said = _run("busctl", "--system", "--timeout=4", "--json=short", "get-property", NAME, WHERE, NAME,
                "ActiveProfile", "Profiles", "PerformanceDegraded", "ActiveProfileHolds").stdout.splitlines()
    try:
        active, rows, slowed, holds = (json.loads(line)["data"] for line in said)
    except (ValueError, KeyError):
        return out | {"ready": False}
    short = {wire: kind for kind, wire in KINDS.items()}
    plain = [{key: cell["data"] for key, cell in row.items()} for row in rows]
    now = next((row for row in plain if row.get("Profile") == active), {})
    return out | {
        "profile": short.get(active, active), "profiles": [short[row["Profile"]] for row in plain if row.get("Profile") in short],
        "driver": ", ".join(dict.fromkeys(v for v in (now.get("CpuDriver"), now.get("PlatformDriver"), now.get("Driver")) if v and v != "multiple")),
        "slowed": slowed, "held": [hold.get("ApplicationId", {}).get("data", "") for hold in holds],
    }


def excuse(now: dict[str, Any]) -> str:
    """Por qué no se pueden elegir perfiles."""
    if now["rival"]:
        return f"La energía la lleva {now['rival']}" + {"TLP": "; con el paquete tlp-pd se puede elegir desde aquí", "TuneD": "; con el paquete tuned-ppd se puede elegir desde aquí"}.get(now["rival"], "")
    if not now["service"]:
        return "Falta el paquete power-profiles-daemon: sudo pacman -S --needed power-profiles-daemon"
    return f"{now['service']} no ha arrancado: systemctl status {now['service']}"


def choose(kind: str) -> str:
    now = status()
    if not now["ready"]:
        raise RuntimeError(excuse(now))
    if kind == "next":
        kind = now["profiles"][(now["profiles"].index(now["profile"]) + 1) % len(now["profiles"])] if now["profile"] in now["profiles"] else "balanced"
    if kind not in now["profiles"]:
        raise RuntimeError(f"Este equipo no ofrece el perfil «{NAMES[kind]}»")
    done = _run("busctl", "--system", "--timeout=8", "set-property", NAME, WHERE, NAME, "ActiveProfile", "s", KINDS[kind])
    if done.returncode:
        if re.search("authori|permission|denied", done.stderr, re.I):
            raise RuntimeError("El sistema no deja cambiar el perfil desde esta sesión")
        raise RuntimeError(f"No se ha podido cambiar el perfil: {done.stderr.strip()[-160:]}")
    return kind
