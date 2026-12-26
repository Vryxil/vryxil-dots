#!/usr/bin/env bash
# Instalador de Plissé. Desde una copia del repositorio: ./install.sh
# O directamente:
#   curl -fsSL https://raw.githubusercontent.com/Vryxil/vryxil-dots/main/install.sh | bash
# Copyright (C) 2026 Vryxil. Licencia GPL-3.0; véase LICENSE.
# Este archivo solo prepara el terreno; el trabajo lo hace installer/plisse_setup.
set -euo pipefail

# Entre llaves para que bash lo lea entero antes de ejecutar nada: con «curl | bash» el guion llega por la
# entrada estándar, que más abajo se cambia por el teclado. De paso, una descarga a medias no ejecuta nada.
{

REPO="${PLISSE_REPO:-https://github.com/Vryxil/vryxil-dots.git}"
say()  { printf '\n  %s\n' "$*"; }
stop() { printf '\n  \033[31m%s\033[0m\n\n' "$*" >&2; exit 1; }

[ "$(id -u)" -ne 0 ] || stop "Ejecútalo con tu usuario, sin sudo. Se pedirá la contraseña solo para instalar paquetes y preparar la pantalla de entrada."

# shellcheck disable=SC1091
os=$( . /etc/os-release 2>/dev/null; echo "${ID:-} ${ID_LIKE:-}" )
case " $os " in
    *" arch "*) command -v pacman >/dev/null || stop "No encuentro pacman en este sistema." ;;
    *) stop "Plissé está hecho para Arch Linux y derivadas. Este sistema es: ${os:-desconocido}" ;;
esac

# Con «curl | bash» o «bash <(curl …)» la entrada puede no ser el teclado.
if [ ! -t 0 ] && [ -r /dev/tty ] && : 2>/dev/null </dev/tty; then exec </dev/tty; fi

need=()
command -v python3 >/dev/null || need+=(python)

here=""
source_file="${BASH_SOURCE[0]:-}"
if [ -f "$source_file" ]; then here=$(cd "$(dirname "$source_file")" && pwd); fi
if [ ! -d "$here/installer/plisse_setup" ]; then
    command -v git >/dev/null || need+=(git)
    here=""
fi
if [ ${#need[@]} -gt 0 ]; then
    say "Hace falta ${need[*]} para empezar:"
    sudo pacman -S --needed "${need[@]}"
    # Se apunta para que desinstalar también los quite.
    state="${XDG_STATE_HOME:-}"
    [ "${state#/}" != "$state" ] || state="$HOME/.local/state"
    mkdir -p "$state/plisse"
    printf '%s\n' "${need[@]}" >>"$state/plisse/bootstrap"
fi
if [ -z "$here" ]; then
    here="${XDG_CACHE_HOME:-$HOME/.cache}/plisse/source"
    if [ -d "$here/.git" ]; then
        say "Actualizando la copia de Plissé…"
        # Sin el mantenimiento que git deja en segundo plano: coincidiría con la limpieza de abajo y la dejaría a medias.
        git -C "$here" -c maintenance.auto=false fetch --quiet --depth 1 origin main && git -C "$here" reset --quiet --hard FETCH_HEAD
        # Solo hace falta la última: sin esto, cada actualización dejaría guardada la anterior.
        { git -C "$here" reflog expire --expire=now --all && git -C "$here" gc --quiet --prune=now; } || true
    else
        say "Descargando Plissé…"
        mkdir -p "$(dirname "$here")"
        git clone --quiet --depth 1 --branch main "$REPO" "$here"
    fi
fi

export PYTHONPATH="$here/installer:$here/lib" PYTHONDONTWRITEBYTECODE=1
exec python3 -m plisse_setup install --source "$here" "$@"
}
