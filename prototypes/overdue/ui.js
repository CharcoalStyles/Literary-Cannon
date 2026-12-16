(function () {
  'use strict';
  var O = window.Overdue, CFG = O.CFG, game = null, term = 3, helpOpen = true;
  var $ = function (id) { return document.getElementById(id); };
  function el(tag, cls, txt) { var e = document.createElement(tag); if (cls) e.className = cls; if (txt != null) e.textContent = txt; return e; }

  fetch('words.json').then(function (r) { return r.json(); }).then(function (list) {
    var set = new Set();
    for (var i = 0; i < list.length; i++) { var w = list[i]; if (w.length >= 3 && w.length <= 10 && /^[a-z]+$/.test(w)) set.add(w); }
    window.__dictSize = set.size;
    var q = new URLSearchParams(location.search), seed = q.get('seed');
    game = new O.Game(set, seed == null ? undefined : +seed);
    window.game = game;
    $('loading').hidden = true; $('main').hidden = false;
    render();
  }).catch(function (e) { $('loading').textContent = 'Could not load words.json: ' + e; });

  function tileEl(t, opts) {
    opts = opts || {};
    var d = el('div', 'tile' + (t.pulp ? ' pulp' : '') + (t.late ? ' late' : '') + (opts.small ? ' small' : ''));
    d.textContent = t.ch.toUpperCase();
    d.appendChild(el('span', 'pts', t.pts));
    d.dataset.letter = t.ch;
    return d;
  }

  function render() {
    var g = game, b = g.b, r = g.run;
    // run bar
    $('runbar').textContent = 'Fight ' + Math.min(r.battle + 1, O.ENEMIES.length) + '/' + O.ENEMIES.length +
      '   Gold ' + r.gold + '   Desk ' + r.desk + '/turn   Pulped ' + r.pulped + '   Bag ' + r.bag.length;

    // enemy panel
    var en = $('enemy'); en.innerHTML = '';
    en.appendChild(el('h3', '', 'Patron: ' + b.enemy.def.name));
    en.appendChild(el('div', 'big', Math.max(0, b.enemy.hp) + ' / ' + b.enemy.maxHp));
    var bar = el('div', 'bar'); var bi = el('i'); bi.style.width = Math.max(0, 100 * b.enemy.hp / b.enemy.maxHp) + '%'; bar.appendChild(bi); en.appendChild(bar);
    var it = g.enemyIntent(), txt;
    if (it.t === 'atk') txt = 'Will hit for ' + g.intentDamage(it);
    else if (it.t === 'eat') txt = 'Will hit for ' + g.intentDamage(it) + ' and eat a loaned tile';
    else txt = 'Will hit for ' + g.intentDamage(it) + ' and add ' + it.fine + ' fines';
    var ie = el('div', 'intent bad', 'Next: ' + txt + (g.enemyMult() > 1 ? '  (x' + g.enemyMult().toFixed(2) + ' from your fines)' : ''));
    en.appendChild(ie);
    en.appendChild(el('div', 'dim', 'Your tank: ' + r.hp + ' / ' + r.maxHp + ' HP'));
    var hb = el('div', 'bar hp'); var hi = el('i'); hi.style.width = (100 * r.hp / r.maxHp) + '%'; hb.appendChild(hi); en.appendChild(hb);

    // overdue clock
    var ck = $('clock'); ck.innerHTML = '';
    var h3 = el('h3', '', 'The Overdue Clock (what you owe)'); h3.title = 'Late tiles add fines. Fines grow 10% each turn and make enemies and shops tougher. Pulping tiles reduces them.'; ck.appendChild(h3);
    ck.appendChild(el('div', 'big ' + (r.fines > 10 ? 'bad' : r.fines > 4 ? 'warn' : 'ok'), r.fines + ' fines'));
    ck.appendChild(el('div', '', g.tier()));
    var fb = el('div', 'bar fine'); var fi = el('i'); fi.style.width = Math.min(100, r.fines * 100 / 60) + '%'; fb.appendChild(fi); ck.appendChild(fb);
    var nextInt = Math.round(r.fines * CFG.interest);
    ck.appendChild(el('div', 'dim', 'Interest next turn: +' + nextInt + '  |  Enemy damage x' + g.enemyMult().toFixed(2) +
      '  |  Enemy HP +' + Math.round(r.fines * CFG.enemyHpPerFine * 100) + '% next fight  |  Shop prices x' + g.priceMult().toFixed(2)));

    // word row
    var wr = $('wordrow'); wr.innerHTML = '';
    b.word.forEach(function (t) {
      var d = tileEl(t);
      d.title = 'Click to put back';
      d.onclick = function (e) { if (e.target.classList.contains('pulpbtn')) return; g.unpick(t); render(); };
      var pb = el('button', 'pulpbtn', t.pulp ? 'PULP!' : 'pulp?');
      pb.title = 'Pulp this tile: permanently withdrawn, counts double, writes off a fine';
      pb.onclick = function (e) { e.stopPropagation(); g.togglePulp(t); render(); };
      d.appendChild(pb);
      wr.appendChild(d);
    });
    for (var i = b.word.length; i < 5; i++) wr.appendChild(el('div', 'slot'));

    // preview
    var pv = g.preview(term), pe = $('preview');
    var w = g.wordString().toUpperCase();
    if (!b.word.length) pe.innerHTML = '<span class="dim">Type letters or click tiles. Enter fires. Backspace removes. 2/3/4 sets the loan term.</span>';
    else {
      var s = w + ' : ' + (pv.len < CFG.minWord ? 'too short' : pv.valid ? 'valid, ' + pv.dmg + ' damage' : 'not in the catalogue');
      if (pv.valid) {
        s += '  (' + pv.base + ' pts x ' + g.lenMult(pv.len) + ' length x ' + (CFG.termMult[term]) + ' term)';
        var back = b.word.filter(function (t) { return !t.pulp; }).length;
        s += '  | ' + back + ' tile(s) due back in ' + term + ' turns' + (pv.pulped ? ', ' + pv.pulped + ' pulped forever' : '');
      }
      pe.textContent = s; pe.className = pv.valid ? 'ok' : 'warn';
    }

    // guide
    var gd = $('guide'); gd.innerHTML = '';
    var steps = el('div', 'steps');
    steps.innerHTML = 'Each turn: <b>1.</b> spell a word &nbsp; <b>2.</b> choose how long to lend the tiles &nbsp; <b>3.</b> check the Returns forecast &nbsp; <b>4.</b> FIRE. Optional: pulp a tile.';
    gd.appendChild(steps);
    var hh = hint(pv, term); gd.appendChild(el('div', 'hint ' + hh.cls, hh.text));

    // controls
    var ct = $('controls'); ct.innerHTML = '';
    ct.appendChild(el('span', 'dim', 'Loan term:'));
    CFG.terms.forEach(function (n) {
      var bt = el('button', n === term ? 'sel' : '', n + ' turns (x' + CFG.termMult[n] + ')');
      bt.title = 'Tiles in this word return after ' + n + ' turns. Longer = a bit more damage, tiles away longer.'; bt.onclick = function () { term = n; render(); }; bt.dataset.term = n; ct.appendChild(bt);
    });
    var fire = el('button', 'primary', 'FIRE'); fire.id = 'fire'; fire.disabled = !pv.valid || g.phase !== 'battle';
    fire.onclick = doFire; ct.appendChild(fire);
    var clr = el('button', '', 'Clear'); clr.onclick = function () { g.clearWord(); render(); }; ct.appendChild(clr);
    var rs = el('button', '', 'Reshelve hand (lose turn)'); rs.title = 'Put your whole hand back in the bag and redraw. No loan, no fine, but the enemy still hits.'; rs.id = 'reshelve'; rs.onclick = function () { g.reshelve(); render(); }; ct.appendChild(rs);

    // hand
    var hd = $('hand'); hd.innerHTML = '';
    b.hand.forEach(function (t) { var d = tileEl(t); d.onclick = function () { g.pick(t); render(); }; hd.appendChild(d); });
    $('handnote').textContent = '(' + b.hand.length + '/' + CFG.handSize + ' tiles; the Stacks hold ' + b.draw.length + ')';
    if (b.hand.length === 0 && !b.word.length) hd.appendChild(el('div', 'bad', 'Nothing in hand: everything is out on loan.'));

    // calendar
    var cal = g.calendar(term, 5), cp = $('calendar'); cp.innerHTML = '';
    var ch3 = el('h3', '', 'Returns forecast: tiles coming back (desk takes ' + r.desk + '/turn)'); ch3.title = 'Each bar is how many tiles are due back on that future turn. Red = more than the desk can take, so the extras are late and cost fines.'; cp.appendChild(ch3);
    var cg = el('div', 'cal');
    var mx = Math.max(r.desk + 2, Math.max.apply(null, cal));
    cal.forEach(function (n, i) {
      var c = el('div', n > r.desk ? 'over' : ''); var bb = el('b'); bb.style.setProperty('--h', (60 * n / mx) + 'px');
      c.appendChild(el('span', '', n)); c.appendChild(bb); c.appendChild(el('span', '', 'T+' + (i + 1) + (n > r.desk ? ' LATE x' + (n - r.desk) : ''))); cg.appendChild(c);
    });
    cp.appendChild(cg);
    cp.appendChild(el('div', 'dim', 'Includes the word you are building. More than the desk can handle means late tiles and fines.'));

    // checked out
    var ot = $('out'); ot.innerHTML = '';
    var oh = el('h3', '', 'Out on loan (' + b.out.length + '): number = turns until back, red ! = late'); oh.title = 'These tiles are not in your bag. They return when the number reaches zero, if the desk has room.'; ot.appendChild(oh);
    var og = el('div', ''); og.id = 'outtiles';
    b.out.slice().sort(function (a, c) { return a.due - c.due; }).forEach(function (t) {
      var d = tileEl(t, { small: true }); d.appendChild(el('span', 'due', t.due <= 0 ? '!' : t.due)); og.appendChild(d);
    });
    if (!b.out.length) og.appendChild(el('span', 'dim', 'Nothing on loan.'));
    ot.appendChild(og);

    // log
    var lg = $('log'); lg.innerHTML = '';
    g.log.slice(-14).forEach(function (m) { lg.appendChild(el('div', m.cls, m.msg)); });
    lg.scrollTop = lg.scrollHeight;

    overlay();
  }

  function hint(pv, term) {
    var g = game, b = g.b, r = g.run;
    if (b.word.length) {
      if (pv.len < CFG.minWord) return { cls: 'warn', text: 'Keep going: words need ' + CFG.minWord + ' or more letters.' };
      if (!pv.valid) return { cls: 'warn', text: 'That is not in the catalogue. Change a letter, or click a tile to put it back.' };
      var cal = g.calendar(term, 5);
      for (var i = 0; i < cal.length; i++) if (cal[i] > r.desk) {
        var over = cal[i] - r.desk;
        return { cls: 'bad', text: 'Warning: on turn T+' + (i + 1) + ' ' + cal[i] + ' tiles come back but the desk only handles ' + r.desk + '. ' + over + ' will be LATE (+' + over + ' fine each turn). Try a different loan term or a shorter word.' };
      }
      return { cls: 'ok', text: 'Looks safe: every return fits the desk. Press FIRE (Enter) to deal ' + pv.dmg + ' damage.' };
    }
    if (b.turn === 1 && g.run.battle === 0 && !b.out.length) return { cls: 'warn', text: 'Start here: click tiles in your hand, or just type letters, to spell a word of 3+ letters.' };
    if (b.hand.length < CFG.handSize) return { cls: 'warn', text: 'Your hand is short because tiles are still out on loan. Spell with what you have, or Reshelve to redraw (costs the turn).' };
    if (b.out.some(function (t) { return t.late; })) return { cls: 'bad', text: 'Some tiles are overdue and waiting for the desk. Each costs a fine every turn. Avoid sending more than the desk can take back at once.' };
    return { cls: '', text: 'Spell a word. Bigger words hit harder, but those tiles stay away longer.' };
  }

  function helpCard() {
    var c = el('div', 'card'), s = el('div', 'scroll'); c.appendChild(s);
    s.innerHTML =
      '<h2>How to play</h2>' +
      '<p>You are a librarian with a tank and a word cannon. Spell words to damage the patron who has your overdue book, before their hits wear your tank down. Every tile you fire is <b>lent out</b>, not used up. It comes back only when it is due. The trick is the timing.</p>' +
      '<h4>Each turn</h4><ul>' +
      '<li><b>Spell a word</b> (3+ letters) from your hand: click tiles or type. Damage is the tile points times a bonus for length.</li>' +
      '<li><b>Pick a loan term</b>: 2, 3 or 4 turns. That is how long the tiles stay out before they return to your bag. Longer terms add a little damage, but you cannot reuse those tiles for longer.</li>' +
      '<li><b>Check the Returns forecast</b> (bottom left). It shows how many tiles come back on each coming turn.</li>' +
      '<li><b>Press FIRE</b>. The patron hits back (their next attack is shown above) and you draw back up to 7.</li></ul>' +
      '<h4>The bag never reshuffles</h4>' +
      '<p>You only get tiles back when loans fall due. If too many are out, your hand runs short. That is the squeeze.</p>' +
      '<h4>The returns desk and fines</h4>' +
      '<p>The desk can take back only <b>3 tiles per turn</b>. If more are due, the extras are <b>late</b> and each late tile adds <b>1 fine</b> every turn it waits. A red bar in the forecast means lateness is coming. Spread your loans out or send shorter words to avoid it.</p>' +
      '<h4>The Overdue clock</h4>' +
      '<p>Fines pile up for the whole run and grow by <b>10% every turn</b> (compound interest). The more you owe, the harder enemies hit, the more HP they have, and the more the shop charges. Fines are the real enemy.</p>' +
      '<h4>Pulping</h4>' +
      '<p>Click <b>pulp?</b> on a tile in your word to destroy it forever. It counts <b>double</b> for damage and <b>forgives 1 fine</b>, but your bag gets smaller for good. Use it on tiles you can spare.</p>' +
      '<h4>Other</h4><ul>' +
      '<li><b>Reshelve</b> dumps your hand and redraws, but you lose the turn.</li>' +
      '<li>Win a fight and visit the <b>shop</b>: hire clerks (desk takes more returns), buy amnesty, heal, or add tiles. Fines carry over, loans do not.</li>' +
      '<li>3 fights, the last is a boss. Silverfish eat a loaned tile. Grak\'thar adds fines.</li>' +
      '<li>Keys: type letters, Enter fires, Backspace undoes, Esc clears, 2/3/4 sets the loan term, 1 pulps the last tile.</li></ul>';
    var go = el('button', 'primary', 'Got it, let me play'); go.id = 'closehelp'; go.style.marginTop = '10px';
    go.onclick = function () { helpOpen = false; render(); }; c.appendChild(go);
    return c;
  }

  function doFire() {
    var res = game.fire(term);
    if (!res.ok) game.say(res.msg, 'warn');
    render();
  }

  function overlay() {
    var o = $('overlay'), g = game, r = g.run;
    if (helpOpen) { o.hidden = false; o.innerHTML = ''; o.appendChild(helpCard()); return; }
    if (g.phase === 'battle') { o.hidden = true; return; }
    o.hidden = false; o.innerHTML = '';
    var c = el('div', 'card'); o.appendChild(c);
    var st = r.stats;
    if (g.phase === 'shop') {
      c.appendChild(el('h2', '', 'Circulation desk'));
      c.appendChild(el('div', 'dim', 'Gold ' + r.gold + ' | Fines ' + r.fines + ' (' + g.tier() + '). Prices are marked up x' + g.priceMult().toFixed(2) + ' because you owe the library.'));
      O.SHOP.forEach(function (it) {
        var row = el('div', 'shopitem'); var left = el('div', '', it.name + ': ' + it.desc);
        var cost = g.price(it), sold = it.max && (r.bought[it.id] || 0) >= it.max;
        var bt = el('button', '', sold ? 'Sold out' : cost + ' gold'); bt.dataset.buy = it.id;
        bt.disabled = sold || r.gold < cost; bt.onclick = function () { g.buy(it.id); render(); };
        row.appendChild(left); row.appendChild(bt); c.appendChild(row);
      });
      var nx = el('button', 'primary', 'Next fight: ' + O.ENEMIES[r.battle].name); nx.id = 'next'; nx.style.marginTop = '10px';
      nx.onclick = function () { g.nextBattle(); render(); }; c.appendChild(nx);
    } else {
      c.appendChild(el('h2', g.phase === 'won' ? 'overdue book repossessed!' : 'run over', g.phase === 'won' ? 'Book repossessed!' : 'The tank is out of commission'));
      c.appendChild(el('div', '', 'Words fired ' + st.words + ' | best ' + (st.bestWord || '-').toUpperCase() + ' (' + st.bestDmg + ')'));
      c.appendChild(el('div', '', 'Late tiles ' + st.lateTiles + ' | fines from lateness ' + st.finesAdded + ' | from interest ' + st.interestPaid + ' | final fines ' + r.fines));
      c.appendChild(el('div', '', 'Tiles pulped ' + st.pulped));
      var again = el('button', 'primary', 'New run'); again.id = 'again'; again.style.marginTop = '10px';
      again.onclick = function () { location.reload(); }; c.appendChild(again);
    }
  }

  $('helpbtn').onclick = function () { helpOpen = true; render(); };
  document.addEventListener('keydown', function (e) {
    if (!game || helpOpen || game.phase !== 'battle' || e.ctrlKey || e.metaKey || e.altKey) return;
    var k = e.key;
    if (/^[a-zA-Z]$/.test(k)) { if (game.pickLetter(k.toLowerCase())) render(); }
    else if (k === 'Backspace') { game.unpickLast(); render(); e.preventDefault(); }
    else if (k === 'Enter') { doFire(); e.preventDefault(); }
    else if (k === 'Escape') { game.clearWord(); render(); }
    else if (k === '2' || k === '3' || k === '4') { term = +k; render(); }
    else if (k === '1' || k === 'p') { var last = game.b.word[game.b.word.length - 1]; if (last) { game.togglePulp(last); render(); } }
  });
})();
