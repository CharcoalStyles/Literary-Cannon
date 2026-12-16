/* Hand-made scenarios. Map legend:
 *   .  floor        S  shelf (1 HP)     D  double-width shelf (2 HP)
 *   o  book chute (anything shoved in is gone)     P  pillar (immovable, indestructible)
 *   w  Bookworm     b  Hardback Boar    i  Inkblot     x  crate prop
 * Coordinates are (x,y) with y growing downward. `draws` = letters that join your rack at the START of a turn.
 * `faces` overrides an enemy's opening direction: 0=N 1=E 2=S 3=W.
 */
(function (root) {
  var SCENARIOS = [
    {
      id: 'overdue', title: '1. Overdue Notice', w: 5, h: 5, maxTurns: 2, allowLoss: 0,
      brief: 'Survive 2 turns without losing a shelf. Spell a word: its meaning picks the verb, its length picks the strength. Red tiles show what the enemy will hit.',
      map: ['.....', '.....', '.....', '..w..', '..S..'],
      rack: 'PUSHWARDTE', draws: { 2: 'TON' }
    },
    {
      id: 'chute', title: '2. The Chute', w: 5, h: 5, maxTurns: 2, allowLoss: 0,
      brief: 'The Boar will flatten the shelf. Pushing a unit into the chute removes it for good, so nothing else it was going to do matters.',
      map: ['.....', '.....', 'o.b.S', '.....', '.....'],
      faces: { '2,2': 1 },
      rack: 'SHOVEARNKLI', draws: { 2: 'LI' }
    },
    {
      id: 'crossfire', title: '3. Crossfire', w: 5, h: 5, maxTurns: 2, allowLoss: 0,
      brief: 'Enemy attacks hit whatever is on the tile, friend or foe. Two worms and an Inkblot are coming for the shelves.',
      map: ['....P', '..w.w', '.....', '.i..S', '....S'],
      rack: 'STORMBNEUA', draws: { 2: 'ERU' }
    },
    {
      id: 'quiet', title: '4. Quiet Hours', w: 6, h: 5, maxTurns: 3, allowLoss: 0,
      brief: 'Three turns and a Boar, a Worm and an Inkblot. Several openings work, but letters you spend now are gone, and only a few arrive later.',
      map: ['...b.w', '..i.o.', '......', '...SS.', '.....P'],
      rack: 'SALIESKIDG', draws: { 2: 'EUT' }
    },
    {
      id: 'cat', title: '5. Lure', w: 6, h: 6, maxTurns: 3, allowLoss: 0,
      brief: 'Enemies walk toward the nearest shelf or bait. Sometimes the answer is to give them something else to chase.',
      map: ['w....b', '......', '..w...', 'P..i..', '.SoD..', '.S....'],
      rack: 'QUWHLATHCT', draws: { 2: 'UAM' }
    },
    {
      id: 'swap', title: '6. Closing Time', w: 6, h: 6, maxTurns: 3, allowLoss: 0,
      brief: 'Only one opening word works. Think about what the enemies are aimed at, not just where they stand.',
      map: ['......', '.bo..w', '.w....', '......', '.PS..i', '..SS..'],
      rack: 'SWPCWIVELA', draws: { 2: 'WDS' }
    }
  ];
  var api = { SCENARIOS: SCENARIOS };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.TacticsScenarios = api;
})(typeof window !== 'undefined' ? window : globalThis);
