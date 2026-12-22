#!/bin/bash
# Confere os scripts e roda os testes sem tela em paralelo; cada um para no primeiro erro de script.
cd "$(dirname "$0")/.."; export G=${GODOT:-$HOME/.local/godot/godot}
ruim=$(ls scripts/*.gd | xargs -P4 -I{} timeout 25 "$G" --headless --check-only --script {} 2>&1 | grep -A1 'Parse Error' | sort -u)
[ -n "$ruim" ] && { echo "$ruim"; exit 1; }
um() { timeout 60 "$G" --headless --fixed-fps 60 --log-file /tmp/floresta_$1.log -- --teste=$1 2>&1 | awk -v m="$1" '
/SCRIPT ERROR/{e=1} /^(ok|FALHA|FIM|     )/||e{print m ": " $0} e&&++n>8{exit 1} /^FIM/{f=1; r=($2!="falhas=0")} END{if(f) exit r; if(!f){print m ": NAO TERMINOU"; exit 1}}'; }
export -f um
mkdir -p ~/.local/share/godot/app_userdata/Floresta && cp tools/dados/mundo_antigo.json ~/.local/share/godot/app_userdata/Floresta/teste_salvo.json
cp tools/dados/mundo_antigo2.json ~/.local/share/godot/app_userdata/Floresta/teste_salvo2.json
printf '%s\n' ${@:-logica novo roca pesca caverna fauna salvo salvo2 tiros vila clima diario} | xargs -P3 -I{} bash -c 'set -o pipefail; um {}'
