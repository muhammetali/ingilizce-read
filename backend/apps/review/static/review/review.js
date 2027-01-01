// The review page: follows the sound word by word and lets the reviewer correct what the page shows.
// The server draws everything. After a change the page is asked for again and its data-live parts are put in place.

/** Index of the last item whose start is at or before the position, or null. The app finds its word the same way:
 *  packages/reader/lib/src/locate.dart; both are tested with contracts/behaviour/positions.json. */
export function lastStarted(starts, position) {
  let low = 0;
  let high = starts.length - 1;
  let found = null;
  while (low <= high) {
    const middle = (low + high) >> 1;
    if (starts[middle] <= position) {
      found = middle;
      low = middle + 1;
    } else {
      high = middle - 1;
    }
  }
  return found;
}

/** Which sentence and which of its words are spoken at a position in milliseconds. */
export function locate(sentences, position) {
  const sentence = lastStarted(sentences.map((entry) => entry.start_ms), position);
  if (sentence === null) return { sentence: null, token: null };
  return { sentence, token: lastStarted(sentences[sentence].tokens.map((word) => word[1]), position) };
}

/** Which sentence and which word the marker is on at a position: it is ahead of the sound by the lead, as in the app
 *  (packages/reader/lib/src/controller.dart). The lead is the app's own setting and comes with the page; both sides are
 *  tested with the lead_cases of contracts/behaviour/positions.json. */
export function marked(sentences, position, lead) {
  if (!Number.isFinite(lead)) throw new Error('The page did not say the lead of the marker.');
  return locate(sentences, position + lead);
}

const POLL_MS = 3000;

