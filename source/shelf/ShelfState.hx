package shelf;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.group.FlxGroup;
import flixel.group.FlxSpriteGroup;
import flixel.input.keyboard.FlxKey;
import flixel.text.FlxText;
import rackgrid.RackGridDictionary;
import rackgrid.TileView;
import shelf.ShelfData.Arch;
import shelf.ShelfModel.BattleState;
import shelf.ShelfModel.Forecast;
import shelf.ShelfModel.WordInfo;
import states.MainMenuState;
import utils.GlobalState;

private enum Phase
{
	Compose;
	Place;
	Over;
}

/** A plain rectangle button. **/
private class ShButton extends FlxSpriteGroup
{
	public var label:FlxText;
	public var enabled:Bool = true;

	var bg:FlxSprite;
	var w:Int;
	var h:Int;
	var cb:() -> Void;
	var baseColour:Int;
	var hoverColour:Int;

	public function new(x:Float, y:Float, w:Int, h:Int, text:String, size:Int, baseColour:Int, hoverColour:Int, cb:() -> Void)
	{
		super(x, y);
		this.w = w;
		this.h = h;
		this.cb = cb;
		this.baseColour = baseColour;
		this.hoverColour = hoverColour;
		bg = new FlxSprite(0, 0);
		bg.makeGraphic(w, h, 0xffffffff);
		bg.color = baseColour;
		add(bg);
		label = new FlxText(0, 0, w, text, size);
		label.setFormat(null, size, 0xffffffff, CENTER);
		label.y = (h - label.height) / 2;
		add(label);
	}

	public function setText(t:String)
	{
		label.text = t;
		label.y = y + (h - label.height) / 2;
	}

	public function over():Bool
		return FlxG.mouse.x >= x && FlxG.mouse.x <= x + w && FlxG.mouse.y >= y && FlxG.mouse.y <= y + h;

	override public function update(elapsed:Float)
	{
		super.update(elapsed);
		var o = enabled && over();
		bg.color = !enabled ? 0xff555555 : (o ? hoverColour : baseColour);
		if (o && FlxG.mouse.justPressed && cb != null)
			cb();
	}
}

/**
 * Noise + shelf prototype. Spell a word from the rack (click tiles or type). Listed nouns spawn units you place in a shelf slot,
 * where neighbours matter; other words fire as plain shells. Loud words raise Noise; at the limit the Library complains and enemies enrage.
 * Everything is forecast before you commit. All rules are in ShelfModel, all numbers in ShelfConfig, all data in ShelfData.
 **/
class ShelfState extends FlxState
{
	static var dict:RackGridDictionary;
	static inline var LETTERS = "abcdefghijklmnopqrstuvwxyz";

	// layout (the window is 1920x1080)
	static inline var CX = 470;
	static inline var CARD_W = 310;
	static inline var CARD_GAP = 20;
	static inline var EY = 100;
	static inline var CARD_H = 250;
	static inline var SLOT_W = 150;
	static inline var SLOT_GAP = 14;
	static inline var SY = 420;
	static inline var SLOT_H = 190;
	static inline var WY = 690;
	static inline var WORD_TILE = 76;
	static inline var RACK_TILE = 100;
	static inline var RACK_GAP = 10;
	static inline var RACK_Y = 790;
	static inline var RX = 1470;

	var model:ShelfModel;
	var phase:Phase = Compose;
	var composed:Array<Int> = [];
	var hoverSlot:Int = -1;
	var lastKey:String = "";
	var dirty:Bool = true;
	var letterKeys:Array<FlxKey> = [];

