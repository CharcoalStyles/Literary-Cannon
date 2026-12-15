package rackgrid;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.group.FlxGroup;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import rackgrid.RackGridConfig.Variant;
import rackgrid.RackGridModel.BattleState;
import rackgrid.RackGridModel.PageResult;
import states.MainMenuState;
import utils.GlobalState;

private enum Phase
{
	Idle;
	Flurry;
	Big;
	PageEnd;
	Over;
	Pick;
}

private enum PickFrom
{
	Rack(i:Int);
	Grid(i:Int);
}

/** A plain rectangle button. **/
private class RgButton extends FlxSpriteGroup
{
	public var label:FlxText;
	public var enabled:Bool = true;
	public var baseColour:Int;
	public var hoverColour:Int;

	var bg:FlxSprite;
	var w:Int;
	var h:Int;
	var cb:() -> Void;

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
		label.y = (h - label.height) / 2; // relative to the group; add() offsets it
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
 * Rack + grid prototype. Place tiles from the 7-tile rack into the 16-slot grid (each placed tile is refilled from the bag),
 * then FIRE: every word of 3+ letters traceable through the grid scores, and the words are revealed one by one.
 * Page scores add up toward the battle target over a few pages. All rules are in RackGridModel; all numbers in RackGridConfig.
 **/
class RackGridState extends FlxState
{
	static var dict:RackGridDictionary;

	// layout (the window is 1920x1080)
	static inline var GAP = 10;
	static inline var GX = 470;
	static inline var GY = 150;
	static inline var RACK_TILE = 120;
	static inline var RACK_GAP = 14;
	static inline var RACK_Y = 880;

	/** Slot size, worked out from the grid size so the grid always fits the same area. **/
	var cell:Int = 150;
	var model:RackGridModel;
	var phase:Phase = Idle;

	var slotBgs:Array<FlxSprite> = [];
	var gridViews:Array<TileView> = [];
	var rackViews:Array<TileView> = [];
	var ghost:TileView;
	var selected:Null<PickFrom> = null;
	var pressX:Float = 0;
	var pressY:Float = 0;
	var dragging:Bool = false;
	var ignoreRelease:Bool = false;

	var autoFillSetting:Bool = RackGridConfig.autoFillOnFire;

	/** Auto-fill is a variant A option only. In B and C the rack tiles are never placed for the player: Fire scores the grid as it stands. **/
	var autoFill(get, never):Bool;

	function get_autoFill():Bool
		return autoFillSetting && RackGridConfig.variant == Standard;
	var preview:Bool = RackGridConfig.livePreview;

	// text
	var titleText:FlxText;
	var statusText:FlxText;
	var previewText:FlxText;
	var bagText:FlxText;
	var pageScoreText:FlxText;
	var popText:FlxText;
	var popScoreText:FlxText;
	var feedText:FlxText;
	var hintText:FlxText;
	var barBg:FlxSprite;
	var bar:FlxSprite;
	var fireBtn:RgButton;
	var modeBtn:RgButton;
	var previewBtn:RgButton;
	var discardBtn:RgButton;
	var gridLabel:FlxText;
	var variantLabel:FlxText;
	var specialsLabel:FlxText;
	var pickedLabel:FlxText;
	var wordLabel:FlxText;

	// end overlay
	var overlay:FlxGroup;
	var overText:FlxText;
	var overSub:FlxText;

	// reveal
	var result:Null<PageResult>;
	var revealIdx:Int = 0;
	var bigStart:Int = 0;
	var flurryAcc:Float = 0;
	var timer:Float = 0;
	var delay:Float = 0;
	var shownPage:Int = 0;
	var shownHits:Array<Int> = [];
	var feed:Array<String> = [];

