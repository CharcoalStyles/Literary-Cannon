/* Deterministic rules engine for the word-verb tactics puzzle.
 * No randomness anywhere. Every function is pure over a plain-JSON state, so the UI can
 * preview any action (and the whole enemy phase after it) exactly, and a solver can search it.
 */
(function (root) {
  var Lex = (typeof require === 'function' && typeof module !== 'undefined') ? require('./lexicon.js') : root.Lexicon;

  var DX = [0, 1, 0, -1], DY = [-1, 0, 1, 0];          // 0=N 1=E 2=S 3=W
  var DIRCH = ['↑', '→', '↓', '←'];

  var ENEMIES = {
    worm: { name: 'Bookworm',      glyph: '🐛', hp: 2, kind: 'nibbler',
            text: 'Bites the tile it faces for 1. Crawls one step toward the nearest shelf or bait.' },
    boar: { name: 'Hardback Boar', glyph: '🐗', hp: 3, kind: 'charger',
            text: 'Charges up to 3 tiles along its facing. The first thing in the way takes 2. Lines itself up with its target.' },
    blot: { name: 'Inkblot',       glyph: '🦑', hp: 2, kind: 'lobber',
            text: 'Lobs ink at the exact tile shown (over anything in between) for 1. Scoots to line up with its target.' }
  };

  function clone(s) { return JSON.parse(JSON.stringify(s)); }
  function inb(s, x, y) { return x >= 0 && y >= 0 && x < s.w && y < s.h; }
  function isPit(s, x, y) { return s.pits.some(function (p) { return p[0] === x && p[1] === y; }); }
  function isPillar(s, x, y) { return s.pillars.some(function (p) { return p[0] === x && p[1] === y; }); }
  function unitAt(s, x, y) { for (var i = 0; i < s.units.length; i++) if (s.units[i].x === x && s.units[i].y === y) return s.units[i]; return null; }
  function shelfAt(s, x, y) { for (var i = 0; i < s.shelves.length; i++) { var h = s.shelves[i]; if (h.hp > 0 && h.x === x && h.y === y) return h; } return null; }
  function spawnAt(s, x, y) { for (var i = 0; i < s.spawns.length; i++) if (s.spawns[i].x === x && s.spawns[i].y === y) return s.spawns[i]; return null; }
  // anything that stops movement
  function blocker(s, x, y) {
    var u = unitAt(s, x, y); if (u) return { kind: 'unit', o: u };
    var h = shelfAt(s, x, y); if (h) return { kind: 'shelf', o: h };
    if (isPillar(s, x, y)) return { kind: 'pillar', o: null };
    return null;
  }
  function free(s, x, y) { return inb(s, x, y) && !blocker(s, x, y) && !isPit(s, x, y); }
  function nameOf(b) { return b.kind === 'unit' ? b.o.name : b.kind === 'shelf' ? 'Shelf' : 'Pillar'; }
  function wordCount(s) { return s.units.filter(function (u) { return u.team === 'enemy'; }).length; }

  // ---------------------------------------------------------------- state construction
  function build(sc) {
    var s = {
      id: sc.id, w: sc.w, h: sc.h, turn: 1, maxTurns: sc.maxTurns, allowLoss: sc.allowLoss || 0,
      shelves: [], pits: [], pillars: [], units: [], spawns: [], lost: 0, nextId: 1,
      rack: sc.rack.split('').sort(), draws: sc.draws || {}, status: 'play', log: []
    };
    var faces = sc.faces || {};
    sc.map.forEach(function (row, y) {
      for (var x = 0; x < row.length; x++) {
        var c = row[x];
        if (c === 'S') s.shelves.push({ x: x, y: y, hp: 1, max: 1, shield: 0 });
        else if (c === 'D') s.shelves.push({ x: x, y: y, hp: 2, max: 2, shield: 0 });
        else if (c === 'o') s.pits.push([x, y]);
        else if (c === 'P') s.pillars.push([x, y]);
        else if (c === 'x') s.units.push(makeProp(s, x, y, 'CRATE', 2, null));
        else if (ENEMIES[{ w: 'worm', b: 'boar', i: 'blot' }[c]]) {
          var e = makeEnemy(s, { w: 'worm', b: 'boar', i: 'blot' }[c], x, y);
          if (faces[x + ',' + y] !== undefined) e.face = faces[x + ',' + y];
          e._fixed = faces[x + ',' + y] !== undefined;
          s.units.push(e);
        }
      }
    });
    (sc.spawns || []).forEach(function (sp) { s.spawns.push({ turn: sp.turn, x: sp.x, y: sp.y, t: sp.t, face: sp.face }); });
    s.units.forEach(function (u) { if (u.team === 'enemy') { if (!u._fixed) reaim(s, u, true); delete u._fixed; } });
    return s;
  }
  function makeEnemy(s, t, x, y) {
    var d = ENEMIES[t];
    return { id: s.nextId++, team: 'enemy', t: t, name: d.name, glyph: d.glyph, x: x, y: y, hp: d.hp, max: d.hp, face: 2, reach: 1, shield: 0, stagger: 0 };
  }
  function makeProp(s, x, y, word, hp, glyph, bait) {
    return { id: s.nextId++, team: 'prop', t: 'prop', name: bait ? 'Bait (' + word.toLowerCase() + ')' : 'Prop (' + word.toLowerCase() + ')', glyph: glyph || '📦',
      x: x, y: y, hp: hp, max: hp, shield: 0, bait: !!bait };
  }

  // ---------------------------------------------------------------- damage + displacement
  function damage(s, tgt, n, msgs, why) {
    var o = tgt.o;
    if (tgt.kind === 'pillar') { msgs.push(why + ': the Pillar does not care.'); return; }
    var nm = nameOf(tgt);
    if (o.shield > 0) { o.shield--; msgs.push(why + ': ' + nm + "'s shield absorbs it."); return; }
    o.hp -= n;
    if (o.hp <= 0) {
      if (tgt.kind === 'unit') { s.units.splice(s.units.indexOf(o), 1); msgs.push(why + ': ' + nm + ' is destroyed.'); }
      else { s.lost++; msgs.push(why + ': ' + nm + ' at (' + o.x + ',' + o.y + ') is DESTROYED.'); }
    } else msgs.push(why + ': ' + nm + ' takes ' + n + ' (' + o.hp + ' left).');
  }

  function pushUnit(s, u, dir, dist, msgs) {
    var moved = 0;
    for (var i = 0; i < dist; i++) {
      var nx = u.x + DX[dir], ny = u.y + DY[dir];
      if (!inb(s, nx, ny)) { if (moved === 0 && i === 0) msgs.push(u.name + ' is already at the edge.'); return moved; }
      var b = blocker(s, nx, ny);
      if (b) {
        msgs.push(u.name + ' slams into ' + nameOf(b) + '!');
        damage(s, { kind: 'unit', o: u }, 1, msgs, 'Collision');
        damage(s, b, 1, msgs, 'Collision');
        return moved;
      }
      u.x = nx; u.y = ny; moved++;
      if (isPit(s, nx, ny)) {
        s.units.splice(s.units.indexOf(u), 1);
        msgs.push(u.name + ' falls down the book chute!');
        return moved;
      }
    }
    return moved;
  }

  // ---------------------------------------------------------------- enemy brains
  function attractors(s) {
    var l = [];
    s.shelves.forEach(function (h) { if (h.hp > 0) l.push({ x: h.x, y: h.y, bait: false }); });
    s.units.forEach(function (u) { if (u.bait) l.push({ x: u.x, y: u.y, bait: true }); });
    return l;
  }
  function nearest(s, e) {
    var best = null, bd = 1e9;
    attractors(s).forEach(function (a) {
      var d = Math.abs(a.x - e.x) + Math.abs(a.y - e.y);
      if (d < bd || (d === bd && best && ((a.bait && !best.bait) || (a.bait === best.bait && (a.y < best.y || (a.y === best.y && a.x < best.x)))))) { best = a; bd = d; }
    });
    return best;
  }
  function faceToward(e, t) {
    var dx = t.x - e.x, dy = t.y - e.y;
    if (dy !== 0 && Math.abs(dy) >= Math.abs(dx)) e.face = dy > 0 ? 2 : 0; else e.face = dx > 0 ? 1 : 3;
  }
  function tryStep(s, e, axis, sign) {
    var nx = e.x + (axis === 'x' ? sign : 0), ny = e.y + (axis === 'y' ? sign : 0);
    if (free(s, nx, ny)) { e.x = nx; e.y = ny; return true; }
    return false;
  }
  // Pick the enemy's next facing (and for crawlers/alignment-types, one step of movement).
  function reaim(s, e, noMove) {
    var t = nearest(s, e); if (!t) return;
    var kind = ENEMIES[e.t].kind, dx = t.x - e.x, dy = t.y - e.y;
    if (!noMove) {
      if (kind === 'nibbler') {
        if (Math.abs(dx) + Math.abs(dy) > 1) {
          var order = Math.abs(dy) >= Math.abs(dx) ? ['y', 'x'] : ['x', 'y'];
          for (var i = 0; i < 2; i++) {
            var ax = order[i], d = ax === 'x' ? dx : dy;
            if (d !== 0 && tryStep(s, e, ax, d > 0 ? 1 : -1)) break;
          }
        }
      } else if (dx !== 0 && dy !== 0) {
        // line up: step along the axis with the smaller offset
        var ax2 = Math.abs(dx) < Math.abs(dy) ? 'x' : (Math.abs(dy) < Math.abs(dx) ? 'y' : 'x');
        var d2 = ax2 === 'x' ? dx : dy;
        tryStep(s, e, ax2, d2 > 0 ? 1 : -1);
      }
    }
    faceToward(e, t);
    dx = t.x - e.x; dy = t.y - e.y;
    if (kind === 'lobber') e.reach = Math.max(1, Math.min(6, e.face % 2 === 0 ? Math.abs(dy) : Math.abs(dx)));
  }

  // Tiles an enemy will touch if it acts now, in order. Used for telegraphs AND for resolution.
  function footprint(s, e) {
    var kind = ENEMIES[e.t].kind, tiles = [], x = e.x, y = e.y;
    if (kind === 'nibbler') {
      tiles.push({ x: x + DX[e.face], y: y + DY[e.face], hit: true });
    } else if (kind === 'charger') {
      for (var i = 1; i <= 3; i++) {
        var nx = x + DX[e.face] * i, ny = y + DY[e.face] * i;
        if (!inb(s, nx, ny)) break;
        var b = blocker(s, nx, ny);
        if (b) { tiles.push({ x: nx, y: ny, hit: true }); break; }
        if (isPit(s, nx, ny)) break;
        tiles.push({ x: nx, y: ny, hit: false });
      }
    } else {
      tiles.push({ x: x + DX[e.face] * e.reach, y: y + DY[e.face] * e.reach, hit: true });
    }
    return tiles.filter(function (t) { return inb(s, t.x, t.y); });
  }

  function enemyAct(s, e, msgs) {
    var kind = ENEMIES[e.t].kind, fp = footprint(s, e);
    if (kind === 'charger') {
      var last = null;
      fp.forEach(function (t) { if (!t.hit) last = t; });
      if (last) { e.x = last.x; e.y = last.y; }
      var hit = fp.filter(function (t) { return t.hit; })[0];
      if (hit) {
        var b = blocker(s, hit.x, hit.y);
        if (b) { msgs.push(e.name + ' charges into ' + nameOf(b) + '.'); damage(s, b, 2, msgs, 'Charge'); }
      } else if (last) msgs.push(e.name + ' charges and hits nothing.');
      else msgs.push(e.name + ' has no room to charge.');
    } else if (fp[0]) {
      var b2 = blocker(s, fp[0].x, fp[0].y);
      if (b2) { msgs.push(e.name + (kind === 'nibbler' ? ' bites ' : ' lobs ink at ') + nameOf(b2) + '.'); damage(s, b2, 1, msgs, kind === 'nibbler' ? 'Bite' : 'Ink'); }
      else msgs.push(e.name + (kind === 'nibbler' ? ' snaps at empty air.' : ' splats ink on an empty tile.'));
    } else msgs.push(e.name + ' attacks the void beyond the room.');
  }

  function enemies(s) {
    return s.units.filter(function (u) { return u.team === 'enemy'; })
      .sort(function (a, b) { return a.y - b.y || a.x - b.x; });
  }

  // Resolve the whole enemy phase. If rec is an array, pushes {msg, state} snapshots for animation.
  function enemyPhase(s, rec) {
    var all = []; // all messages
    function snap(m) { all.push(m); if (rec) rec.push({ msg: m, state: clone(s) }); }
    var order = enemies(s).map(function (e) { return e.id; });
    var acted = {};
    order.forEach(function (id) {
      var e = s.units.filter(function (u) { return u.id === id; })[0];
      if (!e) return;
      if (e.stagger > 0) { e.stagger--; acted[id] = true; snap(e.name + ' is staggered and does nothing.'); return; }
      var m = []; enemyAct(s, e, m); snap(m.join(' '));
    });
    // move + re-aim the survivors that acted normally
    enemies(s).forEach(function (e) {
      if (acted[e.id]) return;
      var ox = e.x, oy = e.y; reaim(s, e);
      if (rec && (ox !== e.x || oy !== e.y)) snap(e.name + ' moves.');
    });
    if (rec && !all.length) snap('Nothing stirs.');
    // emergences
    s.spawns.slice().forEach(function (sp) {
      if (sp.turn !== s.turn) return;
      var b = blocker(s, sp.x, sp.y);
      if (b) {
        var m2 = []; if (b.kind === 'unit') damage(s, b, 1, m2, 'Emergence blocked');
        if (b.kind === 'unit') { sp.turn++; snap(m2.join(' ') + ' The newcomer is delayed a turn.'); }
        else if (b.kind === 'shelf') { sp.turn++; snap('Shelf in the way. The newcomer is delayed a turn.'); }
        else { sp.turn++; }
        return;
      }
      var ne = makeEnemy(s, sp.t, sp.x, sp.y);
      if (sp.face !== undefined) ne.face = sp.face; else reaim(s, ne, true);
      s.units.push(ne);
      s.spawns.splice(s.spawns.indexOf(sp), 1);
      snap(ne.name + ' scuttles out of the shadows at (' + sp.x + ',' + sp.y + ').');
    });
    if (s.lost > s.allowLoss) s.status = 'lost';
    else if (s.turn >= s.maxTurns) s.status = 'won';
    else {
      s.turn++;
      var d = s.draws[s.turn];
      if (d) { s.rack = s.rack.concat(d.split('')).sort(); }
    }
    return all;
  }

  // ---------------------------------------------------------------- player actions
  // A "choice" = {x,y, dir?, rot?, x2?,y2?}. options() lists every legal choice for a word.
  function options(s, entry) {
    var v = entry.verb, out = [], i, j;
    var us = s.units.slice().sort(function (a, b) { return a.y - b.y || a.x - b.x; });
    function dirsFor(u) { var r = []; for (var d = 0; d < 4; d++) if (inb(s, u.x + DX[d], u.y + DY[d])) r.push(d); return r; }
    if (v === 'push' || v === 'slide' || v === 'sweep') {
      us.forEach(function (u) { dirsFor(u).forEach(function (d) { out.push({ x: u.x, y: u.y, dir: d }); }); });
    } else if (v === 'turn') {
      us.forEach(function (u) { if (u.team === 'enemy') { out.push({ x: u.x, y: u.y, rot: 1 }); out.push({ x: u.x, y: u.y, rot: 3 }); } });
    } else if (v === 'flip' || v === 'stagger' || v === 'smash') {
      us.forEach(function (u) { if (u.team === 'enemy') out.push({ x: u.x, y: u.y }); });
    } else if (v === 'shield') {
      s.shelves.forEach(function (h) { if (h.hp > 0) out.push({ x: h.x, y: h.y }); });
      us.forEach(function (u) { if (u.team === 'prop') out.push({ x: u.x, y: u.y }); });
    } else if (v === 'mend') {
      s.shelves.forEach(function (h) { if (h.hp > 0 && h.hp < h.max) out.push({ x: h.x, y: h.y }); });
    } else if (v === 'swap') {
      for (i = 0; i < us.length; i++) for (j = i + 1; j < us.length; j++) out.push({ x: us[i].x, y: us[i].y, x2: us[j].x, y2: us[j].y });
    } else if (v === 'place' || v === 'bait') {
      for (var y = 0; y < s.h; y++) for (var x = 0; x < s.w; x++) if (free(s, x, y)) out.push({ x: x, y: y });
    }
    return out;
  }

  function applyWord(s, entry, ch) {
    var msgs = [], n = entry.n, u, v = entry.verb;
    if (v === 'place' || v === 'bait') {
      var hp = v === 'bait' ? 1 : n + 1;
      var p = makeProp(s, ch.x, ch.y, entry.w, hp, entry.glyph, v === 'bait');
      s.units.push(p); msgs.push(entry.w + ': a ' + p.name.toLowerCase() + ' appears at (' + ch.x + ',' + ch.y + ').');
      return msgs;
    }
    if (v === 'swap') {
      var a = unitAt(s, ch.x, ch.y), b = unitAt(s, ch.x2, ch.y2);
      var tx = a.x, ty = a.y; a.x = b.x; a.y = b.y; b.x = tx; b.y = ty;
      msgs.push(a.name + ' and ' + b.name + ' trade places.');
      return msgs;
    }
    if (v === 'shield' || v === 'mend') {
      var h = shelfAt(s, ch.x, ch.y), o = h || unitAt(s, ch.x, ch.y);
      if (v === 'shield') { o.shield += n; msgs.push((h ? 'Shelf' : o.name) + ' gains ' + n + ' shield.'); }
      else { var before = o.hp; o.hp = Math.min(o.max, o.hp + n); msgs.push('Shelf mended: ' + before + ' → ' + o.hp + '.'); }
      return msgs;
    }
    u = unitAt(s, ch.x, ch.y);
    if (v === 'push') { msgs.push(u.name + ' is pushed ' + DIRCH[ch.dir] + ' ' + n + '.'); pushUnit(s, u, ch.dir, n, msgs); }
    else if (v === 'slide') { msgs.push(u.name + ' slides ' + DIRCH[ch.dir] + '.'); pushUnit(s, u, ch.dir, 6, msgs); }
    else if (v === 'sweep') {
      var horiz = ch.dir % 2 === 1;
      var line = s.units.filter(function (q) { return horiz ? q.y === u.y : q.x === u.x; });
      line.sort(function (p, q) { return (horiz ? (q.x - p.x) : (q.y - p.y)) * (ch.dir === 1 || ch.dir === 2 ? 1 : -1); });
      msgs.push('A wind sweeps ' + DIRCH[ch.dir] + ' along the ' + (horiz ? 'row' : 'column') + '.');
      line.forEach(function (q) { if (s.units.indexOf(q) >= 0) pushUnit(s, q, ch.dir, n, msgs); });
    } else if (v === 'turn') { u.face = (u.face + ch.rot) % 4; msgs.push(u.name + ' turns to face ' + DIRCH[u.face] + '.'); }
    else if (v === 'flip') { u.face = (u.face + 2) % 4; msgs.push(u.name + ' about-faces to ' + DIRCH[u.face] + '.'); }
    else if (v === 'stagger') { u.stagger += n; msgs.push(u.name + ' is staggered for ' + n + ' turn' + (n > 1 ? 's' : '') + '.'); }
    else if (v === 'smash') { damage(s, { kind: 'unit', o: u }, n, msgs, entry.w); }
    return msgs;
  }

  function spend(s, word) {
    word.split('').forEach(function (c) { var i = s.rack.indexOf(c); if (i >= 0) s.rack.splice(i, 1); });
  }

  // Cast a word and then run the enemy phase. Returns {state, playerMsgs, enemyMsgs, rec}
  function playTurn(s0, word, ch, rec) {
    var s = clone(s0), pm = [], em = [];
    if (word) {
      var entry = Lex.lookup(word);
      spend(s, word);
      pm = applyWord(s, entry, ch);
    } else pm = ['You close the book and wait.'];
    if (s.lost > s.allowLoss) s.status = 'lost';
    else if (wordCount(s) === 0 && s.spawns.length === 0) s.status = 'won';
    else em = enemyPhase(s, rec);
    return { state: s, playerMsgs: pm, enemyMsgs: em };
  }

  // Same thing but with the enemy phase shown as it will happen (for the forecast)
  function forecast(s0, word, ch) {
    var s = clone(s0), pm = [], entry = word ? Lex.lookup(word) : null;
    if (entry) { spend(s, word); pm = applyWord(s, entry, ch); }
    var afterPlayer = clone(s), em = [];
    if (s.lost > s.allowLoss) s.status = 'lost';
    else if (wordCount(s) === 0 && s.spawns.length === 0) s.status = 'won';
    else em = enemyPhase(s);
    return { afterPlayer: afterPlayer, final: s, playerMsgs: pm, enemyMsgs: em };
  }

  // Telegraph data for the UI: per-enemy intended tiles, in act order.
  function intents(s) {
    return enemies(s).map(function (e, i) {
      return { id: e.id, order: i + 1, staggered: e.stagger > 0, kind: ENEMIES[e.t].kind, fp: e.stagger > 0 ? [] : footprint(s, e) };
    });
  }

  function key(s) {
    return JSON.stringify([s.turn, s.status, s.lost, s.rack.join(''),
      s.units.map(function (u) { return [u.t, u.x, u.y, u.hp, u.face, u.reach, u.shield, u.stagger, u.bait ? 1 : 0, u.glyph]; }).sort(),
      s.shelves.map(function (h) { return [h.hp, h.shield]; }), s.spawns.map(function (p) { return [p.turn, p.x, p.y]; })]);
  }

  var api = { DX: DX, DY: DY, DIRCH: DIRCH, ENEMIES: ENEMIES, build: build, clone: clone, options: options, applyWord: applyWord,
    playTurn: playTurn, forecast: forecast, intents: intents, key: key, enemies: enemies, unitAt: unitAt, shelfAt: shelfAt,
    isPit: isPit, isPillar: isPillar, inb: inb, free: free, spawnAt: spawnAt };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.TacticsEngine = api;
})(typeof window !== 'undefined' ? window : globalThis);
