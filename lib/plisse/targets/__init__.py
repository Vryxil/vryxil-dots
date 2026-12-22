"""Destinos del tema. Cada módulo expone apply(theme, cfg) -> str con un resumen legible."""

from . import gtk, hyprland, hyprlock, kde, kitty

TARGETS = {
    "Hyprland": hyprland,
    "Kitty": kitty,
    "Dolphin y Qt": kde,
    "Bloqueo": hyprlock,
    "GTK y portales": gtk,
}
