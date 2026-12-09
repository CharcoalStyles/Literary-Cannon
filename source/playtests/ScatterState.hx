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

	public function new()
	{
		super();
		title = "Playtest 3: Scatter (model E)";
		help = "Orange = modifier (x2). Yellow = special tile (+3). Reroll to see a new scatter. Special tiles score more, so go find them.";
	}

	override function buildPanel()
	{
		super.buildPanel();
		panel.header("Scatter");
		panel.row("Variant", () -> "V" + variant, d -> {
			variant = Std.int(Math.max(1, Math.min(3, variant + d)));
			newGrid(false);
		});
		panel.row("X (scattered per page)", () -> Std.string(count), d -> {
			count = Std.int(Math.max(0, Math.min(25, count + d)));
			newGrid(false);
		});
		panel.row("Pool (V2, V3)", () -> rarePool ? "rare QZXJK" : "common ETAOINS", d -> {
			rarePool = !rarePool;
			newGrid(false);
		});
		panel.row("V3 no match", () -> fallback ? "random slot" : "skip", d -> {
			fallback = !fallback;
			newGrid(false);
		});
		panel.row("Lost slots (crowding)", () -> Std.string(lostSlots), d -> {
			lostSlots = Std.int(Math.max(0, Math.min(20, lostSlots + d)));
			newGrid(false);
		});
		newGrid(false);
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
