// Where Cloudflare enters.
import { goRound } from './rounds.mjs';

export default {
  async scheduled(controller, env) {
    const wrong = await goRound(env);
    console.log(wrong.length ? JSON.stringify(wrong) : 'fine');
  },
};
