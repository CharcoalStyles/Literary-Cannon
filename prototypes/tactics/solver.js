/* Exhaustive solver. Used offline to check that every hand-made scenario is solvable and to measure how
 * "tight" it is (number of winning first moves / lines). Also powers the in-game hint.
 */
(function (root) {
  var E = (typeof require === 'function' && typeof module !== 'undefined') ? require('./engine.js') : root.TacticsEngine;
  var Lex = (typeof require === 'function' && typeof module !== 'undefined') ? require('./lexicon.js') : root.Lexicon;

  function moves(s) {
    var out = [{ word: null, ch: null }];
    Lex.spellable(s.rack).forEach(function (entry) {
      E.options(s, entry).forEach(function (ch) { out.push({ word: entry.w, ch: ch }); });
    });
    return out;
  }

  // Returns {lines, best} where lines = number of winning move sequences (capped) from s.
  function solve(s, opts) {
    opts = opts || {};
    var memo = {}, nodes = 0, cap = opts.cap || 1e9;
    function go(st) {
      var k = E.key(st);
      if (memo[k]) return memo[k];
      var total = 0, bestLine = null;
      var seen = {};
      var ms = moves(st);
      for (var i = 0; i < ms.length; i++) {
        var m = ms[i];
        var r = E.playTurn(st, m.word, m.ch);
        nodes++;
        var rk = E.key(r.state);
        var sub;
        if (r.state.status === 'lost') sub = { lines: 0 };
        else if (r.state.status === 'won') sub = { lines: 1, best: [] };
        else sub = go(r.state);
        if (sub.lines > 0) {
          total = Math.min(cap, total + sub.lines);
          if (!bestLine || (m.word && (sub.best || []).length < bestLine.line.length - 1)) bestLine = { move: m, line: [m].concat(sub.best || []) };
        }
      }
      var res = { lines: total, best: bestLine ? bestLine.line : null };
      memo[k] = res;
      return res;
    }
    var res = go(s);
    res.nodes = nodes;
    return res;
  }

  // Winning first moves, grouped by word, for the "how tight is it" report.
  function firstMoves(s) {
    var byWord = {};
    moves(s).forEach(function (m) {
      var r = E.playTurn(s, m.word, m.ch);
      var ok = r.state.status === 'won' ? 1 : r.state.status === 'lost' ? 0 : (solve(r.state).lines > 0 ? 1 : 0);
      var w = m.word || '(pass)';
      byWord[w] = byWord[w] || { total: 0, win: 0 };
      byWord[w].total++; byWord[w].win += ok;
    });
    return byWord;
  }

  var api = { moves: moves, solve: solve, firstMoves: firstMoves };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.TacticsSolver = api;
})(typeof window !== 'undefined' ? window : globalThis);
