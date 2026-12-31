import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { once } from 'node:events';
import { createServer } from 'node:http';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

import { goRound } from './rounds.mjs';

const START = Date.parse('2026-12-31T05:37:00Z');
const fine = {
  'https://api.test/v1/health': '{"status": "ok"}',
  'https://cdn.test/v1/courses.json': '{}',
  'https://site.test/gizlilik': '<a href="mailto:someone@site.test">',
  'https://api.test/status/backup': '2026-12-31T01:15:56Z\n',
};

/** A live site, a memory, a letter box and a clock. */
function setting(answers = {}, memory = {}) {
  const place = { answers: { ...fine, ...answers }, memory, letters: [], asked: [], at: START };
  place.env = {
    API_BASE_URL: 'https://api.test',
    CONTENT_BASE_URL: 'https://cdn.test',
    SITE_BASE_URL: 'https://site.test',
    MAIL_FROM: 'watch@site.test',
    MAIL_TO: 'owner@site.test',
    MEMORY: {
      get: async (key) => place.memory[key] ?? null,
      put: async (key, value) => void (place.memory[key] = value),
      delete: async (key) => void delete place.memory[key],
    },
    MAIL: { send: async (letter) => void place.letters.push(letter) },
  };
  place.world = {
    now: () => place.at,
    sleep: async (ms) => void (place.at += ms),
    fetch: async (url, request) => {
      place.asked.push([url, request.headers['User-Agent']]);
      const answer = place.answers[url];
      const found = typeof answer === 'function' ? answer(place.at - START) : answer;
      if (found instanceof Error) throw found;
      return new Response(typeof found === 'number' ? '' : found, { status: typeof found === 'number' ? found : 200 });
    },
  };
  place.round = () => goRound(place.env, place.world);
  return place;
}

test('nobody hears of a site that is well', async () => {
  const place = setting();
  assert.deepEqual(await place.round(), []);
  assert.deepEqual(place.letters, []);
  assert.deepEqual(place.memory, {});
  assert.deepEqual(new Set(place.asked.map(([, name]) => name)), new Set(['litline-watch']));
  assert.equal(place.asked.length, 4);
});

for (const [url, answer, what, why] of [
  ['https://api.test/v1/health', 503, 'Uygulamanın sunucusu ve veritabanı', 'yanıt 503'],
  ['https://cdn.test/v1/courses.json', 404, 'Yayındaki hikâyeler', 'yanıt 404'],
  ['https://cdn.test/v1/courses.json', new TypeError('gone'), 'Yayındaki hikâyeler', 'ulaşılamadı (TypeError: gone)'],
  // Cloudflare once hid the address behind a script of its own.
  ['https://site.test/gizlilik', '<a href="/cdn-cgi/l/email-protection">', 'Site ve gizlilik metnindeki adres', 'yok'],
  ['https://api.test/status/backup', '2026-12-30T01:15:56Z\n', 'Gece yedeği', 'sonuncusu 2026-12-30T01:15:56Z'],
  ['https://api.test/status/backup', '', 'Gece yedeği', 'sonuncusu bilinmiyor'],
]) {
  test(`the owner is told once: ${what}, ${why}`, async () => {
    const place = setting({ [url]: answer });
    await place.round();
    await place.round();
    assert.equal(place.letters.length, 1);
    const [letter] = place.letters;
    assert.equal(letter.to, 'owner@site.test');
    assert.equal(letter.from.email, 'watch@site.test');
    assert.equal(letter.subject, `Litline: sorun var (${what})`);
    assert.ok(letter.text.includes(`- ${what}: `) && letter.text.includes(why), letter.text);
  });
}

test('and once more when it is well again', async () => {
  const place = setting({ 'https://api.test/v1/health': 503 });
  await place.round();
  place.answers = fine;
  await place.round();
  await place.round();
  assert.deepEqual(
    place.letters.map(({ subject }) => subject),
    ['Litline: sorun var (Uygulamanın sunucusu ve veritabanı)', 'Litline: düzeldi'],
  );
});

