import json
import subprocess
import sys
from pathlib import Path

import pytest

import ssot_check

SCRIPT = Path(__file__).resolve().parents[1] / "ssot_check.py"

APP = "mobile/lib/app/app.dart"
COMPONENT = "packages/design_system/lib/src/components/a.dart"
PALETTE = "packages/design_system/lib/src/palette.dart"
READER = "packages/reader/lib/src/reader_view.dart"
LIBRARY = "mobile/lib/features/library/presentation/library_screen.dart"
SERVICE = "backend/apps/content/services.py"
PUBLISHING = "backend/apps/publishing/services.py"
CONTRACT = "contracts/openapi.json"

# A small repository without a problem.
CLEAN = {
    ".env.example": """\
# Django
SECRET_KEY=change-me
DJANGO_SETTINGS_MODULE=config.settings.dev
LLM_KEY=
POSTGRES_PASSWORD=change-me
""",
    "docker-compose.yml": "password: ${POSTGRES_PASSWORD:?run make setup}\n",
    "infra/server/.env.example": "SERVER_KEY=change-me\nAPI_HOST=api.example\nCERTIFICATE_KEY_FILE=/etc/example.pem\n",
    "docker-compose.prod.yml": "key: ${SERVER_KEY:?}\nimage: web:${APP_VERSION:?}\n",
    "infra/server/nginx.conf": "ssl_certificate_key @CERTIFICATE_KEY_FILE@;\n",
    "infra/server/release.sh": 'curl "$(value API_HOST)"\n',
    "backend/config/env.py": "import os\n\nvalue = os.environ.get(name)\n",
    "backend/config/settings/base.py": """\
KEY = env.required("SECRET_KEY")
LLM = env.optional(
    "LLM_KEY")
MODELS = env.optional("MODEL_FOLDER")
""",
    "infra/docker/worker.Dockerfile": "FROM web\nENV MODEL_FOLDER=/opt/models\n",
    SERVICE: "from django.conf import settings\n",
    "backend/apps/content/tests/test_services.py": 'language = "en"\nimport anthropic\n',
    # An app uses the records of the apps below it and what they offer; its tests may use anything.
    PUBLISHING: (
        "from apps.content.models import Story\n"
        "from apps.content.services import change_status\n"
        "from apps.core.storage import work_storage\n"
        "from apps.curriculum import models, selectors\n"
        "from .packages import build_story\n"
    ),
    "backend/apps/publishing/tests/test_services.py": "from apps.pipeline.queue import take\n",
    "backend/apps/publishing/migrations/0002_b.py": "import apps.review.forms\n",
    "backend/apps/pipeline/providers/claude.py": "def f():\n    import anthropic\n",
    "backend/apps/remote_config/defaults.json": '[{"key": "ads_enabled", "value": false}]',
    CONTRACT: '{"components": {"schemas": {"RemoteConfig": {"properties": {"ads_enabled": {}}}}}}',
    APP: """\
// Colors.red, TextStyle( and EdgeInsets.all(12) are only named here
final c = AppColors.of(context);
Text(l10n.title);
Text('$a / ${b.c}');
// Measures by their names, a part or a multiple of one, nothing at all, and numbers that are no measure.
padding: EdgeInsets.fromLTRB(context.gutter, 0, Space.x4 / 2, 2 * Space.x2),
child: SizedBox(width: double.infinity, height: Sizes.control, child: Text(title, maxLines: 2)),
shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control)),
final faded = Opacity(opacity: 0, child: Icon(icon, size: Sizes.icon));
final strength = colors.ink.withValues(alpha: StateLayer.pressed);
final wait = Duration(milliseconds: 200);
""",
    READER: "final style = AppText.body;\n",
    LIBRARY: "import 'package:litline/features/library/data/stories.dart';\n",
    PALETTE: "static const blue600 = Color(0xFF1F45B0);\n",
    "packages/design_system/lib/src/colors.dart": "static const white = AppColors(pen: Palette.blue600);\n",
    "packages/design_system/lib/src/metrics.dart": "static const grip = Size(32, 4);\nstatic const x4 = 16.0;\n",
    "packages/design_system/lib/src/typography.dart": "const body = TextStyle(fontSize: 17, height: 1.5);\n",
    COMPONENT: "final look = BoxDecoration(color: colors.pen, borderRadius: BorderRadius.circular(Radii.chip));\n",
    # Drawn with the colours of the app, in either case of the letters.
    "packages/design_system/brand/icon.svg": '<rect fill="#1F45B0"/><path fill="#1f45b0"/>\n',
    "tools/store/make_store.py": 'navy = tones["navy"]\n',
    "mobile/ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved": '"revision" : "' + "0a1b2c3d" * 5 + '"\n',
    "site/style.css": "a {\n  color: var(--pen);\n}\n",
    "site/brand/colors.css": ":root {\n  --pen: #1f45b0;\n}\n",
    "mobile/lib/l10n/generated/texts.dart": "const locale = 'tr';\n",
    "contracts/samples/catalog.json": (
        '{"path": "v1/stories/6b0f6a52-5d0e-4c57-9a6e-0f3e1c9b7a11/timings-en-us-1-b3864d1bd21d68b5.json"}\n'
        '{"sha256": "' + "0a1b2c3d" * 8 + '"}\n'
    ),
    ".github/workflows/ci.yml": "- uses: actions/checkout@" + "0a1b2c3d" * 5 + " # v7\nhost: 127.0.0.1\n",
    "backend/uv.lock": "hash = " + "0a1b2c3d" * 8,
    # Google's own account for trying ads out.
    "mobile/env/example.json": '{"ADS_CARD_IOS": "ca-app-pub-3940256099942544/3986624511"}\n',
    "mobile/lib/features/settings/presentation/ads.dart": "import 'package:litline/core/ads/ad_gate.dart';\n",
}


