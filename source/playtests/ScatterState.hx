package playtests;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import playtests.Ui;

/**
 * Playtest 3: letter supply model E. A random base grid, then X special things from the player's pool are scattered on it.
 * V1: modifiers (multipliers) land on random letters. V2: special letters land in random slots (overwriting).
 * V3: special letters land on matching letters already on the grid (no match: skip, or fall back to a random slot).
 * The item drawer (Tab) chooses which modifiers and letters are in the pool.
 **/
class ScatterState extends GridScene
{
	var variant:Int = 1;
	var count:Int = 3;
	var fallback:Bool = false;
	var lostSlots:Int = 0;
	var bonusValue:Int = 3;
	var multWord:Bool = true;
	var selMods:Array<Int> = [2];
	var selLetters:Map<String, Bool> = new Map();
	var info:FlxText;
	var showHelp:Bool = true;

	var drawer:FlxSpriteGroup;
	var drawerOpen:Bool = false;
	var drawerX:Float = 1920;
	var modBtns:Array<{b:Btn, v:Int}> = [];
	var letterBtns:Array<{b:Btn, l:String}> = [];
	var selText:FlxText;

	static var variantText:Array<String> = [
		"V1: MODIFIERS ON ANY LETTER\nYou buy modifiers (stickers). Each page they land on random letters already on the grid, and the letter underneath stays random. Each lands on a different letter (orange). Least control: you only know a modifier will land somewhere. Cheapest to build.",
		"V2: LETTERS INTO RANDOM SLOTS\nYou buy specific letters. Each page they are placed in random slots and overwrite the base tile there (yellow, + bonus points). You choose the letter, not where it lands. It adds new letters, so it can also overwrite a good tile.",
		"V3: LETTERS ONTO MATCHING LETTERS\nYou buy specific letters. They land on matching letters already on the grid (a bought E upgrades an existing E, + bonus points, yellow). It adds no new letters, so it does nothing if the letter is absent (see V3 no match). Most planning, but conditional."
	];

	public function new()
	{
		super();
		title = "Playtest 3: Scatter (model E)";
		help = "Orange tile = multiplier. Yellow tile = special tile (+bonus). Reroll for a new scatter. H hides help, Tab opens the item drawer.";
		for (l in "qzxjk".split(""))
			selLetters.set(l, true);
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
		panel.row("Multiplier applies to", () -> multWord ? "whole word" : "its tile", d -> {
			multWord = !multWord;
			view.multWord = multWord;
			view.refresh();
		});
		panel.hint("Whole word: multipliers on your Path multiply the word total. Its tile: only that tile's points.");
		panel.row("Special tile bonus", () -> "+" + bonusValue, d -> {
			bonusValue = Std.int(Math.max(0, Math.min(10, bonusValue + d)));
			newGrid(false);
		});
		panel.hint("Points a scattered letter adds to its tile (V2, V3).");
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
		panel.button("Item drawer (Tab)", toggleDrawer);
		view.multWord = multWord;
		newGrid(false);
	}

	override public function create()
	{
		super.create();
		info = new FlxText(1180, 800, 700, "", 20);
		info.setFormat(null, 20, 0xffe8eef4, LEFT);
		add(info);
		buildDrawer();
	}

