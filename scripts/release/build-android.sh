#!/usr/bin/env bash
# Builds the Android release APK and the Play Store app bundle (AAB) into
# release/. CI runs this on ubuntu-latest (org release-flutter.yml, which
# publishes both as release assets); it is the same script you run locally.
#
# Both are signed with the upload keystore named in android/key.properties
# (create one with new-android-keystore.sh, or let release-flutter.yml write it
# from the ANDROID_KEYSTORE_* secrets). Without key.properties Gradle falls back
# to the debug key, which is not a release, so the script refuses unless
# ANDROID_SIGNING=debug is set; the artifacts are then named "-debugsigned".
#
# The version comes from pubspec.yaml (`version: X.Y.Z[-rc.N]+BUILD`).
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"

suffix=""
if [[ ! -f android/key.properties ]]; then
  if [[ "${ANDROID_SIGNING:-}" == "debug" ]]; then
    echo "WARNING: android/key.properties is missing and ANDROID_SIGNING=debug: building a debug-signed dry run, not for distribution." >&2
    suffix="-debugsigned"
  else
    echo "android/key.properties is missing. Run scripts/release/new-android-keystore.sh or restore the keystore and key.properties from the password manager. Set ANDROID_SIGNING=debug to build debug-signed on purpose." >&2
    exit 1
  fi
fi

full="$(sed -n 's/^version:[[:space:]]*//p' pubspec.yaml | tr -d '[:space:]')"
app_version="${full%%+*}"
echo "Reelsmith $full → APK + AAB version $app_version"

flutter build apk --release
flutter build appbundle --release

mkdir -p release
apk="release/reelsmith-$app_version-android$suffix.apk"
aab="release/reelsmith-$app_version-android$suffix.aab"
cp build/app/outputs/flutter-apk/app-release.apk "$apk"
cp build/app/outputs/bundle/release/app-release.aab "$aab"
ls -l "$apk" "$aab"