@pytest.fixture
def check(tmp_path):
    """Runs the script on the clean repository with some of its files replaced."""

    def run(changes=None):
        files = CLEAN | (changes or {})
        for path, text in files.items():
            (tmp_path / path).parent.mkdir(parents=True, exist_ok=True)
            (tmp_path / path).write_text(text, encoding="utf-8")
        listed = "\0".join([*files, "deleted.py"])
        command = [sys.executable, str(SCRIPT)]
        return subprocess.run(command, cwd=tmp_path, input=listed, capture_output=True, text=True, check=False)

    return run


def test_a_clean_repository_passes(check):
    result = check()
    assert (result.returncode, result.stdout) == (0, f"{len(CLEAN)} files, 0 problems\n"), result.stderr


# The secrets are put together here, so that the check does not find them in this file.
VIOLATIONS = {
    "a variable missing from the example": (
        "backend/config/settings/base.py",
        CLEAN["backend/config/settings/base.py"] + 'X = env.items("NEW_NAME")\n',
        5,
        "NEW_NAME is not in .env.example",
    ),
    "a variable that an image sets": (
        ".env.example",
        CLEAN[".env.example"] + "MODEL_FOLDER=\n",
        6,
        "MODEL_FOLDER is set by an image",
    ),
    "a variable nobody reads": (".env.example", CLEAN[".env.example"] + "OLD_NAME=1\n", 6, "nothing reads OLD_NAME"),
    "a real value in the example": (
        ".env.example",
        CLEAN[".env.example"].replace("LLM_KEY=", "LLM_KEY=abc"),
        4,
        "LLM_KEY must stay empty or change-me",
    ),
    "a variable missing on the server": (
        "infra/server/nginx.conf",
        CLEAN["infra/server/nginx.conf"] + "server_name @SITE_HOST@;\n",
        2,
        "SITE_HOST is not in infra/server/.env.example",
    ),
    "a variable nobody reads on the server": (
        "infra/server/.env.example",
        CLEAN["infra/server/.env.example"] + "OLD_NAME=1\n",
        4,
        "nothing reads OLD_NAME",
    ),
    "a real value in the example of the server": (
        "infra/server/.env.example",
        CLEAN["infra/server/.env.example"].replace("SERVER_KEY=change-me", "SERVER_KEY=abc"),
        1,
        "SERVER_KEY must stay empty or change-me",
    ),
    "the environment outside config": (SERVICE, 'import os\nx = os.environ["A"]\n', 2, "backend/config only"),
    "a colour by number": (APP, "final c = Color(0xFF000000);\n", 1, "fixed colour"),
    "a colour of the site by number": ("site/style.css", "a {\n  color: #1f45b0;\n}\n", 2, "fixed colour"),
    "a colour of the site by its parts": ("site/style.css", "a { color: rgb(1 2 3) }\n", 1, "fixed colour"),
    "a colour by name": (READER, "\nfinal c = Colors.red;\n", 2, "fixed colour"),
    "a colour by number in a component": (COMPONENT, "final c = Color(0xFF1F45B0);\n", 1, "has the colours"),
    "a colour of the palette on a screen": (LIBRARY, "color: Palette.blue600,\n", 1, "ask AppColors for what it does"),
    "a colour of the palette in a component": (COMPONENT, "color: Palette.blue600,\n", 1, "ask AppColors"),
    "a colour of a drawing that the app does not have": (
        "packages/design_system/brand/icon.svg",
        '<rect fill="#1F45B0"/>\n<path fill="#1F45B1"/>\n',
        2,
        "a colour that the palette does not have",
    ),
    "a colour of a script that the app does not have": (
        "tools/store/make_store.py",
        'navy = "#132456"\n',
        1,
        "a colour that the palette does not have",
    ),
    "a strength of a colour by number": (LIBRARY, "colors.ink.withValues(alpha: 0.08)\n", 1, "fixed strength"),
    "something half seen": (COMPONENT, "Opacity(opacity: 0.5, child: child)\n", 1, "fixed strength"),
    "a distance by number": (LIBRARY, "padding: const EdgeInsets.all(12),\n", 1, "fixed measure"),
    "a distance by number on a line of its own": (
        LIBRARY,
        "padding: EdgeInsets.only(\n  left: context.gutter,\n  top: 12,\n),\n",
        3,
        "fixed measure",
    ),
    "a distance by number behind a call": (
        READER,
        "EdgeInsets.fromLTRB(max(a, b), 0, 6, 0)\n",
        1,
        "fixed measure",
    ),
    "a height by number": (LIBRARY, "\nconst SizedBox(height: 8),\n", 2, "fixed measure"),
    "a size by number": (READER, "Icon(icon, size: 20)\n", 1, "fixed measure"),
    "one of two sizes by number": (LIBRARY, "width: isWide ? 320 : Sizes.rail,\n", 1, "fixed measure"),
    "a corner by number": (COMPONENT, "borderRadius: BorderRadius.circular(6),\n", 1, "fixed measure"),
    "a corner by number, one of four": (
        COMPONENT,
        "BorderRadius.vertical(top: Radius.circular(22))\n",
        1,
        "fixed measure",
    ),
    "a thickness by number": (COMPONENT, "BorderSide(color: colors.rule, width: 1.5)\n", 1, "fixed measure"),
    "a shadow by number": (COMPONENT, "BoxShadow(offset: const Offset(0, 6), blurRadius: x)\n", 1, "fixed measure"),
    "a measure by number in the theme": (
        "packages/design_system/lib/src/theme.dart",
        "navigationRailTheme: NavigationRailThemeData(minWidth: 80),\n",
        1,
        "fixed measure",
    ),
    "a text style": (READER, "final s = TextStyle(height: 1);\n", 1, "fixed text style"),
    "a font size": (LIBRARY, "style: base.copyWith(fontSize: 12),\n", 1, "fixed text style"),
    "a text in a widget": (LIBRARY, "child: const Text(\n  'Kütüphane',\n)\n", 2, "app_tr.arb"),
    "a text beside a value": (LIBRARY, "Text('$count hikâye')\n", 1, "app_tr.arb"),
    "a text in a property": (LIBRARY, 'IconButton(tooltip: "Kapat")\n', 1, "app_tr.arb"),
    "a text in a component": ("packages/design_system/lib/src/a.dart", "Text('Tamam')\n", 1, "app_tr.arb"),
    "a language code in the backend": (SERVICE, 'x = "en"\n', 1, "fixed language code"),
    "a language code in the app": (APP, "const Locale('tr');\n", 1, "fixed language code"),
    "a language code with a region": (READER, "voice('en-US');\n", 1, "fixed language code"),
    "a provider outside its class": (
        SERVICE,
        "def f():\n    from anthropic import Anthropic\n",
        2,
        "only its own class",
    ),
    "the ad network outside its feature": (
        LIBRARY,
        "import 'package:google_mobile_ads/google_mobile_ads.dart';\n",
        1,
        "the ad network",
    ),
    "an ad while reading": (
        "mobile/lib/features/reader/presentation/a.dart",
        "import 'package:litline/core/ads/ad_gate.dart';\n",
        1,
        "an ad where there are none",
    ),
    "a feature that uses another": (
        LIBRARY,
        "import 'package:litline/features/library_extra/a.dart';\n",
        1,
        "another feature",
    ),
    "an app above its place": (SERVICE, "from apps.publishing.services import publish\n", 1, "may not depend on"),
    "an app above its place, imported whole": (
        "backend/apps/audio/models.py",
        "import x\nimport apps.assessment.models\n",
        2,
        "may not depend on",
    ),
    "the inside of another app": (
        PUBLISHING,
        CLEAN[PUBLISHING] + "def f():\n    from apps.audio.sound import cut\n",
        7,
        "the inside of audio",
    ),
    "the inside of another app, by its name": (
        "backend/apps/review/views.py",
        "from apps.pipeline import queue\n",
        1,
        "the inside of pipeline",
    ),
    "an app that the table does not know": (
        "backend/apps/billing/models.py",
        "from apps.content.models import Story\n",
        1,
        "billing is not in the table",
    ),
    "a setting the app does not know": (
        "backend/apps/remote_config/defaults.json",
        '[{"key": "ads_enabled"}, {"key": "new_key"}]',
        1,
        "new_key is not in contracts/openapi.json",
    ),
    "a setting without a first value": (
        CONTRACT,
        CLEAN[CONTRACT].replace('"ads_enabled": {}', '"ads_enabled": {}, "new_key": {}'),
        1,
        "new_key has no first value",
    ),
    "an API key": ("a.md", "\nkey " + "sk-" + "ant-abcdefghijklmnop\n", 2, "an API key"),
    "a token": ("a.md", "gh" + "p_" + "abcdefghij" * 3, 1, "a token"),
    "a private key": ("a.txt", "-----BEGIN RSA " + "PRIVATE KEY-----\n", 1, "a private key"),
    "an ad network id": ("a.json", "ca-app-" + "pub-1234567890", 1, "an ad network id"),
    "an Apple team": ("ios/project.pbxproj", "DEVELOPMENT_" + "TEAM = ABCDE12345;", 1, "an Apple team"),
    "a home folder": ("a.sh", "cd /Us" + "ers/someone/x", 1, "a folder of someone's computer"),
    "a random value": ("a.yml", "password: " + "9f3a7c1e" * 8, 1, "a long random word"),
    "the address of a server": ("a.md", "ssh 8.8." + "4.4\n", 1, "the address of a server"),
}


