"""Rutas del proyecto. Todo pasa por XDG; la única ruta fija es la que lee la pantalla de entrada."""

from __future__ import annotations

import os
import re
from pathlib import Path

APP = "plisse"


def _xdg(var: str, default: str) -> Path:
    value = os.environ.get(var, "")
    # La especificación obliga a ignorar valores relativos.
    return Path(value) if value.startswith("/") else Path.home() / default


def config_home() -> Path:
    return _xdg("XDG_CONFIG_HOME", ".config")


def data_home() -> Path:
    return _xdg("XDG_DATA_HOME", ".local/share")


def config() -> Path:
    return config_home() / APP


def data() -> Path:
    return data_home() / APP


def state() -> Path:
    return _xdg("XDG_STATE_HOME", ".local/state") / APP


def cache() -> Path:
    return _xdg("XDG_CACHE_HOME", ".cache") / APP


def runtime() -> Path:
    base = os.environ.get("XDG_RUNTIME_DIR", "")
    if base.startswith("/") and os.path.isdir(base):
        path = Path(base) / APP
    else:
        import tempfile

        path = Path(tempfile.gettempdir()) / f"{APP}-{os.getuid()}"
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    if path.stat().st_uid != os.getuid():
        raise PermissionError(f"{path} pertenece a otro usuario")
    return path


def greeter() -> Path:
    """Donde la pantalla de entrada busca tu fondo y tu paleta: se abre antes que tu sesión y no puede
    leer tu carpeta personal. La crea el instalador. PLISSE_SYSROOT cambia la raíz para las pruebas."""
    import pwd

    from . import greeter_root

    return greeter_root.at(greeter_root.DATA) / pwd.getpwuid(os.getuid()).pw_name


def pictures() -> Path:
    """Carpeta de imágenes según xdg-user-dirs (puede llamarse Imágenes, Pictures...)."""
    try:
        text = (config_home() / "user-dirs.dirs").read_text(encoding="utf-8")
        found = re.search(r'^XDG_PICTURES_DIR="(.+?)"', text, re.M)
        if found:
            path = Path(found[1].replace("$HOME", str(Path.home())))
            if path != Path.home():
                return path
    except OSError:
        pass
    for name in ("Imágenes", "Pictures"):
        if (Path.home() / name).is_dir():
            return Path.home() / name
    return Path.home() / "Pictures"


def bundled_wallpapers() -> Path:
    return data() / "wallpapers"


def expand(path: str) -> Path:
    return Path(os.path.expandvars(os.path.expanduser(path)))


def tilde(path: Path | str) -> str:
    """Forma corta para mostrar y guardar: ~/Imágenes en lugar de /home/x/Imágenes."""
    text, home = str(path), str(Path.home())
    return "~" + text[len(home):] if text == home or text.startswith(home + "/") else text


def write(path: Path, text: str, mode: int = 0o644) -> bool:
    """Escritura atómica. Devuelve False si el contenido ya era ese (no toca el disco)."""
    try:
        if path.read_text(encoding="utf-8") == text:
            return False
    except (OSError, UnicodeDecodeError):
        pass
    import tempfile

    # Si es un enlace simbólico (gestores de dotfiles), se respeta y se escribe en su destino.
    path = path.resolve() if path.is_symlink() else path
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=path.parent, prefix=f".{path.name}.")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(text)
        os.chmod(tmp, path.stat().st_mode & 0o777 if path.exists() else mode)
        os.replace(tmp, path)
    except BaseException:
        Path(tmp).unlink(missing_ok=True)
        raise
    return True
