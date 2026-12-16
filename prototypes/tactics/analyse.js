#!/usr/bin/env node
/* Authoring study: over many generated boards, which verbs and word lengths actually win?
 * Answers "does one verb or short words dominate?" Usage: node analyse.js [boardsPerPreset] */
var E = require('./engine.js'), S = require('./solver.js'), Lex = require('./lexicon.js'), G = require('./gen.js');
var N = +process.argv[2] || 300, verbHits = {}, verbPossible = {}, lenWin = {}, lenSpell = {}, boards = 0, onlyOne = 0, passWins = 0;
['chute', 'crossfire', 'quiet'].forEach(function (name) {
  for (var seed = 1; seed <= N; seed++) {
    var sc = G.make(G.PRESETS[name], seed), s = E.build(sc);
    var t = s; for (var k = 0; k < sc.maxTurns && t.status === 'play'; k++) t = E.playTurn(t, null, null).state;
    if (t.status === 'won') { passWins++; continue; }
    var r = S.solve(s, { cap: 10 }); if (!r.lines) continue;
    var fm = S.firstMoves(s), win = Object.keys(fm).filter(function (w) { return fm[w].win && w !== '(pass)'; });
    if (!win.length) continue;
    boards++; if (win.length === 1) onlyOne++;
    var seenV = {};
    win.forEach(function (w) { var v = Lex.WORDS[w].verb; seenV[v] = 1; lenWin[w.length] = (lenWin[w.length] || 0) + 1; });
    Object.keys(seenV).forEach(function (v) { verbHits[v] = (verbHits[v] || 0) + 1; });
    Object.keys(fm).forEach(function (w) { if (w === '(pass)') return; var v = Lex.WORDS[w].verb; verbPossible[v] = (verbPossible[v] || 0) + 1; lenSpell[w.length] = (lenSpell[w.length] || 0) + 1; });
  }
});
console.log('solvable boards where passing loses:', boards, '| boards with exactly one winning opening word:', onlyOne, '| boards ignored because doing nothing wins:', passWins);
console.log('\nverb: boards where it is a winning opener / boards where some word of that verb was castable');
Object.keys(Lex.VERBS).forEach(function (v) { console.log('  ' + v + ': ' + (verbHits[v] || 0) + ' / ' + (verbPossible[v] || 0)); });
console.log('\nword length: winning openers / all castable openers');
Object.keys(lenSpell).sort(function (a, b) { return a - b; }).forEach(function (l) { console.log('  ' + l + ': ' + (lenWin[l] || 0) + ' / ' + lenSpell[l] + '  (' + Math.round(100 * (lenWin[l] || 0) / lenSpell[l]) + '%)'); });
