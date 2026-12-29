"""Render the sample story with several voices and speeds, and build a page to compare them.

Run inside the TTS image from the spike directory. The output goes to out/listen/.
"""

import html
import json
from pathlib import Path

import numpy as np
import soundfile as sf
from kokoro_onnx import Kokoro

from pipeline.base_layer import build_base_layer
from pipeline.speech import speech_text

SPIKE_DIR = Path(__file__).parent
OUT_DIR = SPIKE_DIR / "out" / "listen"

VOICES = {
    "af_heart": "Kadın (af_heart)",
    "af_bella": "Kadın (af_bella)",
    "am_michael": "Erkek (am_michael)",
}
ENGINE_SPEEDS = (0.95, 0.8)
SENTENCE_GAP_SECONDS = 0.3
PARAGRAPH_GAP_SECONDS = 0.6
TURKISH_NAMES = "Hello, I am Deniz. My friends are Elif, Emre and Selin. Kerem and Defne live here too."
# Hand-written pronunciations to compare against the engine's own guess.
NAME_PHONEMES = {
    "Deniz": "dɛnˈiːz",
    "Elif": "ɛlˈiːf",
    "Emre": "ˈɛmɹɛ",
    "Selin": "sɛlˈiːn",
    "Kerem": "kɛɹˈɛm",
    "Defne": "dˈɛfnɛ",
}


def names_with_overrides(kokoro: Kokoro) -> str:
    """Phonemes of the names sentence, with each name's phonemes replaced by ours."""
    phonemes = kokoro.tokenizer.phonemize(TURKISH_NAMES, "en-us")
    for name, ours in NAME_PHONEMES.items():
        guess = kokoro.tokenizer.phonemize(name, "en-us")
        if guess not in phonemes:
            raise RuntimeError(f"cannot find {name!r} ({guess}) in {phonemes}")
        phonemes = phonemes.replace(guess, ours)
    return phonemes


def silence(seconds: float, sample_rate: int) -> np.ndarray:
    return np.zeros(int(seconds * sample_rate), dtype=np.float32)


def render_story(kokoro: Kokoro, base: dict, voice: str, speed: float) -> tuple[np.ndarray, int]:
    parts: list[np.ndarray] = []
    sample_rate = 0
    for paragraph in base["paragraphs"]:
        for sentence_index in paragraph:
            spoken = speech_text(base["sentences"][sentence_index]["text"], base["language"])
            samples, sample_rate = kokoro.create(spoken, voice=voice, speed=speed, lang="en-us")
            parts += [samples, silence(SENTENCE_GAP_SECONDS, sample_rate)]
        parts.append(silence(PARAGRAPH_GAP_SECONDS - SENTENCE_GAP_SECONDS, sample_rate))
    return np.concatenate(parts), sample_rate


def build_page(rows: list[dict], text: str) -> str:
    cards = "\n".join(
        f"""<section>
  <h2>{html.escape(row['label'])}, motor hızı {row['speed']}</h2>
  <p class="meta">Hikâye {row['seconds']:.0f} saniye, dakikada yaklaşık {row['wpm']:.0f} kelime</p>
  <p>Hikâye</p><audio controls preload="none" src="{row['story']}"></audio>
  <p>Türkçe adlar (motorun kendi okuyuşu)</p><audio controls preload="none" src="{row['names']}"></audio>
  <p>Türkçe adlar (elle verilen okunuş)</p><audio controls preload="none" src="{row['names_fixed']}"></audio>
</section>"""
        for row in rows
    )
    return f"""<!doctype html>
<html lang="tr">
<meta charset="utf-8">
<title>Ses karşılaştırma</title>
<style>
  body {{ font: 16px/1.5 system-ui, sans-serif; max-width: 640px; margin: 2rem auto; padding: 0 1rem; color: #17191d; }}
  section {{ border-top: 1px solid #d5dbe6; padding: 1rem 0; }}
  h2 {{ font-size: 1rem; margin: 0; }}
  .meta {{ color: #5a5f68; margin: .25rem 0; }}
  audio {{ width: 100%; }}
  blockquote {{ font-family: Georgia, serif; margin: 0; }}
</style>
<h1>Hangi sesi ve hızı beğendin?</h1>
<p>Sayfanın hız ayarı uygulamadaki "Yavaş" (0.75), "Sakin" (0.85) ve "Normal" (1.0) seçeneklerini taklit eder;
ses perdesi değişmez.</p>
<p><label>Oynatma hızı
  <select id="rate">
    <option value="1">Normal (1.0)</option>
    <option value="0.85">Sakin (0.85)</option>
    <option value="0.75">Yavaş (0.75)</option>
  </select></label></p>
<blockquote>{html.escape(text)}</blockquote>
{cards}
<script>
  const rate = document.getElementById("rate");
  const players = () => document.querySelectorAll("audio");
  const apply = (player) => {{ player.playbackRate = Number(rate.value); player.preservesPitch = true; }};
  rate.addEventListener("change", () => players().forEach(apply));
  players().forEach((player) => {{
    player.addEventListener("play", () => {{
      apply(player);
      players().forEach((other) => other !== player && other.pause());
    }});
  }});
</script>
</html>
"""


def main() -> None:
    story = json.loads((SPIKE_DIR / "stories" / "wrong-bus" / "story.json").read_text(encoding="utf-8"))
    base = build_base_layer(story)
    words = sum(len(sentence["tokens"]) for sentence in base["sentences"])
    kokoro = Kokoro(str(SPIKE_DIR / "models" / "kokoro-v1.0.onnx"), str(SPIKE_DIR / "models" / "voices-v1.0.bin"))
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    rows = []
    for voice, label in VOICES.items():
        for speed in ENGINE_SPEEDS:
            story_audio, sample_rate = render_story(kokoro, base, voice, speed)
            names_audio, _ = kokoro.create(TURKISH_NAMES, voice=voice, speed=speed, lang="en-us")
            fixed_audio, _ = kokoro.create(
                names_with_overrides(kokoro), voice=voice, speed=speed, lang="en-us", is_phonemes=True
            )
            stem = f"{voice}-{int(speed * 100)}"
            sf.write(OUT_DIR / f"{stem}-story.wav", story_audio, sample_rate)
            sf.write(OUT_DIR / f"{stem}-names.wav", names_audio, sample_rate)
            sf.write(OUT_DIR / f"{stem}-names-fixed.wav", fixed_audio, sample_rate)
            seconds = len(story_audio) / sample_rate
            rows.append(
                {
                    "label": label,
                    "speed": speed,
                    "seconds": seconds,
                    "wpm": words / seconds * 60,
                    "story": f"{stem}-story.wav",
                    "names": f"{stem}-names.wav",
                    "names_fixed": f"{stem}-names-fixed.wav",
                }
            )
            print(f"{stem}: {seconds:.1f} s, {words / seconds * 60:.0f} wpm")
    text = " ".join(sentence["text"] for sentence in base["sentences"])
    (OUT_DIR / "index.html").write_text(build_page(rows, text), encoding="utf-8")
    print("page:", OUT_DIR / "index.html")


if __name__ == "__main__":
    main()