	// views
	var rackViews:Array<TileView> = [];
	var wordViews:Array<TileView> = [];
	var cardBg:Array<FlxSprite> = [];
	var cardHpBar:Array<FlxSprite> = [];
	var cardName:Array<FlxText> = [];
	var cardRole:Array<FlxText> = [];
	var cardIntent:Array<FlxText> = [];
	var cardFore:Array<FlxText> = [];
	var slotBg:Array<FlxSprite> = [];
	var slotEdge:Array<FlxSprite> = [];
	var slotText:Array<FlxText> = [];
	var slotAim:Array<FlxText> = [];
	var libBar:FlxSprite;
	var noiseGhost:FlxSprite;
	var noiseBar:FlxSprite;
	var libText:FlxText;
	var noiseText:FlxText;
	var waveText:FlxText;
	var bagText:FlxText;
	var fcWord:FlxText;
	var fcDetail:FlxText;
	var fcNoise:FlxText;
	var fcOutcome:FlxText;
	var feedText:FlxText;
	var popText:FlxText;
	var hintText:FlxText;
	var castBtn:ShButton;
	var shushBtn:ShButton;
	var cancelBtn:ShButton;

	var overlay:FlxGroup;
	var overText:FlxText;
	var overSub:FlxText;
	var popTime:Float = 0;

