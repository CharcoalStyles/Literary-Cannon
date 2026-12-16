# Reshelve: word-verb tactics puzzle (prototype)

A deliberately different take on Literary Cannon: an Into the Breach style deterministic puzzle. A small board, telegraphed enemy intents, **no dice, no damage numbers from spelling**. Each turn you spell one word. Its **meaning picks a verb** (push, turn, stagger, shield, swap, place bait...) and its **length picks the strength**. The word never scores.

Plain HTML and JavaScript. No build step, no Haxe. Open `index.html` in a browser, or serve the folder: `python3 -m http.server` and visit `/prototypes/tactics/`.

## Rules in brief

- Protect the shelves (📚) for N turns. Losing more shelves than the scenario allows loses.
- Your rack is fixed per scenario. Spent letters are gone. The letters you will gain next turn are shown in advance.
- One word per turn, or end the turn with no word. Unlisted words do nothing, and the Lexicon panel shows what you can spell.
- Enemies telegraph exactly where they will strike (red tiles, numbered in act order). Pushing, turning or swapping an enemy re-aims the attack, because intent is derived from position and facing.
- Shoving a unit into anything hurts both (1 each). Into the chute 🕳️ removes it.
- Hover any legal target to see the exact result: your word, then the entire enemy phase that follows, then a verdict.

## Verbs

| Verb | Example words | Effect |
|---|---|---|
| Push | PUSH SHOVE NUDGE CATAPULT | move a unit 1/2/3 tiles |
| Slide | SLIDE SKATE ROLL | move a unit until stopped |
| Sweep | GUST STORM TEMPEST | push every unit in a row or column |
| Turn / About-face | TURN SPIN, FLIP REVERSE | rotate an enemy 90 or 180 degrees |
| Stagger | HUSH SLEEP SILENCE | enemy skips its next 1/2/3 turns |
| Shield | WARD GUARD PROTECT | a shelf or prop absorbs 1/2/3 hits |
| Mend | FIX GLUE REPAIR | restore shelf HP |
| Smash | BASH WHACK WALLOP | damage an enemy |
| Swap | SWAP TRADE | two units trade places |
| Place / Bait | WALL CRATE, CAT CHEESE | drop a prop, or something enemies prefer to chase |

Magnitude by length: 3-4 letters = 1, 5-6 = 2, 7+ = 3 (Smash is stingier).

## Files

- `lexicon.js` words and verbs. `engine.js` pure deterministic rules. `solver.js` exhaustive solver. `scenarios.js` hand-picked puzzles. `app.js`/`index.html` the UI.
- `check.js` prints solvability and tightness for each scenario: `node check.js`.
- `trace.js` plays a move list on the command line. `gen.js` scatters pieces and keeps only boards where doing nothing loses and the solver finds a tight win; `analyse.js` tallies which verbs and lengths win across hundreds of generated boards. These are authoring aids, not part of the game.
- The in-game Hint and "solver status" use the same solver.
