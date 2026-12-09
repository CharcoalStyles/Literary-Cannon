package playtests;

import flixel.FlxG;
import playtests.Ui;

/**
 * Playtest 2: the 5-pages-per-battle loop. A page is one submitted Word. Page scores accumulate toward ONE goal for the whole battle.
 * Finishing a page without reaching the goal costs lossTable[page] slots (optionally the winning page too). After a win, repair slots.
 * Missing the goal after page 5 ends the run. Lost slots persist across battles; every page deals fresh letters into the surviving slots.
 **/
class PagesState extends GridScene
{
	var target:Int = 40;
	var total:Int = 0;
	var lossOnWin:Bool = false;
	var pages:Int = 5;
	var page:Int = 1;
	var battle:Int = 1;
	var lossTable:Array<Int> = [0, 0, 1, 1, 0];
	var repair:Int = 1;
	var dead:Bool = false;
	var log:Array<String> = [];

	public function new()
	{
		super();
		title = "Playtest 2: Pages and slot loss";
		help = "Each page is one Word. Page scores add up toward one goal for the whole battle. A page that misses the goal costs slots per the table; a win repairs.";
	}

	override function buildPanel()
	{
		super.buildPanel();
		panel.header("Battle rules");
		panel.row("Battle goal (total score)", () -> Std.string(target), d -> target = Std.int(Math.max(5, target + d * 5)));
		panel.row("Winning page also loses slots", () -> lossOnWin ? "yes" : "no", d -> lossOnWin = !lossOnWin);
		panel.row("Repair after win", () -> Std.string(repair), d -> repair = Std.int(Math.max(0, Math.min(5, repair + d))));
		for (i in 0...5)
			panel.row("Slots lost after page " + (i + 1), () -> Std.string(lossTable[i]), d -> lossTable[i] = Std.int(Math.max(0, Math.min(5, lossTable[i] + d))));
		panel.button("Skip page, score 0 (F)", failPage);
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
		total = 0;
		dead = false;
		log = [];
		model.resize(gridSize);
		view.setModel(model);
		say("New run.");
	}

	function finishPage(won:Bool, note:String)
	{
		var lost = (won && !lossOnWin) ? 0 : model.loseRandom(lossTable[page - 1]);
		if (won)
			total = 0;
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
			line += " | RUN OVER (missed the goal on page 5)";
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
		total += s;
		if (total >= target)
			finishPage(true, w.toUpperCase() + " +" + s + " = " + total + "/" + target + ": BATTLE WON");
		else
			finishPage(false, w.toUpperCase() + " +" + s + " = " + total + "/" + target);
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
		status.text = 'Battle $battle  |  Page $page / $pages  |  Goal $total / $target  |  Slots ' + model.liveCount() + "/" + (model.size * model.size)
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
