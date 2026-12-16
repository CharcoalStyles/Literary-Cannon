// Landing map for Drop-rack: which slot does a ball dropped at x land in? (deterministic physics)
const P = require('../../assets/plinko/engine.js');
const dict = new P.Dict(['a']);
const o = JSON.parse(process.argv[2] || '{}');
const g = new P.DropRack(dict, o);
let line = '', counts = {};
for (let x = 14; x <= g.W - 14; x += 4) {
  const t = P.trace(g.world, x, g.dropY, 0, 0, null, 8000);
  const s = Math.floor(t.landedX / g.slotW); counts[s] = (counts[s] || 0) + 1; line += s;
}
console.log(line); console.log('slot reach counts', counts, 'distinct slots', Object.keys(counts).length);
