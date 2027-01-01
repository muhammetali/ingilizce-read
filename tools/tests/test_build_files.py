"""Facts that two files of the build each hold, and that nothing else compares."""

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_every_image_of_ours_runs_the_python_that_the_backend_asks_for():
    project = (ROOT / "backend/pyproject.toml").read_text()
    required = re.search(r'^requires-python = "==(\d+\.\d+)\.\*"$', project, re.MULTILINE)[1]
    files = [*ROOT.glob("infra/**/*Dockerfile"), *ROOT.glob("tools/**/Dockerfile")]
    found = {
        f"{file.relative_to(ROOT)}: {image}"
        for file in files
        for image in re.findall(r"^FROM (python:\S+)", file.read_text(), re.MULTILINE)
    }
    assert found == {
        f"infra/docker/web.Dockerfile: python:{required}-slim",
        f"tools/brand/Dockerfile: python:{required}-slim",
    }


def test_every_place_runs_the_same_database_and_the_same_web_server():
    """The Caddy whose rules `make caddy-test` holds is the one that serves; the Postgres of the tests, the live one."""
    places = ("Makefile", "docker-compose.yml", "docker-compose.prod.yml", "infra/docker/caddy.Dockerfile")
    found: dict[str, set[str]] = {"postgres": set(), "caddy": set()}
    for place in (*places, "tools/rehearsal.sh"):
        # Not the port of the database in its address: `@postgres:5432`.
        for image, tag in re.findall(r"(?<!@)\b(postgres|caddy):(\d[\w.-]*)", (ROOT / place).read_text()):
            found[image].add(f"{place}: {tag}")
    for image, uses in found.items():
        assert len(uses) >= 3, image
        assert len({use.split(": ")[1] for use in uses}) == 1, sorted(uses)


def test_the_makefile_calls_nothing_a_command_that_it_does_not_have():
    text = (ROOT / "Makefile").read_text()
    named = re.search(r"^\.PHONY:(.*)$", text, re.MULTILINE)[1].split()
    targets = {name for names in re.findall(r"^([a-z][\w -]*):(?!=)", text, re.MULTILINE) for name in names.split()}
    # One name stands for a command of every Dart package; its rule begins with the same name.
    patterns = [name for name in named if name.startswith("$(")]
    assert [name for name in patterns if f"\n{name}: " not in text] == []
    assert [name for name in named if name not in targets and name not in patterns] == []
    assert len(named) == len(set(named))


def test_the_server_keeps_for_a_minute_exactly_the_files_that_a_publication_changes_in_place():
    publishing = ROOT / "backend/apps/publishing"
    index = re.search(r'^COURSE_INDEX_PATH = "(.+)"$', (publishing / "files.py").read_text(), re.MULTILINE)[1]
    pointer = re.search(r'^POINTER_PATH = "(.+)"$', (publishing / "schemas.py").read_text(), re.MULTILINE)[1]
    names = sorted(f"*/{Path(path).name}" for path in (index, pointer))
    rules = (ROOT / "infra/caddy/Caddyfile").read_text()
    # Once for the files that change, once for all the others.
    found = re.findall(r"^\s*(?:not )?path (\*/\S+(?: \*/\S+)*)$", rules, re.MULTILINE)
    assert [sorted(paths.split()) for paths in found] == [names, names]