	function buildDrawer()
	{
		drawer = new FlxSpriteGroup(1920, 0);
		var bg = new FlxSprite(0, 0);
		bg.makeGraphic(760, 1080, 0xff0d141c);
		drawer.add(bg);
		var t = new FlxText(24, 30, 0, "Item drawer", 36);
		t.setFormat(null, 36, 0xffffffff, LEFT);
		drawer.add(t);
		drawer.add(new Btn(520, 28, 200, 44, "Close (Tab)", toggleDrawer));
		var d1 = new FlxText(24, 110, 700, "Modifiers (V1): multiplier values that may land. Green = in the pool.", 20);
		d1.setFormat(null, 20, 0xffb8c4d0, LEFT);
		drawer.add(d1);
		var i = 0;
		for (v in [2, 3, 5])
		{
			var b = new Btn(24 + i * 120, 150, 100, 52, "x" + v, null);
			b.setCb(() ->
			{
				toggleMod(v);
			});
			drawer.add(b);
			modBtns.push({b: b, v: v});
			i++;
		}
		var d2 = new FlxText(24, 250, 700, "Letters (V2, V3): which letters may be scattered. Green = in the pool.", 20);
		d2.setFormat(null, 20, 0xffb8c4d0, LEFT);
		drawer.add(d2);
		var letters = "abcdefghijklmnopqrstuvwxyz".split("");
		for (k in 0...letters.length)
		{
			var l = letters[k];
			var b = new Btn(24 + (k % 9) * 78, 290 + Math.floor(k / 9) * 66, 68, 56, l.toUpperCase(), null);
			b.setCb(() -> toggleLetter(l));
			drawer.add(b);
			letterBtns.push({b: b, l: l});
		}
		var q = 520;
		var presets:Array<{n:String, s:String}> = [
			{n: "Rare", s: "qzxjk"},
			{n: "Common", s: "etaoins"},
			{n: "Vowels", s: "aeiou"},
			{n: "All", s: "abcdefghijklmnopqrstuvwxyz"},
			{n: "None", s: ""}
		];
		for (j in 0...presets.length)
		{
			var p = presets[j];
			drawer.add(new Btn(24 + j * 140, 560, 130, 46, p.n, () ->
			{
				selLetters = new Map();
				for (l in p.s.split(""))
					selLetters.set(l, true);
				changed();
			}));
		}
		selText = new FlxText(24, 640, 700, "", 22);
		selText.setFormat(null, 22, 0xffffd24a, LEFT);
		drawer.add(selText);
		var n = new FlxText(24, 740, 700, "Scatter picks at random from what is selected here. An empty selection falls back to x2 and the rare letters. V1 uses modifiers, V2 and V3 use letters.", 20);
		n.setFormat(null, 20, 0xff8da0b3, LEFT);
		drawer.add(n);
		add(drawer);
		changed(false);
	}

	function toggleMod(v:Int)
	{
		if (selMods.indexOf(v) >= 0)
			selMods.remove(v);
		else
			selMods.push(v);
		changed();
	}

	function toggleLetter(l:String)
	{
		if (selLetters.exists(l))
			selLetters.remove(l);
		else
			selLetters.set(l, true);
		changed();
	}

	function chosenLetters():Array<String>
	{
		var a = [for (l in selLetters.keys()) l];
		return a.length > 0 ? a : "qzxjk".split("");
	}

	function chosenMods():Array<Int>
		return selMods.length > 0 ? selMods : [2];

	function changed(rescatter:Bool = true)
	{
		for (m in modBtns)
			m.b.on = selMods.indexOf(m.v) >= 0;
		for (l in letterBtns)
			l.b.on = selLetters.exists(l.l);
		selText.text = "Selected: " + (selMods.length == 0 ? "no modifiers (x2 used)" : [for (m in selMods) "x" + m].join(" "))
			+ "\n" + (Lambda.count(selLetters) == 0 ? "no letters (rare set used)" : chosenLetters().join(" ").toUpperCase());
		if (rescatter)
			newGrid(false);
	}

	function toggleDrawer()
		drawerOpen = !drawerOpen;

	override public function update(elapsed:Float)
	{
		// the drawer flies in over the right side; underneath controls ignore the mouse while it is open
		drawerX += ((drawerOpen ? 1160 : 1920) - drawerX) * Math.min(1, elapsed * 12);
		drawer.x = drawerX;
		panel.active = !drawerOpen;
		super.update(elapsed);
		if (FlxG.keys.justPressed.TAB)
			toggleDrawer();
		if (FlxG.keys.justPressed.H)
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
		var pool = chosenLetters();
		var mods = chosenMods();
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
					s.mult = mods[FlxG.random.int(0, mods.length - 1)];
					s.special = true;
					placed++;
				case 2:
					model.overwrite(live[k], letter, bonusValue);
					placed++;
				default:
					var matches = [for (i in model.liveIndices()) if (model.slots[i].letter == letter && !model.slots[i].special) i];
					if (matches.length > 0)
					{
						var i = matches[FlxG.random.int(0, matches.length - 1)];
						model.slots[i].bonus = bonusValue;
						model.slots[i].special = true;
						placed++;
					}
					else if (fallback)
					{
						model.overwrite(live[k], letter, bonusValue);
						placed++;
					}
			}
		}
		say('Scattered $placed of $count (' + model.liveCount() + " live slots)");
	}
}
