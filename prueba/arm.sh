#!/bin/bash
# arm.sh APK: un Android ARM de 64 bits nativo (redroid, dentro de Docker), como el procesador de un teléfono
. "$(dirname "$0")/comun.sh"
sudo apt-get update -q > /dev/null 2>&1; sudo apt-get install -y -q adb python3-pil > /tmp/apt.txt 2>&1 || { tail -4 /tmp/apt.txt; sudo apt-get install -y -q android-sdk-platform-tools 2>&1 | tail -3; }
sudo modprobe binder_linux devices="binder,hwbinder,vndbinder" || { sudo apt-get install -y -q "linux-modules-extra-$(uname -r)" 2>&1 | tail -3; sudo modprobe binder_linux devices="binder,hwbinder,vndbinder"; }
lsmod | grep -i binder; nproc; free -g | head -2
docker run -d --privileged --name android -p 5555:5555 "redroid/redroid:${VERSION:-14.0.0}-latest" androidboot.redroid_width=1600 androidboot.redroid_height=720 androidboot.redroid_dpi=280 androidboot.redroid_fps=60 androidboot.redroid_gpu_mode=guest 2>&1 | tail -1
for i in $(seq 1 60); do adb connect localhost:5555 > /dev/null 2>&1; [ "$(adb -s localhost:5555 shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done
adb devices; export ANDROID_SERIAL=localhost:5555
adb root > /dev/null; sleep 4; adb connect localhost:5555 > /dev/null; adb wait-for-device
[ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ] || { docker ps -a; docker logs android 2>&1 | tail -20; sudo dmesg | tail -20; exit 1; }
preparar "$1" || exit 1
. "$AQUI/pasos.sh"
informe
exit 0
