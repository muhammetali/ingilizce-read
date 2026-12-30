import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

import { lastStarted, locate } from '../static/review/review.js';

const samples = new URL('../../../../contracts/behaviour/positions.json', import.meta.url);
const { sentences, cases } = JSON.parse(readFileSync(samples, 'utf8'));

for (const { at_ms, sentence, token, because } of cases) {
  test(`at ${at_ms} ms ${because}`, () => {
    assert.deepEqual(locate(sentences, at_ms), { sentence, token });
  });
}

test('there is no place in an empty story', () => {
  assert.equal(lastStarted([], 100), null);
  assert.deepEqual(locate([], 100), { sentence: null, token: null });
});
