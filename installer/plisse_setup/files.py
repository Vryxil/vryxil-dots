"""Archivos: qué se va a escribir, copias de seguridad, registro y marcha atrás.

El registro (install.json) guarda la huella de cada archivo instalado. Gracias
a eso, repetir la instalación no duplica nada, los archivos que hayas editado se
reconocen como tuyos y la desinstalación solo toca lo que puso Plissé.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import shutil
import sys
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

from plisse import paths

OPEN, CLOSE = "# >>> plisse >>>", "# <<< plisse <<<"
TEMP = ".plisse-nuevo"              # cómo acaba un archivo a medio escribir


def record_file() -> Path:
    return paths.state() / "install.json"


def bootstrap_file() -> Path:
    """Lo que install.sh tuvo que instalar antes de poder arrancar esto (python, git)."""
    return paths.state() / "bootstrap"


def load_record() -> dict[str, Any]:
    record: dict[str, Any] = {"files": {}, "folders": [], "blocks": {}, "packages": []}
    try:
        record |= json.loads(record_file().read_text(encoding="utf-8"))
    except (OSError, ValueError):
        pass
    record["packages"] = sorted({*record["packages"], *_text(bootstrap_file()).split()})
    return record


def save_record(record: dict[str, Any]) -> None:
    paths.write(record_file(), json.dumps(record, ensure_ascii=False, indent=1), 0o600)


def note_packages(record: dict[str, Any], names: list[str]) -> None:
    if names:
        record["packages"] = sorted({*record["packages"], *names})
        save_record(record)


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def _original(path: Path, row: dict[str, Any]) -> Path | None:
    """La copia de lo que había en ese sitio antes de Plissé. En su propia carpeta no había nada: lo guardado de ahí es suyo, retocado."""
    copy = Path(row["original"]) if row.get("original") and paths.data() not in path.parents else None
    return copy if copy and (copy.exists() or copy.is_symlink()) else None


@dataclass
class Copy:
    """Un archivo del proyecto y su destino. `data` sustituye al contenido cuando se genera."""

    target: Path
    source: Path | None = None
    data: bytes | None = None
    once: bool = False              # se crea si no existe y después es de la persona
    executable: bool = False
    group: str = ""

    def content(self) -> bytes:
        return self.data if self.data is not None else self.source.read_bytes()  # type: ignore[union-attr]


@dataclass
class Block:
    """Líneas marcadas dentro de un archivo que ya existía, para no sustituirlo."""

    target: Path
    head: str = ""
    tail: str = ""
    fresh: str = ""                 # contenido inicial si el archivo no existía


@dataclass
class Plan:
    copies: list[Copy]
    blocks: list[Block]
    folders: list[Path]
    code: list[Path] = field(default_factory=list)          # carpetas solo de Plissé: lo que sobra en ellas es suyo
    create: list[Copy] = field(default_factory=list)
    update: list[Copy] = field(default_factory=list)
    replace: list[Copy] = field(default_factory=list)       # existe y no es nuestro: antes, copia
    same: list[Copy] = field(default_factory=list)
    kept: list[Copy] = field(default_factory=list)
    stale: list[Path] = field(default_factory=list)         # de una versión anterior, sin modificar
    aside: list[Path] = field(default_factory=list)         # de una versión anterior, pero cambiados: antes, copia
    gone: list[str] = field(default_factory=list)           # ya no están: solo falta olvidarlos
    junk: list[Path] = field(default_factory=list)          # cachés de Python sin dueño y archivos a medio escribir
    edits: list[Block] = field(default_factory=list)

    def compare(self, record: dict[str, Any]) -> "Plan":
        known = record["files"]
        for copy in self.copies:
            target = copy.target
            if target.is_dir() and not target.is_symlink():
                raise ValueError(f"{paths.tilde(target)} es una carpeta y ahí debe ir un archivo")
            if not target.exists() and not target.is_symlink():
                self.create.append(copy)
            elif copy.once:
                self.kept.append(copy)
            elif target.is_file() and digest(target) == hashlib.sha256(copy.content()).hexdigest():
                self.same.append(copy)
            elif target.is_file() and not target.is_symlink() and known.get(str(target), {}).get("sha") == digest(target):
                self.update.append(copy)
            else:
                self.replace.append(copy)
        wanted = {str(c.target) for c in self.copies}
        for name, row in known.items():
            path = Path(name)
            if name in wanted or row.get("yours"):
                continue
            if path.is_file():
                (self.stale if digest(path) == row["sha"] else self.aside).append(path)
            elif not row.get("original"):
                self.gone.append(name)
        self._sweep(wanted, set(known))
        self.edits = [b for b in self.blocks if _with_block(_text(b.target), b) != _text(b.target)]
        return self

    def _sweep(self, wanted: set[str], known: set[str]) -> None:
        """Lo que el registro no sabe: restos de Python, de una instalación interrumpida o de un registro perdido."""
        self.junk += [temp for c in self.copies if (temp := c.target.with_name(f".{c.target.name}{TEMP}")).is_file()]
        # Una carpeta enlazada es de quien la enlazó: ahí no se busca.
        for path in (p for folder in self.code if not folder.is_symlink() for p in sorted(folder.rglob("*")) if p.is_file() or p.is_symlink()):
            if str(path) in wanted or str(path) in known or path in self.junk:
                continue
            if path.suffix == ".pyc":
                # Vale si es de este Python y su módulo sigue existiendo.
                module, tag = path.name.split(".")[:2]
                if tag != sys.implementation.cache_tag or str(path.parent.parent / f"{module}.py") not in wanted:
                    self.junk.append(path)
            elif path.name.endswith(TEMP):
                self.junk.append(path)
            elif not path.name.startswith("."):
                self.aside.append(path)

    @property
    def idle(self) -> bool:
        return not (self.create or self.update or self.replace or self.stale or self.aside or self.edits)


def _text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except FileNotFoundError:
        return ""


def _without_block(text: str) -> str:
    return re.sub(rf"\n?{re.escape(OPEN)}\n.*?{re.escape(CLOSE)}\n?", "", text, flags=re.S)


def _with_block(text: str, block: Block) -> str:
    body = _without_block(text) or block.fresh
    head = f"{OPEN}\n{block.head}\n{CLOSE}\n" if block.head else ""
    tail = f"\n{OPEN}\n{block.tail}\n{CLOSE}\n" if block.tail else ""
    if body and not body.endswith("\n") and tail:
        body += "\n"
    return head + body + tail


class Session:
    """Una ejecución: escribe, anota y sabe deshacer lo hecho si algo falla a mitad."""

    def __init__(self, record: dict[str, Any]) -> None:
        self.record = record
        self.stamp = time.strftime("%Y-%m-%d_%H%M%S")
        self.vault = paths.state() / "backups" / self.stamp
        self.undo: list[tuple[str, Path, Path | None]] = []
        self.saved: list[tuple[Path, Path]] = []

    def _vault_for(self, path: Path) -> Path:
        try:
            inside = path.relative_to(Path.home())
        except ValueError:
            inside = Path("raiz") / path.relative_to("/")
        return self.vault / inside

    def backup(self, path: Path) -> Path:
        """Copia fiel (también si es un enlace simbólico). Nunca pisa una copia anterior."""
        copy = self._vault_for(path)
        copy.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(path, copy, follow_symlinks=False)
        self.saved.append((path, copy))
        return copy

    def folder(self, path: Path) -> None:
        fresh = []
        probe = path
        while not probe.exists():
            fresh.append(probe)
            probe = probe.parent
        path.mkdir(parents=True, exist_ok=True)
        for made in reversed(fresh):
            self.undo.append(("folder", made, None))
            if str(made) not in self.record["folders"]:
                self.record["folders"].append(str(made))

    def write(self, copy: Copy, foreign: bool = False) -> None:
        target = copy.target
        self.folder(target.parent)
        old = None
        if target.exists() or target.is_symlink():
            old = self.backup(target) if foreign else self._scratch(target)
        self.undo.append(("file", target, old))
        if target.is_symlink():
            target.unlink()         # el enlace ya está en la copia; su destino no se toca
        data = copy.content()
        temp = target.with_name(f".{target.name}{TEMP}")
        temp.write_bytes(data)
        temp.chmod(0o755 if copy.executable else 0o644)
        os.replace(temp, target)
        new = str(target) not in self.record["files"]       # si ya estaba apuntado, lo que hay es de Plissé, retocado
        row = self.record["files"].setdefault(str(target), {})
        row["sha"] = hashlib.sha256(data).hexdigest()
        if foreign and new:
            row["original"] = str(old)
        if copy.once:
            row["yours"] = True

    def _scratch(self, path: Path) -> Path:
        temp = paths.state() / "backups" / f".{self.stamp}" / hashlib.sha1(str(path).encode()).hexdigest()
        temp.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(path, temp, follow_symlinks=False)
        return temp

    def adopt(self, copy: Copy) -> None:
        """Ya estaba igual: solo se anota."""
        self.record["files"].setdefault(str(copy.target), {})["sha"] = hashlib.sha256(copy.content()).hexdigest()

    def edit(self, block: Block) -> None:
        target = block.target.resolve() if block.target.is_symlink() else block.target
        self.folder(target.parent)
        existed = target.exists()
        before = _text(target)
        self.undo.append(("file", target, self.backup(target) if existed else None))
        paths.write(target, _with_block(_text(target), block))
        self.record["blocks"].setdefault(str(target), {"existed": existed, "bare": bool(before) and not before.endswith("\n")})

    def drop(self, path: Path, keep: bool = False) -> None:
        """Retira lo que ya no se usa. `keep`: está cambiado, así que antes se guarda una copia."""
        self.undo.append(("file", path, self.backup(path) if keep else self._scratch(path)))
        path.unlink()
        if original := _original(path, self.record["files"].pop(str(path), {})):
            shutil.copy2(original, path, follow_symlinks=False)     # vuelve el que había antes de Plissé

    def tidy(self, folders: list[Path]) -> None:
        """Quita las carpetas que se han quedado vacías, si son solo de Plissé o si las creó él."""
        ours = {Path(f) for f in self.record["folders"]} - set(folders)
        for top in folders:
            if not top.is_symlink():
                ours |= {p for p in top.rglob("*") if p.is_dir() and not p.is_symlink()}
        dropped = {p.parent for kind, p, _ in self.undo if kind == "file" and not p.exists()}
        for folder in sorted(ours, reverse=True):       # de dentro afuera
            if folder.is_dir() and not any(folder.iterdir()) and (folder in dropped or any(t in folder.parents for t in folders)):
                folder.rmdir()
                dropped.add(folder.parent)
        self.record["folders"] = [f for f in self.record["folders"] if Path(f).is_dir()]

    def commit(self, **extra: Any) -> None:
        self.record.update(extra, date=self.stamp)
        save_record(self.record)
        # Las copias de trabajo: las de esta vez y las de alguna que se cortara a medias.
        vault = paths.state() / "backups"
        for scratch in vault.glob(".*"):
            shutil.rmtree(scratch, ignore_errors=True)
        try:
            vault.rmdir()           # solo si no hay ninguna copia tuya
        except OSError:
            pass

    def rollback(self) -> int:
        """Deshace en orden inverso todo lo de esta ejecución."""
        for kind, path, old in reversed(self.undo):
            if kind == "folder":
                try:
                    path.rmdir()
                except OSError:
                    pass
            else:
                path.unlink(missing_ok=True)
                if old is not None:
                    path.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(old, path, follow_symlinks=False)
        shutil.rmtree(paths.state() / "backups" / f".{self.stamp}", ignore_errors=True)
        return len(self.undo)


# ---------------------------------------------------------------- desinstalación

@dataclass
class Removal:
    remove: list[Path] = field(default_factory=list)
    restore: list[tuple[Path, Path]] = field(default_factory=list)
    edited: list[Path] = field(default_factory=list)        # tuyos o modificados: se apartan, no se borran
    blocks: list[tuple[Path, dict[str, bool]]] = field(default_factory=list)


def removal(record: dict[str, Any]) -> Removal:
    out = Removal()
    for name, row in record["files"].items():
        path = Path(name)
        if path.is_file():
            # Los ajustes son de Plissé aunque los hayas cambiado: se van con él.
            ours = paths.config() in path.parents or digest(path) == row["sha"]
            (out.remove if ours else out.edited).append(path)
        if original := _original(path, row):
            out.restore.append((original, path))
    for name, row in record["blocks"].items():
        path = Path(name)
        if path.exists() and OPEN in _text(path):
            out.blocks.append((path, row))
    return out


def undo_all(record: dict[str, Any], todo: Removal, generated: list[Path]) -> Path | None:
    """Quita lo de Plissé y repone lo anterior. Devuelve dónde quedó lo que habías editado."""
    aside = paths.state() / "backups" / ("editados_" + time.strftime("%Y-%m-%d_%H%M%S"))
    session = Session(record)
    session.vault = aside
    for path in todo.edited:
        session.backup(path)
        path.unlink()
    for path in todo.remove:
        path.unlink(missing_ok=True)
    for path, row in todo.blocks:
        text = _without_block(_text(path))
        if row.get("bare"):
            text = text.removesuffix("\n")
        if row["existed"] or any(line.strip() and not line.startswith("#") for line in text.splitlines()):
            paths.write(path, text)
        else:
            path.unlink()
    for path in generated:
        if path.is_file() or path.is_symlink():
            path.unlink()
    for original, path in todo.restore:
        path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(original, path, follow_symlinks=False)
    # Python deja aquí su caché al usar la orden; es solo código compilado de Plissé.
    for cache in [*(paths.data() / "lib").rglob("__pycache__"), *(paths.data() / "installer").rglob("__pycache__")]:
        shutil.rmtree(cache, ignore_errors=True)
    # Solo carpetas creadas por la instalación y que hayan quedado vacías.
    made = {*record["folders"], *(str(p.parent) for p in generated), str(paths.data_home() / "color-schemes")}
    for name in sorted(made, key=len, reverse=True):
        try:
            Path(name).rmdir()
        except OSError:
            pass
    return aside if todo.edited else None
