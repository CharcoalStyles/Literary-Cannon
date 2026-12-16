#!/usr/bin/env node
/* Usage: node trace.js <scenario-id> [WORD:x,y[:dir|rot|x2,y2] | pass ...]
 * Plays moves in order and prints the board + messages. Handy for authoring scenarios. */
var E = require('./engine.js'), Lex = require('./lexicon.js'), SC = require('./scenarios.js').SCENARIOS;
function draw(s) {
  var rows = [];
  for (var y = 0; y < s.h; y++) {
    var r = '';
    for (var x = 0; x < s.w; x++) {
      var u = E.unitAt(s, x, y), h = E.shelfAt(s, x, y), c = ' . ';
      if (E.isPit(s, x, y)) c = ' o ';
      if (E.isPillar(s, x, y)) c = ' P ';
      if (s.spawns.some(function (p) { return p.x === x && p.y === y; })) c = ' ? ';
      if (h) c = ' S' + h.hp;
      if (u) c = ' ' + (u.team === 'enemy' ? {worm:'w',boar:'B',blot:'i'}[u.t] : u.bait ? 'B' : 'x') + '^>v<'[u.face];
      r += c;
    }
    rows.push(r);
  }
  return rows.join('\n');
}
var sc = SC.filter(function (q) { return q.id === process.argv[2]; })[0];
var s = E.build(sc);
console.log('turn ' + s.turn + ' rack ' + s.rack.join('')); console.log(draw(s));
process.argv.slice(3).forEach(function (m) {
  var p = m.split(':'), word = p[0] === 'pass' ? null : p[0].toUpperCase(), ch = null;
  if (word) {
    var xy = p[1].split(',').map(Number); ch = { x: xy[0], y: xy[1] };
    if (p[2] !== undefined) {
      if (p[2].indexOf(',') >= 0) { var q = p[2].split(',').map(Number); ch.x2 = q[0]; ch.y2 = q[1]; }
      else if (Lex.lookup(word).verb === 'turn') ch.rot = +p[2]; else ch.dir = +p[2];
    }
  }
  var r = E.playTurn(s, word, ch);
  console.log('\n> ' + (word || 'pass') + '\n  ' + r.playerMsgs.join('\n  ') + '\n  -- enemy --\n  ' + r.enemyMsgs.join('\n  '));
  s = r.state;
  console.log('status ' + s.status + '  turn ' + s.turn + ' rack ' + s.rack.join('') + '\n' + draw(s));
});
