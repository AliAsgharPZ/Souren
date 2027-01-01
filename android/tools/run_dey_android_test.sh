#!/usr/bin/env bash
set -euo pipefail
trap 'echo "::error::DEY_SCRIPT_FAILED line=$LINENO cmd=$BASH_COMMAND"' ERR

APP_APK="../Souren-v0.4.7.14.apk"
EVIDENCE="../dey-android-evidence"
APP_ID="ir.souren.souren"
TEST_RUNNER="ir.souren.souren.test/androidx.test.runner.AndroidJUnitRunner"

mkdir -p "$EVIDENCE"
{
  echo "WORKING_DIRECTORY=$(pwd)"
  echo "RELEASE_APK=$APP_APK"
  stat -c 'RELEASE_APK_BYTES=%s' "$APP_APK" || echo "RELEASE_APK_MISSING"
  ls -la .. || true
  ls -la ../build/app/outputs/apk/androidTest/release/ || echo "NO_ANDROIDTEST_OUTPUT_DIR"
  adb devices -l || true
} 2>&1 | tee "$EVIDENCE/preflight.txt" || true

test -s "$APP_APK"
adb wait-for-device
for i in $(seq 1 60); do
  STATE="$(adb get-state 2>/dev/null || echo none)"
  echo "ADB_STATE_ATTEMPT=$i STATE=$STATE" | tee -a "$EVIDENCE/preflight.txt"
  if [[ "$STATE" == "device" ]]; then break; fi
  sleep 2
done
test "$(adb get-state)" = "device"
{
  adb shell getprop ro.build.version.release
  adb shell getprop ro.build.version.sdk
  adb shell getprop ro.product.model
  adb shell getprop sys.boot_completed
} 2>&1 | tee -a "$EVIDENCE/preflight.txt"

echo "=== Generated AndroidTest APK outputs ===" | tee "$EVIDENCE/test-apk-paths.txt"
find ../build/app/outputs -type f -name '*.apk' -path '*androidTest*' -size +0c -print | sort | tee -a "$EVIDENCE/test-apk-paths.txt"
TEST_APK="$(find ../build/app/outputs -type f -name '*.apk' -path '*androidTest*' -size +0c -print | sort | sed -n '1p')"
if [[ -z "$TEST_APK" ]]; then
  echo "No release AndroidTest APK was generated under ../build/app/outputs." >&2
  find ../build/app/outputs -maxdepth 6 -type f -print | sort > "$EVIDENCE/all-build-outputs.txt"
  exit 2
fi
echo "TEST_APK=$TEST_APK" | tee -a "$EVIDENCE/test-apk-paths.txt"
stat -c 'TEST_APK_BYTES=%s' "$TEST_APK" | tee -a "$EVIDENCE/test-apk-paths.txt"

adb install -r "$APP_APK" 2>&1 | tee "$EVIDENCE/install-release-apk.txt"
adb install -r "$TEST_APK" 2>&1 | tee "$EVIDENCE/install-androidtest-apk.txt"

set +e
adb shell am instrument -w -r "$TEST_RUNNER" > "$EVIDENCE/instrumentation-run.txt" 2>&1
TEST_RC=$?
set -e

cat "$EVIDENCE/instrumentation-run.txt"
adb pull "/sdcard/Android/data/$APP_ID/files/dey-android-evidence" "$EVIDENCE/runtime" || true
adb logcat -d -v time -s SourenDey > "$EVIDENCE/logcat-dey-adb.txt" || true
adb logcat -d -v time > "$EVIDENCE/logcat-full-adb.txt" || true

# INSTRUMENTATION_CODE: -1 is Activity.RESULT_OK from am instrument,
# not a failure; run 891 reported OK (1 test) with code -1.
if grep -Eq 'FAILURES|INSTRUMENTATION_FAILED' "$EVIDENCE/instrumentation-run.txt"; then
  echo "Android instrumentation reported test failures." >&2
  TEST_RC=1
fi
if ! grep -q 'OK (1 test)' "$EVIDENCE/instrumentation-run.txt"; then
  echo "Android UI instrumentation did not report one passing test." >&2
  TEST_RC=1
fi
if grep -q 'PlatformException' "$EVIDENCE/logcat-full-adb.txt"; then
  echo "PlatformException appeared in Android logcat." >&2
  TEST_RC=1
fi
if grep -q 'DEY_RUNTIME_FAILURE' "$EVIDENCE/logcat-dey-adb.txt"; then
  echo "Dey runtime failure appeared in Android logcat." >&2
  TEST_RC=1
fi

if [[ "$TEST_RC" != "0" ]]; then
  echo "::error::DEY_INSTRUMENTATION_TAIL $(tail -c 1200 "$EVIDENCE/instrumentation-run.txt" | tr '\n' '|' | tr -d '\r')"
  echo "::error::DEY_LOGCAT_TAIL $(tail -c 1200 "$EVIDENCE/logcat-dey-adb.txt" | tr '\n' '|' | tr -d '\r')"
  echo "::error::DEY_FAILURE_HEAD $(grep -A 12 'DEY_RUNTIME_FAILURE' "$EVIDENCE/logcat-dey-adb.txt" | head -c 1200 | tr '\n' '|' | tr -d '\r')"
  echo "::error::DEY_PLATFORM_HEAD $(grep -m 3 -B 2 -A 2 'PlatformException' "$EVIDENCE/logcat-full-adb.txt" | head -c 1200 | tr '\n' '|' | tr -d '\r')"
  echo "::error::DEY_FATAL_TAIL $(grep -E 'FATAL EXCEPTION|AndroidRuntime|ir.souren|Flutter' "$EVIDENCE/logcat-full-adb.txt" | tail -c 1200 | tr '\n' '|' | tr -d '\r')"
  echo "::error::DEY_HIERARCHY_TAIL $(tail -c 1200 "$EVIDENCE/runtime/dey-android-evidence/window-hierarchy-finally.xml" 2>/dev/null | tr '\n' '|' | tr -d '\r')"
fi

exit "$TEST_RC"
