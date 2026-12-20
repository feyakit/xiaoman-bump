#!/usr/bin/env bash
# Run on a dedicated emulator with an initialized previous build.
set -euo pipefail
: "${ANDROID_HOME:?Set ANDROID_HOME}"
serial=${1:?Pass the emulator serial}
apk=${2:?Pass the signed update APK}
[[ "$serial" == emulator-* ]]
pkg=com.xiaomanbump.xiaoman_bump.v4
device() { "$ANDROID_HOME/platform-tools/adb" -s "$serial" "$@"; }
tools=$(find "$ANDROID_HOME/build-tools" -type f -name apksigner | sort | tail -1)
cert=$("$tools" verify --print-certs "$apk" | sed -n 's/^.*certificate SHA-256 digest: //p' | head -1)
[[ "$cert" == be3e6958f0f09feb20aed2f812a3d07177e98e59b831533cf14f7b9d084e8440 ]]
info() { device shell dumpsys package "$pkg" | tr -d '\r'; }
before=$(info)
first=$(echo "$before" | sed -n 's/.*firstInstallTime=//p'|head -1)
previous=$(echo "$before"|sed -n 's/.*versionCode=\([0-9]*\).*/\1/p'|head -1)
test -n "$first" && test -n "$previous" || exit 1
candidate=$("${tools%/*}/aapt" dump badging "$apk" | sed -n "s/^package: name='$pkg' versionCode='\([0-9]*\)'.*/\1/p")
test "$candidate" -gt "$previous"
device install -r "$apk"
after=$(info)
grep -Fq "firstInstallTime=$first" <<<"$after"
grep -Fq "versionCode=$candidate " <<<"$after"
device shell am start -W -n "$pkg/com.xiaomanbump.xiaoman_bump.MainActivity"
sleep 4
device shell pidof "$pkg"
echo "PASS: signed upgrade $previous -> $candidate; first install $first"