test('a second trouble on top of the first is news', async () => {
  const place = setting({ 'https://api.test/v1/health': 503 });
  await place.round();
  place.answers['https://cdn.test/v1/courses.json'] = 404;
  await place.round();
  assert.equal(place.letters.length, 2);
  assert.ok(place.letters[1].subject.includes('Yayındaki hikâyeler'));
});

test('a short absence is no trouble', async () => {
  const place = setting({ 'https://api.test/v1/health': (passed) => (passed < 100_000 ? 502 : '{}') });
  assert.deepEqual(await place.round(), []);
  assert.deepEqual(place.letters, []);
});

test('a round with everything gone stays within the fifty requests of the free plan, and ends before the next', async () => {
  const place = setting(Object.fromEntries(Object.keys(fine).map((url) => [url, 500])));
  await place.round();
  // Two for the memory before and one after, one for the e-mail.
  assert.ok(place.asked.length + 4 <= 50, String(place.asked.length));
  assert.ok(place.at - START < 5 * 60_000);
});

test('an e-mail that did not go out is sent the next time', async () => {
  const place = setting({ 'https://api.test/v1/health': 503 });
  const { send } = place.env.MAIL;
  place.env.MAIL.send = async () => {
    throw new Error('not now');
  };
  await assert.rejects(place.round(), /not now/);
  place.env.MAIL.send = send;
  await place.round();
  assert.equal(place.letters.length, 1);
});

test('whoever cannot remember still tells of trouble', async () => {
  const place = setting({ 'https://api.test/v1/health': 503 });
  place.env.MEMORY.get = async () => {
    throw new Error('no memory');
  };
  await place.round();
  assert.equal(place.letters.length, 1);
});

test('a drill sends one e-mail and says nothing of trouble', async () => {
  const place = setting({}, { drill: '1' });
  await place.round();
  await place.round();
  assert.deepEqual(
    place.letters.map(({ subject }) => subject),
    ['Litline: tatbikat'],
  );
});

test('an address that nobody gave him is trouble too', async () => {
  const place = setting();
  delete place.env.SITE_BASE_URL;
  await place.round();
  assert.ok(place.letters[0].text.includes('SITE_BASE_URL verilmemiş'));
});

/** What once.mjs says of a real server that gives these answers. */
async function askedOnce(answers) {
  const names = new Set();
  const server = createServer((request, response) => {
    names.add(request.headers['user-agent']);
    const answer = answers[request.url] ?? 404;
    response.writeHead(typeof answer === 'number' ? answer : 200).end(typeof answer === 'number' ? '' : answer);
  }).listen(0, '127.0.0.1');
  await once(server, 'listening');
  const address = `http://127.0.0.1:${server.address().port}`;
  const env = { API_BASE_URL: address, CONTENT_BASE_URL: address, SITE_BASE_URL: address, PATIENCE: '0' };
  const script = fileURLToPath(new URL('./once.mjs', import.meta.url));
  const { code, said } = await new Promise((done) => {
    execFile(process.execPath, [script], { env }, (error, stdout) => done({ code: error?.code ?? 0, said: stdout }));
  });
  server.close();
  return { code, lines: said.trim().split('\n'), names: [...names] };
}

const wellNow = () => ({
  '/v1/health': '{}',
  '/v1/courses.json': '{}',
  '/gizlilik': 'mailto:someone@site.test',
  '/status/backup': new Date().toISOString(),
});

test('asked once, over the network: all is well', async () => {
  const { code, lines, names } = await askedOnce(wellNow());
  assert.equal(code, 0);
  assert.equal(lines.length, 4);
  assert.ok(lines.every((line) => line.endsWith(': iyi')), lines.join());
  assert.deepEqual(names, ['litline-watch']);
});

test('asked once, over the network: the one that is wrong is named, and it fails', async () => {
  const { code, lines } = await askedOnce({ ...wellNow(), '/v1/health': 503 });
  assert.equal(code, 1);
  assert.deepEqual(
    lines.filter((line) => !line.endsWith(': iyi')),
    ['Uygulamanın sunucusu ve veritabanı: yanıt 503'],
  );
});
