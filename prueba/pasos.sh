sleep 20 # recién encendido, Android cambia el tema y reinicia lo que esté abierto
serie() { for i in $(seq 1 $2); do sleep ${3:-4}; foto "$1_$(printf %02d $i)"; vivo || { echo "SE CERRO: $1 $i"; return 1; }; done; }
# 1. Como una persona: título, menú, opciones, carpeta de mods, Freeplay y una canción tocando la pantalla
abrir; sleep 20; tocar 800 360 2; tocar 800 360 6; foto b_menu
tocar 124 597 5; foto c_opciones1
tocar 800 410 5; foto c_opciones2; tocar 800 410 5; foto c_opciones3; adb shell dumpsys activity activities | grep -a "topResumedActivity\|ResumedActivity:" | head -3
adb shell am start -n $PKG/.MainActivity > /dev/null 2>&1; sleep 4; foto c_vuelta; vivo || echo "SE CERRO: carpeta"
tocar 800 210 4; foto c_preferencias; adb shell input keyevent 4; sleep 4; foto c_volver1; adb shell input keyevent 4; sleep 5; foto c_volver2
tocar 789 277 8; foto d_freeplay1; tocar 500 400 3; foto d_freeplay2; tocar 500 400 4; foto d_freeplay3; tocar 500 400 4; foto d_freeplay4
serie e_cancion 5 4
for n in 1 2 3; do
  T=''; for x in 640 750 860 970; do adb shell input swipe $x 610 $x 610 900 & T="$T $!"; done; sleep 0.4; foto e_toques$n; wait $T; sleep 1
done
tocar 1550 50 3; foto e_pausa
adb shell am force-stop $PKG; sleep 2
# 2. Con los mods de prueba: va solo a una canción del juego con un script de cada lenguaje, y después a la canción de un mod de Psych
poner_mods
abrir; serie f 5 4; adb shell am force-stop $PKG; sleep 2
M=prueba_vslice/scripts/modules/PruebaAndroid.hxc; sed "s/'fresh'/'prueba-psych'/" "$AQUI/mods/$M" > /tmp/P.hxc; adb push /tmp/P.hxc /data/local/tmp/P.hxc > /dev/null; adb shell "cat /data/local/tmp/P.hxc > $R/$M; grep fetchEntry $R/$M"
abrir; serie g 12 3; adb shell am force-stop $PKG; sleep 2
echo "===== lo que escribieron los mods ====="; grep -a -i "funciona\|\[prueba\]\|PSYCH \|shader\|FOXLITE" /tmp/logcat.txt | grep -a -v "Script cargado\|ShaderCache" | cut -c1-240 | tail -70
