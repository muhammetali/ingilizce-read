"""Puts the commit of this folder on the live server: `make deploy-prod SERVER=<name in ~/.ssh/config>`.

Only a commit goes out that is on GitHub and passed every check there, and only after its version was typed in.
"""

import json
import os
import subprocess
import sys
from collections.abc import Callable
from pathlib import Path

DEPLOY = Path(__file__).parent / "deploy.sh"


def output_of(*command: str) -> str:
    return subprocess.run(command, check=True, capture_output=True, text=True).stdout.strip()


def objections(commit: str, output_of: Callable[..., str] = output_of) -> list[str]:
    """Why this commit may not go out; empty when it may."""
    found = []
    if output_of("git", "status", "--porcelain"):
        found.append("The folder holds changes that are not in the commit.")
    if not output_of("git", "branch", "--remotes", "--contains", commit):
        found.append("The commit is not on GitHub.")
    query = ("--workflow", "ci.yml", "--commit", commit, "--json", "conclusion")
    runs = json.loads(output_of("gh", "run", "list", *query))
    if not runs or runs[0]["conclusion"] != "success":  # the newest comes first
        found.append("The checks on GitHub have not passed for this commit.")
    return found


def main() -> int:
    server = os.environ.get("SERVER")
    if not server:
        print("SERVER is missing: the name of the server in ~/.ssh/config", file=sys.stderr)
        return 1
    if found := objections(output_of("git", "rev-parse", "HEAD")):
        print(*found, sep="\n", file=sys.stderr)
        return 1
    version = output_of("git", "rev-parse", "--short", "HEAD")
    print(output_of("git", "log", "-1", "--format=%h %s"))
    if input(f"Type {version} to put it on {server}: ") != version:
        print("Nothing was done.", file=sys.stderr)
        return 1
    return subprocess.run([DEPLOY, version, "deploy"], check=False).returncode


if __name__ == "__main__":
    sys.exit(main())
