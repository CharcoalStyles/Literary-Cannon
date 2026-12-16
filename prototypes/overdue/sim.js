// Headless bot runs: node sim.js [runs] [policy]
// Policies: greedy3 (best damage, 3-turn loan), greedy2, greedy4, careful (avoid overloading desk), pulper.
const fs = require('fs'), path = require('path');
const { Game, CFG } = require('./game.js');
const words = JSON.parse(fs.readFileSync(process.env.WORDS || path.join(__dirname, '../../assets/data/words.json'), 'utf8'))
  .filter(w => /^[a-z]+$/.test(w) && w.length >= 3 && w.length <= 8);
const dict = new Set(words);

function best(g, term, opts) {
  const hand = g.b.hand, letters = hand.map(t => t.ch);
  let top = null;
  for (const w of g.spellable(letters, words)) {
    // map word to tiles (prefer high-point tiles)
    const pool = hand.slice(), tiles = [];
    for (const ch of w) { pool.sort((a, b) => b.pts - a.pts); const i = pool.findIndex(t => t.ch === ch); tiles.push(pool.splice(i, 1)[0]); }
    let base = tiles.reduce((s, t) => s + t.pts, 0);
    let score = base * g.lenMult(w.length) * CFG.termMult[term];
    if (opts.cap) score -= Math.max(0, w.length - opts.cap) * (opts.pen || 3);
    if (!top || score > top.score) top = { w, tiles, score };
  }
  return top;
}

function play(policy, seed) {
  const g = new Game(dict, seed);
  let guard = 0;
  const term = policy.term || 3;
  while ((g.phase === 'battle' || g.phase === 'shop') && guard++ < 400) {
    if (g.phase === 'shop') {
      // buy order
      for (const id of policy.shop || ['clerk', 'amnesty', 'heal', 'e', 's']) {
        let tries = 3; while (tries-- > 0 && g.buy(id).ok) {}
      }
      g.nextBattle(); continue;
    }
    const t = best(g, term, policy);
    if (!t) { g.reshelve(); continue; }
    g.clearWord();
    t.tiles.forEach(x => g.pick(x));
    if (policy.pulpLow && g.run.fines > 8) { // pulp up to 2 lowest-value tiles to clear fines
      t.tiles.slice().sort((a, b) => a.pts - b.pts).slice(0, 2).forEach(x => g.togglePulp(x));
    }
    const r = g.fire(term);
    if (!r.ok) { g.clearWord(); g.reshelve(); }
  }
  return g;
}

const N = +process.argv[2] || 100;
const policies = {
  greedy2: { term: 2 }, greedy3: { term: 3 }, greedy4: { term: 4 },
  careful3: { term: 3, cap: 4, pen: 4 }, pulper3: { term: 3, pulpLow: true }
};
const only = process.argv[3];
for (const [name, p] of Object.entries(policies)) {
  if (only && only !== name) continue;
  let wins = 0, fines = 0, late = 0, turns = 0, hp = 0, pulped = 0, bat = 0;
  for (let i = 0; i < N; i++) {
    const g = play(p, i + 1);
    if (g.phase === 'won') wins++;
    fines += g.run.fines; late += g.run.stats.lateTiles; pulped += g.run.stats.pulped; hp += g.run.hp; bat += g.run.battle;
  }
  console.log(name.padEnd(9), 'win', (100 * wins / N).toFixed(0) + '%', 'avg fines', (fines / N).toFixed(1), 'late tiles', (late / N).toFixed(1), 'pulped', (pulped / N).toFixed(1), 'final hp', (hp / N).toFixed(1), 'fights cleared', (bat / N).toFixed(2));
}
