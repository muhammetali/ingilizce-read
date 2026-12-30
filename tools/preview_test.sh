#!/bin/sh
# Opens a story under review in the preview mode of the app, on the phone or simulator $1, against the local server
# (`make up`, `make demo-content`). Lends the test a member of the staff with a token, and one of the stories; both are
# as before when it ends. The token must not come up in anything that the app writes down.
set -eu
cd "$(dirname "$0")/.."
device=$1
fail() { echo "FAILED: $1" >&2; exit 1; }
in_web() { docker compose exec -T web python manage.py shell -v 0; }
folder=$(mktemp -d)
finish() {
  in_web <<PYTHON
from django.contrib.auth import get_user_model
from apps.content.models import Story
get_user_model().objects.filter(username="preview-test").delete()
if "${status:-}":
    Story.objects.filter(public_id="${story:-}").update(status="${status:-}")
PYTHON
  rm -rf "$folder"
}
trap finish EXIT

lent=$(in_web <<'PYTHON'
from django.contrib.auth import get_user_model
from apps.api.models import StaffToken
from apps.api.services import issue_token
from apps.content.models import Story
story = Story.objects.exclude(status=Story.Status.ARCHIVED).filter(narrations__isnull=False).order_by("pk").first()
if story:
    # What an interrupted run left behind.
    get_user_model().objects.filter(username="preview-test").delete()
    user = get_user_model().objects.create_user("preview-test", is_staff=True)
    print(issue_token(StaffToken(user=user, name="preview-test")), story.public_id, story.status)
    Story.objects.filter(pk=story.pk).update(status=Story.Status.IN_REVIEW)
PYTHON
)
[ -n "$lent" ] || fail "there is no story with a sound; run 'make demo-content'"
# shellcheck disable=SC2086 # three words
set -- $lent
token=$1 story=$2 status=$3
(umask 077 && printf '{"PREVIEW_TOKEN": "%s", "PREVIEW_STORY": "%s"}' "$token" "$story" >"$folder/lent.json")

cd mobile
fvm flutter test --no-pub integration_test/preview_test.dart -d "$device" \
  --dart-define-from-file=env/dev.json --dart-define-from-file="$folder/lent.json" >"$folder/log" 2>&1 && passed=yes || passed=no
# What the app itself wrote into the log of the system.
if xcrun simctl list devices booted 2>/dev/null | grep -q "$device"; then
  xcrun simctl spawn "$device" log show --last 5m --predicate 'process == "Runner"' >"$folder/system-log" 2>&1
  grep -q "Runner" "$folder/system-log" || fail "the log of the simulator is empty"
fi
adb="${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb"
if [ -x "$adb" ] && "$adb" -s "$device" get-state >/dev/null 2>&1; then
  "$adb" -s "$device" logcat -d >"$folder/system-log"
  grep -q "flutter" "$folder/system-log" || fail "the log of the phone is empty"
fi
# -e: a token may begin with a dash.
leaks=$(cat "$folder"/*log | grep -cF -e "$token") || true
sed "s/$token/<token>/g" "$folder/log" | tail -40
[ "$leaks" = 0 ] || fail "the token was written down $leaks times"
[ "$passed" = yes ] || fail "the test on $device"
echo "The preview mode works on $device; the token is in no log."
