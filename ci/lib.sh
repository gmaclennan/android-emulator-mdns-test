# Helpers for the Wi-Fi workflow. Source, then call with emulator serials.
set -euo pipefail
APK=app/build/outputs/apk/debug/app-debug.apk
TEST_APK=app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk

wait_boot() {
  local s
  for s in "$@"; do
    timeout 300 adb -s "$s" wait-for-device
    timeout 300 bash -c "until [ \"\$(adb -s $s shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')\" = 1 ]; do sleep 3; done"
    echo "$s booted"
  done
}

wifi_ip() { adb -s "$1" shell ip -4 -br addr show wlan0 2>/dev/null | tr -d '\r' | awk '{split($3,a,"/"); print a[1]}'; }

wait_wifi() {
  local s ip
  for s in "$@"; do
    for _ in $(seq 60); do ip=$(wifi_ip "$s"); [ -n "$ip" ] && break; sleep 3; done
    echo "$s wlan0=${ip:-none}"
    [ -n "$ip" ] || { adb -s "$s" shell ip addr; adb -s "$s" shell dumpsys wifi | grep -m5 -E 'curState|mWifiInfo' || true; return 1; }
  done
}

ping_all() { # ping_all <serial>... : every emulator pings every other's Wi-Fi address
  local a b rc=0
  for a in "$@"; do for b in "$@"; do
    [ "$a" = "$b" ] && continue
    if adb -s "$a" shell ping -c 2 -W 3 "$(wifi_ip "$b")" >/dev/null; then echo "ping $a -> $b ok"; else echo "ping $a -> $b FAILED"; rc=1; fi
  done; done
  return $rc
}

install_all() { local s; for s in "$@"; do adb -s "$s" install -t -r "$APK" >/dev/null; done; adb -s "$1" install -t -r "$TEST_APK" >/dev/null; }

advertise() { # advertise <serial> <service name>
  adb -s "$1" shell am start -n com.example.nsdtest/.MainActivity --es service_name "$2" >/dev/null
}

run_tests() { # run_tests <serial> <expected services, comma-separated>
  adb -s "$1" shell am instrument -w -e class com.example.nsdtest.NsdDiscoveryTest -e expect "$2" \
    com.example.nsdtest.test/androidx.test.runner.AndroidJUnitRunner | tee "$OUT/instrument.txt"
  ! grep -qE 'FAILURES!!!|INSTRUMENTATION_FAILED|Process crashed' "$OUT/instrument.txt"
}

collect() {
  local s
  for s in "$@"; do
    adb -s "$s" logcat -d > "$OUT/logcat-$s.txt" 2>/dev/null || true
    adb -s "$s" shell ip addr > "$OUT/ip-$s.txt" 2>/dev/null || true
  done
}
