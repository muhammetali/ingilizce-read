import subprocess
import sys

import pytest

import compare_snapshots
from compare_snapshots import differences

BEFORE = """\
system\tLinux 6.8 x86_64
now\tload 0.10 0.20 0.30
service\tnginx.service since Mon 2026-12-01 10:00:00 UTC
port\ttcp 0.0.0.0:443
port\ttcp 127.0.0.1:5432
container\t/shop-web-1 shop:3 running since 2026-12-01T10:00:00Z restarts 0
volume\tshop_data
image\tpostgres:16 sha256:aaa
nginx\t/etc/nginx/nginx.conf 111
nginx\t/etc/nginx/sites-available/shop.conf 222
site\thttps://shop.example 200
"""
OURS = """\
container\t/litline-web-1 registry.example/litline/web:abc running since 2026-12-30T10:00:00Z restarts 0
image\tregistry.example/litline/web:abc sha256:bbb
image\tpostgres:18-alpine sha256:ccc
network\tlitline_inside bridge
volume\tlitline_postgres
nginx\t/etc/nginx/sites-available/litline.example.com 333
nginx\t/etc/nginx/sites-enabled/litline.example.com -> /etc/nginx/sites-available/litline.example.com
port\ttcp 127.0.0.1:8300
site\thttps://api.example 200
"""


def test_what_litline_brings_is_no_difference():
    after = (BEFORE + OURS).replace("load 0.10", "load 3.50")
    assert differences(BEFORE, after, port=8300, sites=("api.example",)) == []
    assert differences(after, BEFORE, port=8300, sites=("api.example",)) == []


@pytest.mark.parametrize(
    ("old", "new"),
    [
        ("shop:3 running since 2026-12-01T10:00:00Z", "shop:3 running since 2026-12-30T10:00:00Z"),
        ("nginx.service since Mon 2026-12-01", "nginx.service since Wed 2026-12-30"),
        ("sites-available/shop.conf 222", "sites-available/shop.conf 999"),
        ("https://shop.example 200", "https://shop.example 502"),
    ],
    ids=["a restarted neighbour", "a restarted nginx", "a changed site", "a site that fails"],
)
def test_a_change_to_somebody_else_is_told(old, new):
    was = next(line for line in BEFORE.splitlines() if old in line)
    assert differences(BEFORE, BEFORE.replace(old, new) + OURS, port=8300, sites=("api.example",)) == [
        f"{sign} {line}" for line, sign in sorted([(was, "-"), (was.replace(old, new), "+")])
    ]


@pytest.mark.parametrize(
    "line",
    [
        "port\ttcp 0.0.0.0:8300",
        "port\ttcp 127.0.0.1:8301",
        "site\thttps://other.example 200",
        "nginx\t/etc/nginx/nginx.conf.bak 111",
        "nginx\t/etc/nginx/conf.d/litline.conf 111",
        "container\t/someone-1 litline/web:abc running since 2026-12-30T10:00:00Z restarts 0",
        "volume\tdata",
    ],
)
def test_a_thing_that_is_not_ours_is_told(line):
    assert differences(BEFORE, BEFORE + line + "\n", port=8300, sites=("api.example",)) == [f"+ {line}"]


def test_a_neighbour_that_is_gone_is_told():
    gone = "volume\tshop_data"
    assert differences(BEFORE, BEFORE.replace(gone + "\n", "")) == [f"- {gone}"]


def test_the_program_ends_with_an_error_when_something_else_changed(tmp_path):
    (tmp_path / "before").write_text(BEFORE)
    (tmp_path / "after").write_text(BEFORE + "volume\tdata\n")
    program = [sys.executable, compare_snapshots.__file__]
    same = subprocess.run([*program, tmp_path / "before", tmp_path / "before"], capture_output=True, text=True)
    other = subprocess.run([*program, tmp_path / "before", tmp_path / "after"], capture_output=True, text=True)
    assert (same.returncode, same.stdout) == (0, "Nothing of the others has changed.\n")
    assert (other.returncode, other.stdout) == (1, "+ volume\tdata\n")