	override public function create()
	{
		super.create();
		FlxG.mouse.visible = true;
		bgColor = 0xff1d2230;

		if (dict == null)
			dict = new RackGridDictionary(FlxG.plugins.get(GlobalState).wordList);
		model = new RackGridModel(dict);
		cell = Std.int((630 - GAP * (model.size - 1)) / model.size);

		titleText = text(40, 24, 900, "Rack + Grid prototype", 36, 0xffffd24a);
		hintText = text(40, 1040, 1840, "Click a rack tile, then a slot (or drag it); click a placed tile to move or swap it. D discards the selected rack tile. Words run along rows and columns only. Space or Enter fires, and skips the reveal. Esc leaves.", 18, 0xff8da0b3);

		// slots
		for (i in 0...model.size * model.size)
		{
			var s = new FlxSprite(slotX(i), slotY(i));
			s.makeGraphic(cell, cell, 0xffffffff);
			s.color = 0xff2c3550;
			add(s);
			slotBgs.push(s);
		}
		for (i in 0...model.size * model.size)
		{
			var v = new TileView(cell);
			v.setPosition(slotX(i), slotY(i));
			v.visible = false;
			add(v);
			gridViews.push(v);
			shownHits.push(0);
		}
		for (i in 0...model.rack.length)
		{
			var v = new TileView(RACK_TILE);
			v.setPosition(rackX(i), RACK_Y);
			add(v);
			rackViews.push(v);
		}

		// left panel
		bagText = text(40, 165, 380, "", 24, 0xffffffff);
		variantLabel = text(40, 358, 250, "", 20, 0xffffd24a);
		add(new RgButton(290, 352, 60, 46, "<", 24, 0xff3a506b, 0xff5c7fa8, () -> changeSetting(4, -1)));
		add(new RgButton(360, 352, 60, 46, ">", 24, 0xff3a506b, 0xff5c7fa8, () -> changeSetting(4, 1)));
		gridLabel = text(40, 412, 250, "", 20, 0xffffffff);
		add(new RgButton(290, 406, 60, 46, "-", 24, 0xff3a506b, 0xff5c7fa8, () -> changeSetting(0, -1)));
		add(new RgButton(360, 406, 60, 46, "+", 24, 0xff3a506b, 0xff5c7fa8, () -> changeSetting(0, 1)));
		wordLabel = text(40, 466, 250, "", 20, 0xffffffff);
		add(new RgButton(290, 460, 60, 46, "-", 24, 0xff3a506b, 0xff5c7fa8, () -> changeSetting(1, -1)));
		add(new RgButton(360, 460, 60, 46, "+", 24, 0xff3a506b, 0xff5c7fa8, () -> changeSetting(1, 1)));
		specialsLabel = text(40, 520, 250, "", 20, 0xffffffff);
		add(new RgButton(290, 514, 60, 46, "-", 24, 0xff3a506b, 0xff5c7fa8, () -> changeSetting(2, -1)));
		add(new RgButton(360, 514, 60, 46, "+", 24, 0xff3a506b, 0xff5c7fa8, () -> changeSetting(2, 1)));
		pickedLabel = text(40, 574, 250, "", 20, 0xffffffff);
		add(new RgButton(290, 568, 60, 46, "-", 24, 0xff3a506b, 0xff5c7fa8, () -> changeSetting(3, -1)));
		add(new RgButton(360, 568, 60, 46, "+", 24, 0xff3a506b, 0xff5c7fa8, () -> changeSetting(3, 1)));
		modeBtn = new RgButton(40, 630, 380, 54, "", 20, 0xff3a506b, 0xff5c7fa8, () ->
		{
			if (RackGridConfig.variant == Standard)
				autoFillSetting = !autoFillSetting;
			refreshButtons();
		});
		add(modeBtn);
		previewBtn = new RgButton(40, 692, 380, 54, "", 20, 0xff3a506b, 0xff5c7fa8, () ->
		{
			preview = !preview;
			refreshButtons();
			syncPreview();
		});
		add(previewBtn);
		add(new RgButton(40, 754, 380, 54, "Restart battle", 20, 0xff3a506b, 0xff5c7fa8, restart));
		add(new RgButton(40, 816, 380, 54, "Main menu", 20, 0xff3a506b, 0xff5c7fa8, () -> FlxG.switchState(() -> new MainMenuState())));
		discardBtn = new RgButton(40, 910, 260, 100, "", 24, 0xff7a4a8a, 0xffa064b4, discardSelected);
		add(discardBtn);

		// right panel
		statusText = text(1200, 150, 640, "", 30, 0xffffffff);
		barBg = new FlxSprite(1200, 260);
		barBg.makeGraphic(640, 26, 0xffffffff);
		barBg.color = 0xff2c3550;
		add(barBg);
		bar = new FlxSprite(1200, 260);
		bar.makeGraphic(640, 26, 0xffffffff);
		bar.color = 0xff4cd07d;
		bar.origin.set(0, 0);
		add(bar);
		pageScoreText = text(1200, 310, 640, "", 44, 0xff9fe0ff);
		previewText = text(1200, 380, 640, "", 22, 0xff8da0b3);
		feedText = text(1200, 430, 640, "", 26, 0xffffffff);

		fireBtn = new RgButton(1290, 800, 560, 170, "FIRE NOW!", 72, 0xffd2402b, 0xffff6a4d, fire);
		add(fireBtn);

		popText = text(GX, 40, 630, "", 56, 0xffffffff);
		popText.alignment = CENTER;
		popScoreText = text(GX, 98, 630, "", 40, 0xffffd24a);
		popScoreText.alignment = CENTER;

		ghost = new TileView(RACK_TILE);
		ghost.visible = false;
		ghost.alpha = 0.85;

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
		overlay.add(new RgButton(FlxG.width / 2 - 340, 620, 320, 100, "Play again", 36, 0xff2e8b57, 0xff3fa36b, restart));
		overlay.add(new RgButton(FlxG.width / 2 + 20, 620, 320, 100, "Main menu", 36, 0xff3a506b, 0xff5c7fa8, () -> FlxG.switchState(() -> new MainMenuState())));
		overlay.visible = false;
		overlay.active = false;

		buildPickOverlay();
		add(ghost);
		add(overlay);
		add(pickOverlay);
		overText.exists = true;
		refreshButtons();
		syncAll();
		startPickIfNeeded();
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
		return GX + (i % model.size) * (cell + GAP);

	function slotY(i:Int):Float
		return GY + Std.int(i / model.size) * (cell + GAP);

	function rackX(i:Int):Float
	{
		var total = model.rack.length * RACK_TILE + (model.rack.length - 1) * RACK_GAP;
		return GX + (model.size * (cell + GAP) - GAP) / 2 - total / 2 + i * (RACK_TILE + RACK_GAP);
	}

	function hit():Null<PickFrom>
	{
		var mx = FlxG.mouse.x;
		var my = FlxG.mouse.y;
		for (i in 0...model.slots.length)
			if (mx >= slotX(i) && mx <= slotX(i) + cell && my >= slotY(i) && my <= slotY(i) + cell)
				return Grid(i);
		for (i in 0...model.rack.length)
			if (mx >= rackX(i) && mx <= rackX(i) + RACK_TILE && my >= RACK_Y && my <= RACK_Y + RACK_TILE)
				return Rack(i);
		return null;
	}

	// ---- syncing views to the model ----
	function syncAll()
	{
		for (i in 0...model.slots.length)
		{
			gridViews[i].setTile(model.slots[i].lost ? null : model.slots[i].tile);
			gridViews[i].setPinned(model.slots[i].pinned);
			slotBgs[i].visible = !model.slots[i].lost;
		}
		for (i in 0...model.rack.length)
			rackViews[i].setTile(model.rack[i]);
		syncSelection();
		syncHud();
		syncPreview();
	}

	function syncSelection()
	{
		for (v in gridViews)
			v.setSelected(false);
		for (v in rackViews)
			v.setSelected(false);
		refreshDiscard();
		if (selected != null)
			switch (selected)
			{
				case Rack(i):
					rackViews[i].setSelected(true);
				case Grid(i):
					gridViews[i].setSelected(true);
			}
	}

	function syncHud()
	{
		statusText.text = 'Battle target ${model.total} / ${model.target}\nPage ${model.page} of ${model.pages}';
		var frac = Math.min(1, model.total / model.target);
		bar.scale.x = Math.max(0.0001, frac);
		bagText.text = 'Bag: ${model.bag.length} tiles\nDiscard: ${model.discard.length}\nRack vowels: ${model.rackVowels()} (min ${RackGridConfig.minRackVowels})\nGrid: ${model.placedCount()} / ${model.slots.length} filled';
		var empty = model.emptySlotCount();
		fireBtn.enabled = phase == Idle;
		refreshDiscard();
		fireBtn.label.size = autoFill && empty > 0 && phase == Idle ? 48 : 72;
		fireBtn.setText(autoFill && empty > 0 && phase == Idle ? "FIRE NOW!\n(auto-fills " + Std.int(Math.min(empty, rackCount())) + " slots)" : "FIRE NOW!");
	}

	function refreshDiscard()
	{
		var onRack = selected != null && switch (selected)
		{
			case Rack(_): true;
			default: false;
		};
		discardBtn.enabled = phase == Idle && onRack && model.discardsLeft > 0;
		discardBtn.setText("Discard tile (D)\n" + model.discardsLeft + " left this page");
	}

	function discardSelected()
	{
		if (phase != Idle || selected == null)
			return;
		switch (selected)
		{
			case Rack(i):
				if (model.discardFromRack(i))
				{
					selected = null;
					syncAll();
					pop(rackViews[i]);
				}
			default:
		}
	}

	/** which: 0 grid size, 1 minimum word length, 2 specials owned, 3 specials picked (variant C), 4 variant. Applies by starting a fresh battle. **/
	function changeSetting(which:Int, d:Int)
	{
		switch (which)
		{
			case 0:
				RackGridConfig.gridSize = Std.int(Math.max(3, Math.min(7, RackGridConfig.gridSize + d)));
			case 1:
				RackGridConfig.minWordLength = Std.int(Math.max(3, Math.min(6, RackGridConfig.minWordLength + d)));
			case 2:
				RackGridConfig.specialsOwned = Std.int(Math.max(0, Math.min(16, RackGridConfig.specialsOwned + d)));
				RackGridConfig.specialsPicked = Std.int(Math.min(RackGridConfig.specialsPicked, RackGridConfig.specialsOwned));
			case 3:
				if (RackGridConfig.variant != Picked)
					return;
				RackGridConfig.specialsPicked = Std.int(Math.max(0, Math.min(RackGridConfig.specialsOwned, RackGridConfig.specialsPicked + d)));
			default:
				var all = [Variant.Standard, Variant.Scattered, Variant.Picked];
				var idx = (all.indexOf(RackGridConfig.variant) + d + all.length) % all.length;
				RackGridConfig.applyVariantDefaults(all[idx]);
		}
		FlxG.switchState(() -> new RackGridState());
	}

	function rackCount():Int
	{
		var n = 0;
		for (t in model.rack)
			if (t != null)
				n++;
		return n;
	}

	function syncPreview()
	{
		if (!preview || phase != Idle)
		{
			previewText.text = phase == Idle ? "Live preview off" : "";
			return;
		}
		var r = model.score();
		previewText.text = 'Grid as it stands: ${r.words.length} words, ${r.total} points';
	}

	function refreshButtons()
	{
		variantLabel.text = switch (RackGridConfig.variant)
		{
			case Standard: "A: standard";
			case Scattered: "B: scattered specials";
			case Picked: "C: picked specials";
		};
		gridLabel.text = "Grid: " + RackGridConfig.gridSize + " x " + RackGridConfig.gridSize;
		wordLabel.text = "Min word: " + RackGridConfig.minWordLength + " letters";
		specialsLabel.text = "Specials owned: " + RackGridConfig.specialsOwned;
		pickedLabel.text = RackGridConfig.variant == Picked ? "Picked for grid: " + RackGridConfig.specialsPicked : "Picked: (variant C only)";
		pickedLabel.color = RackGridConfig.variant == Picked ? 0xffffffff : 0xff6a7a8c;
		modeBtn.setText(RackGridConfig.variant != Standard ? "Fire: scores grid as it stands (auto-fill is A only)" : "Fire: " + (autoFill ? "auto-fill empty slots" : "score grid as it stands"));
		modeBtn.enabled = RackGridConfig.variant == Standard;
		previewBtn.setText("Live preview: " + (preview ? "on" : "off"));
		syncHud();
	}

	function restart()
	{
		model.newBattle();
		phase = Idle;
		selected = null;
		result = null;
		feed = [];
		feedText.text = "";
		pageScoreText.text = "";
		popText.text = "";
		popScoreText.text = "";
		overlay.visible = false;
		overlay.active = false;
		for (i in 0...shownHits.length)
			shownHits[i] = 0;
		syncAll();
		startPickIfNeeded();
	}

	// ---- input ----
	override public function update(elapsed:Float)
	{
		super.update(elapsed);
		if (FlxG.keys.justPressed.ESCAPE)
			FlxG.switchState(() -> new MainMenuState());

		switch (phase)
		{
			case Idle:
				handleInput();
				if (FlxG.keys.justPressed.SPACE || FlxG.keys.justPressed.ENTER)
					fire();
				if (FlxG.keys.justPressed.D)
					discardSelected();
			case Flurry:
				if (skipPressed())
					finishRevealNow();
				else
					updateFlurry(elapsed);
			case Big:
				if (skipPressed())
					finishRevealNow();
				else
					updateBig(elapsed);
			case PageEnd:
				timer -= elapsed;
				if (timer <= 0 || skipPressed())
					endPage();
			case Over:
				if (FlxG.keys.justPressed.R)
					restart();
			case Pick:
				handlePick();
		}
	}

	function skipPressed():Bool
		return FlxG.keys.justPressed.SPACE || FlxG.keys.justPressed.ENTER || (FlxG.mouse.justPressed && !fireBtn.over());

	function handleInput()
	{
		var mx = FlxG.mouse.x;
		var my = FlxG.mouse.y;
		if (FlxG.mouse.justPressed)
		{
			pressX = mx;
			pressY = my;
			dragging = false;
			ignoreRelease = false;
			var h = hit();
			if (h != null)
			{
				if (selected != null)
				{
					act(h);
					ignoreRelease = true;
				}
				else if (tileAt(h) != null && !isPinned(h))
					selected = h;
				syncSelection();
			}
			else if (selected != null && !over(fireBtn) && !over(modeBtn) && !over(previewBtn))
			{
				selected = null;
				syncSelection();
			}
		}
		if (FlxG.mouse.pressed && selected != null && !ignoreRelease)
		{
			if (!dragging && Math.abs(mx - pressX) + Math.abs(my - pressY) > 14)
				dragging = true;
		}
		if (dragging && selected != null)
		{
			ghost.setTile(tileAt(selected));
			ghost.setPosition(mx - RACK_TILE / 2, my - RACK_TILE / 2);
			ghost.visible = true;
		}
		else
			ghost.visible = false;
		if (FlxG.mouse.justReleased)
		{
			if (dragging && selected != null && !ignoreRelease)
			{
				var h = hit();
				if (h != null)
					act(h);
				else
				{
					selected = null;
					syncSelection();
				}
			}
			dragging = false;
			ghost.visible = false;
		}
	}

	function isPinned(p:PickFrom):Bool
		return switch (p)
		{
			case Grid(i): model.slots[i].pinned;
			default: false;
		}

	function over(b:RgButton):Bool
		return b.over();

	function tileAt(p:PickFrom):Null<TileSpec>
		return switch (p)
		{
			case Rack(i): model.rack[i];
			case Grid(i): model.slots[i].tile;
		}

	/** Do whatever "selection onto target" means. **/
	function act(target:PickFrom)
	{
		var sel = selected;
		if (sel == null)
			return;
		switch [sel, target]
		{
			case [Rack(r), Grid(g)]:
				if (model.placeFromRack(r, g))
				{
					selected = null;
					syncAll();
					pop(gridViews[g]);
					pop(rackViews[r]);
				}
				else if (model.slots[g].tile != null && !model.slots[g].pinned)
					selected = target; // chose a placed tile instead
			case [Grid(a), Grid(b)]:
				if (a == b)
					selected = null;
				else if (model.moveInGrid(a, b))
				{
					selected = null;
					syncAll();
					pop(gridViews[b]);
				}
			case [_, Rack(r)]:
				selected = model.rack[r] != null && !sameRack(sel, r) ? target : null;
			default:
		}
		syncSelection();
	}

	function sameRack(p:PickFrom, r:Int):Bool
		return switch (p)
		{
			case Rack(i): i == r;
			default: false;
		}

	function pop(v:FlxSpriteGroup, from:Float = 1.18)
	{
		v.scale.set(from, from);
		FlxTween.tween(v.scale, {x: 1, y: 1}, 0.18, {ease: FlxEase.backOut});
	}

	// ---- variant C: pick which specials go on the grid ----
	var pickOverlay:FlxGroup;
	var pickViews:Array<TileView> = [];
	var pickSel:Array<Bool> = [];
	var pickTitle:FlxText;
	var pickStart:RgButton;

	function buildPickOverlay()
	{
		pickOverlay = new FlxGroup();
		var dim = new FlxSprite(0, 0);
		dim.makeGraphic(FlxG.width, FlxG.height, 0xff000000);
		dim.alpha = 0.8;
		pickOverlay.add(dim);
		pickTitle = new FlxText(0, 200, FlxG.width, "", 44);
		pickTitle.setFormat(null, 44, 0xffffd24a, CENTER);
		pickOverlay.add(pickTitle);
		var sub = new FlxText(0, 270, FlxG.width, "Picked specials are placed on random slots of the grid at the start of every page. The rest go into the bag as random draws.", 24);
		sub.setFormat(null, 24, 0xff9fb3c8, CENTER);
		pickOverlay.add(sub);
		pickStart = new RgButton(FlxG.width / 2 - 200, 760, 400, 100, "Start", 40, 0xff2e8b57, 0xff3fa36b, confirmPick);
		pickOverlay.add(pickStart);
		pickOverlay.visible = false;
		pickOverlay.active = false;
	}

	function startPickIfNeeded()
	{
		if (!model.pickPending)
			return;
		phase = Pick;
		for (v in pickViews)
			pickOverlay.remove(v, true);
		pickViews = [];
		pickSel = [];
		var perRow = 8;
		var n = model.owned.length;
		for (i in 0...n)
		{
			var v = new TileView(110);
			v.setTile(model.owned[i]);
			var row = Std.int(i / perRow);
			var inRow = Std.int(Math.min(perRow, n - row * perRow));
			v.setPosition(FlxG.width / 2 - (inRow * 124 - 14) / 2 + (i % perRow) * 124, 380 + row * 140);
			pickOverlay.add(v);
			pickViews.push(v);
			pickSel.push(false);
		}
		refreshPick();
		pickOverlay.visible = true;
		pickOverlay.active = true;
	}

	function pickLimit():Int
		return Std.int(Math.min(RackGridConfig.specialsPicked, model.owned.length));

	function pickCount():Int
	{
		var n = 0;
		for (b in pickSel)
			if (b)
				n++;
		return n;
	}

	function refreshPick()
	{
		for (i in 0...pickViews.length)
			pickViews[i].setSelected(pickSel[i]);
		pickTitle.text = "Pick " + pickLimit() + " of your " + model.owned.length + " special tiles  (" + pickCount() + " picked)";
		pickStart.enabled = pickCount() == pickLimit();
	}

	function handlePick()
	{
		if (!FlxG.mouse.justPressed)
			return;
		for (i in 0...pickViews.length)
		{
			var v = pickViews[i];
			if (FlxG.mouse.x >= v.x && FlxG.mouse.x <= v.x + 110 && FlxG.mouse.y >= v.y && FlxG.mouse.y <= v.y + 110)
			{
				if (pickSel[i])
					pickSel[i] = false;
				else if (pickCount() < pickLimit())
					pickSel[i] = true;
				refreshPick();
				return;
			}
		}
	}

	function confirmPick()
	{
		if (!pickStart.enabled)
			return;
		model.confirmPicks([for (i in 0...pickSel.length) if (pickSel[i]) model.owned[i]]);
		pickOverlay.visible = false;
		pickOverlay.active = false;
		phase = Idle;
		syncAll();
	}

	// ---- fire and reveal ----
	function fire()
	{
		if (phase != Idle)
			return;
		selected = null;
		dragging = false;
		ghost.visible = false;
		result = model.fire(autoFill);
		syncAll();
		syncPreviewOff();
		for (i in 0...shownHits.length)
		{
			shownHits[i] = 0;
			gridViews[i].setHits(0);
		}
		shownPage = 0;
		pageScoreText.text = "Page score: 0";
		feed = [];
		feedText.text = "";
		popText.text = "";
		popScoreText.text = "";
		revealIdx = 0;
		var n = result.words.length;
		bigStart = Std.int(Math.max(0, n - RackGridConfig.revealBigWords));
		flurryAcc = 0;
		delay = RackGridConfig.revealFirstDelay;
		timer = 0.35;
		phase = bigStart > 0 ? Flurry : Big;
		if (n == 0)
		{
			popText.text = "No words";
			phase = PageEnd;
			timer = 1.2;
		}
		syncHud();
	}

	function syncPreviewOff()
		previewText.text = "";

	function addWord(i:Int)
	{
		var f = result.words[i];
		shownPage += f.score;
		for (p in f.path)
		{
			shownHits[p]++;
			gridViews[p].setHits(shownHits[p]);
		}
	}

	function updateFlurry(elapsed:Float)
	{
		timer -= elapsed;
		if (timer > 0)
			return;
		flurryAcc += elapsed * bigStart / RackGridConfig.revealFlurrySeconds;
		while (flurryAcc >= 1 && revealIdx < bigStart)
		{
			flurryAcc -= 1;
			addWord(revealIdx);
			popText.text = result.words[revealIdx].word.toUpperCase();
			popText.size = 40;
			revealIdx++;
		}
		pageScoreText.text = "Page score: " + shownPage;
		popScoreText.text = revealIdx + " / " + result.words.length + " words";
		if (revealIdx >= bigStart)
		{
			phase = Big;
			timer = 0.4;
			popScoreText.text = "";
		}
	}

	function updateBig(elapsed:Float)
	{
		timer -= elapsed;
		if (timer > 0)
			return;
		if (revealIdx >= result.words.length)
		{
			popText.text = "PAGE: +" + result.total;
			popText.size = 64;
			popScoreText.text = "";
			pop(cast popText, 1.4);
			phase = PageEnd;
			timer = 1.6;
			return;
		}
		var f = result.words[revealIdx];
		for (g in gridViews)
			g.lit(false, null);
		for (p in f.path)
			gridViews[p].lit(true, model.slots[p].tile);
		addWord(revealIdx);
		popText.text = f.word.toUpperCase();
		popText.size = 56;
		popScoreText.text = "+" + f.score + scoreDetail(f);
		pop(cast popText, 1.25);
		pop(cast popScoreText, 1.35);
		pageScoreText.text = "Page score: " + shownPage;
		pop(cast pageScoreText, 1.12);
		feed.push(f.word.toUpperCase() + "  +" + f.score);
		while (feed.length > 10)
			feed.shift();
		feedText.text = feed.join("\n");
		revealIdx++;
		var last = revealIdx >= result.words.length;
		delay = Math.max(RackGridConfig.revealMinDelay, delay * RackGridConfig.revealSpeedup);
		timer = last ? delay + 0.35 : delay;
	}

	function scoreDetail(f:WordFinder.FoundWord):String
	{
		var s = "";
		if (f.flat > 0)
			s += "  (+" + f.flat + " bonus)";
		if (f.mult > 1)
			s += "  (x" + f.mult + ")";
		return s;
	}

	function finishRevealNow()
	{
		for (i in revealIdx...result.words.length)
			addWord(i);
		revealIdx = result.words.length;
		for (g in gridViews)
			g.lit(false, null);
		pageScoreText.text = "Page score: " + shownPage;
		popText.text = "PAGE: +" + result.total;
		popText.size = 64;
		popScoreText.text = "";
		phase = PageEnd;
		timer = 1.0;
	}

	function endPage()
	{
		for (g in gridViews)
			g.lit(false, null);
		model.finishPage(result);
		popText.text = "";
		popScoreText.text = "";
		pageScoreText.text = "";
		feedText.text = "";
		phase = Idle;
		syncAll();
		switch (model.state)
		{
			case Placing:
			case Won:
				showOver("BATTLE WON!", 0xff7dff9b);
			case Lost:
				showOver("OUT OF PAGES", 0xffff7a6b);
		}
	}

	function showOver(msg:String, colour:Int)
	{
		phase = Over;
		overText.text = msg;
		overText.color = colour;
		overSub.text = 'Total ${model.total} / ${model.target} over ${model.page} page' + (model.page > 1 ? "s" : "");
		overlay.visible = true;
		overlay.active = true;
	}
}
