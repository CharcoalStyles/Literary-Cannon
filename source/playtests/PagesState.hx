package playtests;

import flixel.FlxG;
import playtests.Ui;

/**
 * Playtest 2: the 5-pages-per-battle loop. A page is one submitted Word. Hitting the target wins the battle.
 * When you finish page N (win or fail) you lose lossTable[N] slots. After a win, repair slots. Failing page 5 ends the run.
 * Lost slots persist across battles; every page deals fresh letters into the surviving slots.
 **/
class PagesState extends GridScene
{
	var target:Int = 15;
	var pages:Int = 5;
	var page:Int = 1;
	var battle:Int = 1;
	var lossTable:Array<Int> = [0, 0, 0, 1, 1];
	var repair:Int = 1;
	var dead:Bool = false;
	var log:Array<String> = [];

	public function new()
	{
		super();
		title = "Playtest 2: Pages and slot loss";
		help = "Each page is one Word. Score the target to win the battle. Finishing a page costs slots per the table; a win repairs.";
	}

	override function buildPanel()
	{
		super.buildPanel();
		panel.header("Battle rules");
		panel.row("Target score", () -> Std.string(target), d -> target = Std.int(Math.max(1, target + d * 5)));
		panel.row("Repair after win", () -> Std.string(repair), d -> repair = Std.int(Math.max(0, Math.min(5, repair + d))));
		for (i in 0...5)
			panel.row("Slots lost after page " + (i + 1), () -> Std.string(lossTable[i]), d -> lossTable[i] = Std.int(Math.max(0, Math.min(5, lossTable[i] + d))));
		panel.button("Fail this page (F)", failPage);
		panel.button("Restart run (R)", restart);
	}

	override function newGrid(resize:Bool)
	{
		// resizing mid-run starts a new run, since lost slots no longer line up
		if (resize)
		{
			super.newGrid(true);
			restart();
			return;
		}
		super.newGrid(false);
	}

	function restart()
	{
		page = 1;
		battle = 1;
		dead = false;
		log = [];
		model.resize(gridSize);
		view.setModel(model);
		say("New run.");
	}

	function finishPage(won:Bool, note:String)
	{
		var lost = model.loseRandom(lossTable[page - 1]);
		var line = 'Battle $battle page $page: $note';
		if (lost > 0)
			line += ' | lost $lost slot' + (lost > 1 ? "s" : "");
		if (won)
		{
			var fixed = model.repairRandom(repair);
			if (fixed > 0)
				line += ' | repaired $fixed';
			battle++;
			page = 1;
		}
		else if (page >= pages)
		{
			dead = true;
			line += " | RUN OVER (failed page 5)";
		}
		else
			page++;
		log.push(line);
		say(line);
		if (!dead)
			newGrid(false);
		if (model.liveCount() == 0)
			dead = true;
	}

	override function onWord(w:String, s:Int)
	{
		if (dead)
		{
			say("Run is over. Press R to restart.");
			return;
		}
		if (s >= target)
			finishPage(true, w.toUpperCase() + " scores " + s + ", target hit: BATTLE WON");
		else
			finishPage(false, w.toUpperCase() + " scores " + s + " (target " + target + ")");
	}

	function failPage()
	{
		if (!dead)
			finishPage(false, "page failed");
	}

	override public function update(elapsed:Float)
	{
		super.update(elapsed);
		if (FlxG.keys.justPressed.F)
			failPage();
		if (FlxG.keys.justPressed.R)
			restart();
		var shown = [for (i in Std.int(Math.max(0, log.length - 5))...log.length) log[i]];
		status.text = 'Battle $battle  |  Page $page / $pages  |  Target $target  |  Slots ' + model.liveCount() + "/" + (model.size * model.size)
			+ (dead ? "  |  RUN OVER" : "") + "\n" + shown.join("\n");
	}

	var status:flixel.text.FlxText;

	override public function create()
	{
		super.create();
		status = new flixel.text.FlxText(1180, 760, 700, "", 20);
		status.setFormat(null, 20, 0xffffffff, LEFT);
		add(status);
	}
}
