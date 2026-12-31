"""Builds what goes into the shops: `make store-build PLATFORM=android|ios`.

Only a commit is built that is on GitHub and passed every check there, only with the values of the live app
(mobile/env/prod.json), and for Google Play only with the upload key. The stories inside the app are fetched anew.
The commit gets a tag with the version, so that no other one is built with it: `make store-release` raises it.
"""

import json
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import urlsplit

import deploy_prod

MOBILE = Path(__file__).resolve().parents[1] / "mobile"
PUBSPEC = MOBILE / "pubspec.yaml"
VERSION = re.compile(r"^version: (\S+)$", re.MULTILINE)
VALUES = "env/prod.json"
# The number of the publisher in all sample ads: https://developers.google.com/admob/android/test-ads
GOOGLE_TESTS = "3940256099942544"
# What R8 writes down when it makes the app for Android small.
R8 = "build/app/outputs/mapping/release"
# Nobody makes one of these: only static methods, only constants, and an abstract class.
NEVER_MADE = {
    "com.google.android.gms.ads.MobileAds",
    "org.chromium.support_lib_boundary.ProcessGlobalConfigConstants",
    "androidx.work.impl.WorkDatabase",
}
BUILDS = {
    "android": (("appbundle", "--android-project-arg=shop=true"), "build/app/outputs/bundle/release/app-release.aab"),
    "ios": (("ipa",), "build/ios/ipa/*.ipa"),
}


def objections(platform: str, values: dict[str, str], example: dict[str, str], *, has_key: bool) -> list[str]:
    """Why the app may not be built for the shops with these values; empty when it may."""
    found = [f"{name} is missing in {VALUES}." for name in example if not values.get(name)]
    if values.get("APP_ENV", "prod") != "prod":
        found.append(f"APP_ENV in {VALUES} is not prod.")
    for name, value in values.items():
        address = urlsplit(value)
        if name.endswith("_URL") and (address.scheme != "https" or "localhost" in (address.hostname or "")):
            found.append(f"{name} in {VALUES} is not a public address.")
        if GOOGLE_TESTS in value:
            found.append(f"{name} in {VALUES} is one of the sample ads of Google.")
    if platform == "android" and not has_key:
        found.append("There is no upload key for Google Play: tools/upload_key.sh makes it.")
    return found


def version_in(pubspec: str) -> str:
    return VERSION.search(pubspec)[1]


def tags() -> dict[str, str]:
    """Every tag on GitHub with its commit."""
    git = ("git", "-C", str(MOBILE))
    subprocess.run([*git, "fetch", "--quiet", "--tags", "origin"], check=True)
    lines = deploy_prod.output_of(*git, "for-each-ref", "refs/tags", "--format=%(refname:strip=2) %(objectname)")
    return dict(line.split() for line in lines.splitlines())


def was_built_before(version: str, commit: str, tags: dict[str, str]) -> str | None:
    """Why this version may not be built from [commit]; both shops get theirs from the same one."""
    built = tags.get(f"app-{version}", commit)
    return None if built == commit else f"{version} was built from {built[:7]}: make store-release raises it."


def is_signed_for_the_shop(certificate: str) -> bool:
    """Reads what `keytool -printcert` says about a file."""
    return "Owner:" in certificate and "Android Debug" not in certificate


def lost_constructors(mapping: str, usage: str) -> list[str]:
    """The classes that R8 left their name but took their empty constructor from.

    Who makes one by its name fails, as the app then does at the start. An old library whose rules say only
    `-keep class X` is hit by this since version 9 of the Android build tools: a newer one of it is the way out.
    """
    kept = {name for name, new in re.findall(r"^(\S+) -> (\S+):$", mapping, re.MULTILINE) if name == new}
    lost, name = [], ""
    for line in usage.splitlines():
        if not line.startswith(" "):
            name = line.rstrip(":")
        elif line.endswith(" void <init>()") and name in kept and name not in NEVER_MADE:
            lost.append(name)
    return lost


def main(arguments: list[str]) -> int:
    if len(arguments) != 1 or arguments[0] not in BUILDS:
        print(__doc__, file=sys.stderr)
        return 2
    platform = arguments[0]
    values = json.loads((MOBILE / VALUES).read_text())
    example = json.loads((MOBILE / "env/example.json").read_text())
    has_key = (MOBILE / "android/key.properties").is_file()
    commit = deploy_prod.output_of("git", "rev-parse", "HEAD")
    version = version_in(PUBSPEC.read_text())
    known = tags()
    found = deploy_prod.objections(commit) + objections(platform, values, example, has_key=has_key)
    if before := was_built_before(version, commit, known):
        found.append(before)
    if found:
        print(*found, sep="\n", file=sys.stderr)
        return 1
    options, result = BUILDS[platform]
    subprocess.run(["make", "seed", "ENV=prod"], cwd=MOBILE.parent, check=True)
    command = ["fvm", "flutter", "build", *options, "--release", f"--dart-define-from-file={VALUES}"]
    subprocess.run(command, cwd=MOBILE, check=True)
    (built,) = MOBILE.glob(result)
    if platform == "android":
        certificate = subprocess.run(["keytool", "-printcert", "-jarfile", built], capture_output=True, text=True)
        if not is_signed_for_the_shop(certificate.stdout):
            print(f"{built} is not signed with the upload key.", file=sys.stderr)
            return 1
        mapping, usage = ((MOBILE / R8 / name).read_text() for name in ("mapping.txt", "usage.txt"))
        if lost := lost_constructors(mapping, usage):
            print("R8 took the constructor these are made with:", *lost, sep="\n  ", file=sys.stderr)
            return 1
    if (tag := f"app-{version}") not in known:
        subprocess.run(["git", "tag", tag, commit], cwd=MOBILE, check=True)
        subprocess.run(["git", "push", "--quiet", "origin", f"refs/tags/{tag}"], cwd=MOBILE, check=True)
    print(f"{built} ({version}, {built.stat().st_size / 1e6:.1f} MB) can go to the shop.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
