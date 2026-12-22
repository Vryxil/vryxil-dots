#!/usr/bin/env python3
"""Lo que hace falta como administrador para manejar monitores externos. Solo escribe estos archivos:

  /etc/modules-load.d/plisse-monitor.conf              carga i2c-dev, la puerta para hablar con el monitor
  /etc/udev/rules.d/70-plisse-monitor.rules            deja usarla a quien tiene la sesión abierta, solo en gráficas
  /usr/lib/plisse/screen-range                         la orden que cambia el rango RGB (lib/plisse/drm.py)
  /usr/share/polkit-1/actions/org.plisse.monitor.policy   permite esa orden, y solo esa, sin contraseña
  /var/lib/plisse/monitor.json                         quién lo usa, para retirarlo cuando no quede nadie

Se ejecuta suelto con sudo, como greeter_root.py. PLISSE_SYSROOT cambia la raíz para las pruebas.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

PREFIX = os.environ.get("PLISSE_SYSROOT", "").rstrip("/")
HELPER = "/usr/lib/plisse/screen-range"
RECORD = "/var/lib/plisse/monitor.json"
_NOTE = "Lo escribe el instalador de Plissé. Para quitarlo: plisse uninstall"
FILES = {
    "/etc/modules-load.d/plisse-monitor.conf": f"# {_NOTE}\ni2c-dev\n",
    # Debe ir antes que 73-seat-late.rules, que es quien reparte los permisos marcados con «uaccess».
    "/etc/udev/rules.d/70-plisse-monitor.rules": f'# {_NOTE}\nSUBSYSTEM=="i2c-dev", KERNEL=="i2c-[0-9]*", ATTRS{{class}}=="0x03*", TAG+="uaccess"\n',
    "/usr/share/polkit-1/actions/org.plisse.monitor.policy": f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE policyconfig PUBLIC "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/PolicyKit/1/policyconfig.dtd">
<!-- {_NOTE} -->
<policyconfig>
  <vendor>Plissé</vendor>
  <action id="org.plisse.monitor.range">
    <description>Change the RGB range of a display</description>
    <description xml:lang="es">Cambiar el rango RGB de una pantalla</description>
    <message>Authentication is required to change the RGB range of a display</message>
    <message xml:lang="es">Hace falta permiso para cambiar el rango RGB de una pantalla</message>
    <defaults>
      <allow_any>auth_admin</allow_any>
      <allow_inactive>auth_admin</allow_inactive>
      <allow_active>yes</allow_active>
    </defaults>
    <annotate key="org.freedesktop.policykit.exec.path">{HELPER}</annotate>
  </action>
</policyconfig>
""",
}


def at(path: str) -> Path:
    return Path(PREFIX + path)


def wanted() -> dict[str, str]:
    return {**FILES, HELPER: Path(__file__).with_name("drm.py").read_text(encoding="utf-8")}


def read(path: str) -> str:
    try:
        return at(path).read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return ""


def users() -> list[str]:
    try:
        return list(json.loads(read(RECORD) or "{}").get("users", []))
    except ValueError:
        return []


def _write(path: str, text: str, mode: int = 0o644) -> None:
    target = at(path)
    target.parent.mkdir(parents=True, exist_ok=True)
    fresh = target.with_name(f".{target.name}.plisse-nuevo")
    fresh.write_text(text, encoding="utf-8")
    fresh.chmod(mode)
    os.replace(fresh, target)


def _wake() -> None:
    """Pone en marcha los permisos ya, sin reiniciar. Si algo falla (núcleo recién actualizado) valen al reiniciar."""
    for command in () if PREFIX else (["modprobe", "i2c-dev"], ["udevadm", "control", "--reload"],
                                      ["udevadm", "trigger", "--subsystem-match=i2c-dev"], ["udevadm", "settle", "--timeout=5"]):
        try:
            subprocess.run(command, capture_output=True, timeout=15, check=False)
        except (OSError, subprocess.TimeoutExpired):
            continue


def install(user: str) -> None:
    for path, text in wanted().items():
        if read(path) != text:
            _write(path, text, 0o755 if path == HELPER else 0o644)
    if user not in (people := users()):
        _write(RECORD, json.dumps({"users": sorted([*people, user])}, ensure_ascii=False) + "\n")
    _wake()


def remove(user: str) -> None:
    left = [name for name in users() if name != user]
    if left:                        # otra persona de este equipo lo sigue usando
        _write(RECORD, json.dumps({"users": left}, ensure_ascii=False) + "\n")
        return
    for path in (*FILES, HELPER, RECORD):
        at(path).unlink(missing_ok=True)
    for folder in (at(HELPER).parent, at(RECORD).parent):
        try:
            folder.rmdir()          # solo si están vacías
        except OSError:
            pass
    _wake()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["install", "remove"])
    parser.add_argument("--user", required=True)
    args = parser.parse_args()
    try:
        install(args.user) if args.action == "install" else remove(args.user)
    except OSError as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
