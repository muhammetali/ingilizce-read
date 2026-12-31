#!/bin/sh
# Shows Google's sample ads in the app on the phone or simulator $1 and takes a picture of each place that has one:
# mobile/build/ads/. What is in the pictures has to be looked at; nothing in the app can see what the ad network draws.
# An emulator needs an image with Google's own services whose WebView is not years old.
set -eu
cd "$(dirname "$0")/../mobile"
device=$1
folder=build/ads
rm -rf "$folder"
mkdir -p "$folder"
adb="${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb"
picture() {
  if xcrun simctl list devices booted 2>/dev/null | grep -q "$device"; then
    xcrun simctl io "$device" screenshot "$1" >/dev/null 2>&1
  else
    "$adb" -s "$device" exec-out screencap -p >"$1"
  fi
}
python3 - ../contracts/samples/*.json >"$folder/samples.json" <<'PYTHON'
import json, pathlib, sys
samples = {path.stem: json.loads(path.read_text()) for path in map(pathlib.Path, sys.argv[1:])}
json.dump({"CONTRACT_SAMPLES": json.dumps(samples)}, sys.stdout)
PYTHON
fvm flutter test --no-pub integration_test/ads_test.dart -d "$device" --dart-define-from-file=env/example.json \
  --dart-define-from-file="$folder/samples.json" \
  >"$folder/log" 2>&1 &
app=$!
trap 'kill $app 2>/dev/null || true' EXIT
seen=0
while kill -0 $app 2>/dev/null; do
  name=$(sed -n 's/.*LOOK \([a-z]*\).*/\1/p' "$folder/log" | sed -n "$((seen + 1))p")
  if [ -n "$name" ]; then
    seen=$((seen + 1))
    # What comes over the screen moves at first.
    sleep 2
    picture "$folder/$name.png"
  fi
  sleep 0.3
done
grep -E "No ad|CONSENT|cannot|could not|All tests|Some tests|EXCEPTION|^  (Expected|Actual)" "$folder/log" || true
wait $app || { tail -40 "$folder/log"; echo "FAILED on $device" >&2; exit 1; }
echo "Look at the $seen pictures in mobile/$folder."
