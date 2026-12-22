#!/usr/bin/env bash
# Desinstala Plissé y devuelve las configuraciones anteriores. Pide confirmación.
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)
# Funciona desde el repositorio y desde la copia instalada en ~/.local/share/plisse/installer.
if [ -d "$here/installer/plisse_setup" ]; then code="$here/installer"; lib="$here/lib"; else code="$here"; lib="$here/../lib"; fi
export PYTHONPATH="$code:$lib" PYTHONDONTWRITEBYTECODE=1
exec python3 -m plisse_setup uninstall "$@"
