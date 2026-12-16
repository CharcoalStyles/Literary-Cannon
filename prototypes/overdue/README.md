# Overdue: library-lending prototype

A small playable variant of Literary Cannon with no grid. Tiles you spell are **checked out** and
come back to the bag on a due date. Based on mechanics-shortlist items 3 (overdue clock), 6 (sacrifice) and 10 (due dates).

Play: open `index.html` through any static server with `words.json` beside it
(`cp assets/data/words.json prototypes/overdue/ && cd prototypes/overdue && python3 -m http.server`).
`?seed=N` fixes the tile order. Keys: type letters, Enter fires, Backspace undoes, 2/3/4 loan term, 1 pulps the last tile.
`node sim.js 40` runs greedy bots (rules live in `game.js`, shared with the UI).

## Rules
- Hand of 7 from the Stacks (bag). No reshuffle: the only way tiles return is a due date.
- Spell a 3+ letter word. Damage = points x length multiplier x loan-term multiplier (2 turns 0.9, 3 turns 1.0, 4 turns 1.1).
- Spelled tiles go to **Checked out** and return after the chosen term.
- The **returns desk** processes 3 tiles per turn (clerks in the shop add more), most overdue first. Extras are **late**:
  +1 fine per late tile per turn.
- **Fines** compound 10% per turn and persist for the whole run. They scale enemy damage (+3% each), enemy HP next fight
  (+2% each) and shop prices (+5% each).
- **Pulp**: mark a tile in the word. It counts double, is destroyed forever, and writes off 1 fine.
- Reshelve: dump the hand, lose the turn, no loan.
- Enemies: Bookmite, Silverfish (eats a loaned tile), Grak'thar (adds fines).
