"""Edición quirúrgica de archivos INI de KDE: cambia claves sueltas y respeta todo lo demás."""

from __future__ import annotations

import re

Groups = dict[str, dict[str, str | None]]


def read(text: str, wanted: Groups) -> Groups:
    """Valor actual de cada clave pedida (None si no existe)."""
    out: Groups = {g: {k: None for k in keys} for g, keys in wanted.items()}
    group = ""
    for line in text.splitlines():
        if line.startswith("["):
            group = line.strip()
        elif "=" in line and group in out:
            key, value = line.split("=", 1)
            if key.strip() in out[group]:
                out[group][key.strip()] = value
    return out


def merge(text: str, changes: Groups) -> str:
    """Escribe las claves dadas; None borra la clave."""
    pending = {g: dict(keys) for g, keys in changes.items()}
    lines: list[str] = []
    group = ""

    def flush() -> None:
        rest = [f"{k}={v}" for k, v in pending.pop(group, {}).items() if v is not None]
        if rest:
            blanks = 0
            while lines and not lines[-1].strip():
                lines.pop()
                blanks += 1
            lines.extend(rest + [""] * blanks)

    for line in text.splitlines():
        if line.startswith("["):
            flush()
            group = line.strip()
            lines.append(line)
            continue
        key = line.split("=", 1)[0].strip() if "=" in line and not line.startswith("#") else None
        if key and key in pending.get(group, {}):
            value = pending[group].pop(key)
            if value is not None:
                lines.append(f"{key}={value}")
        else:
            lines.append(line)
    flush()
    for group, keys in list(pending.items()):
        rows = [f"{k}={v}" for k, v in keys.items() if v is not None]
        if rows:
            if lines and lines[-1].strip():
                lines.append("")
            lines += [group, *rows]
    # Quita las secciones que hayan quedado vacías por nosotros.
    result = "\n".join(lines).strip("\n") + "\n"
    for g, keys in changes.items():
        if all(v is None for v in keys.values()):
            result = re.sub(rf"^{re.escape(g)}\n+(?=\[|\Z)", "", result, flags=re.M)
    return result.strip("\n") + "\n" if result.strip() else ""
