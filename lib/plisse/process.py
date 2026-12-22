"""Procesos que viven lo mismo que quien los lanzó."""

from __future__ import annotations

import ctypes
import signal


def tie() -> None:
    """Si el proceso padre muere, aunque sea de golpe, este recibe SIGTERM y no se queda solo en segundo plano."""
    ctypes.CDLL(None, use_errno=True).prctl(1, signal.SIGTERM)      # PR_SET_PDEATHSIG
