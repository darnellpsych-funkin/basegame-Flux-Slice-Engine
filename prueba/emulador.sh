#!/bin/bash
# emulador.sh APK: un Android x86_64 que traduce ARM (el emulador oficial)
. "$(dirname "$0")/comun.sh"
IMG="system-images;android-${API:-34};google_apis;x86_64"; T="$ANDROID_HOME/cmdline-tools/latest/bin"; export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
export ANDROID_AVD_HOME="$HOME/.android/avd"; mkdir -p "$ANDROID_AVD_HOME"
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
preparar "$1" || exit 1
. "$AQUI/pasos.sh"
informe
exit 0
