#!/bin/bash
# emulador.sh APK: lo instala en un emulador, lo usa como una persona y después con los mods de prueba, y escribe las fotos en el registro
APK=$1; PKG=com.darnellpsychfunkin.basegamefluxslice; AQUI=$(cd "$(dirname "$0")" && pwd)
IMG="system-images;android-${API:-34};google_apis;x86_64"; T="$ANDROID_HOME/cmdline-tools/latest/bin"; export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
export ANDROID_AVD_HOME="$HOME/.android/avd"; mkdir -p "$ANDROID_AVD_HOME" fotos
python3 -m pip install -q --break-system-packages pillow > /tmp/pip.txt 2>&1 || tail -3 /tmp/pip.txt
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
adb root > /dev/null; sleep 4; adb wait-for-device
adb shell getprop ro.product.cpu.abilist; adb shell getprop ro.build.version.release
adb shell settings put global window_animation_scale 0; adb shell svc power stayon true; adb shell input keyevent 82
adb shell settings put secure immersive_mode_confirmations confirmed
adb logcat -G 16M; adb logcat -b all -v threadtime > /tmp/logcat.txt 2>/dev/null &
adb install -r -g "$APK" || exit 1
foto() {
  adb exec-out screencap -p > /tmp/f.png 2>/dev/null
  python3 -c "import sys; from PIL import Image; i=Image.open('/tmp/f.png').convert('RGB'); i.thumbnail((900,900)); i.save(sys.argv[1], quality=70)" "fotos/$1.jpg" 2>&1 | tail -1
}
vivo() { adb shell pidof $PKG > /dev/null; }
abrir() { adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1; sleep 1; PIDS="$PIDS $(adb shell pidof $PKG | tr -d '\r')"; echo "abierto: $PIDS"; }
tocar() { adb shell input tap $1 $2; sleep ${3:-4}; }
. "$AQUI/pasos.sh"
echo "===== logcat del juego (pids$PIDS) ====="
P=$(echo $PIDS | tr ' ' '\n' | sed 's/.*/ & /' | paste -sd'|')
grep -a -E "$P|$PKG|DEBUG  |tombstone|lowmemorykiller|AndroidRuntime" /tmp/logcat.txt | grep -a -v "app_time_stats\|libvlc decoder\|GmsDebug\|InputDispatcher\|VLC.*late\|MediaProvider\|libEGL  : \|nativeloader" | cut -c1-250 | head -${LINEAS:-420}
echo "===== archivos ====="; D=/sdcard/Android/data/$PKG/files; adb shell "ls -la $D $D/logs $D/crashes 2>/dev/null; tail -40 $D/logs/*.txt 2>/dev/null" | tail -80
adb shell ls -la /data/tombstones 2>/dev/null | tail -5; adb shell 'for t in $(ls /data/tombstones/* | grep -v pb$ | tail -2); do head -60 $t; done' 2>/dev/null | cut -c1-200
echo "===== fotos ====="; ls fotos | tr '\n' ' '; echo
for f in $(ls fotos); do echo "FOTO $f"; base64 -w 3000 "fotos/$f"; echo "FINFOTO"; done
exit 0
