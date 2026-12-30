#!/bin/sh
# Usage: tools/brand/make.sh APP_DIR   (a Flutter app, relative to the repository)
# Renders the brand images, then lets the app's packages write the platform files.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
app=${1:?usage: tools/brand/make.sh APP_DIR}
docker build -q -t litline-brand "$root/tools/brand" >/dev/null
docker run --rm -v "$root:/repo" -w /repo -e PYTHONDONTWRITEBYTECODE=1 litline-brand python tools/brand/make_brand.py "$app"
cd "$root/$app"
# Both packages also rewrite project files without need (flutter_launcher_icons 0.14.4
# puts "AppIcon" into an unrelated build setting, flutter_native_splash takes the
# orientation out of the manifest), so keep these as they were.
keep=$(mktemp -d)
cp ios/Runner.xcodeproj/project.pbxproj ios/Runner/Info.plist android/app/src/main/AndroidManifest.xml "$keep/"
restore() {
  cp "$keep/project.pbxproj" ios/Runner.xcodeproj/project.pbxproj
  cp "$keep/Info.plist" ios/Runner/Info.plist
  cp "$keep/AndroidManifest.xml" android/app/src/main/AndroidManifest.xml
  rm -rf "$keep"
}
trap restore EXIT
fvm dart run flutter_launcher_icons
fvm dart run flutter_native_splash:create
