package playtests;

import flixel.FlxG;

/**
 * Playtest 3: letter supply model E. A random base grid, then X special things from the player's pool are scattered on it.
 * V1: modifiers (x2) land on random letters. V2: special letters land in random slots (overwriting).
 * V3: special letters land on matching letters already on the grid (no match: skip, or fall back to a random slot).
 **/
class ScatterState extends GridScene
{
	var variant:Int = 1;
	var count:Int = 3;
	var rarePool:Bool = true;
	var fallback:Bool = false;
	var lostSlots:Int = 0;
	var info:flixel.text.FlxText;
	var showHelp:Bool = true;

	static var variantText:Array<String> = [
		"V1: MODIFIERS ON ANY LETTER\nYou buy modifiers (stickers). Each page they land on random letters already on the grid, and the letter underneath stays random. Here a modifier is x2 on that tile (orange). Least control: you only know a modifier will land somewhere. Cheapest to build.",
		"V2: LETTERS INTO RANDOM SLOTS\nYou buy specific letters. Each page they are placed in random slots and overwrite the base tile there (yellow, +3). You choose the letter, not where it lands. It adds new letters, so it can also overwrite a good tile.",
		"V3: LETTERS ONTO MATCHING LETTERS\nYou buy specific letters. They land on matching letters already on the grid (a bought E upgrades an existing E, +3, yellow). It adds no new letters, so it does nothing if the letter is absent (see V3 no match). Most planning, but conditional."
	];

	public function new()
	{
		super();
		title = "Playtest 3: Scatter (model E)";
		help = "Orange tile = modifier (x2). Yellow tile = special tile (+3). Reroll to see a new scatter. Press H to hide or show the help text.";
	}

	override function buildPanel()
	{
		super.buildPanel();
		panel.header("Scatter");
		panel.row("Variant", () -> "V" + variant, d -> {
			variant = Std.int(Math.max(1, Math.min(3, variant + d)));
			newGrid(false);
		});
		panel.hint("Which scatter rule is used. Read the box at the bottom for what each does.");
		panel.row("X (scattered per page)", () -> Std.string(count), d -> {
			count = Std.int(Math.max(0, Math.min(25, count + d)));
			newGrid(false);
		});
		panel.hint("How many items are scattered each page. Capped at the surviving slots.");
		panel.row("Pool (V2, V3)", () -> rarePool ? "rare QZXJK" : "common ETAOINS", d -> {
			rarePool = !rarePool;
			newGrid(false);
		});
		panel.hint("Which letters the special tiles are. Not used by V1. Rare = Q Z X J K.");
		panel.row("V3 no match", () -> fallback ? "random slot" : "skip", d -> {
			fallback = !fallback;
			newGrid(false);
		});
		panel.hint("V3 only: when the letter is not on the grid, skip it or drop it in a random slot.");
		panel.row("Lost slots (crowding)", () -> Std.string(lostSlots), d -> {
			lostSlots = Std.int(Math.max(0, Math.min(20, lostSlots + d)));
			newGrid(false);
		});
		panel.hint("Slots removed before scatter, to see X crowd a damaged grid.");
		newGrid(false);
	}

	override public function create()
	{
		super.create();
		info = new flixel.text.FlxText(1180, 740, 700, "", 20);
		info.setFormat(null, 20, 0xffe8eef4, LEFT);
		add(info);
	}

	override public function update(elapsed:Float)
	{
		super.update(elapsed);
		if (flixel.FlxG.keys.justPressed.H)
			showHelp = !showHelp;
		panel.showHints(showHelp);
		info.visible = showHelp;
		info.text = variantText[variant - 1];
	}

	override function newGrid(resize:Bool)
	{
		super.newGrid(resize);
		if (model == null)
			return;
		for (s in model.slots)
			s.lost = false;
		model.fill();
		model.loseRandom(lostSlots);
		scatter();
		view.refresh();
	}

	function scatter()
	{
		var pool = (rarePool ? "qzxjk" : "etaoins").split("");
		var live = model.liveIndices();
		FlxG.random.shuffle(live);
		var n = Std.int(Math.min(count, live.length)); // X is capped at the surviving slot count
		var placed = 0;
		for (k in 0...n)
		{
			var letter = pool[FlxG.random.int(0, pool.length - 1)];
			switch (variant)
			{
				case 1:
					var s = model.slots[live[k]];
					s.mult = 2;
					s.special = true;
					placed++;
				case 2:
					model.overwrite(live[k], letter, 3);
					placed++;
				default:
					var matches = [for (i in model.liveIndices()) if (model.slots[i].letter == letter && !model.slots[i].special) i];
					if (matches.length > 0)
					{
						var i = matches[FlxG.random.int(0, matches.length - 1)];
						model.slots[i].bonus = 3;
						model.slots[i].special = true;
						placed++;
					}
					else if (fallback)
					{
						model.overwrite(live[k], letter, 3);
						placed++;
					}
			}
		}
		say('Scattered $placed of $count (' + model.liveCount() + " live slots)");
	}
}
