"""Presentación en terminal: la misma paleta y el mismo tono que el escritorio."""

from __future__ import annotations

import os
import shutil
import sys
import textwrap
import threading
import time
from contextlib import contextmanager

TTY = sys.stdout.isatty()
COLOR = TTY and "NO_COLOR" not in os.environ and os.environ.get("TERM", "") != "dumb"
ROSE, MAUVE, CHAMPAGNE, SAGE, CLAY, STONE = (
    (222, 165, 168), (178, 140, 170), (217, 188, 150), (163, 197, 147), (240, 140, 132), (150, 140, 134))


def ink(text: str, rgb: tuple[int, int, int] | None = None, *, bold: bool = False, italic: bool = False, dim: bool = False) -> str:
    if not COLOR:
        return text
    codes = [c for c, on in (("1", bold), ("2", dim), ("3", italic)) if on]
    if rgb:
        codes.append("38;2;%d;%d;%d" % rgb)
    return f"\033[{';'.join(codes)}m{text}\033[0m" if codes else text


def width() -> int:
    return min(92, shutil.get_terminal_size((88, 24)).columns)


def _arch(open_: float) -> list[str]:
    """La marca: tres arcos, uno dentro de otro, dibujados con medios bloques."""
    w, h = 18, 20
    shades = [ROSE, (176, 120, 130), (104, 68, 78)]

    def pixel(x: int, y: int):
        found = None
        for i, shade in enumerate(shades):
            k = 1 - i * .31 * open_
            half, top = w / 2 * k, h * (1 - (.4 + .6 * k))
            dx, dy = x + .5 - w / 2, y + .5
            if abs(dx) <= half and dy >= top and (dy >= top + half or dx * dx + (dy - top - half) ** 2 <= half * half):
                found = shade
        return found

    rows = []
    for y in range(0, h, 2):
        row = ""
        for x in range(w):
            a, b = pixel(x, y), pixel(x, y + 1)
            if a and b:
                row += "\033[38;2;%d;%d;%dm\033[48;2;%d;%d;%dm▀\033[0m" % (*a, *b)
            elif a or b:
                row += "\033[38;2;%d;%d;%dm%s\033[0m" % (*(a or b), "▀" if a else "▄")
            else:
                row += " "
        rows.append(row)
    return rows


def header(title: str, lines: list[str], animate: bool = True) -> None:
    print()
    if not COLOR:
        print(f"  {title}")
        for line in lines:
            print(f"  {line}")
        print()
        return
    text = {3: ink(title, bold=True), **{5 + i: ink(line, STONE) for i, line in enumerate(lines)}}
    frames = [0, .12, .3, .5, .7, .86, .95, 1] if animate else [1]
    for n, step in enumerate(frames):
        rows = _arch(step)
        if n:
            print(f"\033[{len(rows)}A", end="")
        for i, row in enumerate(rows):
            print(f"\033[2K  {row}   {text.get(i, '')}")
        sys.stdout.flush()
        if n < len(frames) - 1:
            time.sleep(.045)
    print()


def section(title: str) -> None:
    line = "─" * max(4, width() - len(title) - 7)
    print(f"\n  {ink(title, ROSE, italic=True, bold=True)} {ink(line, STONE, dim=True)}")


def _wrap(text: str, indent: int) -> str:
    return ("\n" + " " * indent).join(textwrap.wrap(text, max(30, width() - indent)) or [""])


def good(text: str, note: str = "") -> None:
    print(f"  {ink('✓', SAGE)} {_wrap(text, 4)}" + (f"  {ink(note, STONE)}" if note else ""))


def bad(text: str, note: str = "") -> None:
    print(f"  {ink('✗', CLAY)} {_wrap(text, 4)}" + (f"\n    {ink(_wrap(note, 4), STONE)}" if note else ""))


def warn(text: str) -> None:
    print(f"  {ink('!', CHAMPAGNE, bold=True)} {_wrap(text, 4)}")


def item(text: str, note: str = "") -> None:
    fits = len(text) + len(note) + 6 <= width()
    print(f"  {ink('·', MAUVE)} {_wrap(text, 4)}" + (f"  {ink(note, STONE)}" if note and fits else ""))
    if note and not fits:
        quiet(note)


def text(value: str) -> None:
    print(f"  {_wrap(value, 2)}")


def quiet(value: str) -> None:
    print(f"    {ink(_wrap(value, 4), STONE)}")


def command(value: str) -> None:
    print(f"    {ink('$', MAUVE)} {ink(value, CHAMPAGNE)}")


def flow(words: list[str]) -> None:
    """Lista larga en párrafos, sin una línea por elemento."""
    for line in textwrap.wrap("  ".join(words), max(30, width() - 4), break_long_words=False, break_on_hyphens=False):
        print(f"    {ink(line, STONE)}")


class Declined(Exception):
    """La persona ha dicho que no."""


def ask(question: str, default: bool = True, assume: bool = False) -> bool:
    hint = "S/n" if default else "s/N"
    if assume:
        print(f"\n  {ink('?', ROSE, bold=True)} {question} {ink('sí (--yes)', STONE)}")
        return True
    if not sys.stdin.isatty():
        raise SystemExit("  Necesito una terminal para preguntar. Usa --yes para aceptar el plan sin preguntas.")
    while True:
        reply = input(f"\n  {ink('?', ROSE, bold=True)} {question} {ink(f'[{hint}]', STONE)} ").strip().casefold()
        if not reply:
            return default
        if reply in ("s", "si", "sí", "y", "yes"):
            return True
        if reply in ("n", "no"):
            return False


def prompt(question: str, default: str, assume: bool = False) -> str:
    if assume or not sys.stdin.isatty():
        return default
    return input(f"  {ink('?', ROSE, bold=True)} {question} {ink(f'[{default}]', STONE)} ").strip() or default


@contextmanager
def working(label: str):
    """Un pliegue que se abre y se cierra mientras algo tarda."""
    if not COLOR:
        print(f"  … {label}")
        yield
        return
    stop = threading.Event()

    def spin() -> None:
        frames = "▏▎▍▌▋▊▉█▉▊▋▌▍▎"
        n = 0
        while not stop.is_set():
            print(f"\r\033[2K  {ink(frames[n % len(frames)], ROSE)} {label}", end="", flush=True)
            n += 1
            stop.wait(.07)

    thread = threading.Thread(target=spin, daemon=True)
    thread.start()
    try:
        yield
    finally:
        stop.set()
        thread.join()
        print("\r\033[2K", end="", flush=True)
