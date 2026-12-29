"""A test page that plays the story and marks the word being spoken."""

import html
import json


def build_sync_page(base: dict, narrations: list[dict]) -> str:
    """`narrations` entries: voice, label, audio file name, sentences, guessed words, suspect words."""
    paragraphs = []
    for paragraph in base["paragraphs"]:
        sentences = []
        for index in paragraph:
            sentences.append(_sentence_html(base["sentences"][index]))
        paragraphs.append(f"<p>{' '.join(sentences)}</p>")
    data = json.dumps(narrations, ensure_ascii=False).replace("<", "\\u003c")
    return _PAGE.replace("__TITLE__", html.escape(base["title"])).replace("__TEXT__", "\n".join(paragraphs)).replace(
        "__DATA__", data
    )


def _sentence_html(sentence: dict) -> str:
    text, parts, cursor = sentence["text"], [], 0
    for token in sentence["tokens"]:
        parts.append(html.escape(text[cursor : token["start"]]))
        parts.append(
            f'<span id="w{sentence["index"]}-{token["index"]}">{html.escape(text[token["start"]:token["end"]])}</span>'
        )
        cursor = token["end"]
    parts.append(html.escape(text[cursor:]))
    return "".join(parts)


_PAGE = """<!doctype html>
<html lang="tr">
<meta charset="utf-8">
<title>Vurgu sınaması</title>
<style>
  body { font: 16px/1.5 system-ui, sans-serif; max-width: 640px; margin: 2rem auto; padding: 0 1rem; color: #17191d; }
  article { font-family: Georgia, serif; font-size: 1.35rem; line-height: 1.9; }
  article span { cursor: pointer; border-radius: 2px; }
  article span.now { background: #ffe94a; }
  .controls { display: flex; gap: 1rem; flex-wrap: wrap; align-items: center; }
  audio { width: 100%; margin: .75rem 0; }
  .note { color: #5a5f68; }
</style>
<h1>__TITLE__</h1>
<p class="note">Oynat ve sarı işaretin sesle birlikte ilerleyip ilerlemediğine bak. Bir kelimeye tıklarsan ses oradan başlar.</p>
<div class="controls">
  <label>Ses <select id="voice"></select></label>
  <label>Hız <select id="rate"><option value="0.75">Yavaş</option><option value="0.85" selected>Sakin</option><option value="1">Normal</option></select></label>
  <label>İşaret sesten önde <select id="lead"><option>0</option><option selected>60</option><option>120</option></select> ms</label>
</div>
<audio id="player" controls preload="auto"></audio>
<article id="text">__TEXT__</article>
<p class="note" id="report"></p>
<script>
  const data = __DATA__;
  const $ = (id) => document.getElementById(id);
  const player = $("player");
  let current = data[0], words = [], shown = null;

  data.forEach((n, i) => $("voice").add(new Option(n.label, i)));

  function load(i) {
    current = data[i];
    words = current.sentences.flatMap((s) => s.tokens.map(([t, a, b]) => ({ id: `w${s.index}-${t}`, a, b })));
    player.src = current.audio;
    player.playbackRate = Number($("rate").value);
    const name = (w) => $(`w${w[0]}-${w[1]}`).textContent;
    $("report").textContent =
      `Zamanı tahminle bulunan kelime: ${current.guessed.length ? current.guessed.map(name).join(", ") : "yok"}. ` +
      `Sessizlik üstünde kalan kelime: ${current.suspect.length ? current.suspect.map(name).join(", ") : "yok"}.`;
  }

  function mark(id) {
    if (id === shown) return;
    if (shown) $(shown).classList.remove("now");
    if (id) $(id).classList.add("now");
    shown = id;
  }

  function follow() {
    const at = player.currentTime * 1000 + Number($("lead").value);
    const word = words.findLast((w) => w.a <= at);
    mark(word && at < word.b + 120 ? word.id : null);
    requestAnimationFrame(follow);
  }

  $("voice").addEventListener("change", (e) => load(e.target.value));
  $("rate").addEventListener("change", (e) => { player.playbackRate = Number(e.target.value); });
  player.addEventListener("play", () => { player.playbackRate = Number($("rate").value); });
  $("text").addEventListener("click", (e) => {
    const word = words.find((w) => w.id === e.target.id);
    if (word) { player.currentTime = word.a / 1000; player.play(); }
  });
  load(0);
  follow();
</script>
</html>
"""
