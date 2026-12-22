#!/bin/sh
# Brillo: plisse brightness up | down | dim | restore
#
# En muchos paneles un valor cercano a 0 apaga la luz del todo, así que nunca se baja del 1 %
# del máximo. La curva (exponente 3) reparte los pasos como los percibe el ojo.
# El deslizador del tocador usa los mismos dos números: shell/core/Brightness.qml.
# Las teclas van directas a la interfaz; esto las atiende si no está en marcha. Sin pantalla
# integrada se habla con el monitor externo (lib/plisse/ddc.py), que no se atenúa por inactividad.

max=$(brightnessctl -c backlight max 2>/dev/null) || case "${1:-}" in
    up|down) exec "$PLISSE_BIN" ddc "$1" ;;
    *)       echo "plisse: no hay pantalla integrada que atenuar" >&2; exit 1 ;;
esac
floor=$(( (max + 99) / 100 ))
panel() { exec brightnessctl -q -c backlight -e3 -n"$floor" "$@"; }

case "${1:-}" in
    up)      panel set 5%+ ;;
    down)    panel set 5%- ;;
    dim)     panel -s set 40%- ;;       # por inactividad: guarda el valor y atenúa
    restore) panel -r ;;
    *)       echo "uso: plisse brightness up | down | dim | restore" >&2; exit 2 ;;
esac
