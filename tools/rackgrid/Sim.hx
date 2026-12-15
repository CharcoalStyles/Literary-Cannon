import rackgrid.RackGridConfig;
import rackgrid.RackGridDictionary;
import rackgrid.RackGridModel;
import rackgrid.TileSpec;
import sys.io.File;

/**
 * Headless check of the rack + grid rules, and a rough difficulty read.
 * Run from the repo root:  [RUNS=n] haxe tools/rackgrid/sim.hxml
 * Compares random placement with a swap hill-climber (a stand-in for a thoughtful player), per page.
 **/
class Sim
{
	static function main()
	{
		var words:Array<String> = haxe.Json.parse(File.getContent("assets/data/words.json"));
		var dict = new RackGridDictionary(words);
		var env = Sys.getEnv("RUNS");
		var runs = env != null ? Std.parseInt(env) : 100;

		// rules checks
		var m = new RackGridModel(dict);
		assert(m.bag.length + m.rack.length == 76, "bag + rack should hold every tile (68 letters + 8 specials)");
		for (i in 0...300)
		{
			var m2 = new RackGridModel(dict);
			assert(m2.rackVowels() >= RackGridConfig.minRackVowels, "rack deals with at least 2 vowels");
			for (k in 0...30)
			{
				var ri = Std.random(m2.rack.length);
				var free = [for (j in 0...m2.slots.length) if (m2.slots[j].tile == null) j];
				if (free.length == 0)
					break;
				m2.placeFromRack(ri, free[Std.random(free.length)]);
				assert(m2.rackVowels() >= RackGridConfig.minRackVowels, "rack keeps at least 2 vowels after a placement");
			}
		}
		// a known grid
		var t = new RackGridModel(dict);
		var layout = "catxoxxxxxxxxxxx";
		for (i in 0...16)
			t.slots[i].tile = new TileSpec(layout.charAt(i), 1);
		var r = t.score();
		var ws = [for (f in r.words) f.word];
		assert(ws.indexOf("cat") >= 0, "finds CAT");
		assert(ws.indexOf("tax") >= 0 || ws.indexOf("tao") >= 0 || ws.length >= 1, "finds words");
		Sys.println("rules ok. words in sample grid: " + ws.join(","));

		// difficulty read
		Sys.println('--- ${runs} battles per strategy (target ${RackGridConfig.targetScore}, ${RackGridConfig.pagesPerBattle} pages) ---');
		for (strat in ["random", "hillclimb"])
		{
			var pageScores:Array<Int> = [];
			var wins = 0;
			var wordCounts = 0;
			for (n in 0...runs)
			{
				var b = new RackGridModel(dict);
				while (b.state == Placing)
				{
					randomFill(b);
					if (strat == "hillclimb")
						climb(b);
					var res = b.fire(false);
					pageScores.push(res.total);
					wordCounts += res.words.length;
					b.finishPage(res);
				}
				if (b.state == Won)
					wins++;
			}
			var sum = 0;
			for (p in pageScores)
				sum += p;
			pageScores.sort((a, b) -> a - b);
			Sys.println('$strat: mean page ${Std.int(sum / pageScores.length)}, median ${pageScores[pageScores.length >> 1]}, p10 ${pageScores[Std.int(pageScores.length * 0.1)]}, p90 ${pageScores[Std.int(pageScores.length * 0.9)]}, words/page ${Math.round(10 * wordCounts / pageScores.length) / 10}, win rate ${Math.round(100 * wins / runs)}%');
		}
	}

	static function assert(c:Bool, msg:String)
	{
		if (!c)
		{
			Sys.println("FAIL: " + msg);
			Sys.exit(1);
		}
	}

	static function randomFill(b:RackGridModel)
	{
		while (!b.isGridFull())
		{
			var free = [for (j in 0...b.slots.length) if (b.slots[j].tile == null && !b.slots[j].lost) j];
			var ri = Std.random(b.rack.length);
			if (b.rack[ri] != null)
				b.placeFromRack(ri, free[Std.random(free.length)]);
		}
	}

	/** Swap pairs of grid tiles, keeping any swap that raises the page score. **/
	static function climb(b:RackGridModel)
	{
		var best = b.score().total;
		var improved = true;
		var rounds = 0;
		while (improved && rounds < 4)
		{
			improved = false;
			rounds++;
			for (i in 0...16)
				for (j in i + 1...16)
				{
					b.moveInGrid(i, j);
					var s = b.score().total;
					if (s > best)
					{
						best = s;
						improved = true;
					}
					else
						b.moveInGrid(i, j);
				}
		}
	}
}
