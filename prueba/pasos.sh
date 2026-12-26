# 1. Abrirlo cuatro veces, para ver si se cierra solo
for v in 1 2 3 4; do
  abrir
  for i in 1 2 3 4 5; do sleep 5; foto "a${v}_$i"; vivo || { echo "SE CERRO: vez $v, foto $i"; break; }; done
  vivo && echo "vez $v: sigue abierto"
  adb shell am force-stop $PKG; sleep 2
done
# 2. Como una persona: título, menú
abrir
for i in $(seq 1 14); do
  sleep 5; foto "b$(printf %02d $i)"; vivo || { echo "SE CERRO: b $i"; break; }
  if [ $i -ge 6 ] && [ $((i % 3)) = 0 ]; then adb shell input tap 800 360; fi
done
adb shell dumpsys meminfo $PKG 2>/dev/null | grep -i "TOTAL PSS"
adb shell am force-stop $PKG; sleep 2
# 3. Con los mods de prueba: va solo a una canción
R=/data/media/0/Android/data/$PKG/files/mods; DUENO=$(adb shell stat -c %U:%G $R | tr -d '\r')
adb push "$AQUI/mods" /data/local/tmp/ 2>&1 | tail -1; adb shell "cp -r /data/local/tmp/mods/* $R/; chown -R $DUENO $R/*; chmod -R u+rwX,g+rX $R/*; ls -la $R"
abrir
for i in $(seq 1 20); do sleep 5; foto "c$(printf %02d $i)"; vivo || { echo "SE CERRO: c $i"; break; }; done