@pytest.mark.parametrize(("path", "text", "line", "message"), VIOLATIONS.values(), ids=VIOLATIONS)
def test_a_violation_is_reported_with_its_file_and_line(check, path, text, line, message):
    result = check({path: text})
    assert result.returncode == 1, result.stdout + result.stderr
    start = f"{path}:{line}: "
    assert any(found.startswith(start) and message in found for found in result.stdout.splitlines()), result.stdout


def test_a_secret_is_not_shown(check):
    secret = "sk-" + "ant-abcdefghijklmnop"
    result = check({"a.md": secret})
    assert result.returncode == 1
    assert secret not in result.stdout + result.stderr


def test_an_exception_needs_a_reason(check):
    assert check({SERVICE: 'x = "tr"  # ssot-ok: the language of the panel\n'}).returncode == 0
    assert check({SERVICE: 'x = "tr"  # ssot-ok:\n'}).returncode == 1


def test_a_leak_that_is_known_by_name_is_let_through_until_it_is_closed(check):
    path, module = "backend/apps/review/services.py", "pipeline.queue"
    assert [leak for leak in ssot_check.KNOWN_LEAKS if leak[0] == path] == [(path, module)]
    assert check({path: f"from apps.{module} import check_free\n"}).returncode == 0
    result = check({path: "from apps.pipeline.services import check_free\n"})
    assert result.returncode == 1
    assert f"{path}:1: no longer reaches into {module}" in result.stdout, result.stdout


