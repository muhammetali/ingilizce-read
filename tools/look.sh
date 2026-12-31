#!/bin/sh
# Runs the test mobile/integration_test/$2 on the phone or simulator $1. Whenever the app says "LOOK <name>", a picture
# of the whole screen is taken, with what no test can see from inside: mobile/$3/<name>.png. What follows goes to Flutter.
set -eu
cd "$(dirname "$0")/../mobile"
device=$1 test=$2 folder=$3
shift 3
mkdir -p "$folder"
adb="${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb"
picture() {
  if xcrun simctl list devices booted 2>/dev/null | grep -q "$device"; then
    xcrun simctl io "$device" screenshot "$1" >/dev/null 2>&1
  else
    "$adb" -s "$device" exec-out screencap -p >"$1"
  fi
}
# The first picture takes much longer than the others.
picture "$folder/warm-up.png" && rm "$folder/warm-up.png"
# Without --no-uninstall the app goes from the phone afterwards, with all that its owner has read.
fvm flutter test --no-pub --no-uninstall "integration_test/$test" -d "$device" "$@" >"$folder/log" 2>&1 &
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
grep -E "No ad|cannot|could not|All tests|Some tests|EXCEPTION|^  (Expected|Actual)" "$folder/log" || true
wait $app || { tail -40 "$folder/log"; echo "FAILED on $device" >&2; exit 1; }
echo "Look at the $seen pictures in mobile/$folder."
