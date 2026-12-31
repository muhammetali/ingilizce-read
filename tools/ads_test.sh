#!/bin/sh
# Shows Google's sample ads in the app on the phone or simulator $1 and takes a picture of each place that has one:
# mobile/build/ads/. What is in the pictures has to be looked at; nothing in the app can see what the ad network draws.
# An emulator needs an image with Google's own services whose WebView is not years old.
set -eu
cd "$(dirname "$0")/.."
folder=build/ads
rm -rf "mobile/$folder"
mkdir -p "mobile/$folder"
python3 - contracts/samples/*.json >"mobile/$folder/samples.json" <<'PYTHON'
import json, pathlib, sys
samples = {path.stem: json.loads(path.read_text()) for path in map(pathlib.Path, sys.argv[1:])}
json.dump({"CONTRACT_SAMPLES": json.dumps(samples)}, sys.stdout)
PYTHON
tools/look.sh "$1" ads_test.dart "$folder" --dart-define-from-file=env/example.json \
  --dart-define-from-file="$folder/samples.json"
