#!/usr/bin/env python3
"""Lo que el tema de SDDM necesita hacer como administrador. Solo toca estas rutas:

  /usr/share/sddm/themes/plisse/      el tema
  /etc/sddm.conf.d/zz-plisse.conf     qué tema se usa
  /etc/sddm.conf                      solo la línea Current=, y solo si ya elegía otro tema
  /etc/X11/xorg.conf.d/90-plisse-teclado.conf   tu teclado, si el del sistema es otro
  /var/lib/plisse/                    fondo y paleta de cada persona, registro y copias

Se ejecuta suelto con sudo: no importa nada del resto del proyecto. PLISSE_SYSROOT
cambia la raíz para poder probarlo sin tocar el sistema.
"""

from __future__ import annotations

import argparse
import json
import os
import pwd
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

PREFIX = os.environ.get("PLISSE_SYSROOT", "").rstrip("/")
THEME = "/usr/share/sddm/themes/plisse"
DROPIN = "/etc/sddm.conf.d/zz-plisse.conf"
MAIN = "/etc/sddm.conf"
KEYS = "/etc/X11/xorg.conf.d/90-plisse-teclado.conf"
STATE = "/var/lib/plisse"
DATA = f"{STATE}/greeter"
RECORD = f"{STATE}/sddm.json"
UNIT = "/etc/systemd/system/display-manager.service"
TEXT = "# Lo escribe el instalador de Plissé. Para quitarlo: plisse uninstall\n[Theme]\nCurrent=plisse\n"


def keys(layout: str, variant: str) -> str:
    """Teclado para Xorg, que es quien dibuja la pantalla de entrada. Mismo formato que escribe localectl."""
    if not re.fullmatch(r"[\w,-]+", layout) or not re.fullmatch(r"[\w,-]*", variant):
        raise RuntimeError(f"distribución de teclado no válida: {layout}:{variant}")
    return ("# Lo escribe el instalador de Plissé para que la contraseña se teclee igual que en tu sesión.\n"
            'Section "InputClass"\n        Identifier "plisse-teclado"\n        MatchIsKeyboard "on"\n'
            f'        Option "XkbLayout" "{layout}"\n' + (f'        Option "XkbVariant" "{variant}"\n' if variant else "") + "EndSection\n")


def at(path: str) -> Path:
    return Path(PREFIX + path)


def manager() -> str:
    """El gestor de sesión activado en systemd, o cadena vacía."""
    link = at(UNIT)
    return Path(os.readlink(link)).name.removesuffix(".service") if link.is_symlink() else ""


def _find(text: str) -> re.Match | None:
    """La línea Current= de la sección [Theme]."""
    section = re.search(r"^\[Theme\][^\n]*\n(?:(?!\[).*(?:\n|\Z))*", text, re.M)
    if not section:
        return None
    return re.compile(r"^[ \t]*Current[ \t]*=[ \t]*(.*?)[ \t]*$", re.M).search(text, section.start(), section.end())


