// Asks the live site once and fails when something is wrong: node infra/watch/once.mjs
// The addresses come from the environment. PATIENCE is how many seconds a bad answer may last; 0 for a drill.
import { askAll, PATIENCE } from './rounds.mjs';

const { env } = process;
const found = await askAll(env, undefined, env.PATIENCE ? Number(env.PATIENCE) * 1000 : PATIENCE);
for (const { what, why } of found) console.log(`${what}: ${why ?? 'iyi'}`);
process.exitCode = found.some(({ why }) => why) ? 1 : 0;
