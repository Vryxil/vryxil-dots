#!/bin/sh
# Brillo de la pantalla integrada: plisse brightness up | down | dim | restore
#
# En muchos paneles un valor cercano a 0 apaga la luz del todo, así que nunca se baja del 1 %
# del máximo. La curva (exponente 3) reparte los pasos como los percibe el ojo.
# El deslizador del tocador usa los mismos dos números: shell/core/Brightness.qml.
# Es un guion y no Python porque se ejecuta en cada repetición de la tecla.

max=$(brightnessctl -c backlight max 2>/dev/null) || { echo "plisse: esta pantalla no permite cambiar el brillo" >&2; exit 1; }
floor=$(( (max + 99) / 100 ))
panel() { exec brightnessctl -q -c backlight -e3 -n"$floor" "$@"; }

case "${1:-}" in
    up)      panel set 5%+ ;;
    down)    panel set 5%- ;;
    dim)     panel -s set 40%- ;;       # por inactividad: guarda el valor y atenúa
    restore) panel -r ;;
    *)       echo "uso: plisse brightness up | down | dim | restore" >&2; exit 2 ;;
esac
