sleep 20 # recién encendido, Android cambia el tema y reinicia lo que esté abierto
serie() { for i in $(seq 1 $2); do sleep ${3:-4}; foto "$1_$(printf %02d $i)"; vivo || { echo "SE CERRO: $1 $i"; return 1; }; done; }
# 1. Como una persona: título, menú, opciones, Freeplay y una canción tocando la pantalla
abrir; sleep 20; foto a_titulo; tocar 800 360 5; foto b_menu
tocar 124 597 5; foto c_opciones1; tocar 1472 615 4; foto c_opciones2
adb shell input keyevent 4; sleep 4; foto c_volver
tocar 789 277 7; foto d_freeplay1; tocar 800 420 4; foto d_freeplay2; tocar 800 360 4; foto d_freeplay3; tocar 800 360 6; foto d_freeplay4
serie e_cancion 8 4
T=''; for x in 200 600 1000 1400; do adb shell input swipe $x 500 $x 500 900 & T="$T $!"; done; sleep 0.4; foto e_toques; wait $T; sleep 3
adb shell dumpsys meminfo $PKG 2>/dev/null | grep -i "TOTAL PSS\|Native Heap:\|Graphics:"
adb shell am force-stop $PKG; sleep 2
# 2. Con los mods de prueba: va solo a una canción
poner_mods
for v in 1 2; do
  abrir; serie "f${v}" $((v == 1 ? 22 : 9)) 4; adb shell am force-stop $PKG; sleep 2
done
echo "===== lo que escribieron los mods ====="; grep -a -i "funciona\|\[prueba\]\|PSYCH " /tmp/logcat.txt | cut -c1-220 | tail -60
