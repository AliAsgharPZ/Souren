#!/usr/bin/env bash
set -euo pipefail

APP_APK="../Souren-v0.4.7.14.apk"
TEST_APK="app/build/outputs/apk/androidTest/release/app-release-androidTest.apk"
EVIDENCE="../dey-android-evidence"
APP_ID="ir.souren.souren"
TEST_RUNNER="ir.souren.souren.test/androidx.test.runner.AndroidJUnitRunner"

mkdir -p "$EVIDENCE"
test -s "$APP_APK"
./gradlew :app:assembleReleaseAndroidTest --stacktrace
test -s "$TEST_APK"

adb install -r "$APP_APK"
adb install -r "$TEST_APK"

set +e
adb shell am instrument -w -r "$TEST_RUNNER" > "$EVIDENCE/instrumentation-run.txt" 2>&1
TEST_RC=$?
set -e

cat "$EVIDENCE/instrumentation-run.txt"
adb pull "/sdcard/Android/data/$APP_ID/files/dey-android-evidence" "$EVIDENCE/runtime" || true
adb logcat -d -v time -s SourenDey > "$EVIDENCE/logcat-dey-adb.txt" || true
adb logcat -d -v time > "$EVIDENCE/logcat-full-adb.txt" || true
adb shell getprop ro.build.version.release > "$EVIDENCE/android-release.txt" || true
adb shell getprop ro.build.version.sdk > "$EVIDENCE/android-api.txt" || true
adb shell getprop ro.product.model > "$EVIDENCE/device-model.txt" || true

if grep -Eq 'FAILURES|INSTRUMENTATION_CODE: -1|INSTRUMENTATION_FAILED' "$EVIDENCE/instrumentation-run.txt"; then
  echo "Android instrumentation reported test failures." >&2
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
if ! grep -q 'OK (1 test)' "$EVIDENCE/instrumentation-run.txt"; then
  echo "Android UI instrumentation did not report one passing test." >&2
  TEST_RC=1
fi

exit "$TEST_RC"
