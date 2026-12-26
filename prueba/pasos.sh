sleep 20 # recién encendido, Android cambia el tema y reinicia lo que esté abierto
serie() { for i in $(seq 1 $2); do sleep ${3:-4}; foto "$1_$(printf %02d $i)"; vivo || { echo "SE CERRO: $1 $i"; return 1; }; done; }
# Como una persona: Freeplay, una canción tocando la pantalla, pausa, salir al inicio y volver (el primer toque elige y el segundo entra)
abrir; sleep 22; tocar 800 360 7; tocar 789 277 3; tocar 789 277 9; foto d1_freeplay; tocar 800 412 3; foto d2_freeplay; tocar 800 412 4; foto d3_freeplay
serie e_cancion 4 4
for n in 1 2 3 4 5 6; do
  T=''; for x in 511 709 900 1100; do adb shell input swipe $x 600 $x 600 500 & T="$T $!"; done; sleep 0.3; foto f_toques$n; wait $T
done
for n in 1 2 3 4 5 6 7 8; do for x in 511 709 900 1100; do adb shell input swipe $x 600 $x 600 70; done; done; foto f_toques7
tocar 1540 60 3; foto g_pausa1; adb shell input keyevent 3; sleep 5; foto g_inicio; adb shell am start -n $PKG/.MainActivity > /dev/null 2>&1; sleep 5; foto g_vuelta; vivo || echo "SE CERRO: volver"
tocar 800 250 4; foto h_sigue1; sleep 4; foto h_sigue2; vivo && echo "sigue abierto"
adb shell input keyevent 3; sleep 4; adb shell am start -n $PKG/.MainActivity > /dev/null 2>&1; sleep 4; foto i_vuelta; vivo && echo "sigue abierto 2"
adb shell dumpsys meminfo $PKG 2>/dev/null | grep -i "TOTAL PSS"
adb shell am force-stop $PKG; sleep 2
