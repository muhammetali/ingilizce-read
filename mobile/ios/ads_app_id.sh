#!/bin/sh
# Writes the name of the app at the ad network into the finished Info.plist. Xcode runs it with the settings of the
# build; the value comes from mobile/env/*.json, like every other one that depends on the build.
set -eu
name=ADS_APP_ID_IOS
for define in $(printf %s "${DART_DEFINES:-}" | tr , ' '); do
  value=$(printf %s "$define" | base64 --decode)
  case $value in
    "$name="?*)
      plutil -replace GADApplicationIdentifier -string "${value#"$name="}" "$TARGET_BUILD_DIR/$INFOPLIST_PATH"
      exit
      ;;
  esac
done
echo "error: $name not set. Build with --dart-define-from-file=env/<environment>.json." >&2
exit 1
