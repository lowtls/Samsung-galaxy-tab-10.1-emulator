#!/usr/bin/env bash
set -u

# Samsung Galaxy Tab 10.1 (1280x800, 149 dpi) - recolector de datos, FPS y pruebas
OUT=out
mkdir -p "$OUT/info" "$OUT/screens" "$OUT/perf" "$OUT/video"
APK="${APK:-app/build/outputs/apk/debug/app-debug.apk}"

if ! command -v adb >/dev/null 2>&1; then
  echo "Error: adb no está disponible en PATH" >&2
  exit 1
fi

if [ ! -f "$APK" ]; then
  echo "Error: no existe el APK: $APK" >&2
  exit 1
fi

# --- Pantalla de la Galaxy Tab 10.1 ---
adb shell wm size 1280x800
adb shell wm density 149

# --- Instalar y detectar package ---
adb install -r "$APK" > "$OUT/info/00_install.txt" 2>&1
PKG="${PKG:-}"
if [ -z "$PKG" ]; then
  AAPT=""
  if [ -n "${ANDROID_HOME:-}" ]; then
    AAPT=$(ls "$ANDROID_HOME"/build-tools/*/aapt 2>/dev/null | tail -1)
  fi
  if [ -n "$AAPT" ] && [ -x "$AAPT" ]; then
    PKG=$($AAPT dump badging "$APK" 2>/dev/null | sed -n "s/package: name='\([^']*\)'.*/\1/p")
  fi
fi

if [ -z "$PKG" ]; then
  echo "Error: no se pudo detectar el package. Define PKG=com.example.tabtest" >&2
  exit 1
fi

echo "Package: $PKG" | tee "$OUT/info/00_package.txt"

g() { n=$1; shift; adb shell "$@" > "$OUT/info/$n.txt" 2>&1 || true; }

# --- INFO DEL DISPOSITIVO (1-20) ---
g 01_getprop getprop
g 02_model getprop ro.product.model
g 03_manufacturer getprop ro.product.manufacturer
g 04_android_version getprop ro.build.version.release
g 05_sdk getprop ro.build.version.sdk
g 06_cpu_abi getprop ro.product.cpu.abi
g 07_fingerprint getprop ro.build.fingerprint
g 08_wm_size wm size
g 09_wm_density wm density
g 10_display dumpsys display
g 11_meminfo dumpsys meminfo
g 12_proc_meminfo cat /proc/meminfo
g 13_cpuinfo dumpsys cpuinfo
g 14_proc_cpuinfo cat /proc/cpuinfo
g 15_battery dumpsys battery
g 16_uptime uptime
g 17_df df
g 18_ps ps -A
g 19_top top -n 1 -b
g 20_ip ip addr

# --- AJUSTES Y PAQUETES (21-30) ---
g 21_settings_system settings list system
g 22_settings_secure settings list secure
g 23_settings_global settings list global
g 24_packages pm list packages
g 25_packages_3rd pm list packages -3
g 26_pm_path pm path "$PKG"
g 27_dumpsys_package dumpsys package "$PKG"
g 28_permissions dumpsys package "$PKG" | grep permission || true
g 29_features pm list features
g 30_libraries pm list libraries

# --- SERVICIOS DEL SISTEMA (31-50) ---
g 31_activities dumpsys activity activities
g 32_window dumpsys window
g 33_surfaceflinger dumpsys SurfaceFlinger
g 34_input dumpsys input
g 35_notification dumpsys notification
g 36_alarm dumpsys alarm
g 37_connectivity dumpsys connectivity
g 38_wifi dumpsys wifi
g 39_sensors dumpsys sensorservice
g 40_audio dumpsys audio
g 41_power dumpsys power
g 42_services dumpsys activity services
g 43_processes dumpsys activity processes
g 44_diskstats dumpsys diskstats
g 45_location dumpsys location
g 46_media_session dumpsys media_session
g 47_batterystats dumpsys batterystats
g 48_usagestats dumpsys usagestats
g 49_package_list_full dumpsys package packages
g 50_services_list service list

# --- LANZAR LA APP + CAPTURAS (51-56) ---
adb shell dumpsys gfxinfo "$PKG" reset > /dev/null 2>&1
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1
sleep 8
adb exec-out screencap -p > "$OUT/screens/51_inicio.png"
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 0
sleep 3
adb exec-out screencap -p > "$OUT/screens/52_vertical.png"
adb shell settings put system user_rotation 1
sleep 3
adb exec-out screencap -p > "$OUT/screens/53_horizontal.png"
adb shell input swipe 640 600 640 200 300
sleep 2
adb exec-out screencap -p > "$OUT/screens/54_scroll_abajo.png"
adb shell input tap 640 400
sleep 2
adb exec-out screencap -p > "$OUT/screens/55_tap_centro.png"
adb shell input keyevent KEYCODE_BACK
sleep 2
adb exec-out screencap -p > "$OUT/screens/56_atras.png"

# --- VIDEO (57) ---
adb shell screenrecord --time-limit 15 /sdcard/rec.mp4 &
REC=$!
adb shell monkey -p "$PKG" --throttle 100 -s 42 150 > "$OUT/perf/57_monkey_video.txt" 2>&1
wait "$REC" || true
adb pull /sdcard/rec.mp4 "$OUT/video/57_grabacion.mp4" > /dev/null 2>&1 || true

# --- FPS (58-60) ---
adb shell dumpsys gfxinfo "$PKG" reset > /dev/null 2>&1
T0=$(date +%s)
adb shell monkey -p "$PKG" --throttle 50 -s 7 600 > "$OUT/perf/58_monkey_stress.txt" 2>&1
T1=$(date +%s)
adb shell dumpsys gfxinfo "$PKG" > "$OUT/perf/59_gfxinfo.txt" 2>&1
adb shell dumpsys gfxinfo "$PKG" framestats > "$OUT/perf/60_framestats.txt" 2>&1
FRAMES=$(sed -n 's/.*Total frames rendered: \([0-9]*\).*/\1/p' "$OUT/perf/59_gfxinfo.txt" | head -1)
JANKY=$(sed -n 's/.*Janky frames: \([0-9]*\).*/\1/p' "$OUT/perf/59_gfxinfo.txt" | head -1)
P50=$(sed -n 's/.*50th percentile: \([0-9]*\)ms.*/\1/p' "$OUT/perf/59_gfxinfo.txt" | head -1)
P90=$(sed -n 's/.*90th percentile: \([0-9]*\)ms.*/\1/p' "$OUT/perf/59_gfxinfo.txt" | head -1)
DUR=$((T1-T0)); [ "$DUR" -lt 1 ] && DUR=1
FPS=$(awk -v f="${FRAMES:-0}" -v d="$DUR" 'BEGIN{printf "%.1f", f/d}')

# --- MEMORIA/LOGS DE LA APP (61-65) ---
g 61_app_meminfo dumpsys meminfo "$PKG"
g 62_app_cpu dumpsys cpuinfo
adb logcat -d > "$OUT/info/63_logcat_completo.txt"
adb logcat -d -b crash > "$OUT/info/64_logcat_crash.txt"
adb logcat -d '*:E' > "$OUT/info/65_logcat_errores.txt"
CRASH=$(grep -c "FATAL EXCEPTION" "$OUT/info/63_logcat_completo.txt" || true)

# --- RESUMEN (66) ---
cat > "$OUT/66_RESUMEN.md" << SUM
# Resumen Samsung Galaxy Tab 10.1 (emulada)
- Package: $PKG
- Pantalla: 1280x800 @ 149 dpi
- FPS promedio (estrés ${DUR}s): $FPS
- Frames renderizados: ${FRAMES:-n/d}
- Frames con jank: ${JANKY:-n/d}
- Percentil 50 / 90: ${P50:-n/d}ms / ${P90:-n/d}ms
- Crashes (FATAL EXCEPTION): $CRASH
- Capturas: $(find "$OUT/screens" -type f | wc -l) | Archivos de info: $(find "$OUT/info" -type f | wc -l)
SUM

cat "$OUT/66_RESUMEN.md"