	override public function create()
	{
		super.create();
		FlxG.mouse.visible = true;
		bgColor = 0xff1d2230;

		if (dict == null)
			dict = new RackGridDictionary(FlxG.plugins.get(GlobalState).wordList);
		model = new ShelfModel(dict);
		#if html5
		// ?rack=dogscats sets the starting rack (handy for trying specific words)
		var q = js.Browser.location.search;
		var at = q.indexOf("rack=");
		if (at >= 0)
		{
			var r = q.substr(at + 5);
			var amp = r.indexOf("&");
			model.setRack(amp >= 0 ? r.substr(0, amp) : r);
		}
		#end
		for (c in LETTERS.split(""))
			letterKeys.push(FlxKey.fromString(c.toUpperCase()));

		text(40, 20, 900, "Noise + Shelf prototype", 36, 0xffffd24a);
		waveText = text(720, 26, 700, "", 30, 0xffffffff);

		// ---- left panel: Library, Noise ----
		text(40, 100, 380, "THE LIBRARY", 22, 0xff8da0b3);
		var lb = new FlxSprite(40, 134);
		lb.makeGraphic(380, 30, 0xffffffff);
		lb.color = 0xff2c3550;
		add(lb);
		libBar = new FlxSprite(40, 134);
		libBar.makeGraphic(380, 30, 0xffffffff);
		libBar.color = 0xff4cd07d;
		libBar.origin.set(0, 0);
		add(libBar);
		libText = text(40, 170, 380, "", 22, 0xffffffff);

		text(40, 230, 380, "NOISE", 22, 0xff8da0b3);
		var nb = new FlxSprite(40, 264);
		nb.makeGraphic(380, 40, 0xffffffff);
		nb.color = 0xff2c3550;
		add(nb);
		noiseGhost = new FlxSprite(40, 264);
		noiseGhost.makeGraphic(380, 40, 0xffffffff);
		noiseGhost.color = 0xff8a6a3a;
		noiseGhost.origin.set(0, 0);
		add(noiseGhost);
		noiseBar = new FlxSprite(40, 264);
		noiseBar.makeGraphic(380, 40, 0xffffffff);
		noiseBar.color = 0xffe0a030;
		noiseBar.origin.set(0, 0);
		add(noiseBar);
		var rowdyX = 40 + 380 * ShelfConfig.rowdyAt / ShelfConfig.noiseMax;
		var tick = new FlxSprite(rowdyX - 2, 258);
		tick.makeGraphic(4, 52, 0xffffffff);
		add(tick);
		text(rowdyX - 60, 308, 120, "ROWDY", 16, 0xffffd24a).alignment = CENTER;
		var tick2 = new FlxSprite(40 + 380 - 3, 258);
		tick2.makeGraphic(4, 52, 0xffff5a4a);
		add(tick2);
		text(40 + 380 - 120, 308, 126, "LIMIT", 16, 0xffff7a6a).alignment = RIGHT;
		noiseText = text(40, 334, 380, "", 20, 0xffffffff);
		bagText = text(40, 440, 380, "", 20, 0xff8da0b3);

		shushBtn = new ShButton(40, 640, 380, 80, "", 22, 0xff3a6b50, 0xff52906f, shush);
		add(shushBtn);
		add(new ShButton(40, 740, 380, 54, "Clear word (Esc)", 20, 0xff3a506b, 0xff5c7fa8, clearWord));
		add(new ShButton(40, 810, 380, 54, "Restart battle", 20, 0xff3a506b, 0xff5c7fa8, restart));
		add(new ShButton(40, 880, 380, 54, "Main menu", 20, 0xff3a506b, 0xff5c7fa8, () -> FlxG.switchState(() -> new MainMenuState())));

		// ---- enemies ----
		for (i in 0...3)
		{
			var x = CX + i * (CARD_W + CARD_GAP);
			var bg = new FlxSprite(x, EY);
			bg.makeGraphic(CARD_W, CARD_H, 0xffffffff);
			bg.color = 0xff3a2a33;
			add(bg);
			cardBg.push(bg);
			var hb = new FlxSprite(x + 12, EY + 62);
			hb.makeGraphic(CARD_W - 24, 18, 0xffffffff);
			hb.color = 0xffd2402b;
			hb.origin.set(0, 0);
			add(hb);
			cardHpBar.push(hb);
			cardName.push(text(x + 12, EY + 10, CARD_W - 24, "", 26, 0xffffffff));
			var role = text(x + 12, EY + 40, CARD_W - 24, "", 16, 0xffb8a0a8);
			cardRole.push(role);
			cardIntent.push(text(x + 12, EY + 92, CARD_W - 24, "", 20, 0xffffc9a0));
			cardFore.push(text(x + 12, EY + 186, CARD_W - 24, "", 22, 0xffffffff));
		}

		// ---- shelf ----
		text(CX, SY - 34, 900, "THE SHELF: shared tags buff, a WALL shields its neighbours", 18, 0xff8da0b3);
		for (i in 0...ShelfConfig.slots)
		{
			var x = slotX(i);
			var e = new FlxSprite(x - 4, SY - 4);
			e.makeGraphic(SLOT_W + 8, SLOT_H + 8, 0xffffffff);
			e.color = 0xffffe066;
			e.visible = false;
			add(e);
			slotEdge.push(e);
			var bg = new FlxSprite(x, SY);
			bg.makeGraphic(SLOT_W, SLOT_H, 0xffffffff);
			bg.color = 0xff2c3550;
			add(bg);
			slotBg.push(bg);
			slotText.push(text(x + 6, SY + 6, SLOT_W - 12, "", 16, 0xffffffff));
			slotAim.push(text(x, SY + SLOT_H + 6, SLOT_W, "", 16, 0xffff7a6a));
		}

		// ---- word bar and rack ----
		for (i in 0...ShelfConfig.rackSize)
		{
			var wv = new TileView(WORD_TILE);
			wv.setPosition(wordX(i), WY);
			wv.visible = false;
			add(wv);
			wordViews.push(wv);
			var rv = new TileView(RACK_TILE);
			rv.setPosition(rackX(i), RACK_Y);
			add(rv);
			rackViews.push(rv);
		}
		castBtn = new ShButton(CX, 915, 520, 90, "", 28, 0xffd2402b, 0xffff6a4d, castPressed);
		add(castBtn);
		cancelBtn = new ShButton(CX + 540, 915, 330, 90, "Cancel placing (Esc)", 22, 0xff3a506b, 0xff5c7fa8, cancelPlace);
		add(cancelBtn);

		// ---- right panel: forecast ----
		text(RX, 100, 420, "FORECAST", 22, 0xff8da0b3);
		fcWord = text(RX, 134, 420, "", 28, 0xffffffff);
		fcDetail = text(RX, 214, 420, "", 20, 0xffcfd8e3);
		fcNoise = text(RX, 470, 420, "", 22, 0xffe0a030);
		fcOutcome = text(RX, 590, 420, "", 20, 0xffffffff);
		text(RX, 760, 420, "LAST TURN", 22, 0xff8da0b3);
		feedText = text(RX, 794, 420, "", 18, 0xffcfd8e3);

		popText = text(1180, 24, 600, "", 44, 0xffffffff);
		popText.alpha = 0;
		hintText = text(40, 1040, 1840,
			"Click rack tiles or type to spell. Enter casts. A listed noun spawns a unit: click a shelf slot to place it (Esc backs out). Anything else fires as a shell at the front enemy. Longer words and BOMBs are loud; SUPPORT is quiet; Shush passes and cools the room.",
			17, 0xff8da0b3);

		overlay = new FlxGroup();
		var dim = new FlxSprite(0, 0);
		dim.makeGraphic(FlxG.width, FlxG.height, 0xff000000);
		dim.alpha = 0.7;
		overlay.add(dim);
		overText = text(0, 330, FlxG.width, "", 110, 0xffffffff);
		overText.alignment = CENTER;
		overSub = text(0, 480, FlxG.width, "", 40, 0xffffd24a);
		overSub.alignment = CENTER;
		overlay.add(overText);
		overlay.add(overSub);
		overlay.add(new ShButton(FlxG.width / 2 - 340, 620, 320, 100, "Play again", 36, 0xff2e8b57, 0xff3fa36b, restart));
		overlay.add(new ShButton(FlxG.width / 2 + 20, 620, 320, 100, "Main menu", 36, 0xff3a506b, 0xff5c7fa8, () -> FlxG.switchState(() -> new MainMenuState())));
		overlay.visible = false;
		overlay.active = false;
		add(overlay);
		overText.exists = true;
	}

