#!/bin/sh
# Usage: tools/upload_key.sh [FOLDER [PROPERTIES]]
# Makes the key that everything for Google Play is signed with, once, in FOLDER (~/litline-keys), and tells the Android
# build where it is (mobile/android/key.properties, which never goes into the repository). The password is a random one
# that is not shown; it is in both places. Keep a copy of FOLDER outside of this computer.
set -eu
umask 077
folder=${1:-$HOME/litline-keys}
properties=${2:-$(cd "$(dirname "$0")/.." && pwd)/mobile/android/key.properties}
key=$folder/upload.jks
if [ -e "$key" ] || [ -e "$properties" ]; then
  echo "There is a key already: $key or $properties. Nothing was done." >&2
  exit 1
fi
mkdir -p "$folder"
UPLOAD_KEY_PASSWORD=$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 40)
export UPLOAD_KEY_PASSWORD
keytool -genkeypair -keystore "$key" -storetype PKCS12 -alias upload -keyalg RSA -keysize 4096 -validity 10950 \
  -dname "CN=Litline" -storepass:env UPLOAD_KEY_PASSWORD -keypass:env UPLOAD_KEY_PASSWORD
for file in "$properties" "$folder/key.properties"; do
  printf 'storeFile=%s\nstorePassword=%s\nkeyAlias=upload\nkeyPassword=%s\n' \
    "$key" "$UPLOAD_KEY_PASSWORD" "$UPLOAD_KEY_PASSWORD" >"$file"
done
echo "The key is in $folder. Copy this folder to a safe place outside of this computer."
