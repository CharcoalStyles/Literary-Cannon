#!/usr/bin/env node
/* Authoring aid: scatter pieces on a small board with a seeded RNG, then keep only layouts where
 * (a) doing nothing loses, (b) the exhaustive solver finds a win, (c) the win is tight.
 * I then hand-pick, edit and name the survivors. Not used at runtime.
 *
 * Usage: node gen.js <preset> <seed-start> <count>
 */
var E = require('./engine.js'), S = require('./solver.js'), Lex = require('./lexicon.js');
function rng(seed) { var a = seed >>> 0; return function () { a |= 0; a = a + 0x6D2B79F5 | 0; var t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }

var PRESETS = {
  chute:   { w: 5, h: 5, turns: 2, shelves: 2, pits: 1, pillars: 0, enemies: ['boar', 'worm'], wordLen: [4, 5], seedWords: 2, noise: 2, draw: 2 },
  crossfire: { w: 5, h: 5, turns: 2, shelves: 2, pits: 0, pillars: 1, enemies: ['worm', 'worm', 'blot'], wordLen: [4, 5], seedWords: 2, noise: 2, draw: 3 },
  quiet:   { w: 6, h: 5, turns: 3, shelves: 2, pits: 1, pillars: 1, enemies: ['worm', 'boar', 'blot'], wordLen: [4, 6], seedWords: 3, noise: 2, draw: 3 },
  bait:    { w: 6, h: 6, turns: 3, shelves: 3, pits: 1, pillars: 1, enemies: ['worm', 'worm', 'boar', 'blot'], wordLen: [3, 6], seedWords: 3, noise: 2, draw: 3 },
  closing: { w: 6, h: 6, turns: 4, shelves: 3, pits: 2, pillars: 2, enemies: ['worm', 'boar', 'blot', 'worm'], wordLen: [4, 7], seedWords: 3, noise: 2, draw: 3 }
};

function make(p, seed) {
  var r = rng(seed);
  function pick(a) { return a[Math.floor(r() * a.length)]; }
  var cells = [];
  for (var y = 0; y < p.h; y++) for (var x = 0; x < p.w; x++) cells.push([x, y]);
  function take() { var i = Math.floor(r() * cells.length); return cells.splice(i, 1)[0]; }
  var grid = []; for (var yy = 0; yy < p.h; yy++) { grid.push(new Array(p.w + 1).join('.').split('')); }
  function put(ch) { var c = take(); grid[c[1]][c[0]] = ch; return c; }
  // shelves cluster toward one edge so enemies have somewhere to go
  for (var i = 0; i < p.shelves; i++) {
    var c;
    do { c = take(); } while (c[1] < p.h - 2 && r() < 0.8);
    grid[c[1]][c[0]] = r() < 0.2 ? 'D' : 'S';
  }
  for (i = 0; i < p.pits; i++) put('o');
  for (i = 0; i < p.pillars; i++) put('P');
  p.enemies.forEach(function (t) {
    var c; do { c = take(); } while (c[1] > p.h - 2);
    grid[c[1]][c[0]] = { worm: 'w', boar: 'b', blot: 'i' }[t];
  });
  var all = Object.keys(Lex.WORDS).filter(function (w) { return w.length >= p.wordLen[0] && w.length <= p.wordLen[1]; });
  var letters = '';
  for (i = 0; i < p.seedWords; i++) letters += pick(all);
  var vow = 'AEIOU', con = 'BCDFGHKLMNPRSTW';
  for (i = 0; i < p.noise; i++) letters += (r() < 0.4 ? pick(vow.split('')) : pick(con.split('')));
  var draws = {}, extra = '';
  for (i = 0; i < p.draw; i++) extra += (r() < 0.4 ? pick(vow.split('')) : pick(con.split('')));
  draws[2] = extra;
  if (p.turns >= 4) draws[3] = (r() < .5 ? pick(vow.split('')) : pick(con.split(''))) + pick(con.split(''));
  // too many letters makes everything solvable: cap the rack
  var rack = letters.split(''); while (rack.length > 10) rack.splice(Math.floor(r() * rack.length), 1);
  return { id: 'gen' + seed, title: 'gen ' + seed, w: p.w, h: p.h, maxTurns: p.turns, allowLoss: 0, map: grid.map(function (rw) { return rw.join(''); }), rack: rack.join(''), draws: draws };
}

if (require.main !== module) { module.exports = { make: make, PRESETS: PRESETS }; return; }
var preset = PRESETS[process.argv[2]], start = +process.argv[3] || 1, count = +process.argv[4] || 2000, kept = 0;
for (var seed = start; seed < start + count && kept < 12; seed++) {
  var sc = make(preset, seed), s = E.build(sc);
  // doing nothing must lose
  var t = s; for (var k = 0; k < sc.maxTurns && t.status === 'play'; k++) t = E.playTurn(t, null, null).state;
  if (t.status === 'won') continue;
  // every enemy should do something by the end of the game when ignored (not trivially harmless)
  var t0 = Date.now(), r;
  try { r = S.solve(s, { cap: 5000 }); } catch (e) { continue; }
  if (r.lines === 0 || Date.now() - t0 > 4000) continue;
  var fm = S.firstMoves(s), winWords = Object.keys(fm).filter(function (w) { return fm[w].win > 0; });
  if (winWords.length < 1 || winWords.length > 5 || r.lines > 400) continue;
  if (!r.best || r.best.length < 1) continue;
  kept++;
  console.log(JSON.stringify({ seed: seed, lines: r.lines, firstWords: winWords, sc: sc }));
}
