import pytest
from django.core.cache import cache


@pytest.fixture(autouse=True)
def _empty_cache():
    """No test sees what another one left in the memory of the process."""
    cache.clear()


@pytest.fixture(autouse=True)
def _own_published_files(settings, tmp_path):
    settings.PUBLISH_DIR = tmp_path / "publish"