def _read(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return ""


def current() -> str:
    """El tema que SDDM usaría ahora: manda sddm.conf y, si no dice nada, el último archivo de sddm.conf.d."""
    found = ""
    for source in (*sorted(at("/usr/lib/sddm/sddm.conf.d").glob("*")), *sorted(at("/etc/sddm.conf.d").glob("*")), at(MAIN)):
        line = _find(_read(source)) if source.is_file() else None
        if line:
            found = line[1]
    return found


def _write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_name(f".{path.name}.plisse-nuevo")
    temp.write_text(text, encoding="utf-8")
    temp.chmod(path.stat().st_mode & 0o777 if path.exists() else 0o644)
    os.replace(temp, path)


def _load() -> dict:
    try:
        return json.loads(at(RECORD).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def _systemctl(*args: str) -> None:
    if PREFIX:
        return
    done = subprocess.run(["systemctl", *args], capture_output=True, text=True, check=False)
    if done.returncode:
        raise RuntimeError(f"systemctl {' '.join(args)}: {done.stderr.strip()}")


def _ours(folder: Path) -> bool:
    return "Theme-Id=plisse\n" in _read(folder / "metadata.desktop")


def install(stage: Path, user: str, enable: bool, keyboard: str) -> None:
    if not (stage / "Main.qml").is_file() or not _ours(stage):
        raise RuntimeError("el tema preparado está incompleto")
    owner = pwd.getpwnam(user)
    record = _load()

    # 1. El tema: se copia al lado y se cambia de una vez, para que nunca haya uno a medias.
    target = at(THEME)
    if target.exists() and not _ours(target):
        raise RuntimeError(f"{THEME} ya existe y no es de Plissé: no se toca")
    fresh = target.with_name(".plisse-nuevo")
    old = target.with_name(".plisse-anterior")
    for leftover in (fresh, old):
        shutil.rmtree(leftover, ignore_errors=True)
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(stage, fresh, copy_function=shutil.copyfile)
    for path in (fresh, *fresh.rglob("*")):
        path.chmod(0o755 if path.is_dir() else 0o644)
    if target.exists():
        os.replace(target, old)
    os.replace(fresh, target)
    shutil.rmtree(old, ignore_errors=True)

    # 2. Una carpeta por persona. Dentro solo hay datos (una imagen y una lista de colores), nunca código:
    #    el tema, que sí es código, pertenece al administrador.
    base = at(DATA)
    base.mkdir(parents=True, exist_ok=True)
    for path in (at(STATE), base):
        path.chmod(0o755)
    mine = base / user
    mine.mkdir(exist_ok=True)
    mine.chmod(0o755)
    if os.geteuid() == 0:
        os.chown(mine, owner.pw_uid, owner.pw_gid, follow_symlinks=False)

    # 3. La elección del tema. sddm.conf manda sobre sddm.conf.d: si ya nombra otro, se cambia esa línea.
    if not at(DROPIN).parent.is_dir():
        record["folder"] = True
    _write(at(DROPIN), TEXT)
    text = _read(at(MAIN))
    line = _find(text)
    if line and line[1] != "plisse":
        copies = at(STATE) / "copias"
        copies.mkdir(exist_ok=True)
        shutil.copy2(at(MAIN), copies / f"sddm.conf_{time.strftime('%Y-%m-%d_%H%M%S')}")
        record["current"] = line[1]
        _write(at(MAIN), text[:line.start(1)] + "plisse" + text[line.end(1):])

    if keyboard:
        layout, _, variant = keyboard.partition(":")
        _write(at(KEYS), keys(layout, variant))

    # 4. El arranque, solo si se ha pedido.
    if enable and manager() != "sddm":
        record["manager"] = manager()
        _systemctl("enable", "--force", "sddm.service")
        if PREFIX:
            at(UNIT).parent.mkdir(parents=True, exist_ok=True)
            at(UNIT).unlink(missing_ok=True)
            at(UNIT).symlink_to("/usr/lib/systemd/system/sddm.service")
    _write(at(RECORD), json.dumps(record, ensure_ascii=False, indent=1) + "\n")


def remove(user: str) -> None:
    record = _load()
    base = at(DATA)
    if base.is_dir() and (base / user).is_dir() and "/" not in user and user not in ("", ".", ".."):
        shutil.rmtree(base / user)
    if base.is_dir() and any(base.iterdir()):
        return                      # otra persona de este equipo lo sigue usando
    if _ours(at(THEME)):
        shutil.rmtree(at(THEME))
    if _read(at(DROPIN)) == TEXT:
        at(DROPIN).unlink()
    if 'Identifier "plisse-teclado"' in _read(at(KEYS)):
        at(KEYS).unlink()
    line = _find(_read(at(MAIN)))
    if line and line[1] == "plisse" and "current" in record:
        text = _read(at(MAIN))
        _write(at(MAIN), text[:line.start(1)] + record["current"] + text[line.end(1):])
    # Si fue Plissé quien activó SDDM, el arranque vuelve a quedar como estaba.
    if "manager" in record and manager() == "sddm":
        before = record["manager"]
        if PREFIX:
            at(UNIT).unlink()
            if before:
                at(UNIT).symlink_to(f"/usr/lib/systemd/system/{before}.service")
        elif before:
            _systemctl("enable", "--force", f"{before}.service")
        else:
            _systemctl("disable", "sddm.service")
    at(RECORD).unlink(missing_ok=True)
    for folder in (base, at(STATE), *([at(DROPIN).parent] if record.get("folder") else [])):
        try:
            folder.rmdir()          # solo si están vacías; las copias se quedan
        except OSError:
            pass


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["install", "remove"])
    parser.add_argument("--stage", type=Path)
    parser.add_argument("--user", required=True)
    parser.add_argument("--enable", action="store_true")
    parser.add_argument("--keyboard", default="")
    args = parser.parse_args()
    try:
        install(args.stage, args.user, args.enable, args.keyboard) if args.action == "install" else remove(args.user)
    except (OSError, RuntimeError, KeyError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
