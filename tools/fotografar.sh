#!/bin/bash
# Exporta e tira as fotos de teste na placa de video do Windows. Uso: tools/fotografar.sh PASTA_WINDOWS
cd "$(dirname "$0")/.."; mkdir -p build
timeout 120 "${GODOT:-$HOME/.local/godot/godot}" --headless --export-release Windows build/Floresta.exe 2>&1 | grep -iE '^(error|script error)' -A2
cp build/Floresta.exe "$1/" && cd "$1" && timeout 90 ./Floresta.exe -- --teste=${2:-captura} 2>&1 | tr -d '\r' | grep -E 'fps|FIM|ERROR|SHADER' -A1
