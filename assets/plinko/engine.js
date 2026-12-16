// Letter Plinko engine: tiny deterministic physics + two game modes. No DOM, runs in browser and node.
(function (root) {
  'use strict';
  const VALUES = { a:1,b:3,c:3,d:2,e:1,f:4,g:2,h:4,i:1,j:8,k:5,l:1,m:3,n:1,o:1,p:3,q:10,r:1,s:1,t:1,u:1,v:4,w:4,x:8,y:4,z:10 };
  const FREQ = { a:9,b:2,c:2,d:4,e:12,f:2,g:3,h:2,i:9,j:1,k:1,l:4,m:2,n:6,o:8,p:2,q:1,r:6,s:4,t:6,u:4,v:2,w:2,x:1,y:2,z:1 };
  const VOWELS = 'aeiou';
  const DT = 1 / 240;

  function rng(seed) {
    let a = seed | 0;
    return function () {
      a = (a + 0x6D2B79F5) | 0;
      let t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  function lenMult(n) { return n <= 2 ? 0.5 : n === 3 ? 1 : n === 4 ? 1.5 : n === 5 ? 2 : n === 6 ? 3 : 4; }
  function pickLetter(r, vowelBoost) {
    let total = 0;
    for (const k in FREQ) total += FREQ[k] * (VOWELS.includes(k) ? vowelBoost : 1);
    let x = r() * total;
    for (const k in FREQ) { x -= FREQ[k] * (VOWELS.includes(k) ? vowelBoost : 1); if (x <= 0) return k; }
    return 'e';
  }

  // ---------- physics ----------
  // Static geometry is a list of capsules {x1,y1,x2,y2,r,id}. A peg is a capsule with x1==x2,y1==y2.
  class World {
    constructor(o) {
      this.w = o.w; this.h = o.h; this.g = o.g || 900; this.e = o.e == null ? 0.62 : o.e;
      this.segs = o.segs; this.ballR = o.ballR; this.floorY = o.floorY == null ? null : o.floorY;
      this.ball = null; this.t = 0; this.touch = new Set(); this.events = [];
    }
    spawn(x, y, vx, vy) {
      this.ball = { x, y, vx, vy, alive: true, ax: x, ay: y, at: 0 };
      this.t = 0; this.touch.clear(); this.events = [];
    }
    step(dt) {
      const b = this.ball; if (!b || !b.alive) return;
      const r = this.ballR;
      b.vy += this.g * dt; b.x += b.vx * dt; b.y += b.vy * dt; this.t += dt;
      for (let it = 0; it < 2; it++) {
        for (const s of this.segs) {
          const dx = s.x2 - s.x1, dy = s.y2 - s.y1, l2 = dx * dx + dy * dy;
          let u = l2 ? ((b.x - s.x1) * dx + (b.y - s.y1) * dy) / l2 : 0; u = u < 0 ? 0 : u > 1 ? 1 : u;
          const cx = s.x1 + dx * u, cy = s.y1 + dy * u;
          let nx = b.x - cx, ny = b.y - cy; const d = Math.sqrt(nx * nx + ny * ny), R = r + s.r;
          if (d < R) {
            if (d > 1e-6) { nx /= d; ny /= d; } else { nx = 0; ny = -1; }
            b.x += nx * (R - d); b.y += ny * (R - d);
            const vn = b.vx * nx + b.vy * ny;
            if (vn < 0) { b.vx -= (1 + this.e) * vn * nx; b.vy -= (1 + this.e) * vn * ny; b.vx *= 0.995; }
            if (!this.touch.has(s.id)) { this.touch.add(s.id); this.events.push({ type: 'hit', id: s.id, x: cx, y: cy, t: this.t }); }
          } else if (d > R + 2) this.touch.delete(s.id);
        }
      }
      if (b.x < r) { b.x = r; if (b.vx < 0) b.vx = -b.vx * this.e; }
      if (b.x > this.w - r) { b.x = this.w - r; if (b.vx > 0) b.vx = -b.vx * this.e; }
      if (this.floorY != null) {
        if (b.y > this.floorY - r) {
          b.y = this.floorY - r; b.alive = false;
          this.events.push({ type: 'land', x: b.x, y: b.y, t: this.t });
        }
      } else {
        // open bottom: ball is done when it leaves; kick it if it is wedged on a peg
        b.at += dt;
        if (b.at > 1.0) {
          const moved = Math.hypot(b.x - b.ax, b.y - b.ay);
          if (moved < 6) { b.vx += (this.t * 7919 % 2 < 1 ? 1 : -1) * 90; b.vy -= 60; this.events.push({ type: 'kick' }); }
          b.ax = b.x; b.ay = b.y; b.at = 0;
        }
        if (b.y > this.h + r || this.t > 25) { b.alive = false; this.events.push({ type: 'exit', t: this.t }); }
      }
      if (b.y < -200) b.alive = false;
    }
  }
  function cloneWorld(w) { return new World({ w: w.w, h: w.h, g: w.g, e: w.e, segs: w.segs, ballR: w.ballR, floorY: w.floorY }); }
  // Deterministic ghost path: the same fixed-step physics the real shot will use, truncated after N bounces.
  function trace(world, x, y, vx, vy, maxHits, maxSteps, nudges) {
    const w = cloneWorld(world); w.spawn(x, y, vx, vy);
    const pts = [{ x, y }]; let hits = 0; let n = 0; let landed = null; const hitIds = [];
    while (w.ball.alive && n < (maxSteps || 3000)) {
      w.step(DT); n++;
      if (nudges && nudges[n]) w.ball.vx += nudges[n];
      if (n % 4 === 0) pts.push({ x: w.ball.x, y: w.ball.y });
      for (const ev of w.events) { if (ev.type === 'hit') { hits++; if (hitIds.indexOf(ev.id) < 0) hitIds.push(ev.id); } if (ev.type === 'land') landed = ev.x; }
      w.events.length = 0;
      if (maxHits != null && hits > maxHits) break;
    }
    pts.push({ x: w.ball.x, y: w.ball.y });
    return { pts, hits, hitIds, landedX: landed, done: !w.ball.alive };
  }

  // ---------- dictionary ----------
  class Dict {
    constructor(list) { this.list = list; this.set = new Set(list); }
    has(w) { return this.set.has(w); }
  }
  // Best way to embed word as a subsequence of tape letters, maximising adjacent pairs. Returns {idx, adj} or null.
  function embed(word, tape) {
    const n = word.length, m = tape.length;
    if (n > m) return null;
    // dp[i][j] = best adjacency choosing word[0..i] with word[i] at tape[j]; -1 impossible
    const dp = [], from = [];
    for (let i = 0; i < n; i++) { dp.push(new Array(m).fill(-1)); from.push(new Array(m).fill(-1)); }
    for (let j = 0; j < m; j++) if (tape[j] === word[0]) dp[0][j] = 0;
    for (let i = 1; i < n; i++) for (let j = i; j < m; j++) {
      if (tape[j] !== word[i]) continue;
      for (let k = i - 1; k < j; k++) {
        if (dp[i - 1][k] < 0) continue;
        const v = dp[i - 1][k] + (k === j - 1 ? 1 : 0);
        if (v > dp[i][j]) { dp[i][j] = v; from[i][j] = k; }
      }
    }
    let bj = -1, bv = -1;
    for (let j = 0; j < m; j++) if (dp[n - 1][j] > bv) { bv = dp[n - 1][j]; bj = j; }
    if (bj < 0) return null;
    const idx = new Array(n); let j = bj;
    for (let i = n - 1; i >= 0; i--) { idx[i] = j; j = from[i][j]; }
    return { idx, adj: bv };
  }
  function baseSum(word) { let s = 0; for (const c of word) s += VALUES[c] || 0; return s; }
  function ricochetScore(word, adj) {
    const n = word.length; const tight = n > 1 ? adj / (n - 1) : 0;
    return Math.round(baseSum(word) * lenMult(n) * (1 + tight));
  }
  function dropScore(word) { return Math.round(baseSum(word) * lenMult(word.length)); }

  // ---------- Mode A: Ricochet (the ball's path spells a tape; you pick a word from the tape) ----------
  const A_DEFAULTS = { target: 200, pages: 5, ballsPerPage: 2, previewBounces: 2, pegCount: 34, minLen: 3, seed: 1, vowelBoost: 1.5 };
  class Ricochet {
    constructor(dict, opts) {
      this.dict = dict; this.o = Object.assign({}, A_DEFAULTS, opts || {});
      this.W = 560; this.H = 660; this.cannon = { x: this.W / 2, y: 26 }; this.speed = 560; this.ballR = 9; this.pegR = 11;
      this.page = 0; this.score = 0; this.phase = 'aim'; this.log = [];
      this.newPage();
    }
    newPage() {
      const r = rng(this.o.seed * 1000 + this.page * 77 + 5);
      const pegs = []; let tries = 0;
      while (pegs.length < this.o.pegCount && tries++ < 4000) {
        const x = 40 + r() * (this.W - 80), y = 120 + r() * (this.H - 230);
        if (pegs.every(p => Math.hypot(p.x - x, p.y - y) > 64)) pegs.push({ x, y, ch: pickLetter(r, this.o.vowelBoost), spent: false });
      }
      this.pegs = pegs; this.tape = []; this.sel = []; this.ballsLeft = this.o.ballsPerPage; this.phase = 'aim';
      const segs = pegs.map((p, i) => ({ x1: p.x, y1: p.y, x2: p.x, y2: p.y, r: this.pegR, id: i }));
      this.world = new World({ w: this.W, h: this.H, segs, ballR: this.ballR, g: 900, e: 0.66 });
    }
    vel(angle) { return { vx: Math.sin(angle) * this.speed, vy: Math.cos(angle) * this.speed }; }
    preview(angle) {
      const v = this.vel(angle);
      return trace(this.world, this.cannon.x, this.cannon.y, v.vx, v.vy, this.o.previewBounces < 0 ? null : this.o.previewBounces, 6000);
    }
    launch(angle) {
      if (this.phase !== 'aim') return false;
      const v = this.vel(angle); this.world.spawn(this.cannon.x, this.cannon.y, v.vx, v.vy); this.phase = 'fly'; return true;
    }
    update(dt) { // call with real frame time; steps fixed DT
      if (this.phase !== 'fly') return [];
      const out = []; let acc = dt;
      while (acc > 0 && this.world.ball.alive) { this.world.step(DT); acc -= DT; this.handle(out); }
      if (!this.world.ball.alive) this.endBall();
      return out;
    }
    handle(out) {
      for (const ev of this.world.events) {
        if (ev.type === 'hit') {
          const p = this.pegs[ev.id];
          if (!p.spent) { p.spent = true; this.tape.push({ ch: p.ch, peg: ev.id }); out.push({ type: 'collect', ch: p.ch, x: p.x, y: p.y }); }
          else out.push({ type: 'bounce', x: ev.x, y: ev.y });
        } else out.push(ev);
      }
      this.world.events.length = 0;
    }
    endBall() {
      this.ballsLeft--; this.phase = this.ballsLeft > 0 ? 'aim' : 'pick';
    }
    stopEarly() { if (this.phase === 'aim' && this.tape.length >= this.o.minLen) this.phase = 'pick'; }
    toggle(i) {
      if (this.phase !== 'pick' && this.phase !== 'aim') return;
      const k = this.sel.indexOf(i); if (k >= 0) this.sel.splice(k, 1); else { this.sel.push(i); this.sel.sort((a, b) => a - b); }
    }
    current() {
      const word = this.sel.map(i => this.tape[i].ch).join('');
      let adj = 0; for (let k = 1; k < this.sel.length; k++) if (this.sel[k] === this.sel[k - 1] + 1) adj++;
      const valid = word.length >= this.o.minLen && this.dict.has(word);
      return { word, valid, adj, dmg: valid ? ricochetScore(word, adj) : 0 };
    }
    best() {
      const tape = this.tape.map(t => t.ch); const tapeSet = new Set(tape); let best = null;
      for (const w of this.dict.list) {
        if (w.length < this.o.minLen || w.length > tape.length) continue;
        let ok = true; for (let i = 0; i < w.length; i++) if (!tapeSet.has(w[i])) { ok = false; break; }
        if (!ok) continue;
        const e = embed(w, tape); if (!e) continue;
        const s = ricochetScore(w, e.adj);
        if (!best || s > best.dmg) best = { word: w, idx: e.idx, adj: e.adj, dmg: s };
      }
      return best;
    }
    fire() {
      const c = this.current(); if (!c.valid) return null;
      this.score += c.dmg; this.log.push({ page: this.page, word: c.word, dmg: c.dmg, adj: c.adj });
      return this.endPage(c);
    }
    pass() { this.log.push({ page: this.page, word: null, dmg: 0 }); return this.endPage(null); }
    endPage(c) {
      this.page++;
      if (this.score >= this.o.target) { this.phase = 'won'; return c; }
      if (this.page >= this.o.pages) { this.phase = 'lost'; return c; }
      this.newPage(); return c;
    }
  }

  // ---------- Mode B: Drop-rack (lettered balls fall; the row of landing slots is the word) ----------
  const B_DEFAULTS = { target: 60, pages: 5, rack: 7, slots: 9, nudges: 3, nudgeV: 130, previewBounces: 3, minLen: 3, seed: 1, rows: 5, spacing: 84 };
  class DropRack {
    constructor(dict, opts) {
      this.dict = dict; this.o = Object.assign({}, B_DEFAULTS, opts || {});
      this.slotW = 56; this.W = this.slotW * this.o.slots; this.H = 640; this.ballR = 13; this.pegR = 7;
      this.slotTop = 500; this.floorY = 620; this.dropY = 34;
      this.r = rng(this.o.seed * 31 + 7); this.bag = []; this.rack = []; this.row = new Array(this.o.slots).fill(null);
      this.page = 0; this.score = 0; this.phase = 'place'; this.nudgesLeft = this.o.nudges; this.sel = 0; this.log = [];
      this.buildWorld(); this.refill();
    }
    buildWorld() {
      const segs = []; let id = 0; const o = this.o;
      for (let r = 0; r < o.rows; r++) {
        const y = 110 + r * 66, off = (r % 2) * (o.spacing / 2);
        for (let x = off + o.spacing / 2 - (r % 2 ? 0 : 0); x < this.W - 4; x += o.spacing) {
          if (x < 10 || x > this.W - 10) continue;
          segs.push({ x1: x, y1: y, x2: x, y2: y, r: this.pegR, id: id++ });
        }
      }
      for (let k = 1; k < o.slots; k++) segs.push({ x1: k * this.slotW, y1: this.slotTop, x2: k * this.slotW, y2: this.floorY, r: 3, id: id++ });
      this.world = new World({ w: this.W, h: this.H, segs, ballR: this.ballR, g: 900, e: 0.5, floorY: this.floorY });
    }
    draw1() {
      if (!this.bag.length) {
        for (const k in FREQ) for (let i = 0; i < FREQ[k]; i++) this.bag.push(k);
        for (let i = this.bag.length - 1; i > 0; i--) { const j = Math.floor(this.r() * (i + 1)); [this.bag[i], this.bag[j]] = [this.bag[j], this.bag[i]]; }
      }
      return this.bag.pop();
    }
    refill() { while (this.rack.length < this.o.rack) this.rack.push(this.draw1()); }
    clampX(x) { return Math.max(this.ballR, Math.min(this.W - this.ballR, x)); }
    preview(x) { return trace(this.world, this.clampX(x), this.dropY, 0, 0, this.o.previewBounces < 0 ? null : this.o.previewBounces, 6000); }
    drop(x, rackIdx) {
      if (this.phase !== 'place' || !this.rack.length) return false;
      const i = rackIdx == null ? this.sel : rackIdx; if (i < 0 || i >= this.rack.length) return false;
      this.flying = this.rack.splice(i, 1)[0]; this.sel = Math.min(this.sel, this.rack.length - 1);
      this.world.spawn(this.clampX(x), this.dropY, 0, 0); this.phase = 'fall'; return true;
    }
    nudge(dir) {
      if (this.phase !== 'fall' || this.nudgesLeft <= 0) return false;
      this.nudgesLeft--; this.world.ball.vx += dir * this.o.nudgeV; return true;
    }
    update(dt) {
      if (this.phase !== 'fall') return [];
      const out = []; let acc = dt;
      while (acc > 0 && this.world.ball.alive) {
        this.world.step(DT); acc -= DT;
        for (const ev of this.world.events) {
          if (ev.type === 'land') {
            const s = Math.max(0, Math.min(this.o.slots - 1, Math.floor(ev.x / this.slotW)));
            const old = this.row[s]; this.row[s] = this.flying; out.push({ type: 'land', slot: s, ch: this.flying, replaced: old });
            this.flying = null; this.phase = 'place';
          } else out.push(ev);
        }
        this.world.events.length = 0;
      }
      return out;
    }
    best() {
      let best = null; const n = this.o.slots;
      for (let a = 0; a < n; a++) {
        if (!this.row[a]) continue; let w = '';
        for (let b = a; b < n && this.row[b]; b++) {
          w += this.row[b];
          if (w.length >= this.o.minLen && this.dict.has(w)) { const s = dropScore(w); if (!best || s > best.dmg) best = { word: w, from: a, to: b, dmg: s }; }
        }
      }
      return best;
    }
    fire() {
      if (this.phase !== 'place') return null; const b = this.best(); if (!b) return null;
      for (let i = b.from; i <= b.to; i++) this.row[i] = null;
      this.score += b.dmg; this.log.push({ page: this.page, word: b.word, dmg: b.dmg });
      return this.endPage(b);
    }
    pass() { if (this.phase !== 'place') return null; this.log.push({ page: this.page, word: null, dmg: 0 }); return this.endPage(null); }
    endPage(b) {
      this.page++; this.nudgesLeft = this.o.nudges; this.refill();
      if (this.score >= this.o.target) this.phase = 'won';
      else if (this.page >= this.o.pages) this.phase = 'lost';
      return b || {};
    }
  }

  root.Plinko = { VALUES, FREQ, DT, rng, lenMult, World, trace, Dict, embed, ricochetScore, dropScore, Ricochet, DropRack, A_DEFAULTS, B_DEFAULTS };
  if (typeof module !== 'undefined') module.exports = root.Plinko;
})(typeof window !== 'undefined' ? window : globalThis);