function start() {
  const audio = document.querySelector('.review audio');
  const dialog = document.querySelector('.review-box');
  const message = document.querySelector('.review-message');
  const clip = new Audio();
  let sound = null; // the voice that is chosen, with its times
  let stopAt = null; // set while a single sentence or word is played
  let marked = [];

  // Listening

  function chooseVoice() {
    const sounds = JSON.parse(document.getElementById('sounds').textContent);
    const code = document.querySelector('input[name=voice]:checked')?.value;
    const chosen = sounds.find((entry) => entry.voice === code) ?? null;
    if (chosen?.story !== sound?.story) {
      const sentence = sound && audio.currentTime > 0 ? locate(sound.sentences, audio.currentTime * 1000).sentence : null;
      audio.pause();
      if (chosen) audio.src = chosen.story;
      else audio.removeAttribute('src');
      const place = chosen?.sentences[sentence]?.start_ms;
      if (place !== undefined) audio.addEventListener('loadedmetadata', () => seek(place), { once: true });
    }
    sound = chosen;
    mark();
  }

  function seek(milliseconds) {
    audio.currentTime = milliseconds / 1000;
  }

  function mark() {
    const position = Math.round(audio.currentTime * 1000);
    const isHeard = sound && audio.currentTime > 0;
    const { sentence, token } = isHeard ? marked(sound.sentences, position, sound.lead_ms) : {};
    const now = [
      document.getElementById(`sentence-${sentence}`),
      document.querySelector(`[data-word="${sentence}:${token}"]`),
    ].filter(Boolean);
    if (now.length === marked.length && now.every((element, index) => element === marked[index])) return;
    if (now[0] && now[0] !== marked[0] && !audio.paused) now[0].scrollIntoView({ block: 'nearest' });
    marked.forEach((element) => element.classList.remove('now'));
    now.forEach((element) => element.classList.add('now'));
    marked = now;
  }

  function follow() {
    if (stopAt !== null && audio.currentTime * 1000 >= stopAt) {
      audio.pause();
      stopAt = null;
    }
    mark();
    if (!audio.paused) requestAnimationFrame(follow);
  }

  function playSentence(index) {
    const entry = sound?.sentences[index];
    if (!entry) return;
    seek(entry.start_ms);
    stopAt = entry.end_ms;
    audio.play();
  }

  function playWord(place) {
    const [sentence, token] = place.split(':').map(Number);
    const span = sound?.clips[sentence]?.[token];
    if (!span) return;
    audio.pause();
    if (!clip.src.endsWith(sound.words)) clip.src = sound.words;
    const stop = () => {
      if (clip.currentTime * 1000 >= span[1]) clip.pause();
      if (!clip.paused) requestAnimationFrame(stop);
    };
    clip.currentTime = span[0] / 1000;
    clip.play().then(() => requestAnimationFrame(stop));
  }

  audio.addEventListener('play', () => requestAnimationFrame(follow));
  audio.addEventListener('seeked', mark);
  audio.addEventListener('pause', () => {
    stopAt = null;
  });

  // Correcting

  function say(text) {
    message.textContent = text;
    message.hidden = !text;
  }

  async function ask(address, options) {
    try {
      return await fetch(address, { credentials: 'same-origin', ...options });
    } catch {
      return new Response('Sunucuya ulaşılamadı.', { status: 503 });
    }
  }

  async function openBox(address, word) {
    const response = await ask(address);
    const text = await response.text();
    if (!response.ok) return say(response.status === 503 ? text : 'Bu kutu açılamadı; sayfayı yenileyin.');
    say('');
    dialog.innerHTML = text;
    if (word) {
      const button = document.createElement('button');
      button.type = 'button';
      button.textContent = 'Kelimenin kaydını dinle';
      button.addEventListener('click', () => playWord(word));
      dialog.prepend(button);
    }
    dialog.showModal();
  }

  /** Sends a form. Returns the answer when it was not accepted. */
  async function send(form, button) {
    // The property formAction is never empty: without the attribute it names the page itself.
    const address = button?.getAttribute('formaction') ?? form.action;
    const response = await ask(address, { method: 'POST', body: new FormData(form, button) });
    if (response.status === 204) {
      await refresh();
      return null;
    }
    return { status: response.status, text: await response.text() };
  }

  async function refresh() {
    const response = await ask(location.href);
    if (!response.ok || response.redirected) return say('Sayfa yenilenemedi; oturum kapanmış olabilir.');
    const page = new DOMParser().parseFromString(await response.text(), 'text/html');
    const voice = document.querySelector('input[name=voice]:checked')?.value;
    for (const part of document.querySelectorAll('[data-live]')) {
      const fresh = page.getElementById(part.id);
      if (!fresh) return location.reload(); // another status, another page
      if (withoutTokens(fresh) !== withoutTokens(part)) part.replaceWith(document.adoptNode(fresh));
    }
    const same = document.querySelector(`input[name=voice][value="${voice}"]`);
    if (same) same.checked = true;
    marked = [];
    chooseVoice();
    allow();
    watch();
  }

  /** Every answer has another secret in its forms, and the reviewer has put the marks. Neither is a change. */
  function withoutTokens(part) {
    const copy = part.cloneNode(true);
    copy.querySelectorAll('input[name=csrfmiddlewaretoken]').forEach((input) => input.remove());
    copy.querySelectorAll('.now').forEach((element) => element.classList.remove('now'));
    copy.classList.remove('now');
    return copy.outerHTML.replaceAll(' class=""', '');
  }

  let timer = null;
  function watch() {
    clearTimeout(timer);
    if (document.querySelector('#state[data-working]')) timer = setTimeout(refresh, POLL_MS);
  }

  /** A story can be approved once everything is ticked off and nothing is open. The server looks again. */
  function allow() {
    const approve = document.querySelector('.decision button.default[value=approved]');
    if (!approve) return;
    const boxes = [...document.querySelectorAll('.decision input[type=checkbox]')];
    approve.disabled = !boxes.every((box) => box.checked) || document.querySelector('#problems .problem') !== null;
  }

  document.addEventListener('click', (event) => {
    const target = event.target.closest('button');
    if (!target) return;
    if (target.dataset.play) playSentence(Number(target.dataset.play));
    else if (target.dataset.edit) openBox(target.dataset.edit, target.dataset.word);
    else if (target.dataset.word) playWord(target.dataset.word);
    else if ('close' in target.dataset) dialog.close();
  });

  document.addEventListener('change', (event) => {
    if (event.target.name === 'voice') chooseVoice();
    allow();
  });

  document.addEventListener('submit', async (event) => {
    const form = event.target;
    const inBox = dialog.contains(form);
    if (!inBox && !('quiet' in form.dataset)) return;
    event.preventDefault();
    const buttons = [...form.querySelectorAll('button')];
    const sending = send(form, event.submitter);
    buttons.forEach((button) => (button.disabled = true));
    const refused = await sending;
    buttons.forEach((button) => (button.disabled = false));
    if (refused === null) {
      dialog.close();
      say('');
    } else if (inBox && refused.status === 422) {
      dialog.innerHTML = refused.text;
    } else {
      const text = refused.status === 409 || refused.status === 503 ? refused.text : 'Kaydedilemedi; sayfayı yenileyin.';
      const place = inBox ? form.querySelector('.problem') : message;
      place.textContent = text;
      place.hidden = false;
    }
  });

  chooseVoice();
  allow();
  watch();
}

if (typeof document !== 'undefined') start();