def test_every_app_of_the_backend_is_in_the_table_and_uses_only_apps_that_are():
    apps = {folder.name for folder in (SCRIPT.parents[1] / "backend/apps").iterdir() if (folder / "apps.py").is_file()}
    assert set(ssot_check.APP_MAY_USE) == apps
    assert {used for uses in ssot_check.APP_MAY_USE.values() for used in uses} <= apps
    assert all("core" not in uses for uses in ssot_check.APP_MAY_USE.values()), "core is open to every app anyway"


def test_no_app_of_the_backend_can_reach_itself_through_others():
    def reach(app: str, seen: frozenset[str] = frozenset()) -> set[str]:
        assert app not in seen, f"{app} depends on itself through {sorted(seen)}"
        return {app}.union(*(reach(used, seen | {app}) for used in ssot_check.APP_MAY_USE[app]))

    for app in ssot_check.APP_MAY_USE:
        reach(app)


def test_no_list_of_files_is_an_error_not_a_pass(tmp_path):
    command = [sys.executable, str(SCRIPT)]
    result = subprocess.run(command, cwd=tmp_path, input="", capture_output=True, text=True, check=False)
    assert result.returncode == 2


def test_the_contract_really_has_the_settings_of_the_app():
    contract = json.loads((SCRIPT.parents[1] / "contracts/openapi.json").read_text(encoding="utf-8"))
    assert "ads_enabled" in contract["components"]["schemas"]["RemoteConfig"]["properties"]
