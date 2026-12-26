sleep 20 # recién encendido, Android cambia el tema y reinicia lo que esté abierto
serie() { for i in $(seq 1 $2); do sleep ${3:-4}; foto "$1_$(printf %02d $i)"; vivo || { echo "SE CERRO: $1 $i"; return 1; }; done; }
arriba() { adb shell dumpsys activity activities | grep -a "topResumedActivity" | head -1; }
# Como una persona: título, menú, opciones, carpeta de mods, Freeplay y una canción tocando la pantalla
abrir; sleep 22; foto a_titulo; tocar 800 360 7; foto b_menu; tocar 124 597 5; foto c1_opciones
tocar 800 420 5; foto c2_carpeta; arriba; adb shell input keyevent 4; sleep 4; foto c3_vuelta; arriba; vivo || echo "SE CERRO: carpeta"
tocar 800 210 4; foto c4_preferencias; adb shell input swipe 800 550 800 150 300; sleep 3; foto c5_preferencias; adb shell input swipe 800 550 800 150 300; sleep 3; foto c6_preferencias
adb shell input keyevent 4; sleep 4; foto c7_volver; adb shell input keyevent 4; sleep 5; foto c8_volver
tocar 789 277 9; foto d1_freeplay; tocar 500 400 3; foto d2_freeplay; tocar 500 400 4; foto d3_freeplay; tocar 500 400 4; foto d4_freeplay
serie e_cancion 5 4
for n in 1 2 3; do
  T=''; for x in 560 720 880 1040; do adb shell input swipe $x 610 $x 610 900 & T="$T $!"; done; sleep 0.4; foto f_toques$n; wait $T; sleep 1
done
tocar 1550 50 3; foto g_pausa; vivo && echo "sigue abierto"
adb shell am force-stop $PKG; sleep 2