	function text(x:Float, y:Float, w:Float, s:String, size:Int, colour:Int):FlxText
	{
		var t = new FlxText(x, y, w, s, size);
		t.setFormat(null, size, colour, LEFT);
		add(t);
		return t;
	}

	// ---- layout helpers ----
	function slotX(i:Int):Float
		return CX + i * (SLOT_W + SLOT_GAP);

	function wordX(i:Int):Float
		return CX + i * (WORD_TILE + 8);

	function rackX(i:Int):Float
		return CX + i * (RACK_TILE + RACK_GAP);

	// ---- actions ----
	function restart()
	{
		FlxG.switchState(() -> new ShelfState());
	}

	function clearWord()
	{
		if (phase == Over)
			return;
		composed = [];
		phase = Compose;
		dirty = true;
	}

	function cancelPlace()
	{
		if (phase == Place)
		{
			phase = Compose;
			dirty = true;
		}
	}

	function addRack(i:Int)
	{
		if (phase == Over || model.rack[i] == null)
			return;
		if (phase == Place)
			phase = Compose;
		if (composed.indexOf(i) >= 0)
			return;
		composed.push(i);
		dirty = true;
	}

	function removeAt(k:Int)
	{
		if (phase == Place)
			phase = Compose;
		composed.splice(k, 1);
		dirty = true;
	}

	function addLetter(l:String)
	{
		for (i in 0...model.rack.length)
			if (model.rack[i] != null && model.rack[i].letter == l && composed.indexOf(i) < 0)
			{
				addRack(i);
				return;
			}
	}

	function castPressed()
	{
		if (phase == Over)
			return;
		var inf = model.info(composed);
		if (!inf.valid)
			return;
		if (inf.arch == Shell)
			commit(0);
		else if (phase == Compose)
		{
			phase = Place;
			dirty = true;
		}
	}

	function shush()
	{
		if (phase == Over)
			return;
		model.shush();
		composed = [];
		phase = Compose;
		afterTurn("SHHH!", 0xff7bc47f);
	}

