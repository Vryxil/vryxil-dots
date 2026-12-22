"""Pantalla de entrada (SDDM): monta el tema y decide qué hace falta en el sistema.

Es lo único de Plissé que vive fuera de la carpeta personal. Aquí se prepara todo sin
permisos; lo que necesita ser administrador lo hace `plisse/greeter_root.py`, en un solo paso.
"""

from __future__ import annotations

import getpass
import os
import re
import shutil
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path

from plisse import greeter_root as root
from plisse import paths

from . import system

DESIGN = ("Sheet", "T", "Glyph", "Move", "Tap", "Ring", "Pleat", "Masked", "Flip", "Kbd")
SHADERS = ("sheet", "mask", "pleat")
FONTS = ("Newsreader[opsz,wght].ttf", "Newsreader-Italic[opsz,wght].ttf", "HankenGrotesk[wght].ttf", "OFL-Newsreader.txt", "OFL-HankenGrotesk.txt")


def _shared(path: Path) -> str:
    text = path.read_text(encoding="utf-8")
    return re.search(r"^ *// >>> compartido.*?\n(.*?)^ *// <<< compartido", text, re.S | re.M)[1].rstrip()


def compose(repo: Path) -> dict[str, bytes]:
    """El tema completo. Las piezas de diseño son las de la interfaz: no hay una segunda copia que mantener."""
    base, shell = repo / "config/sddm", repo / "shell"
    out = {}
    for path in sorted(base.rglob("*")):
        if path.is_file():
            data = path.read_bytes()
            if b"// @compartido@" in data:
                data = data.decode().replace("    // @compartido@", _shared(shell / "core" / path.name)).encode()
            out[str(path.relative_to(base))] = data
    for name in DESIGN:
        out[f"design/{name}.qml"] = (shell / f"design/{name}.qml").read_text(encoding="utf-8").replace("import qs.core", 'import "../core"').encode()
    for path in sorted((shell / "shaders").glob("*.qsb")):
        if path.name.split(".")[0] in SHADERS:
            out[f"shaders/{path.name}"] = path.read_bytes()
    for name in FONTS:
        out[f"fonts/{name}"] = (repo / "share/fonts" / name).read_bytes()
    out["wallpaper.jpg"] = (repo / "share/wallpapers/arcada.jpg").read_bytes()
    out["LICENSE"] = (repo / "LICENSE").read_bytes()
    return out


@dataclass
class Door:
    """Qué hay ahora, qué falta y si hay que hacerlo."""

    files: dict[str, bytes]
    present: bool                               # el programa sddm está instalado
    manager: str = ""                           # con qué pantalla de entrada arranca el equipo: «sddm», «gdm»…
    todo: list[str] = field(default_factory=list)
    other: str = ""                             # tema de SDDM elegido ahora, si no es el nuestro
    wanted: bool = False
    enable: bool = False
    keyboard: str = ""                          # el teclado que habría que darle, si el suyo es otro
    has: str = ""                               # el que tiene ahora
    reason: str = ""                            # por qué no se toca

    @property
    def pending(self) -> bool:
        return self.wanted and bool(self.todo or self.enable or self.keyboard)


def plan(repo: Path, wanted: bool | None, packages: bool, keyboard: tuple[str, str]) -> Door:
    """`wanted`: None decide según el equipo; True y False son --sddm y --no-sddm."""
    door = inspect(compose(repo))
    if wanted is False:
        door.reason = "lo has pedido con --no-sddm"
    elif not door.present and not packages:
        door.reason = "SDDM no está instalado y has pedido no instalar paquetes"
    elif door.manager not in ("", "sddm") and not wanted:
        # Cambiar la forma de entrar al equipo es una decisión de su dueño.
        door.reason = f"este equipo arranca con {door.manager}. Para usar la de Plissé, repite con --sddm"
    else:
        door.wanted, door.enable = True, door.manager != "sddm"
        door.keyboard, door.has = _keyboard(*keyboard)
    return door


def inspect(files: dict[str, bytes]) -> Door:
    state = Door(files, root.at("/usr/bin/sddm").exists(), root.manager())
    folder = root.at(root.THEME)
    have = {str(p.relative_to(folder)): p for p in folder.rglob("*") if p.is_file()} if folder.is_dir() else {}
    if set(have) != set(files) or any(have[n].read_bytes() != data for n, data in files.items()):
        state.todo.append("actualizar el tema" if have else "instalar el tema")
    if not os.access(root.at(root.DATA) / getpass.getuser(), os.W_OK):
        state.todo.append("abrir una carpeta para tu fondo y tu paleta")
    current = root.current()
    if current != "plisse":
        state.other = current
        state.todo.append("elegirlo en la configuración de SDDM")
    return state


def _elevated(*args: str) -> None:
    script = str(Path(root.__file__).resolve())
    command = [sys.executable, "-I", script, *args]
    if not root.PREFIX and os.getuid() != 0:
        command = ["sudo", *command]
    done = subprocess.run(command, stderr=subprocess.PIPE, text=True, check=False)
    if done.returncode:
        lines = [line for line in (done.stderr or "").strip().splitlines() if line]
        raise RuntimeError(lines[-1] if lines else "no se pudo obtener permiso de administrador")


def install(files: dict[str, bytes], enable: bool, keyboard: str = "") -> None:
    stage = Path(tempfile.mkdtemp(prefix="plisse-sddm-", dir=paths.runtime()))
    try:
        for name, data in files.items():
            path = stage / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        _elevated("install", "--stage", str(stage), "--user", getpass.getuser(), *(["--enable"] if enable else []), *(["--keyboard", keyboard] if keyboard else []))
    finally:
        shutil.rmtree(stage, ignore_errors=True)


def installed() -> bool:
    """¿Hay algo de Plissé en el sistema que quitar?"""
    return (root.at(root.DATA) / getpass.getuser()).is_dir()


def shared() -> bool:
    folder = root.at(root.DATA)
    return folder.is_dir() and any(p.name != getpass.getuser() for p in folder.iterdir())


def remove() -> None:
    _elevated("remove", "--user", getpass.getuser())


def _keyboard(layout: str, variant: str) -> tuple[str, str]:
    """SDDM usa el teclado del sistema, no el de Hyprland. Si no coinciden, la contraseña no se teclea igual."""
    try:
        if root.at(root.KEYS).read_text(encoding="utf-8") == root.keys(layout, variant):
            return "", ""
    except OSError:
        pass
    status = "" if root.PREFIX else system.run("localectl", "status")
    have = [found[1] if (found := re.search(rf"X11 {key}:\s*([\w,-]+)", status)) and found[1] != "n/a" else "" for key in ("Layout", "Variant")]
    have[0] = have[0] or "us"                   # lo que usa Xorg si nadie dice nada
    return ("", "") if have == [layout, variant] else (layout + (f":{variant}" if variant else ""), have[0] + (f":{have[1]}" if have[1] else ""))
