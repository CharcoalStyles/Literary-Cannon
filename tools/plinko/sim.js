// Headless playtest bots. Usage: node sim.js [games] [A|B|AB]; prints win rates and word stats per config.
const P = require('../../assets/plinko/engine.js');
const dict = new P.Dict(require('../../assets/data/words.json'));
const N = +process.argv[2] || 20;
const rnd = P.rng(99);
const extra = JSON.parse(process.argv[4] || '{}');
function runA(seed, skilled, o) {
  const g = new P.Ricochet(dict, Object.assign({ seed }, extra, o)); let tapeLens = [], iters = 0;
  while (g.phase !== 'won' && g.phase !== 'lost' && iters++ < 200) {
    if (g.phase === 'aim') {
      let a = (rnd() * 2 - 1) * 1.2;
      if (skilled) { let bestN = -1; for (let t = -1.3; t <= 1.3; t += 0.02) { const r = P.trace(g.world, g.cannon.x, g.cannon.y, Math.sin(t) * g.speed, Math.cos(t) * g.speed, null, 6000); const n = r.hitIds.filter(i => !g.pegs[i].spent).length; if (n > bestN) { bestN = n; a = t; } } }
      g.launch(a); while (g.phase === 'fly') g.update(0.05);
    } else if (g.phase === 'pick') {
      tapeLens.push(g.tape.length); const b = g.best();
      if (b) { g.sel = b.idx.slice(); g.fire(); } else g.pass();
    }
  }
  return { won: g.phase === 'won', score: g.score, pages: g.page, tape: tapeLens, words: g.log };
}
function rowValue(g) { const b = g.best(); let v = b ? b.dmg : 0; let run = 0; for (const t of g.row) { if (t) { run++; v += run * run * 0.8; } else run = 0; } return v; }
function runB(seed, skilled, o) {
  const g = new P.DropRack(dict, Object.assign({ seed }, extra, o)); let iters = 0, drops = 0, passes = 0;
  while (g.phase !== 'won' && g.phase !== 'lost' && iters++ < 400) {
    if (g.phase === 'place') {
      const b = g.best();
      if (g.rack.length === 0 || (b && b.dmg >= 10 && (!skilled || g.rack.length <= 2))) { if (b) g.fire(); else { g.pass(); passes++; } continue; }
      let pick = { i: 0, x: rnd() * g.W, v: -1e9 };
      if (!skilled) pick = { i: Math.floor(rnd() * g.rack.length), x: 14 + rnd() * (g.W - 28) };
      else for (let i = 0; i < g.rack.length; i++) for (let x = 16; x < g.W - 16; x += 6) {
        const t = P.trace(g.world, x, g.dropY, 0, 0, null, 8000); const s = Math.floor(t.landedX / g.slotW);
        const keep = g.row.slice(); keep[s] = g.rack[i]; const save = g.row; g.row = keep; const v = rowValue(g) + rnd() * 0.01; g.row = save;
        if (v > pick.v) pick = { i, x, v };
      }
      g.drop(pick.x, pick.i); drops++; while (g.phase === 'fall') g.update(0.05);
    }
  }
  return { won: g.phase === 'won', score: g.score, pages: g.page, drops, passes, words: g.log };
}
function summarise(name, f) {
  let w = 0, sc = 0, words = 0, wlen = 0; const res = [];
  for (let s = 1; s <= N; s++) { const r = f(s); res.push(r); w += r.won; sc += r.score; for (const x of r.words) if (x.word) { words++; wlen += x.word.length; } }
  console.log(name.padEnd(40), 'win', (100 * w / N).toFixed(0) + '%', ' avg score', (sc / N).toFixed(0), ' avg word len', (wlen / Math.max(1, words)).toFixed(1), ' pages used', (res.reduce((a, r) => a + r.pages, 0) / N).toFixed(1));
  return res;
}
const which = process.argv[3] || 'AB';
if (which.includes('A')) {
  summarise('A random aim', s => runA(s, false));
  const r = summarise('A greedy aim (full trace)', s => runA(s, true));
  const tl = r.flatMap(x => x.tape);
  console.log('   avg tape length per page', (tl.reduce((a, b) => a + b, 0) / tl.length).toFixed(1), '| sample', r[0].words.map(x => x.word + ':' + x.dmg).join(' '));
}
if (which.includes('B')) {
  summarise('B random drop', s => runB(s, false));
  const r = summarise('B greedy drop (full trace, no nudge)', s => runB(s, true));
  console.log('   passes', r.reduce((a, x) => a + x.passes, 0), '| drops/game', (r.reduce((a, x) => a + x.drops, 0) / N).toFixed(1), '| sample', r[0].words.map(x => x.word + ':' + x.dmg).join(' '));
}
