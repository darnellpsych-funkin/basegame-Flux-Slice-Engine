#!/bin/bash
# compilar.sh OPCIONES...: compila el juego para Windows, muestra cómo va cada minuto y, si falla, los errores
L=/tmp/compilar.txt; F=/tmp/termino; rm -f "$F"
( haxelib run lime build windows -release "$@" > "$L" 2>&1; echo $? > "$F" ) &
s=0
while [ ! -e "$F" ]; do
  sleep 5; s=$((s + 5)); [ $((s % 60)) = 0 ] || continue
  echo "$(date -u +%H:%M) líneas: $(wc -l < "$L") | $(tail -c 400 "$L" | tr '\n\r\033' '   ' | tail -c 170)"
done
R=$(cat "$F")
grep -v "^ *- \|^Creating \|warning C\|^\s*$" "$L" | cut -c1-300 | tail -80
if [ "$R" != 0 ]; then echo "===== errores (código $R) ====="; grep -n -i "error" "$L" | cut -c1-400 | head -60; df -h; fi
exit "$R"
