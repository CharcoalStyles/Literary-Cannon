package playtests;

import flixel.FlxG;
import flixel.FlxState;
import flixel.text.FlxText;
import playtests.Ui;
import states.MainMenuState;
import utils.GlobalState;

/** Shared base for the playtest scenes: grid + Path selection + live word preview + tweak panel. Esc returns to the menu. **/
class GridScene extends FlxState
{
	var gs:GlobalState;
	var model:GridModel;
	var view:GridView;
	var panel:Panel;
	var preview:FlxText;
	var msg:FlxText;

	var title:String = "Playtest";
	var help:String = "";
	var gridSize:Int = 5;
	var minLen:Int = 3;
	var diagonals:Bool = true;

	override public function create()
	{
		super.create();
		FlxG.mouse.visible = true;
		bgColor = 0xff1b2733;
		gs = FlxG.plugins.get(GlobalState);

		model = new GridModel(gridSize, gs.playerDetails.tileBag);
		view = new GridView(80, 150, model);
		add(view);

		var t = new FlxText(80, 40, 0, title, 44);
		t.setFormat(null, 44, 0xffffffff, LEFT);
		add(t);
		var h = new FlxText(80, 98, 1000, help, 20);
		h.setFormat(null, 20, 0xffb8c4d0, LEFT);
		add(h);

		preview = new FlxText(80, 800, 900, "", 40);
		preview.setFormat(null, 40, 0xffffffff, LEFT);
		add(preview);
		msg = new FlxText(80, 870, 1000, "", 28);
		msg.setFormat(null, 28, 0xffffd24a, LEFT);
		add(msg);

		add(new Btn(80, 960, 200, 44, "Submit (Enter)", submit));
		add(new Btn(300, 960, 200, 44, "Clear (Bksp)", () -> view.clearPath()));
		add(new Btn(520, 960, 200, 44, "Back (Esc)", back));

		panel = new Panel(1180, 60);
		add(panel);
		buildPanel();
	}

	function buildPanel()
	{
		panel.header("Tweaks");
		panel.row("Grid size", () -> gridSize + "x" + gridSize, d ->
		{
			gridSize = Std.int(Math.max(3, Math.min(7, gridSize + d)));
			newGrid(true);
		});
		panel.row("Min word length", () -> Std.string(minLen), d -> minLen = Std.int(Math.max(1, Math.min(8, minLen + d))));
		panel.row("Diagonal adjacency", () -> diagonals ? "on" : "off", d ->
		{
			diagonals = !diagonals;
			view.diagonals = diagonals;
			view.clearPath();
		});
		panel.button("Reroll grid", () -> newGrid(false));
		panel.gap();
	}

	/** Fresh letters (and a resize if asked). Subclasses extend this (e.g. scatter). **/
	function newGrid(resize:Bool)
	{
		if (resize)
		{
			model.resize(gridSize);
			view.setModel(model);
		}
		else
		{
			model.fill();
		}
		view.clearPath();
	}

	function say(s:String)
		msg.text = s;

	function back()
		FlxG.switchState(() -> new MainMenuState());

	function submit()
	{
		var w = view.word();
		if (w.length < minLen)
		{
			say('Too short: "' + w.toUpperCase() + '" (min ' + minLen + ')');
			return;
		}
		if (!gs.dictionary.exists(w))
		{
			say('"' + w.toUpperCase() + '" is not in the dictionary');
			return;
		}
		var s = view.score();
		view.clearPath();
		onWord(w, s);
	}

	/** A valid Word was submitted for score s. **/
	function onWord(w:String, s:Int)
		say(w.toUpperCase() + " scores " + s);

	override public function update(elapsed:Float)
	{
		super.update(elapsed);
		if (FlxG.keys.justPressed.ESCAPE)
			back();
		if (FlxG.keys.justPressed.ENTER)
			submit();
		if (FlxG.keys.justPressed.BACKSPACE)
			view.clearPath();
		var w = view.word();
		var tag = w.length == 0 ? "" : (w.length < minLen ? "  (too short)" : (gs.dictionary.exists(w) ? "  (word!)  " + view.scoreText() : "  (not a word)"));
		preview.text = w.toUpperCase() + tag;
	}
}