	function commit(slot:Int)
	{
		var inf = model.info(composed);
		if (!inf.valid)
			return;
		var pop = ShelfData.info(inf.arch);
		model.castWord(composed, slot);
		composed = [];
		phase = Compose;
		afterTurn(pop.pop, pop.colour);
	}

	function afterTurn(pop:String, colour:Int)
	{
		popText.text = pop;
		popText.color = colour;
		popTime = 1.4;
		popText.alpha = 1;
		hoverSlot = -1;
		dirty = true;
		if (model.board.state != Fighting)
		{
			phase = Over;
			overlay.visible = true;
			overlay.active = true;
			overText.text = model.board.state == Won ? "THE LIBRARY IS QUIET AGAIN" : "OVERDUE. FOREVER.";
			overText.size = 80;
			overSub.text = "Turns: " + (model.board.turn - 1) + "    Complaints: " + model.board.complaints;
		}
	}

	// ---- update ----
	override public function update(elapsed:Float)
	{
		super.update(elapsed);
		if (popTime > 0)
		{
			popTime -= elapsed;
			popText.alpha = Math.max(0, Math.min(1, popTime / 0.8));
		}
		if (phase == Over)
			return;

		if (FlxG.keys.justPressed.ESCAPE)
		{
			if (phase == Place)
				cancelPlace();
			else if (composed.length > 0)
				clearWord();
			else
				FlxG.switchState(() -> new MainMenuState());
		}
		if (FlxG.keys.justPressed.BACKSPACE && composed.length > 0)
			removeAt(composed.length - 1);
		if (FlxG.keys.justPressed.ENTER)
			castPressed();
		for (k in 0...letterKeys.length)
			if (FlxG.keys.anyJustPressed([letterKeys[k]]))
				addLetter(LETTERS.charAt(k));
		if (FlxG.keys.pressed.SHIFT && FlxG.keys.justPressed.ONE)
			addLetter("!");

		// hover and clicks
		hoverSlot = -1;
		var mx = FlxG.mouse.x;
		var my = FlxG.mouse.y;
		for (i in 0...ShelfConfig.slots)
			if (mx >= slotX(i) && mx <= slotX(i) + SLOT_W && my >= SY && my <= SY + SLOT_H)
				hoverSlot = i;
		if (FlxG.mouse.justPressed && !castBtn.over() && !cancelBtn.over())
		{
			if (phase == Place && hoverSlot >= 0)
				commit(hoverSlot);
			else
			{
				for (i in 0...model.rack.length)
					if (mx >= rackX(i) && mx <= rackX(i) + RACK_TILE && my >= RACK_Y && my <= RACK_Y + RACK_TILE)
					{
						if (composed.indexOf(i) >= 0)
							composed.remove(i);
						else
							addRack(i);
						dirty = true;
					}
				for (k in 0...composed.length)
					if (mx >= wordX(k) && mx <= wordX(k) + WORD_TILE && my >= WY && my <= WY + WORD_TILE)
					{
						removeAt(k);
						break;
					}
			}
		}

		var key = Std.string(phase) + "|" + composed.join(",") + "|" + (phase == Place ? hoverSlot : -1) + "|" + model.board.turn;
		if (dirty || key != lastKey)
		{
			lastKey = key;
			dirty = false;
			sync();
		}
	}

