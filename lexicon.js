/* Lexicon: every word the Library recognises, and the verb it performs.
 *
 * Design rule being tested: the word's MEANING picks the verb, its LENGTH picks the magnitude.
 * Unlisted words do nothing (no shells, no damage), so the player always sees a verb before committing.
 */
(function (root) {
  // magnitude by length. 3-4 letters = 1, 5-6 = 2, 7+ = 3 (smash is stingier so damage stays rare)
  function std(len) { return len <= 4 ? 1 : len <= 6 ? 2 : 3; }
  function smashMag(len) { return len <= 5 ? 1 : len <= 7 ? 2 : 3; }

  var VERBS = {
    push:    { name: 'Push',    icon: '➡️', mag: std,
               text: function (n) { return 'Shove any unit ' + n + ' tile' + (n > 1 ? 's' : '') + ' in a direction you choose.'; } },
    slide:   { name: 'Slide',   icon: '🛷', mag: function () { return 6; },
               text: function () { return 'Shove a unit in a direction; it keeps sliding until something stops it.'; } },
    sweep:   { name: 'Sweep',   icon: '🌬️', mag: std,
               text: function (n) { return 'Push EVERY unit in that row or column ' + n + ' tile' + (n > 1 ? 's' : '') + ' in one direction.'; } },
    turn:    { name: 'Turn',    icon: '↻', mag: std,
               text: function () { return 'Rotate an enemy a quarter turn (you choose which way). Its attack re-aims.'; } },
    flip:    { name: 'About-face', icon: '🔄', mag: std,
               text: function () { return 'Spin an enemy 180 degrees. Its attack re-aims.'; } },
    stagger: { name: 'Stagger', icon: '💤', mag: std,
               text: function (n) { return 'An enemy loses its next ' + n + ' turn' + (n > 1 ? 's' : '') + ' (no attack, no move).'; } },
    shield:  { name: 'Shield',  icon: '🛡️', mag: std,
               text: function (n) { return 'A shelf or prop absorbs the next ' + n + ' hit' + (n > 1 ? 's' : '') + '.'; } },
    mend:    { name: 'Mend',    icon: '🩹', mag: std,
               text: function (n) { return 'Restore ' + n + ' HP to a damaged shelf (cannot raise a destroyed one).'; } },
    smash:   { name: 'Smash',   icon: '💥', mag: smashMag,
               text: function (n) { return 'Deal ' + n + ' damage to an enemy.'; } },
    swap:    { name: 'Swap',    icon: '🔀', mag: std,
               text: function () { return 'Two units trade places. No collisions.'; } },
    place:   { name: 'Place',   icon: '🧱', mag: std,
               text: function (n) { return 'Put a prop (HP ' + (n + 1) + ') on an empty tile. Props block and can be shoved.'; } },
    bait:    { name: 'Bait',    icon: '🎣', mag: function () { return 1; },
               text: function () { return 'Put bait (HP 1) on an empty tile. Enemies prefer the nearest shelf OR bait.'; } }
  };

  var GROUPS = {
    push:    'PUSH BUMP KICK SHOO PROD HURL TOSS NUDGE SHOVE HEAVE SHUNT FLING THRUST LAUNCH CATAPULT',
    slide:   'SLIDE SKATE ROLL SKID GLIDE',
    sweep:   'GUST BLOW GALE WIND STORM SWEEP BREEZE TEMPEST',
    turn:    'TURN SPIN VEER TWIST PIVOT WHIRL SWIVEL',
    flip:    'FLIP BACK REVERSE',
    stagger: 'SHH PSST HUSH STUN LULL NAP DAZE CALM SLEEP STILL FREEZE QUIET SILENCE SLUMBER LULLABY',
    shield:  'WARD SAFE HIDE GUARD COVER SHIELD ARMOR PROTECT',
    mend:    'FIX MEND GLUE TAPE PATCH STITCH REPAIR RESTORE',
    smash:   'HIT BASH BONK SLAP WHACK SMASH SMITE CRUSH THUMP WALLOP',
    swap:    'SWAP TRADE SWITCH SHUFFLE',
    place:   'WALL DOOR DESK CART CRATE TABLE CHAIR BENCH STOOL LADDER BARRICADE',
    bait:    'CAT FISH BONE MOUSE CHEESE'
  };

  var GLYPH = {
    WALL: '🧱', DOOR: '🚪', DESK: '🗄️', CART: '🛒', CRATE: '📦', TABLE: '🍽️', CHAIR: '🪑',
    BENCH: '🛋️', STOOL: '🪑', LADDER: '🪜', BARRICADE: '🚧',
    CAT: '🐱', FISH: '🐟', BONE: '🦴', MOUSE: '🐭', CHEESE: '🧀'
  };

  var WORDS = {};
  Object.keys(GROUPS).forEach(function (verb) {
    GROUPS[verb].split(' ').forEach(function (w) {
      if (WORDS[w]) throw new Error('duplicate word ' + w);
      WORDS[w] = { w: w, verb: verb, n: VERBS[verb].mag(w.length), glyph: GLYPH[w] || null };
    });
  });

  function lookup(w) { return WORDS[(w || '').toUpperCase()] || null; }

  function canSpell(rack, w) {
    var pool = {};
    for (var i = 0; i < rack.length; i++) pool[rack[i]] = (pool[rack[i]] || 0) + 1;
    for (var j = 0; j < w.length; j++) {
      var c = w[j];
      if (!pool[c]) return false;
      pool[c]--;
    }
    return true;
  }

  function spellable(rack) {
    return Object.keys(WORDS).filter(function (w) { return canSpell(rack, w); }).map(function (w) { return WORDS[w]; });
  }

  var api = { VERBS: VERBS, WORDS: WORDS, GROUPS: GROUPS, lookup: lookup, canSpell: canSpell, spellable: spellable };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.Lexicon = api;
})(typeof window !== 'undefined' ? window : globalThis);
