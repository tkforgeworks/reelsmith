#!/usr/bin/env bash
# Creates the Android upload keystore and android/key.properties, once: PKCS12,
# RSA 2048, 10000 days, with a generated 32-character password that is written
# to key.properties and never printed. Both files are gitignored.
#
# One keystore for the life of the app: Android ties updates to the signing
# key. Save both files in the password manager before doing anything else.
#
# Usage: scripts/release/new-android-keystore.sh [alias]   (default: upload)
set -euo pipefail
trap 'echo "new-android-keystore.sh: failed at line $LINENO (exit $?)" >&2' ERR

alias="${1:-upload}"
dname="CN=Reelsmith, O=TK ForgeWorks"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
keystore="$root/android/upload-keystore.jks"
props="$root/android/key.properties"

for f in "$keystore" "$props"; do
  if [[ -e "$f" ]]; then
    echo "$f already exists. Not overwriting signing material." >&2
    exit 1
  fi
done
command -v keytool >/dev/null || { echo "keytool not on PATH (install a JDK)." >&2; exit 1; }

# Read a fixed amount of entropy first: a `tr </dev/urandom | head` pipeline
# dies of SIGPIPE under pipefail.
raw="$(head -c 256 /dev/urandom | base64 | LC_ALL=C tr -dc 'A-Za-z0-9')"
password="${raw:0:32}"
(( ${#password} == 32 )) || { echo "Password generation failed" >&2; exit 1; }

umask 077
# Passed through the environment so it never shows in a process listing.
KEYSTORE_PASSWORD="$password" keytool -genkeypair -keystore "$keystore" -storetype PKCS12 \
  -keyalg RSA -keysize 2048 -validity 10000 -alias "$alias" -dname "$dname" \
  -storepass:env KEYSTORE_PASSWORD -keypass:env KEYSTORE_PASSWORD

printf 'storePassword=%s\nkeyPassword=%s\nkeyAlias=%s\nstoreFile=../upload-keystore.jks\n' \
  "$password" "$password" "$alias" > "$props"

cat <<MSG

Keystore:   $keystore
Properties: $props  (holds the password, alias '$alias')
Save both files in the password manager now; neither is in git.

Then set the secrets the release pipeline reads (from the repo root, in bash):
  base64 -w0 android/upload-keystore.jks | gh secret set ANDROID_KEYSTORE_BASE64
  sed -n 's/^storePassword=//p' android/key.properties | tr -d '\n' | gh secret set ANDROID_KEYSTORE_PASSWORD
  printf %s '$alias' | gh secret set ANDROID_KEY_ALIAS
MSG
