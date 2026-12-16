#!/usr/bin/env node
/* Usage: node check.js [scenario-id ...]   Prints solvability and tightness for each scenario. */
var E = require('./engine.js'), S = require('./solver.js'), SC = require('./scenarios.js').SCENARIOS;
var ids = process.argv.slice(2);
SC.forEach(function (sc) {
  if (ids.length && ids.indexOf(sc.id) < 0) return;
  var t0 = Date.now(), s = E.build(sc);
  var r = S.solve(s);
  var fm = S.firstMoves(s);
  var winWords = Object.keys(fm).filter(function (w) { return fm[w].win > 0; });
  var allWords = Object.keys(fm);
  var line = (r.best || []).map(function (m) { return m.word ? m.word + '@' + m.ch.x + ',' + m.ch.y + (m.ch.dir !== undefined ? 'd' + m.ch.dir : '') + (m.ch.rot ? 'r' + m.ch.rot : '') + (m.ch.x2 !== undefined ? '↔' + m.ch.x2 + ',' + m.ch.y2 : '') : 'pass'; }).join(' | ');
  console.log('\n== ' + sc.title + '  (' + (Date.now() - t0) + 'ms, ' + r.nodes + ' nodes)');
  console.log('winning lines: ' + (r.lines >= 1e9 ? '1e9+' : r.lines) + '   winning first words: ' + winWords.length + ' of ' + allWords.length);
  console.log('first words that can win: ' + winWords.join(' '));
  console.log('shortest line: ' + line);
});
