#!/bin/sh
# Copy the built stories into the trial app. Run after build_content.py, narrate.py and record_words.py.
set -e
cd "$(dirname "$0")"
assets=reader_app/assets/generated
cp voices.json "$assets/"
for story in wrong-bus missing-keys long-story; do
  cp "out/$story/base.json" "out/$story/support-tr.json" out/$story/timings-*.json out/$story/audio-*.m4a \
    out/$story/words-*.json out/$story/words-*.m4a "$assets/$story/"
done
