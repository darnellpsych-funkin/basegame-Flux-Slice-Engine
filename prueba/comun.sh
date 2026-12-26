# Lo que usan las dos pruebas (emulador y ARM): sacar fotos, tocar la pantalla, abrir el juego y mostrar los registros
PKG=com.darnellpsychfunkin.basegamefluxslice; AQUI=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); mkdir -p fotos
foto() {
  adb exec-out screencap -p > /tmp/f.png 2>/dev/null
  python3 -c "import sys; from PIL import Image; i=Image.open('/tmp/f.png').convert('RGB'); i.thumbnail((900,900)); i.save(sys.argv[1], quality=70)" "fotos/$1.jpg" 2>&1 | tail -1
}
vivo() { adb shell pidof $PKG > /dev/null; }
abrir() { adb shell am start -n $PKG/.MainActivity > /dev/null 2>&1; sleep 1; PIDS="$PIDS $(adb shell pidof $PKG | tr -d '\r')"; echo "$(date +%T) abierto: $PIDS"; }
tocar() { adb shell input tap $1 $2; sleep ${3:-4}; }
preparar() {
  adb shell getprop ro.product.cpu.abilist; adb shell getprop ro.build.version.release
  adb shell settings put global window_animation_scale 0; adb shell svc power stayon true; adb shell input keyevent 82
  adb shell settings put secure immersive_mode_confirmations confirmed; adb shell setprop debug.debuggerd.translate_proto_to_text 1
  adb logcat -G 16M; adb logcat -b all -v threadtime > /tmp/logcat.txt 2>/dev/null &
  sleep 1; adb install -r -g "$1"
}
poner_mods() {
  R=/data/media/0/Android/data/$PKG/files/mods; DUENO=$(adb shell stat -c %U:%G $R | tr -d '\r')
  adb push "$AQUI/mods" /data/local/tmp/ 2>&1 | tail -1; adb shell "cp -r /data/local/tmp/mods/* $R/; chown -R $DUENO $R/*; chmod -R u+rwX,g+rX $R/*; ls -la $R"
}
informe() {
  echo "===== final de cada vez que se abrió ====="
  for p in $PIDS; do echo "--- $p"; grep -a -E " $p +[0-9]+ [VDIWEF] " /tmp/logcat.txt | grep -a -v "app_time_stats\|libvlc decoder\|VLC.*late\|libEGL  : " | tail -${COLA:-28} | cut -c1-230; done
  echo "===== muertes ====="; grep -a -E "am_proc_died|am_crash|am_kill|lowmemorykiller: Kill|Fatal signal|has died|Scudo ERROR|Abort message" /tmp/logcat.txt | cut -c1-240 | tail -40
  echo "===== cierres (tombstones) ====="
  adb shell 'for t in $(ls /data/tombstones/* 2>/dev/null | grep -v "pb$"); do echo "######## $t"; sed -n "1,/^memory near/p" $t; done' | cut -c1-260 | head -${LINEAS:-400}
  adb shell 'for t in $(ls /data/tombstones/* 2>/dev/null | grep -v "pb$"); do echo "######## mapa $t"; grep -E "base.apk|libluajit|LuaJIT" $t | head -12; done' | cut -c1-260 | head -60
  echo "===== archivos ====="; D=/sdcard/Android/data/$PKG/files; adb shell "ls -la $D $D/logs $D/crashes 2>/dev/null; tail -40 $D/logs/*.txt 2>/dev/null" | tail -80
  echo "===== fotos ====="; ls fotos | tr '\n' ' '; echo
  for f in $(ls fotos); do echo "FOTO $f"; base64 -w 3000 "fotos/$f"; echo "FINFOTO"; done
}
