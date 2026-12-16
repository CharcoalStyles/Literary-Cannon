/* Overdue: a library-lending word battler (prototype logic, no DOM).
 * Works in the browser (window.Overdue) and in node (module.exports) so the
 * same rules can be driven by the UI and by sim.js.
 */
(function (root) {
  'use strict';

  var POINTS = { a:1,b:3,c:3,d:2,e:1,f:4,g:2,h:4,i:1,j:8,k:5,l:1,m:3,n:1,o:1,p:3,q:10,r:1,s:1,t:1,u:1,v:4,w:4,x:8,y:4,z:10 };

  var CFG = {
    handSize: 7,
    minWord: 3,
    deskBase: 3,            // tiles the returns desk can process per turn
    deskMax: 6,
    terms: [2, 3, 4],       // loan terms (turns) the player can pick
    termMult: { 2: 0.9, 3: 1, 4: 1.1 },
    lenMult: { 3: 1, 4: 1.25, 5: 1.5, 6: 2, 7: 2.5 },
    lenMultMax: 3,          // 8+ letters
    pulpMult: 2,            // a pulped tile counts double
    pulpWriteOff: 1,        // fines forgiven per tile pulped
    lateFine: 1,            // fine per late tile per turn it is overdue
    interest: 0.10,         // compounding, applied to the fine total each turn
    enemyDmgPerFine: 0.03,
    enemyHpPerFine: 0.02,
    priceScalePerFine: 0.05,
    playerHp: 60,
    startGold: 6
  };

  var STARTER = 'aaeeeeiiooouu' + 'rrttnnsslldg' + 'bcmphfw';

  var TIERS = [
    [0, 'In good standing'], [4, 'Gentle reminder'], [10, 'Second notice'],
    [20, 'Final notice'], [35, 'Collections'], [55, 'Bailiffs at the door']
  ];

  var ENEMIES = [
    { name: 'Bookmite', hp: 50, gold: 10,
      intents: [{ t: 'atk', n: 5 }, { t: 'atk', n: 5 }, { t: 'atk', n: 9 }] },
    { name: 'Silverfish Swarm', hp: 70, gold: 14,
      intents: [{ t: 'atk', n: 4 }, { t: 'eat', n: 3, eat: 1 }, { t: 'atk', n: 7 }] },
    { name: "Grak'thar the Shredder", hp: 100, gold: 0, boss: true,
      intents: [{ t: 'atk', n: 7 }, { t: 'fine', n: 4, fine: 3 }, { t: 'atk', n: 6 }, { t: 'atk', n: 14 }] }
  ];

  var SHOP = [
    { id: 'clerk', name: 'Hire a clerk', desc: 'Returns desk +1 per turn', base: 18, max: 2 },
    { id: 'amnesty', name: 'Fine amnesty week', desc: 'Wipe 10 fines', base: 10 },
    { id: 'heal', name: 'Tea and a sit down', desc: 'Heal 12 HP', base: 8 },
    { id: 'e', name: 'Acquire an E', desc: '+1 tile (1 pt)', base: 5, tile: 'e' },
    { id: 's', name: 'Acquire an S', desc: '+1 tile (1 pt)', base: 5, tile: 's' },
    { id: 'r', name: 'Acquire an R', desc: '+1 tile (1 pt)', base: 5, tile: 'r' },
    { id: 'x', name: 'Acquire an X', desc: '+1 tile (8 pts)', base: 9, tile: 'x' },
    { id: 'z', name: 'Acquire a Z', desc: '+1 tile (10 pts)', base: 9, tile: 'z' }
  ];

  function mulberry(seed) {
    var a = seed >>> 0;
    return function () {
      a = (a + 0x6D2B79F5) >>> 0;
      var t = a;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  function Game(dict, seed) {
    this.dict = dict;               // Set or {has}
    this.rnd = mulberry(seed == null ? (Date.now() & 0xffffffff) : seed);
    this.nextId = 1;
    this.run = {
      hp: CFG.playerHp, maxHp: CFG.playerHp, gold: CFG.startGold, fines: 0,
      desk: CFG.deskBase, battle: 0, pulped: 0, bag: [], bought: {},
      stats: { words: 0, lateTiles: 0, finesAdded: 0, interestPaid: 0, pulped: 0, bestWord: '', bestDmg: 0 }
    };
    for (var i = 0; i < STARTER.length; i++) this.run.bag.push(this.makeTile(STARTER[i]));
    this.phase = 'battle';          // battle | shop | won | lost
    this.log = [];
    this.startBattle();
  }
  var P = Game.prototype;

  P.makeTile = function (ch) { return { id: this.nextId++, ch: ch, pts: POINTS[ch], due: 0, late: false, pulp: false }; };
  P.say = function (msg, cls) { this.log.push({ msg: msg, cls: cls || '', turn: this.b ? this.b.turn : 0 }); if (this.log.length > 60) this.log.shift(); };

  P.tier = function () {
    var f = this.run.fines, name = TIERS[0][1];
    for (var i = 0; i < TIERS.length; i++) if (f >= TIERS[i][0]) name = TIERS[i][1];
    return name;
  };
  P.enemyMult = function () { return 1 + this.run.fines * CFG.enemyDmgPerFine; };
  P.priceMult = function () { return 1 + this.run.fines * CFG.priceScalePerFine; };
  P.price = function (item) { return Math.ceil(item.base * this.priceMult()); };

  P.shuffle = function (a) {
    for (var i = a.length - 1; i > 0; i--) { var j = Math.floor(this.rnd() * (i + 1)); var t = a[i]; a[i] = a[j]; a[j] = t; }
    return a;
  };

  P.startBattle = function () {
    var def = ENEMIES[this.run.battle];
    var hp = Math.round(def.hp * (1 + this.run.fines * CFG.enemyHpPerFine));
    this.b = { enemy: { def: def, hp: hp, maxHp: hp, idx: 0 }, draw: [], hand: [], word: [], out: [], turn: 0, over: false, reshelved: 0 };
    var self = this;
    this.run.bag.forEach(function (t) { t.due = 0; t.late = false; t.pulp = false; self.b.draw.push(t); });
    this.shuffle(this.b.draw);
    this.phase = 'battle';
    this.say('A wild ' + def.name + ' appears. ' + (hp !== def.hp ? '(Scaled up by your fines: ' + def.hp + ' to ' + hp + ' HP.)' : ''), 'sys');
    this.startTurn();
  };

  /* Start of a turn: tick loans, run the returns desk, charge fines and interest, draw. */
  P.startTurn = function () {
    var b = this.b, r = this.run, self = this;
    b.turn++;
    if (b.turn > 1) {
      b.out.forEach(function (t) { t.due -= 1; });
      var ready = b.out.filter(function (t) { return t.due <= 0; })
        .sort(function (a, c) { return a.due - c.due; });          // most overdue first
      var onTime = 0, lateReturned = 0, stillLate = 0, fine = 0;
      ready.forEach(function (t, i) {
        if (i < r.desk) {
          b.out.splice(b.out.indexOf(t), 1);
          b.draw.splice(Math.floor(self.rnd() * (b.draw.length + 1)), 0, t);
          if (t.late) lateReturned++; else onTime++;
          t.late = false;
        } else {
          t.late = true; stillLate++; fine += CFG.lateFine;
        }
      });
      if (onTime + lateReturned) this.say('Desk returned ' + (onTime + lateReturned) + ' tile(s)' + (lateReturned ? ' (' + lateReturned + ' of them late)' : '') + '.', 'ok');
      if (stillLate) {
        r.fines += fine; r.stats.finesAdded += fine; r.stats.lateTiles += stillLate;
        this.say(stillLate + ' tile(s) overdue and still waiting for the desk: +' + fine + ' fine(s).', 'bad');
      }
      var int = Math.round(r.fines * CFG.interest);
      if (int > 0) { r.fines += int; r.stats.interestPaid += int; this.say('Compound interest: +' + int + ' fine(s).', 'bad'); }
    }
    while (b.hand.length < CFG.handSize && b.draw.length) b.hand.push(b.draw.pop());
    if (b.hand.length < CFG.handSize) this.say('The Stacks are bare: only ' + b.hand.length + ' tile(s) in hand. Your books are out on loan.', 'warn');
    b.word = [];
  };

  /* ---------- word building ---------- */
  P.wordString = function () { return this.b.word.map(function (t) { return t.ch; }).join(''); };
  P.pick = function (tile) {
    var b = this.b, i = b.hand.indexOf(tile);
    if (i < 0) return false;
    b.hand.splice(i, 1); b.word.push(tile); return true;
  };
  P.pickLetter = function (ch) {
    var t = this.b.hand.filter(function (x) { return x.ch === ch; })[0];
    return t ? this.pick(t) : false;
  };
  P.unpick = function (tile) {
    var b = this.b, i = b.word.indexOf(tile);
    if (i < 0) return false;
    b.word.splice(i, 1); tile.pulp = false; b.hand.push(tile); return true;
  };
  P.unpickLast = function () { var w = this.b.word; return w.length ? this.unpick(w[w.length - 1]) : false; };
  P.clearWord = function () { while (this.b.word.length) this.unpick(this.b.word[0]); };
  P.togglePulp = function (tile) { if (this.b.word.indexOf(tile) >= 0) tile.pulp = !tile.pulp; };

  P.lenMult = function (n) { return n >= 8 ? CFG.lenMultMax : (CFG.lenMult[n] || 0); };
  P.preview = function (term) {
    var w = this.b.word, base = 0, pulped = 0;
    w.forEach(function (t) { base += t.pts * (t.pulp ? CFG.pulpMult : 1); if (t.pulp) pulped++; });
    var valid = w.length >= CFG.minWord && this.dict.has(this.wordString());
    var dmg = Math.round(base * this.lenMult(w.length) * (CFG.termMult[term] || 1));
    return { valid: valid, dmg: dmg, base: base, pulped: pulped, len: w.length };
  };

  /* Cards due back on each upcoming turn start, including the word being built. */
  P.calendar = function (term, horizon) {
    var b = this.b, cal = [], i;
    for (i = 1; i <= horizon; i++) cal.push(0);
    function add(t, dueIn) { var k = Math.max(dueIn, 1); if (k <= horizon) cal[k - 1]++; }
    b.out.forEach(function (t) { add(t, t.due <= 0 ? 1 : t.due - 0); });
    b.word.forEach(function (t) { if (!t.pulp) add(t, term); });
    return cal;
  };

  /* Fire the word. Returns {ok, msg, dmg}. */
  P.fire = function (term) {
    var b = this.b, r = this.run, self = this;
    if (this.phase !== 'battle' || b.over) return { ok: false, msg: 'Not in battle.' };
    var pv = this.preview(term);
    if (pv.len < CFG.minWord) return { ok: false, msg: 'Words need ' + CFG.minWord + '+ letters.' };
    if (!pv.valid) return { ok: false, msg: '"' + this.wordString().toUpperCase() + '" is not in the catalogue.' };
    var word = this.wordString();
    var pulped = b.word.filter(function (t) { return t.pulp; });
    b.word.forEach(function (t) {
      if (t.pulp) { var k = r.bag.indexOf(t); if (k >= 0) r.bag.splice(k, 1); }
      else { t.due = term; t.late = false; b.out.push(t); }
    });
    b.word = [];
    var writeOff = Math.min(r.fines, pulped.length * CFG.pulpWriteOff);
    if (pulped.length) { r.pulped += pulped.length; r.stats.pulped += pulped.length; r.fines -= writeOff; }
    r.stats.words++;
    if (pv.dmg > r.stats.bestDmg) { r.stats.bestDmg = pv.dmg; r.stats.bestWord = word; }
    b.enemy.hp -= pv.dmg;
    this.say('You fire ' + word.toUpperCase() + ' (' + term + '-turn loan) for ' + pv.dmg + '.' +
      (pulped.length ? ' Pulped ' + pulped.length + ' tile(s), ' + writeOff + ' fine(s) written off.' : ''), 'hit');
    if (b.enemy.hp <= 0) { this.winBattle(); return { ok: true, dmg: pv.dmg, won: true }; }
    this.enemyTurn();
    if (!b.over) this.startTurn();
    return { ok: true, dmg: pv.dmg };
  };

  /* Give up the turn: hand goes back to the stacks (no loan, no fine). */
  P.reshelve = function () {
    var b = this.b;
    if (this.phase !== 'battle' || b.over) return false;
    this.clearWord();
    var self = this;
    b.hand.forEach(function (t) { b.draw.splice(Math.floor(self.rnd() * (b.draw.length + 1)), 0, t); });
    b.hand = [];
    b.reshelved++;
    this.say('You reshelve your hand and lose the turn.', 'warn');
    this.enemyTurn();
    if (!b.over) this.startTurn();
    return true;
  };

  P.enemyIntent = function () { var e = this.b.enemy; return e.def.intents[e.idx % e.def.intents.length]; };
  P.intentDamage = function (it) { return Math.round(it.n * this.enemyMult()); };

  P.enemyTurn = function () {
    var b = this.b, r = this.run, e = b.enemy, it = this.enemyIntent(), dmg = this.intentDamage(it);
    r.hp -= dmg;
    var extra = '';
    if (it.t === 'eat' && b.out.length) {
      var t = b.out.splice(Math.floor(this.rnd() * b.out.length), 1)[0];
      var k = r.bag.indexOf(t); if (k >= 0) r.bag.splice(k, 1);
      extra = ' It eats your loaned ' + t.ch.toUpperCase() + ' for good.';
    }
    if (it.t === 'fine') { r.fines += it.fine; r.stats.finesAdded += it.fine; extra = ' It dog-ears your account: +' + it.fine + ' fines.'; }
    this.say(e.def.name + ' hits for ' + dmg + '.' + extra, 'bad');
    e.idx++;
    if (r.hp <= 0) { r.hp = 0; b.over = true; this.phase = 'lost'; this.say('The tank is overdue for repairs. Run over.', 'bad'); }
  };

  P.winBattle = function () {
    var b = this.b, r = this.run, def = b.enemy.def;
    b.over = true;
    var gold = def.gold;
    r.gold += gold;
    this.say(def.name + ' returns the book. +' + gold + ' gold. All loans are settled; fines are not.', 'ok');
    r.battle++;
    if (r.battle >= ENEMIES.length) { this.phase = 'won'; return; }
    this.phase = 'shop';
  };

  P.buy = function (id) {
    if (this.phase !== 'shop') return { ok: false, msg: 'No shop now.' };
    var item = SHOP.filter(function (s) { return s.id === id; })[0], r = this.run;
    if (!item) return { ok: false, msg: '?' };
    var cost = this.price(item);
    if (r.gold < cost) return { ok: false, msg: 'Not enough gold.' };
    if (item.max && (r.bought[id] || 0) >= item.max) return { ok: false, msg: 'Sold out.' };
    r.gold -= cost; r.bought[id] = (r.bought[id] || 0) + 1;
    if (id === 'clerk') r.desk = Math.min(CFG.deskMax, r.desk + 1);
    else if (id === 'amnesty') r.fines = Math.max(0, r.fines - 10);
    else if (id === 'heal') r.hp = Math.min(r.maxHp, r.hp + 12);
    else if (item.tile) r.bag.push(this.makeTile(item.tile));
    return { ok: true };
  };

  P.nextBattle = function () { if (this.phase === 'shop') this.startBattle(); };

  /* Every word in the dictionary a hand could spell (for bots and hints). */
  P.spellable = function (letters, words) {
    var cnt = {}, out = [];
    letters.forEach(function (c) { cnt[c] = (cnt[c] || 0) + 1; });
    for (var i = 0; i < words.length; i++) {
      var w = words[i];
      if (w.length < CFG.minWord || w.length > letters.length) continue;
      var c2 = {}, ok = true;
      for (var j = 0; j < w.length; j++) {
        var ch = w[j]; c2[ch] = (c2[ch] || 0) + 1;
        if (c2[ch] > (cnt[ch] || 0)) { ok = false; break; }
      }
      if (ok) out.push(w);
    }
    return out;
  };

  var api = { Game: Game, CFG: CFG, POINTS: POINTS, ENEMIES: ENEMIES, SHOP: SHOP, TIERS: TIERS };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.Overdue = api;
})(typeof window !== 'undefined' ? window : globalThis);
