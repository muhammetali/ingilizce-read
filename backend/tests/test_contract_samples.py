"""The samples in contracts/ are what the app's classes are tested with, so they must be what we publish."""

import json
from pathlib import Path

import pytest

from apps.publishing import schemas
from apps.publishing.files import canonical_json, sha256, short
from apps.publishing.packages import check_layers
from apps.remote_config.models import defaults

SAMPLES = Path("/contracts/samples")
MODELS = {
    "base": schemas.BaseLayer,
    "support": schemas.SupportLayer,
    "timings": schemas.Timings,
    "words": schemas.WordClips,
    "catalog": schemas.CatalogManifest,
    "current": schemas.CatalogPointer,
    "courses": schemas.CourseIndex,
}


def _read(name):
    return json.loads((SAMPLES / f"{name}.json").read_text())


@pytest.fixture
def documents():
    return {name: model.model_validate(_read(name)) for name, model in MODELS.items()}


def test_there_is_a_sample_of_every_file():
    assert {path.stem for path in SAMPLES.iterdir()} == {*MODELS, "config"}


@pytest.mark.parametrize("name", MODELS)
def test_a_sample_has_every_field(name, documents):
    assert json.loads(canonical_json(documents[name])) == _read(name)


def test_the_settings_are_the_first_values():
    assert _read("config") == {key: entry["value"] for key, entry in defaults().items()}


def test_the_layers_belong_together(documents):
    base, support, timings, words = (documents[name] for name in ("base", "support", "timings", "words"))
    check_layers(base, support, timings, words)
    assert {support.base_hash, timings.base_hash, words.base_hash} == {short(sha256(canonical_json(base)))}


def test_the_catalog_names_the_other_samples(documents):
    files = documents["catalog"].stories[0].files
    narration = files.narrations[documents["timings"].voice]
    refs = {
        "base": files.base,
        "support": files.support,
        "timings": narration.timings,
        "words": narration.words,
        "catalog": documents["current"].manifest,
    }
    for name, ref in refs.items():
        data = canonical_json(documents[name])
        assert (ref.sha256, ref.bytes) == (sha256(data), len(data)), name
        assert short(ref.sha256) in ref.path, name
