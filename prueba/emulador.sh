#!/bin/bash
# emulador.sh APK: lo instala en un emulador, lo usa como una persona y después con los mods de prueba, y escribe las fotos en el registro
APK=$1; PKG=com.darnellpsychfunkin.basegamefluxslice; AQUI=$(cd "$(dirname "$0")" && pwd)
IMG="system-images;android-${API:-34};google_apis;x86_64"; T="$ANDROID_HOME/cmdline-tools/latest/bin"; export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
export ANDROID_AVD_HOME="$HOME/.android/avd"; mkdir -p "$ANDROID_AVD_HOME" fotos
sudo apt-get install -y -q imagemagick > /tmp/apt.txt 2>&1 || tail -3 /tmp/apt.txt
yes 2> /dev/null | "$T/sdkmanager" --install emulator platform-tools "$IMG" > /tmp/sdk.txt 2>&1 || { tail -5 /tmp/sdk.txt; exit 1; }
echo no | "$T/avdmanager" create avd -n prueba -k "$IMG" --force > /dev/null 2>&1
cat >> "$ANDROID_AVD_HOME/prueba.avd/config.ini" <<'C'
hw.ramSize=4096
hw.lcd.width=720
hw.lcd.height=1600
hw.lcd.density=280
hw.keyboard=yes
hw.initialOrientation=landscape
disk.dataPartition.size=8G
vm.heapSize=512
C
emulator -avd prueba -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -memory 5000 -cores 4 > /tmp/emulador.txt 2>&1 &
timeout 400 adb wait-for-device shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 2; done' || { tail -20 /tmp/emulador.txt; exit 1; }
adb shell getprop ro.product.cpu.abilist; adb shell getprop ro.build.version.release
adb shell settings put global window_animation_scale 0; adb shell svc power stayon true; adb shell input keyevent 82
adb shell settings put secure immersive_mode_confirmations confirmed
adb install -r -g "$APK" || exit 1
foto() { adb exec-out screencap -p > /tmp/f.png 2>/dev/null; convert /tmp/f.png -resize 900x -quality 72 "fotos/$1.jpg" || { ls -la /tmp/f.png; head -c 200 /tmp/f.png; }; }
vivo() { adb shell pidof $PKG > /dev/null; }
abrir() { adb logcat -c; adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1; }
mostrar() {
  echo "===== registro $1 ====="; adb logcat -d -v brief 2>/dev/null | grep -i "$(adb shell pidof $PKG | tr -d '\r')\|AndroidRuntime\|DEBUG\|libc\|trace\|haxe\|SDL" | grep -v "chatty\|OpenGLRenderer\|GnssLocation\|WifiHAL\|app_time_stats\|libvlc decoder\|GmsDebug" | cut -c1-260 | tail -${2:-120}
}
# 1. Como una persona: título, menú y Freeplay
abrir
for i in $(seq 1 ${VUELTAS1:-24}); do
  sleep 6; foto "a$(printf %02d $i)"; vivo || { echo "SE CERRO en la vuelta $i"; break; }
  if [ $i -ge 8 ] && [ $((i % 3)) = 2 ]; then adb shell input tap 800 360; fi
done
adb shell dumpsys meminfo $PKG 2>/dev/null | grep -i "TOTAL PSS\|TOTAL RSS\|Native Heap\|EGL\|GL mtrack" | head
mostrar uno 150
adb shell am force-stop $PKG
# 2. Con los mods de prueba: va solo a una canción
D=/sdcard/Android/data/$PKG/files; adb shell ls -la $D $D/mods
adb root; sleep 4; adb wait-for-device; R=/data/media/0/Android/data/$PKG/files/mods; DUENO=$(adb shell stat -c %U:%G $R | tr -d '\r')
adb push "$AQUI/mods" /data/local/tmp/ 2>&1 | tail -1; adb shell "cp -r /data/local/tmp/mods/* $R/; chown -R $DUENO $R/*; chmod -R u+rwX,g+rX $R/*; ls -laR $R | head -40"
abrir
for i in $(seq 1 ${VUELTAS2:-26}); do sleep 6; foto "b$(printf %02d $i)"; vivo || { echo "SE CERRO en la vuelta $i"; break; }; done
mostrar dos 220
adb shell "ls -la $D $D/logs $D/crashes 2>/dev/null; cat $D/logs/*.txt 2>/dev/null" | tail -60
echo "===== fotos ====="; ls fotos | tr '\n' ' '; echo
for f in $(ls fotos); do echo "FOTO $f"; base64 -w 3000 "fotos/$f"; echo "FINFOTO"; done
exit 0
