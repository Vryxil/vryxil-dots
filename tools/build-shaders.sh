#!/bin/sh
# Compila los shaders a .qsb (hace falta qt6-shadertools). El repositorio ya
# incluye el resultado: solo se ejecuta al modificar un shader.
set -eu
cd "$(dirname "$0")/../shell/shaders"
qsb=$(command -v qsb || echo /usr/lib/qt6/bin/qsb)
for file in *.vert *.frag; do
    "$qsb" --glsl "100 es,120,150" -O -o "$file.qsb" "$file"
    echo "$file"
done
