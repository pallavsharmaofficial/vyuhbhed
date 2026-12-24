#!/usr/bin/env bash
# Builds the signed APK for PhonePe Appstore, checks it, and puts it with the
# other store APKs.
#
#   ./tool/build-store-apk.sh
#
# Needs android/key.properties on this machine. Refuses to hand over a
# debug-signed APK: users could never update from one to a signed build.

set -euo pipefail
cd "$(dirname "$0")/.."

[[ -f android/key.properties ]] || {
  echo "android/key.properties is missing, so the APK would not be release-signed."
  exit 1
}

VERSION=$(sed -n 's/^version: *//p' pubspec.yaml)
OUT="${1:-$HOME/Desktop/PhonePe-APKs}"
APK=build/app/outputs/flutter-apk/app-release.apk

flutter pub get
flutter analyze --fatal-infos --fatal-warnings
flutter test

# No AI model ships in this build, so the Qualcomm accelerator libraries
# (about 54 MB) would never be used.
ORG_GRADLE_PROJECT_saathExcludeQnn=true ORG_GRADLE_PROJECT_vyuhbhedArmOnly=true \
  flutter build apk --release --target-platform android-arm,android-arm64

./tool/verify-apk.sh "$APK"

SDK="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
SIGNER=$(ls "$SDK"/build-tools/*/apksigner | sort -V | tail -1)
CERT=$("$SIGNER" verify --print-certs "$APK")
echo "$CERT" | grep -E 'DN|SHA-256' || true
if echo "$CERT" | grep -q 'CN=Android Debug'; then
  echo "FAIL  this APK is signed with the debug key."
  exit 1
fi

mkdir -p "$OUT"
DEST="$OUT/Vyuhbhed-${VERSION/+/-build}.apk"
cp "$APK" "$DEST"
ls -lh "$DEST"
