// What the watchman does each time he is woken: he asks the live site every question of questions.json and writes an
// e-mail when the answer to "what is wrong?" is not the one he gave the last time.
import questions from './questions.json' with { type: 'json' };

// A change of version or the way back to a backup takes the site away for less than this.
export const PATIENCE = 120_000;
// The free plan allows fifty requests a round.
const PAUSE = 30_000;
const LONGEST_ANSWER = 15_000;

const real = {
  fetch: (...request) => fetch(...request),
  now: () => Date.now(),
  sleep: (ms) => new Promise((done) => setTimeout(done, ms)),
};

/** Why this question gets no good answer; null when it does. */
async function problem({ base, path, says, no_older_than_hours: hours }, env, world) {
  if (!env[base]) return `${base} verilmemiş`;
  try {
    const answer = await world.fetch(env[base] + path, {
      headers: { 'User-Agent': 'litline-watch' },
      cache: 'no-store',
      signal: AbortSignal.timeout(LONGEST_ANSWER),
    });
    const text = await answer.text();
    if (answer.status !== 200) return `yanıt ${answer.status}`;
    if (says && !text.includes(says)) return `sayfada "${says}" yok`;
    // Not a time at all is not young either.
    if (hours && !(world.now() - Date.parse(text.trim()) < hours * 3_600_000)) {
      return `sonuncusu ${text.trim().slice(0, 40) || 'bilinmiyor'}`;
    }
    return null;
  } catch (error) {
    return `ulaşılamadı (${error.name}: ${error.message})`;
  }
}

/** The last problem of a question that got no good answer for as long as our patience lasts. */
async function lastingProblem(question, env, world, patience) {
  const end = world.now() + patience;
  for (;;) {
    const found = await problem(question, env, world);
    if (!found || world.now() >= end) return found;
    await world.sleep(PAUSE);
  }
}

/** Every question with what is wrong about its answer: `why` is null when nothing is. */
export const askAll = (env, world = real, patience = PATIENCE) =>
  Promise.all(
    questions.map(async (question) => ({
      what: question.what,
      why: await lastingProblem(question, env, world, patience),
    })),
  );

const time = (at) => new Date(at).toLocaleString('tr-TR', { timeZone: 'Europe/Istanbul' });

export async function goRound(env, world = real) {
  const wrong = (await askAll(env, world)).filter(({ why }) => why);
  // What was told the last time. Whoever cannot remember tells it again.
  const [told, drill] = await Promise.all([
    env.MEMORY.get('told').catch(() => null),
    env.MEMORY.get('drill').catch(() => null),
  ]);
  const news = wrong.map(({ what }) => what).join(', ');

  const mail = (subject, text) =>
    env.MAIL.send({ from: { name: 'Litline', email: env.MAIL_FROM }, to: env.MAIL_TO, subject, text });

  // The memory comes after the e-mail: one that did not go out is sent the next time.
  if (drill) {
    await mail('Litline: tatbikat', `Nöbetçi çalışıyor ve e-postası ulaşıyor.\n\n${time(world.now())}`);
    await env.MEMORY.delete('drill');
  }
  if (news === (told ?? '')) return wrong;
  if (wrong.length) {
    const lines = wrong.map(({ what, why }) => `- ${what}: ${why}`).join('\n');
    await mail(
      `Litline: sorun var (${news})`,
      `${time(world.now())}\n\n${lines}\n\nNe yapılacağı: docs/isletme.md. Düzelince bir e-posta daha gelir.`,
    );
  } else {
    await mail('Litline: düzeldi', `${time(world.now())}\n\nDüzelen: ${told}`);
  }
  await env.MEMORY.put('told', news);
  return wrong;
}