	// ---- drawing ----
	function sync()
	{
		var b = model.board;
		waveText.text = 'Wave ${b.wave + 1} of ${b.waveCount()}     Turn ${b.turn}';

		// rack and word bar
		for (i in 0...model.rack.length)
		{
			rackViews[i].setTile(model.rack[i]);
			rackViews[i].setSelected(composed.indexOf(i) >= 0);
			rackViews[i].alpha = composed.indexOf(i) >= 0 ? 0.35 : 1;
		}
		for (k in 0...wordViews.length)
		{
			if (k < composed.length)
				wordViews[k].setTile(model.rack[composed[k]]);
			else
				wordViews[k].visible = false;
		}

		var inf = model.info(composed);
		var fc:Null<Forecast> = null;
		if (inf.valid)
		{
			if (inf.arch == Shell)
				fc = model.forecast(inf, 0);
			else if (phase == Place && hoverSlot >= 0)
				fc = model.forecast(inf, hoverSlot);
		}

		syncLibraryAndNoise(inf, fc);
		syncEnemies(fc);
		syncShelf(inf);
		syncForecast(inf, fc);

		var spawn = inf.valid && inf.arch != Shell;
		castBtn.enabled = inf.valid && phase != Place;
		castBtn.setText(!inf.valid ? (inf.reason == "" ? "Spell a word" : inf.reason) : (spawn ? "CAST (Enter), then pick a slot" : "FIRE SHELL (Enter)"));
		cancelBtn.enabled = phase == Place;
		shushBtn.setText("SHUSH (pass the turn)\nNoise -" + ShelfConfig.shushNoise + ", redraw the rack");
		bagText.text = 'Bag: ${model.bag.length} tiles   Discard: ${model.discard.length}\nRack vowels: ${model.rackVowels()}';
		feedText.text = b.log.join("\n");
	}

	function syncLibraryAndNoise(inf:WordInfo, fc:Null<Forecast>)
	{
		var b = model.board;
		libBar.scale.x = Math.max(0.0001, Math.max(0, b.libHp) / ShelfConfig.libraryHp);
		libText.text = 'HP ${Math.ceil(Math.max(0, b.libHp))} / ${ShelfConfig.libraryHp}';
		if (fc != null && Math.round(fc.libAfter) != Math.round(fc.libBefore))
			libText.text += "   -> " + Math.ceil(Math.max(0, fc.libAfter));
		var max = ShelfConfig.noiseMax;
		noiseBar.scale.x = Math.max(0.0001, Math.min(1, b.noise / max));
		noiseBar.color = b.isRowdy() ? 0xffff8a30 : 0xffe0a030;
		var wouldBe = b.noise;
		if (inf.valid)
			wouldBe = Std.int(Math.max(0, b.noise + inf.noiseDelta));
		noiseGhost.scale.x = Math.max(0.0001, Math.min(1, wouldBe / max));
		noiseGhost.color = wouldBe >= max ? 0xffff4a3a : 0xff8a6a3a;
		var t = 'Noise ${b.noise} / $max' + (b.isRowdy() ? "   ROWDY: everything hits +" + Math.round(ShelfConfig.rowdyBonus * 100) + "%" : "");
		if (inf.valid && inf.noiseDelta != 0)
			t += "\nThis word: " + (inf.noiseDelta > 0 ? "+" : "") + inf.noiseDelta + " -> " + wouldBe;
		if (ShelfConfig.ambientNoise != 0)
			t += "\nRoom adds " + (ShelfConfig.ambientNoise > 0 ? "+" : "") + ShelfConfig.ambientNoise + " each turn";
		noiseText.text = t;
	}

