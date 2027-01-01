import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

import { lastStarted, locate, marked } from '../static/review/review.js';

const samples = new URL('../../../../contracts/behaviour/positions.json', import.meta.url);
const { sentences, cases, lead_cases } = JSON.parse(readFileSync(samples, 'utf8'));

for (const { at_ms, sentence, token, because } of cases) {
  test(`at ${at_ms} ms ${because}`, () => {
    assert.deepEqual(locate(sentences, at_ms), { sentence, token });
  });
}

// The app moves its marker ahead of the sound by a lead; the page shows what the reader of the app sees.
for (const { at_ms, lead_ms, sentence, token, because } of lead_cases) {
  test(`at ${at_ms} ms with a lead of ${lead_ms} ms ${because}`, () => {
    assert.deepEqual(marked(sentences, at_ms, lead_ms), { sentence, token });
  });
}

test('a page that was not told the lead marks nothing, and not the place without one', () => {
  assert.throws(() => marked(sentences, 600, undefined), /lead/);
});

test('there is no place in an empty story', () => {
  assert.equal(lastStarted([], 100), null);
  assert.deepEqual(locate([], 100), { sentence: null, token: null });
});
