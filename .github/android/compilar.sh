#!/bin/bash
# compilar.sh OPCIONES...: compila el APK, muestra cómo va cada minuto y, si falla, los errores
L=/tmp/compilar.txt; F=/tmp/termino
# Los encabezados precompilados no sirven de una vez para la otra (Clang mira la fecha de cada archivo), y con uno viejo hxcpp se queda esperando
[ -d "$HXCPP_COMPILE_CACHE" ] && find "$HXCPP_COMPILE_CACHE" -name '*.pch' -delete
# Hay archivos de C++ con expresiones tan anidadas que Clang se queda sin pila (8 MB) y se corta sin decir nada
ulimit -s unlimited 2>/dev/null || ulimit -s "$(ulimit -H -s)"; echo "pila: $(ulimit -s)"
for vez in 1 2 3; do
  rm -f "$F"; echo "== intento $vez =="
  ( timeout --signal=KILL "${LIMITE:-100m}" haxelib run lime build android -release "$@" > "$L" 2>&1; echo $? > "$F" ) &
  s=0
  while [ ! -e "$F" ]; do
    sleep 5; s=$((s + 5)); [ $((s % 60)) = 0 ] || continue
    echo "$(date -u +%H:%M) líneas: $(wc -l < "$L") | $(tail -c 400 "$L" | tr '\n\r\033' '   ' | tail -c 170)"
    ps -eo pcpu,rss,comm --sort=-pcpu | sed -n 2,4p | awk '{printf "      %s%% %d MB %s\n", $1, $2/1024, $3}'
  done
  R=$(cat "$F")
  # Si uno de los archivos se corta solo ("killed by signal"), se dice cuál es y se hace otra vuelta: los demás ya quedaron guardados
  [ "$R" != 0 ] && grep -q "killed by signal\|hxcpp-cache/.*\.obj'" "$L" || break
  grep -n "killed by signal\|\.obj'" "$L" | cut -c1-200
  grep -B3 "killed by signal" "$L" | grep -o "[^ ]*\.cpp" | sort -u
done
grep -v "^ *- \|^Creating \|Warning :\|^\s*$" "$L" | cut -c1-300 | tail -80
if [ "$R" != 0 ]; then echo "===== errores (código $R) ====="; grep -n -i "error\|FAILURE\|went wrong" "$L" | cut -c1-400 | head -60; df -h /; fi
exit "$R"