	function syncEnemies(fc:Null<Forecast>)
	{
		var b = model.board;
		for (i in 0...3)
		{
			if (i >= b.enemies.length)
			{
				cardBg[i].visible = false;
				cardHpBar[i].visible = false;
				cardName[i].text = "";
				cardRole[i].text = "";
				cardIntent[i].text = "";
				cardFore[i].text = "";
				continue;
			}
			var e = b.enemies[i];
			cardBg[i].visible = true;
			cardHpBar[i].visible = true;
			cardBg[i].color = e.rage > 0 ? 0xff5a2a2a : 0xff3a2a33;
			cardName[i].text = e.name;
			cardRole[i].text = i == 0 ? "front (BRUISER hits it)" : (i == b.enemies.length - 1 ? "back (FLYER hits it)" : "middle");
			cardHpBar[i].scale.x = Math.max(0.0001, Math.max(0, e.hp) / e.maxHp);
			var it = e.intent();
			var line = e.stunned ? "Staggered: loses its next move." : it.label + " (" + e.dmg() + ")";
			if (!e.stunned && it.shelf)
			{
				var s = b.shelfTarget();
				line += s >= 0 ? " Aimed at slot " + (s + 1) + "." : " Shelf is empty, so the Library.";
			}
			if (e.rage > 0)
				line += "\nENRAGED x" + e.rage + " (+" + Math.round(e.rage * ShelfConfig.enrageStep * 100) + "%)";
			cardIntent[i].text = line;
			var f = "HP " + Math.ceil(Math.max(0, e.hp)) + " / " + Std.int(e.maxHp);
			cardFore[i].color = 0xffffffff;
			if (fc != null && i < fc.enemies.length && fc.enemies[i] == e)
			{
				var after = fc.enemies[i].hp;
				if (after <= 0)
				{
					f += "  ->  FALLS";
					cardFore[i].color = 0xff7bf08f;
				}
				else if (after < e.hp - 0.5)
				{
					f += "  ->  " + Math.ceil(after);
					cardFore[i].color = 0xffffd24a;
				}
			}
			cardFore[i].text = f;
		}
	}

	function syncShelf(inf:WordInfo)
	{
		var b = model.board;
		for (i in 0...ShelfConfig.slots)
		{
			var u = b.shelf[i];
			var hover = phase == Place && hoverSlot == i;
			slotEdge[i].visible = hover || (phase == Place);
			slotEdge[i].color = hover ? 0xffffe066 : 0xff5a6a90;
			slotAim[i].text = "";
			if (u == null)
			{
				slotBg[i].color = hover ? 0xff3a4a70 : 0xff2c3550;
				slotText[i].text = hover && inf.valid ? "NEW\n" + inf.word.toUpperCase() : "empty\nslot " + (i + 1);
				slotText[i].color = 0xff8da0b3;
				continue;
			}
			var a = ShelfData.info(u.arch);
			slotBg[i].color = a.colour;
			slotText[i].color = 0xff101010;
			var mult = b.adjMult(u, i);
			var t = u.word.toUpperCase() + (u.single ? "" : "  x" + u.alive() + "/" + u.n);
			t += "\n" + a.name;
			t += "\nOut " + Math.round(b.output(u, i)) + (mult > 1 ? "  (x" + Math.round(mult * 100) / 100 + ")" : "");
			t += u.targetable() ? "\nHP " + Math.ceil(u.hp) : "\nno HP";
			t += u.arch == Bomb ? (u.age >= 1 ? "\nBLASTS now" : "\nFuse: next turn") : "\nLeaves in " + u.life;
			var m = b.tagMatches(u, i);
			if (m.length > 0)
				t += "\nlinked " + m.length;
			if (b.fortified(u, i))
				t += "\nfortified";
			if (hover)
				t += "\n(replaced)";
			slotText[i].text = t;
		}
		// aimed shelf attacks
		var aim = b.shelfTarget();
		if (aim >= 0)
		{
			var who = [];
			for (e in b.enemies)
				if (!e.stunned && e.intent().shelf)
					who.push(e.name);
			if (who.length > 0)
				slotAim[aim].text = "^ " + who.join(", ") + " aims here";
		}
	}

