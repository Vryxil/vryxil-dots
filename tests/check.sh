#!/usr/bin/env bash
# Todas las comprobaciones del proyecto. Lo que no esté instalado se salta y se dice.
#   tests/check.sh            todo
#   tests/check.sh engine     solo un grupo: engine, setup, entrance, lint, hyprland
set -uo pipefail
cd "$(dirname "$(readlink -f "$0")")/.." || exit 1
export PYTHONDONTWRITEBYTECODE=1
only="${1:-}"; failed=0
want() { [ -z "$only" ] || [ "$only" = "$1" ]; }
result() { if [ "$1" -eq 0 ]; then echo "✓ $2"; else echo "✗ $2"; failed=1; fi; }

if want engine; then python3 -m unittest -q tests.test_engine; result $? "motor"; fi
if want setup; then python3 -m unittest -q tests.test_setup; result $? "instalador"; fi
if want entrance; then python3 -m unittest -q tests.test_entrance; result $? "pantalla de entrada"; fi

if want lint; then
    if command -v shellcheck >/dev/null; then
        shellcheck install.sh uninstall.sh bin/plisse lib/plisse/brightness.sh tests/check.sh; result $? "shellcheck"
    else echo "· shellcheck no está instalado"; fi
    python3 - <<'PY'; result $? "sintaxis de Python y JSON"
import ast, pathlib
for path in [*pathlib.Path("lib").rglob("*.py"), *pathlib.Path("installer").rglob("*.py"), *pathlib.Path("tools").glob("*.py")]:
    ast.parse(path.read_text(encoding="utf-8"), str(path))
PY
    stale=0
    for source in shell/shaders/*.frag shell/shaders/*.vert; do
        [ -f "$source.qsb" ] || { echo "  falta compilar $source"; stale=1; }
    done
    result $stale "sombreadores compilados"
    qmlformat=$(command -v qmlformat || echo /usr/lib/qt6/bin/qmlformat)
    if [ -x "$qmlformat" ]; then
        bad=0
        while IFS= read -r file; do "$qmlformat" "$file" >/dev/null 2>&1 || { echo "  sintaxis: $file"; bad=1; }; done < <(find shell config/sddm -name '*.qml')
        result $bad "sintaxis de QML"
    else echo "· qmlformat no está instalado"; fi
fi

if want hyprland; then
    if command -v Hyprland >/dev/null; then
        home=$(mktemp -d); trap 'rm -rf "${home:?}"' EXIT
        mkdir -p "$home/.config/hypr" "$home/run"; chmod 700 "$home/run"
        cp -R config/hypr/. "$home/.config/hypr/"
        sed -i 's/@KB_LAYOUT@/es/; s/@KB_VARIANT@//' "$home/.config/hypr/user.lua"
        verify() {
            HOME="$home" XDG_RUNTIME_DIR="$home/run" Hyprland --verify-config -c "$home/.config/hypr/hyprland.lua" >"$home/log" 2>&1
            code=$?; [ $code -eq 0 ] || tail -20 "$home/log"
            result $code "configuración de Hyprland$1"
        }
        verify ""
        # Lo que Plissé escribe por su cuenta, con cada opción que lo cambia. Sin la sesión de quien lo prueba: no debe tocarla.
        for turn in 0 1 2; do
            env -u HYPRLAND_INSTANCE_SIGNATURE -u XDG_CONFIG_HOME -u XDG_STATE_HOME -u XDG_CACHE_HOME -u XDG_DATA_HOME \
                HOME="$home" XDG_RUNTIME_DIR="$home/run" PYTHONPATH=lib:. python3 - $turn <<'PY'; result $? "archivos generados, tanda $((turn + 1))"
import sys
from plisse import apps, display, settings, theme, touchpad
from plisse.targets import hyprland
from tests.test_engine import screen
turn = int(sys.argv[1])
settings.put("appearance.mode", ("dark", "light", "dark")[turn])
settings.put("appearance.motion", ("full", "calm", "none")[turn])
settings.put("touchpad.scroll", ("fingers", "edge", "fingers")[turn])
settings.put("touchpad.natural", turn != 1)
cfg = settings.load()
hyprland.apply(theme.describe(cfg), cfg)
touchpad.apply()
apps.sync()
display.save([screen(vrr=turn, bitdepth=(8, 10, 8)[turn], scale=(1.0, 1.25, 2.0)[turn], transform=turn), screen("HDMI-A-1", x=2560, enabled=turn != 1, mirror=("", "", "DP-1")[turn])])
PY
            verify " con ellos"
        done
    else echo "· Hyprland no está instalado"; fi
fi
exit $failed
