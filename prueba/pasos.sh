sleep 20 # recién encendido, Android cambia el tema y reinicia lo que esté abierto
# 1. Abrirlo varias veces, para ver si se cierra solo
for v in $(seq 1 ${VECES:-3}); do
  abrir
  for i in 1 2 3 4; do sleep 6; foto "a${v}_$i"; vivo || { echo "SE CERRO: vez $v, foto $i"; break; }; done
  vivo && echo "vez $v: sigue abierto"
  adb shell am force-stop $PKG; sleep 2
done
# 2. Con los mods de prueba: va solo a una canción (tres veces)
poner_mods
for v in 1 2; do
  abrir
  for i in $(seq 1 14); do sleep 5; foto "c${v}_$(printf %02d $i)"; vivo || { echo "SE CERRO: c$v $i"; break; }; done
  adb shell am force-stop $PKG; sleep 2
done
