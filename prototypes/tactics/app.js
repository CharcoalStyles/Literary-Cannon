/* UI for the word-verb tactics prototype. All rules live in engine.js; this file only draws and routes input. */
(function () {
  var E = TacticsEngine, Lex = Lexicon, SOLVER = TacticsSolver, SC = TacticsScenarios.SCENARIOS;
  var C = 84; // cell size in SVG units
  var DMG = { nibbler: 1, charger: 2, lobber: 1 };
  var $ = function (id) { return document.getElementById(id); };
  var svg = $('board');

  var G = { idx: 0, sc: null, s: null, hist: [], buffer: '', sel: null, hover: null, anim: false, hint: 0, hintLine: null, done: {}, frame: null, animMsg: '' };
  try { G.done = JSON.parse(localStorage.getItem('reshelve-done') || '{}'); } catch (e) { G.done = {}; }

  // ------------------------------------------------------------------ helpers
  function esc(t) { return String(t).replace(/&/g, '&amp;').replace(/</g, '&lt;'); }
  function entry() { var w = G.buffer; var en = Lex.lookup(w); return en && Lex.canSpell(G.s.rack, w) ? en : null; }
  function allOpts() { var en = entry(); return en ? E.options(G.s, en) : []; }
  function optsAt(x, y) {
    return allOpts().filter(function (o) { return (o.x === x && o.y === y) || (o.x2 !== undefined && o.x2 === x && o.y2 === y); });
  }
  function isSimple(cs) { return cs.length === 1 && cs[0].dir === undefined && cs[0].rot === undefined && cs[0].x2 === undefined; }
  function partnerChoice(sel, x, y) {
    return allOpts().filter(function (o) {
      return (o.x === sel.x && o.y === sel.y && o.x2 === x && o.y2 === y) || (o.x2 === sel.x && o.y2 === sel.y && o.x === x && o.y === y);
    })[0] || null;
  }
  function dirChoice(sel, x, y) {
    var cs = optsAt(sel.x, sel.y);
    for (var d = 0; d < 4; d++) if (sel.x + E.DX[d] === x && sel.y + E.DY[d] === y) return cs.filter(function (o) { return o.dir === d; })[0] || null;
    return null;
  }
  function choiceAtCell(x, y) {
    var en = entry(); if (!en) return null;
    if (!G.sel) { var cs = optsAt(x, y); return isSimple(cs) ? cs[0] : null; }
    if (en.verb === 'swap') return partnerChoice(G.sel, x, y);
    var cs2 = optsAt(G.sel.x, G.sel.y);
    if (cs2.length && cs2[0].dir !== undefined) return dirChoice(G.sel, x, y);
    return null;
  }
  function sameChoice(a, b) { return JSON.stringify(a) === JSON.stringify(b); }

  // ------------------------------------------------------------------ board drawing
  function cx(x) { return x * C + C / 2; }
  function T(x, y, txt, size, extra) {
    return '<text x="' + x + '" y="' + y + '" font-size="' + size + '" text-anchor="middle" dominant-baseline="central" ' + (extra || '') + '>' + txt + '</text>';
  }
  function pips(x, y, hp, max, col) {
    var out = '', w = 9, gap = 3, tot = max * w + (max - 1) * gap, x0 = x - tot / 2;
    for (var i = 0; i < max; i++) out += '<rect x="' + (x0 + i * (w + gap)) + '" y="' + y + '" width="' + w + '" height="6" rx="2" fill="' + (i < hp ? col : '#0003') + '" stroke="#0005" stroke-width=".7"/>';
    return out;
  }

  function drawUnit(u, opts) {
    var x = cx(u.x), y = cx(u.y), g = '', enemy = u.team === 'enemy';
    var fill = enemy ? '#e7b2a8' : u.bait ? '#bfe0b9' : '#e6d3a6', stroke = enemy ? '#8c2a20' : '#6b5846';
    g += '<g opacity="' + (opts && opts.ghost ? .35 : 1) + '">';
    g += '<rect x="' + (x - 31) + '" y="' + (y - 31) + '" width="62" height="62" rx="' + (enemy ? 31 : 10) + '" fill="' + fill + '" stroke="' + stroke + '" stroke-width="2.5"' + (opts && opts.ghost ? ' stroke-dasharray="5 4"' : '') + '/>';
    g += T(x, y - 2, u.glyph, 36);
    if (!(opts && opts.ghost)) {
      g += pips(x, y + 22, u.hp, u.max, enemy ? '#b3382c' : '#6b5846');
      if (enemy) { // facing marker
        var d = u.face, fx = x + E.DX[d] * 31, fy = y + E.DY[d] * 31, px = -E.DY[d], py = E.DX[d];
        g += '<polygon points="' + (fx + E.DX[d] * 9) + ',' + (fy + E.DY[d] * 9) + ' ' + (fx + px * 8) + ',' + (fy + py * 8) + ' ' + (fx - px * 8) + ',' + (fy - py * 8) + '" fill="#8c2a20"/>';
      }
      if (u.shield > 0) g += '<circle cx="' + x + '" cy="' + y + '" r="35" fill="none" stroke="#2b8fd0" stroke-width="3.5" stroke-dasharray="' + (u.shield > 1 ? '0' : '7 4') + '"/>' + T(x + 28, y - 28, '🛡️' + (u.shield > 1 ? u.shield : ''), 15);
      if (u.stagger > 0) g += T(x + 26, y - 27, '💤' + (u.stagger > 1 ? u.stagger : ''), 18);
    }
    g += '</g>';
    return g;
  }

  function drawIntent(s, it) {
    var e = s.units.filter(function (u) { return u.id === it.id; })[0], g = '';
    if (!e) return '';
    var dmg = DMG[it.kind];
    it.fp.forEach(function (t, i) {
      g += '<rect x="' + (t.x * C + 3) + '" y="' + (t.y * C + 3) + '" width="' + (C - 6) + '" height="' + (C - 6) + '" rx="8" fill="rgba(200,50,35,' + (t.hit ? .38 : .2) + ')" stroke="#c0392b" stroke-width="' + (t.hit ? 3 : 1.5) + '" stroke-dasharray="' + (t.hit ? '0' : '5 4') + '"/>';
    });
    if (it.fp.length) {
      var last = it.fp[it.fp.length - 1], x1 = cx(e.x), y1 = cx(e.y), x2 = cx(last.x), y2 = cx(last.y);
      if (it.kind === 'lobber') {
        var mx = (x1 + x2) / 2, my = (y1 + y2) / 2 - 30;
        g += '<path d="M' + x1 + ',' + y1 + ' Q' + mx + ',' + my + ' ' + x2 + ',' + y2 + '" fill="none" stroke="#c0392b" stroke-width="3" stroke-dasharray="7 5" marker-end="url(#ah)"/>';
      } else {
        var dx = x2 - x1, dy = y2 - y1, len = Math.sqrt(dx * dx + dy * dy) || 1, sx = x1 + dx / len * 32, sy = y1 + dy / len * 32;
        g += '<line x1="' + sx + '" y1="' + sy + '" x2="' + x2 + '" y2="' + y2 + '" stroke="#c0392b" stroke-width="4" marker-end="url(#ah)" opacity=".9"/>';
      }
      if (last.hit) g += T(x2 + 22, y2 - 24, '−' + dmg, 17, 'font-weight="bold" fill="#8c2a20" stroke="#fff" stroke-width="3" paint-order="stroke"');
    }
    return g;
  }

  function renderBoard() {
    var s = G.frame || G.s, pv = G.preview || null, show = pv ? pv.fc.afterPlayer : s;
    var W = show.w * C, H = show.h * C, g = '';
    svg.setAttribute('viewBox', '0 0 ' + W + ' ' + H);
    g += '<defs><marker id="ah" markerWidth="8" markerHeight="8" refX="6" refY="4" orient="auto"><path d="M0,0 L8,4 L0,8 z" fill="#c0392b"/></marker></defs>';
    var x, y;
    for (y = 0; y < show.h; y++) for (x = 0; x < show.w; x++) {
      g += '<rect x="' + x * C + '" y="' + y * C + '" width="' + C + '" height="' + C + '" fill="' + ((x + y) % 2 ? '#e9dcc0' : '#f1e6cc') + '" stroke="#c9b78e" stroke-width="1"/>';
    }
    show.pits.forEach(function (p) { g += '<rect x="' + (p[0] * C + 4) + '" y="' + (p[1] * C + 4) + '" width="' + (C - 8) + '" height="' + (C - 8) + '" rx="10" fill="#1b1410"/>' + T(cx(p[0]), cx(p[1]) - 3, '🕳️', 32) + T(cx(p[0]), cx(p[1]) + 27, 'CHUTE', 10, 'fill="#bba98a" font-family="sans-serif"'); });
    show.pillars.forEach(function (p) { g += '<rect x="' + (p[0] * C + 10) + '" y="' + (p[1] * C + 10) + '" width="' + (C - 20) + '" height="' + (C - 20) + '" rx="6" fill="#8d8a84" stroke="#5c5a55" stroke-width="3"/>' + T(cx(p[0]), cx(p[1]), '🏛️', 34); });
    show.shelves.forEach(function (h) {
      if (h.hp <= 0) { g += T(cx(h.x), cx(h.y), '🪵', 28, 'opacity=".5"'); return; }
      g += '<rect x="' + (h.x * C + 6) + '" y="' + (h.y * C + 6) + '" width="' + (C - 12) + '" height="' + (C - 12) + '" rx="6" fill="#a9c9a0" stroke="#2f6f4f" stroke-width="3"/>' + T(cx(h.x), cx(h.y) - 3, '📚', 38);
      g += pips(cx(h.x), h.y * C + C - 17, h.hp, h.max, '#2f6f4f');
      if (h.shield > 0) g += '<rect x="' + (h.x * C + 3) + '" y="' + (h.y * C + 3) + '" width="' + (C - 6) + '" height="' + (C - 6) + '" rx="9" fill="none" stroke="#2b8fd0" stroke-width="3.5"/>' + T(cx(h.x) + 28, cx(h.y) - 28, '🛡️' + (h.shield > 1 ? h.shield : ''), 15);
    });
    show.spawns.forEach(function (sp) {
      g += '<circle cx="' + cx(sp.x) + '" cy="' + cx(sp.y) + '" r="30" fill="none" stroke="#7a2e8c" stroke-width="3" stroke-dasharray="4 5"/>' +
        T(cx(sp.x), cx(sp.y) - 2, E.ENEMIES[sp.t].glyph, 28, 'opacity=".45"') + T(cx(sp.x), sp.y * C + 13, 'arrives end of turn ' + sp.turn, 10, 'fill="#7a2e8c" font-family="sans-serif"');
    });
    // intents (hidden during the enemy animation)
    var its = G.frame ? [] : E.intents(show);
    its.forEach(function (it) { g += drawIntent(show, it); });
    // ghosts of where units were (preview)
    if (pv) {
      G.s.units.forEach(function (u0) {
        var u1 = show.units.filter(function (u) { return u.id === u0.id; })[0];
        if (!u1) { g += drawUnit(u0, { ghost: true }) + T(cx(u0.x), cx(u0.y), '✖', 44, 'fill="#b3382c" stroke="#fff" stroke-width="3" paint-order="stroke"'); }
        else if (u1.x !== u0.x || u1.y !== u0.y) {
          g += drawUnit(u0, { ghost: true });
          g += '<line x1="' + cx(u0.x) + '" y1="' + cx(u0.y) + '" x2="' + cx(u1.x) + '" y2="' + cx(u1.y) + '" stroke="#2b6d9a" stroke-width="4" stroke-dasharray="3 5" marker-end="url(#ah2)" opacity=".8"/>';
        }
      });
    }
    // units
    show.units.forEach(function (u) { g += drawUnit(u); });
    // order badges
    its.forEach(function (it, i) {
      var e = show.units.filter(function (u) { return u.id === it.id; })[0]; if (!e) return;
      g += '<circle cx="' + (e.x * C + 14) + '" cy="' + (e.y * C + 14) + '" r="10" fill="#8c2a20" stroke="#fff" stroke-width="2"/>' + T(e.x * C + 14, e.y * C + 14.5, String(it.order), 13, 'fill="#fff" font-family="sans-serif" font-weight="bold"');
    });
    // preview outcomes after the enemy phase
    if (pv) {
      var fin = pv.fc.final;
      show.shelves.forEach(function (h, i) {
        var f = fin.shelves[i]; if (!f || h.hp <= 0) return;
        if (f.hp < h.hp || (h.shield > 0 && f.shield < h.shield && f.hp === h.hp)) {
          if (f.hp <= 0) g += T(cx(h.x), cx(h.y), '✖', 58, 'fill="#b3382c" stroke="#fff" stroke-width="4" paint-order="stroke"');
          else if (f.hp < h.hp) g += T(cx(h.x) + 22, cx(h.y) - 24, '−' + (h.hp - f.hp), 20, 'font-weight="bold" fill="#b3382c" stroke="#fff" stroke-width="3" paint-order="stroke"');
          else g += T(cx(h.x) + 22, cx(h.y) - 24, '🛡️✓', 16);
        }
      });
      show.units.forEach(function (u) {
        var f = fin.units.filter(function (q) { return q.id === u.id; })[0];
        if (!f) g += T(cx(u.x), cx(u.y), '☠', 40, 'fill="#222" stroke="#fff" stroke-width="3" paint-order="stroke"');
        else if (f.hp < u.hp) g += T(cx(u.x) - 22, cx(u.y) - 24, '−' + (u.hp - f.hp), 18, 'font-weight="bold" fill="#8c2a20" stroke="#fff" stroke-width="3" paint-order="stroke"');
      });
    }
    // targeting overlays
    if (!G.anim && G.s.status === 'play' && !pv) { /* keep clean */ }
    var en = entry();
    if (en && !G.anim && G.s.status === 'play') {
      if (!G.sel) {
        var seen = {};
        allOpts().forEach(function (o) {
          [[o.x, o.y], o.x2 !== undefined ? [o.x2, o.y2] : null].forEach(function (p) {
            if (!p || seen[p[0] + ',' + p[1]]) return; seen[p[0] + ',' + p[1]] = 1;
            g += '<rect x="' + (p[0] * C + 2) + '" y="' + (p[1] * C + 2) + '" width="' + (C - 4) + '" height="' + (C - 4) + '" rx="10" fill="rgba(47,111,79,.12)" stroke="#2f6f4f" stroke-width="3" stroke-dasharray="8 5"><animate attributeName="stroke-dashoffset" from="0" to="26" dur="1.4s" repeatCount="indefinite"/></rect>';
          });
        });
      } else {
        g += '<rect x="' + (G.sel.x * C + 1) + '" y="' + (G.sel.y * C + 1) + '" width="' + (C - 2) + '" height="' + (C - 2) + '" rx="10" fill="none" stroke="#2b6d9a" stroke-width="5"/>';
        var cs = optsAt(G.sel.x, G.sel.y);
        cs.forEach(function (o) {
          if (o.dir !== undefined) {
            var nx = G.sel.x + E.DX[o.dir], ny = G.sel.y + E.DY[o.dir];
            g += '<rect x="' + (nx * C + 4) + '" y="' + (ny * C + 4) + '" width="' + (C - 8) + '" height="' + (C - 8) + '" rx="10" fill="rgba(43,109,154,.18)" stroke="#2b6d9a" stroke-width="2.5"/>' + T(cx(nx), cx(ny), E.DIRCH[o.dir], 46, 'fill="#2b6d9a" font-family="sans-serif" font-weight="bold"');
          } else if (o.x2 !== undefined) {
            var px = o.x === G.sel.x && o.y === G.sel.y ? o.x2 : o.x, py = o.x === G.sel.x && o.y === G.sel.y ? o.y2 : o.y;
            g += '<rect x="' + (px * C + 2) + '" y="' + (py * C + 2) + '" width="' + (C - 4) + '" height="' + (C - 4) + '" rx="10" fill="rgba(43,109,154,.15)" stroke="#2b6d9a" stroke-width="3" stroke-dasharray="8 5"/>';
          }
        });
      }
    }
    // hover cell
    if (G.hoverCell && !G.anim) g += '<rect x="' + (G.hoverCell[0] * C) + '" y="' + (G.hoverCell[1] * C) + '" width="' + C + '" height="' + C + '" fill="rgba(255,255,255,.12)" pointer-events="none"/>';
    // coordinate labels
    for (x = 0; x < show.w; x++) g += T(cx(x), show.h * C - 5, x, 9, 'fill="#8a7a5c" font-family="sans-serif"');
    for (y = 0; y < show.h; y++) g += T(7, cx(y), y, 9, 'fill="#8a7a5c" font-family="sans-serif"');
    g = g.replace('</defs>', '<marker id="ah2" markerWidth="8" markerHeight="8" refX="6" refY="4" orient="auto"><path d="M0,0 L8,4 L0,8 z" fill="#2b6d9a"/></marker></defs>');
    svg.innerHTML = g;
  }

  // ------------------------------------------------------------------ side panels
  function renderStats() {
    var s = G.frame || G.s, sh = s.shelves.filter(function (h) { return h.hp > 0; }).length;
    var foes = s.units.filter(function (u) { return u.team === 'enemy'; }).length;
    $('stats').innerHTML = '<span>Turn <b>' + Math.min(s.turn, s.maxTurns) + '</b> of ' + s.maxTurns + '</span>' +
      '<span class="' + (s.lost ? 'bad' : '') + '">Shelves lost <b>' + s.lost + '</b> (allowed ' + s.allowLoss + ')</span>' +
      '<span>Shelves standing <b>' + sh + '</b></span><span>Enemies <b>' + foes + '</b>' + (s.spawns.length ? ' +' + s.spawns.length + ' arriving' : '') + '</span>';
  }
  function renderLegend() {
    var s = G.s, kinds = {}, h = '';
    s.units.concat(s.spawns).forEach(function (u) { if (u.t && E.ENEMIES[u.t]) kinds[u.t] = 1; });
    Object.keys(kinds).forEach(function (k) { var d = E.ENEMIES[k]; h += '<div><b>' + d.glyph + ' ' + d.name + '</b> (HP ' + d.hp + '): ' + d.text + '</div>'; });
    h += '<div style="margin-top:4px"><span class="k">🟥 red tiles = what will be hit</span> <span class="k">① numbers = the order enemies act</span> <span class="k">▶ dark corner = facing</span></div>' +
      '<div>Shoving into a unit, shelf or pillar hurts the shoved unit and the thing it hits (1 each). Shoving off the board does nothing. Shoving into 🕳️ removes the unit.</div>' +
      '<div>No dice. Hover any target to see the exact result, including the enemy turn that follows.</div>';
    $('legend').innerHTML = h;
  }
  function usedCounts() { var m = {}; G.buffer.split('').forEach(function (c) { m[c] = (m[c] || 0) + 1; }); return m; }
  function renderRack() {
    var used = usedCounts(), h = '';
    G.s.rack.forEach(function (c, i) {
      var isUsed = used[c] > 0; if (isUsed) used[c]--;
      h += '<div class="tile' + (isUsed ? ' used' : '') + '" data-c="' + c + '">' + c + '</div>';
    });
    $('rack').innerHTML = h || '<i style="color:var(--ink2)">No letters left.</i>';
    var d = G.s.draws[G.s.turn + 1];
    $('incoming').innerHTML = d && G.s.turn < G.s.maxTurns ? ' · next turn you gain: ' + d.split('').map(function (c) { return '<span class="tile incoming" style="display:inline-flex;width:24px;height:26px;font-size:14px">' + c + '</span>'; }).join('') : '';
    var b = $('buffer'); b.className = 'tiles' + (G.buffer ? '' : ' empty');
    b.innerHTML = G.buffer.split('').map(function (c, i) { return '<div class="tile" data-i="' + i + '">' + c + '</div>'; }).join('');
  }
  function renderCard() {
    var c = $('card'), cb = $('choicebar'), en = Lex.lookup(G.buffer), V = Lex.VERBS;
    cb.innerHTML = '';
    if (G.s.status !== 'play') { c.className = 'wordcard'; c.innerHTML = ''; return; }
    if (!G.buffer) { c.className = 'wordcard'; c.innerHTML = '<span style="color:var(--ink2)">The word you spell becomes a verb. Its meaning picks the verb; its length picks how strong. Not in the Lexicon = nothing happens, so you will always see the verb before you commit.</span>'; return; }
    if (!en) { c.className = 'wordcard bad'; c.innerHTML = '<span class="big">' + esc(G.buffer) + '</span> is not in the Lexicon. <span style="color:var(--ink2)">(Only listed words do anything.)</span>'; return; }
    if (!Lex.canSpell(G.s.rack, en.w)) { c.className = 'wordcard bad'; c.innerHTML = '<span class="big">' + en.w + '</span> needs letters you do not have.'; return; }
    var v = V[en.verb], opts = allOpts();
    c.className = 'wordcard ok';
    var prompt;
    if (!opts.length) prompt = '<b style="color:var(--red)">No legal target for this verb right now.</b>';
    else if (!G.sel) prompt = en.verb === 'place' || en.verb === 'bait' ? 'Click an empty tile.' : en.verb === 'swap' ? 'Click the first unit to swap.' : isSimple(optsAt(opts[0].x, opts[0].y)) && opts.every(function (o) { return o.dir === undefined && o.rot === undefined; }) ? 'Click a highlighted target.' : 'Click a highlighted unit.';
    else if (en.verb === 'swap') prompt = 'Click the second unit.';
    else if (opts[0].rot !== undefined) prompt = 'Choose which way to turn.';
    else prompt = 'Click the tile in the direction you want, or use the buttons.';
    c.innerHTML = '<span class="big">' + v.icon + ' ' + en.w + '</span><span class="tag">' + v.name + (en.verb === 'slide' ? '' : ' ' + en.n) + '</span><div>' + esc(v.text(en.n)) + '</div><div style="color:var(--blue);margin-top:3px">' + prompt + '</div>';
    if (G.sel && en.verb !== 'swap') {
      var cs = optsAt(G.sel.x, G.sel.y);
      cs.forEach(function (o, i) {
        var lbl = o.dir !== undefined ? E.DIRCH[o.dir] + ' ' + ['north', 'east', 'south', 'west'][o.dir] : o.rot === 1 ? '↻ clockwise' : '↺ anticlockwise';
        var b = document.createElement('button'); b.textContent = lbl; b.dataset.i = i;
        b.onmouseenter = function () { setPreview(o); }; b.onmouseleave = function () { setPreview(null); };
        b.onclick = function () { commit(o); };
        cb.appendChild(b);
      });
    }
  }
  function verdict(fin, s0) {
    if (fin.status === 'lost') return '<div class="line badl">✖ This loses: ' + fin.lost + (fin.lost === 1 ? ' shelf' : ' shelves') + ' destroyed (allowed ' + fin.allowLoss + ').</div>';
    if (fin.status === 'won') return '<div class="line good">✓ This wins the round.</div>';
    var lostNow = fin.lost - s0.lost, foes = fin.units.filter(function (u) { return u.team === 'enemy'; }).length;
    return '<div class="line ' + (lostNow ? 'badl' : 'good') + '">' + (lostNow ? '⚠ Shelves lost this turn: ' + lostNow : '✓ No shelf lost this turn') + ' · enemies left: ' + foes + '</div>';
  }
  function renderForecast() {
    var f = $('forecast'), h = '';
    if (G.anim) { f.className = 'panel'; f.innerHTML = '<h3>Enemy turn</h3><div class="line">' + esc(G.animMsg) + '</div>'; return; }
    if (G.s.status !== 'play') { f.className = 'panel'; f.innerHTML = ''; return; }
    var fc, title;
    if (G.preview) {
      fc = G.preview.fc; f.className = 'panel preview';
      h += '<h3>Forecast · exactly what will happen</h3><div class="sub">Your word</div>' + fc.playerMsgs.map(function (m) { return '<div class="line">' + esc(m) + '</div>'; }).join('');
    } else {
      fc = E.forecast(G.s, null, null); f.className = 'panel';
      h += '<h3>Forecast · if you end the turn with no word</h3>';
    }
    h += '<div class="sub">Then the enemies act</div>' + (fc.enemyMsgs.length ? fc.enemyMsgs.map(function (m, i) { return '<div class="line' + (/DESTROYED|falls|destroyed/.test(m) ? ' dim' : '') + '">' + esc(m) + '</div>'; }).join('') : '<div class="line dim">No enemies.</div>');
    h += verdict(fc.final, G.s);
    f.innerHTML = h;
  }
  function renderLex() {
    var only = $('onlySpell').checked, h = '', V = Lex.VERBS;
    Object.keys(Lex.GROUPS).forEach(function (verb) {
      var words = Lex.GROUPS[verb].split(' '), chips = '';
      words.forEach(function (w) {
        var ok = Lex.canSpell(G.s.rack, w);
        if (only && !ok) return;
        chips += '<span class="chip' + (ok ? '' : ' no') + '" data-w="' + w + '">' + w + ' <small>' + (verb === 'slide' ? '∞' : Lex.WORDS[w].n) + '</small></span>';
      });
      if (!chips) return;
      h += '<div class="lexgroup"><div class="lg">' + V[verb].icon + ' <b>' + V[verb].name + '</b> · ' + esc(V[verb].text(1).replace(/ 1 tiles?/, ' N tiles').replace(/ 1 (hits?|turns?)/, ' N $1').replace(/^(.*) 1 HP/, '$1 N HP')) + '</div>' + chips + '</div>';
    });
    $('lex').innerHTML = h || '<i style="color:var(--ink2)">No listed word can be spelled from these letters.</i>';
  }
  function renderTabs() {
    $('tabs').innerHTML = '';
    SC.forEach(function (sc, i) {
      var b = document.createElement('button'); b.textContent = sc.title; b.className = (i === G.idx ? 'on ' : '') + (G.done[sc.id] ? 'done' : '');
      b.onclick = function () { load(i); }; $('tabs').appendChild(b);
    });
  }
  function renderBrief() { $('brief').innerHTML = '<h2>' + esc(G.sc.title) + '</h2><p>' + esc(G.sc.brief) + '</p>'; }
  function renderOverlay() {
    var o = $('overlay'), s = G.s;
    if (G.anim || s.status === 'play') { o.className = ''; o.innerHTML = ''; return; }
    o.className = 'show';
    var next = G.idx + 1 < SC.length;
    if (s.status === 'won') {
      o.innerHTML = '<h2>📚 The stacks are safe</h2><div>' + (s.lost ? s.lost + ' shelf lost, within the allowance. ' : 'Not a single shelf lost. ') + 'Solved in ' + (G.hist.length) + ' turn' + (G.hist.length === 1 ? '' : 's') + '.</div><div class="btnrow">' + (next ? '<button class="b" id="oNext">Next puzzle</button>' : '') + '<button class="b alt" id="oUndo">Undo last turn</button><button class="b alt" id="oRe">Replay</button></div>';
    } else {
      o.innerHTML = '<h2>🪵 A shelf has fallen</h2><div>Too many shelves lost. Undo the last turn and try another word.</div><div class="btnrow"><button class="b" id="oUndo">Undo last turn</button><button class="b alt" id="oRe">Restart</button></div>';
    }
    if ($('oNext')) $('oNext').onclick = function () { load(G.idx + 1); };
    if ($('oUndo')) $('oUndo').onclick = undo;
    if ($('oRe')) $('oRe').onclick = function () { load(G.idx); };
  }
  function renderSolver() {
    var el = $('hint');
    if (G.hint === 0) el.textContent = '';
    if ($('solverOn').checked && G.s.status === 'play') {
      setTimeout(function () {
        var r = SOLVER.solve(G.s, { cap: 1e6 });
        var tag = r.lines > 0 ? '✓ still winnable (' + (r.lines >= 1e6 ? '1M+' : r.lines) + ' winning lines)' : '✗ dead end: undo';
        if (G.hint === 0) el.textContent = tag;
      }, 20);
    }
  }
  function renderAll() { renderBoard(); renderStats(); renderRack(); renderCard(); renderForecast(); renderLex(); renderOverlay(); }

  // ------------------------------------------------------------------ actions
  function setPreview(ch) {
    if (G.anim) return;
    var en = entry();
    if (!ch || !en) { if (G.preview) { G.preview = null; renderBoard(); renderForecast(); } return; }
    if (G.preview && sameChoice(G.preview.ch, ch)) return;
    G.preview = { ch: ch, fc: E.forecast(G.s, en.w, ch) };
    renderBoard(); renderForecast();
  }
  function setBuffer(b) {
    G.buffer = b; G.sel = null; G.preview = null; G.hint = G.hint; renderBoard(); renderRack(); renderCard(); renderForecast(); renderLex();
  }
  function addLetter(c) {
    if (G.anim || G.s.status !== 'play') return;
    var have = G.s.rack.filter(function (q) { return q === c; }).length, used = G.buffer.split('').filter(function (q) { return q === c; }).length;
    if (used < have) setBuffer(G.buffer + c);
  }
  function back() {
    if (G.sel) { G.sel = null; G.preview = null; renderBoard(); renderCard(); renderForecast(); }
    else if (G.buffer) setBuffer('');
  }
  function commit(ch) {
    var en = entry(); if (!en || G.anim || G.s.status !== 'play') return;
    runTurn(en.w, ch);
  }
  function pass() { if (!G.anim && G.s.status === 'play') runTurn(null, null); }
  function runTurn(word, ch) {
    var rec = [], s0 = G.s;
    var res = E.playTurn(s0, word, ch, rec);
    var fc = E.forecast(s0, word, ch);
    G.hist.push(s0); G.buffer = ''; G.sel = null; G.preview = null; G.hint = 0; G.hintLine = null; $('hint').textContent = '';
    var frames = [{ msg: 'You: ' + res.playerMsgs.join(' '), state: fc.afterPlayer }].concat(rec);
    $('log').innerHTML = '<div><b>You</b></div>' + res.playerMsgs.map(function (m) { return '<div>' + esc(m) + '</div>'; }).join('') + (res.enemyMsgs.length ? '<div style="margin-top:4px"><b>Enemies</b></div>' + res.enemyMsgs.map(function (m) { return '<div>' + esc(m) + '</div>'; }).join('') : '');
    G.anim = true; var i = 0;
    (function step() {
      if (i >= frames.length) {
        G.anim = false; G.frame = null; G.s = res.state;
        if (G.s.status === 'won') { G.done[G.sc.id] = true; try { localStorage.setItem('reshelve-done', JSON.stringify(G.done)); } catch (e) {} renderTabs(); }
        renderAll(); renderSolver(); return;
      }
      G.frame = frames[i].state; G.animMsg = frames[i].msg; i++;
      G.frame.status = 'play';
      renderBoard(); renderStats(); renderForecast(); renderRack();
      setTimeout(step, 720);
    })();
    renderCard();
  }
  function undo() {
    if (G.anim || !G.hist.length) return;
    G.s = G.hist.pop(); G.buffer = ''; G.sel = null; G.preview = null; G.hint = 0; $('hint').textContent = '';
    $('log').textContent = 'Turn undone.'; renderAll(); renderSolver();
  }
  function load(i) {
    G.idx = i; G.sc = SC[i]; G.s = E.build(G.sc); G.hist = []; G.buffer = ''; G.sel = null; G.preview = null; G.frame = null; G.anim = false; G.hint = 0;
    $('hint').textContent = ''; $('log').textContent = 'Nothing has happened yet.';
    renderTabs(); renderBrief(); renderLegend(); renderAll(); renderSolver();
  }
  function hint() {
    if (G.anim || G.s.status !== 'play') return;
    var r = SOLVER.solve(G.s, { cap: 1e6 });
    if (!r.best) { $('hint').textContent = 'No winning line from here. Undo a turn.'; return; }
    var m = r.best[0]; G.hint = Math.min(3, G.hint + 1);
    if (!m.word) { $('hint').textContent = 'Hint: you can afford to wait this turn.'; return; }
    var en = Lex.lookup(m.word), v = Lex.VERBS[en.verb];
    var t = G.hint === 1 ? 'Try a ' + v.name + ' word (' + en.w.length + ' letters).' : G.hint === 2 ? 'Try ' + en.w + '.' :
      'Try ' + en.w + ' on (' + m.ch.x + ',' + m.ch.y + ')' + (m.ch.dir !== undefined ? ' toward ' + E.DIRCH[m.ch.dir] : m.ch.rot ? (m.ch.rot === 1 ? ' clockwise' : ' anticlockwise') : m.ch.x2 !== undefined ? ' and (' + m.ch.x2 + ',' + m.ch.y2 + ')' : '') + '.';
    $('hint').textContent = t + (G.hint < 3 ? ' (press Hint again for more)' : '');
  }

  // ------------------------------------------------------------------ events
  function cellFromEvent(ev) {
    var r = svg.getBoundingClientRect(), x = Math.floor((ev.clientX - r.left) / r.width * G.s.w), y = Math.floor((ev.clientY - r.top) / r.height * G.s.h);
    return x >= 0 && y >= 0 && x < G.s.w && y < G.s.h ? [x, y] : null;
  }
  svg.addEventListener('mousemove', function (ev) {
    if (G.anim) return;
    var c = cellFromEvent(ev), prev = G.hoverCell; G.hoverCell = c;
    if (!c) { setPreview(null); return; }
    var ch = choiceAtCell(c[0], c[1]);
    if (ch) setPreview(ch); else if (G.preview) setPreview(null);
    if (!prev || prev[0] !== c[0] || prev[1] !== c[1]) { if (!G.preview) renderBoard(); }
  });
  svg.addEventListener('mouseleave', function () { G.hoverCell = null; setPreview(null); renderBoard(); });
  svg.addEventListener('click', function (ev) {
    if (G.anim || G.s.status !== 'play') return;
    var c = cellFromEvent(ev); if (!c) return;
    var en = entry(); if (!en) return;
    var ch = choiceAtCell(c[0], c[1]);
    if (ch) { commit(ch); return; }
    var cs = optsAt(c[0], c[1]);
    if (cs.length) { G.sel = { x: c[0], y: c[1] }; G.preview = null; renderBoard(); renderCard(); renderForecast(); }
    else if (G.sel) { G.sel = null; G.preview = null; renderBoard(); renderCard(); renderForecast(); }
  });
  svg.addEventListener('contextmenu', function (ev) { ev.preventDefault(); back(); });
  $('rack').addEventListener('click', function (ev) { var t = ev.target.closest('.tile'); if (t && !t.classList.contains('used')) addLetter(t.dataset.c); });
  $('buffer').addEventListener('click', function (ev) { var t = ev.target.closest('.tile'); if (t) setBuffer(G.buffer.slice(0, +t.dataset.i) + G.buffer.slice(+t.dataset.i + 1)); });
  $('lex').addEventListener('click', function (ev) { var c = ev.target.closest('.chip'); if (c && !c.classList.contains('no') && !G.anim) setBuffer(c.dataset.w); });
  $('onlySpell').onchange = renderLex;
  $('solverOn').onchange = function () { $('hint').textContent = ''; renderSolver(); };
  $('bClear').onclick = function () { setBuffer(''); };
  $('bPass').onclick = pass;
  $('bUndo').onclick = undo;
  $('bRestart').onclick = function () { load(G.idx); };
  $('bHint').onclick = hint;
  document.addEventListener('keydown', function (ev) {
    if (ev.ctrlKey || ev.metaKey || ev.altKey) { if ((ev.key === 'z' || ev.key === 'Z') && !ev.altKey) { ev.preventDefault(); undo(); } return; }
    if (ev.key === 'Escape') back();
    else if (ev.key === 'Backspace') { ev.preventDefault(); setBuffer(G.buffer.slice(0, -1)); }
    else if (ev.key === ' ') { ev.preventDefault(); pass(); }
    else if (/^[a-zA-Z]$/.test(ev.key)) addLetter(ev.key.toUpperCase());
  });

  window.__game = G; window.__load = load; window.__setBuffer = setBuffer;
  var start = +(new URLSearchParams(location.search).get('s') || 0);
  load(start >= 0 && start < SC.length ? start : 0);
})();
