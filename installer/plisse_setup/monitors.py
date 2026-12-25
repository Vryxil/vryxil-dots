"""Monitores externos: el permiso para cambiar su brillo por el cable y el rango RGB.

Como la pantalla de entrada, vive fuera de la carpeta personal: aquí se mira qué falta y lo escribe
`plisse/monitor_root.py` como administrador.
"""

from __future__ import annotations

import getpass

from plisse import monitor_root as root

from . import system


def pending() -> bool:
    return getpass.getuser() not in root.users() or any(root.read(path) != text for path, text in root.wanted().items())


def install() -> None:
    system.elevated(root.__file__, "install", "--user", getpass.getuser())


def installed() -> bool:
    return getpass.getuser() in root.users()


def shared() -> bool:
    return any(name != getpass.getuser() for name in root.users())


def remove() -> None:
    system.elevated(root.__file__, "remove", "--user", getpass.getuser())