	function syncForecast(inf:WordInfo, fc:Null<Forecast>)
	{
		var b = model.board;
		fcNoise.text = "";
		fcOutcome.text = "";
		if (composed.length == 0)
		{
			fcWord.text = "Spell a word";
			fcWord.color = 0xff8da0b3;
			var s = "";
			for (a in [Arch.Swarm, Arch.Bruiser, Arch.Flyer, Arch.Turret, Arch.Bomb, Arch.Wall, Arch.Support, Arch.Zone])
			{
				var i = ShelfData.info(a);
				s += i.name + ": " + i.blurb + "\n";
			}
			fcDetail.text = s;
			fcDetail.size = 16;
			return;
		}
		fcDetail.size = 20;
		if (!inf.valid)
		{
			fcWord.text = inf.word.toUpperCase() + (inf.bangs > 0 ? "!" : "");
			fcWord.color = 0xffff7a6a;
			fcDetail.text = inf.reason;
			return;
		}
		var a = ShelfData.info(inf.arch);
		fcWord.text = inf.word.toUpperCase() + (inf.bangs > 0 ? " " + StringTools.rpad("", "!", inf.bangs) : "");
		fcWord.color = a.colour;
		var d = "";
		if (inf.arch == Shell)
			d = "Plain shell: " + Math.round(inf.power * ShelfConfig.shellScale) + " damage to the front enemy, once.\n(Not a listed noun, so no unit.)";
		else
		{
			d = a.name + (inf.pack ? " PACK x" + inf.n : " (single, big)") + "   tags: " + inf.noun.tags.join(", ");
			var out = inf.power * ShelfConfig.spawnScale * (inf.pack ? 1.0 : ShelfConfig.singleBonus);
			d += "\nOutput about " + Math.round(out) + " per turn, for " + a.life + " turns.\n" + a.blurb;
			if (phase == Compose)
				d += "\n\nPress Enter, then click a slot.";
			else if (fc != null)
				d += "\n\nHere: neighbours give x" + Math.round(fc.adj * 100) / 100 + (fc.adj > 1 ? " (linked)" : " (no linked neighbours)");
			else
				d += "\n\nHover a slot to see the forecast.";
		}
		fcDetail.text = d;

		var after = Std.int(Math.max(0, b.noise + inf.noiseDelta));
		var n = "Noise " + b.noise + " -> " + after + "  (" + (inf.noiseDelta >= 0 ? "+" : "") + inf.noiseDelta + ")";
		var parts = [];
		if (inf.len >= 5)
			parts.push("long word");
		if (inf.len <= 3)
			parts.push("whisper");
		if (a.noise != 0)
			parts.push(a.name.toLowerCase() + (a.noise > 0 ? " +" : " ") + a.noise);
		if (inf.bangs > 0)
			parts.push("! +" + inf.bangs * ShelfConfig.bangNoise);
		if (parts.length > 0)
			n += "\n(" + parts.join(", ") + ")";
		if (ShelfConfig.ambientNoise != 0)
			n += "\nThe room adds " + (ShelfConfig.ambientNoise > 0 ? "+" : "") + ShelfConfig.ambientNoise + " at turn end.";
		var complains = b.noise + inf.noiseDelta >= ShelfConfig.noiseMax || (fc != null && fc.complaint);
		if (complains)
			n += "\nTHE LIBRARY WILL COMPLAIN: every enemy enraged";
		fcNoise.text = n;
		fcNoise.color = complains ? 0xffff5a4a : (b.noise + inf.noiseDelta >= ShelfConfig.rowdyAt ? 0xffff9a40 : 0xffe0a030);

		if (fc != null)
		{
			var o = "AFTER THIS TURN\n";
			for (i in 0...fc.enemies.length)
			{
				var e = fc.enemies[i];
				o += e.name + ": " + Math.ceil(Math.max(0, fc.hpBefore[i])) + " -> " + (e.hp <= 0 ? "falls" : Std.string(Math.ceil(e.hp))) + "\n";
			}
			o += "Library: " + Math.ceil(Math.max(0, fc.libBefore)) + " -> " + Math.ceil(Math.max(0, fc.libAfter)) + "\n";
			if (fc.waveCleared)
				o += "WAVE CLEARED\n";
			if (fc.state == Won)
				o += "YOU WIN\n";
			if (fc.state == Lost)
				o += "THE LIBRARY FALLS\n";
			fcOutcome.text = o;
			fcOutcome.color = fc.state == Lost ? 0xffff5a4a : 0xffffffff;
		}
	}
}
