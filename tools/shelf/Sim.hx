import rackgrid.RackGridDictionary;
import shelf.ShelfConfig;
import shelf.ShelfData;
import shelf.ShelfModel;
import sys.io.File;

/**
 * Headless check of the Noise + shelf rules, and a rough difficulty read.
 * Run from the repo root:  [RUNS=n] haxe tools/shelf/sim.hxml
 * Compares a random player (random spellable word, random slot) with a greedy forecaster (a stand-in for a thoughtful player).
 **/
class Sim
{
	static var words:Array<String>;
	static var dict:RackGridDictionary;
	static var stats:Array<Float> = [];
	static var powers:Array<Float> = [];

	static function main()
	{
		words = haxe.Json.parse(File.getContent("assets/data/words.json"));
		dict = new RackGridDictionary(words);
		var env = Sys.getEnv("RUNS");
		var runs = env != null ? Std.parseInt(env) : 40;

		checks();

		for (mode in ["random", "greedy", "reckless"])
		{
			var wins = 0;
			var turns = 0;
			var complaints = 0;
			var waves = 0;
			var libLeft = 0.0;
			for (r in 0...runs)
			{
				var m = new ShelfModel(dict);
				var t = 0;
				while (m.board.state == Fighting && t < 60)
				{
					if (mode == "random")
						randomTurn(m);
					else
						greedyTurn(m, mode == "reckless");
					t++;
				}
				if (m.board.state == Won)
					wins++;
				turns += t;
				complaints += m.board.complaints;
				waves += m.board.wave;
				libLeft += Math.max(0, m.board.libHp);
			}
			if (powers.length > 0)
			{
				var sp = 0.0;
				var pw = 0.0;
				for (x in stats)
					sp += x;
				for (x in powers)
					pw += x;
				Sys.println("  greedy casts: " + Math.round(sp / stats.length * 100) + "% spawns, avg power " + Math.round(pw / powers.length * 10) / 10);
			}
			Sys.println(mode + ": won " + wins + "/" + runs + ", avg turns " + Math.round(turns / runs * 10) / 10 + ", avg complaints "
				+ Math.round(complaints / runs * 10) / 10 + ", avg waves cleared " + Math.round(waves / runs * 10) / 10 + ", avg Library HP left "
				+ Math.round(libLeft / runs));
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

	static function checks()
	{
		var m = new ShelfModel(dict);
		assert(m.bag.length + m.rack.length == 68 + ShelfConfig.bangTiles, "bag + rack hold every tile");
		assert(m.rackVowels() >= 2, "rack has at least 2 vowels");
		// noun lookup, plurals and packs
		assert(ShelfData.noun("dog") != null && ShelfData.noun("dog").arch == Swarm, "dog is a SWARM");
		assert(ShelfData.pluralOf("dogs") != null && ShelfData.pluralOf("dogs").word == "dog", "dogs is the plural of dog");
		assert(ShelfData.pluralOf("flies") == null, "unlisted plural is not a noun");
		for (w in ShelfData.allSpawnWords())
			if (!dict.exists(w))
				Sys.println("note: " + w + " is not in the dictionary");
		// a hand-built rack: DOGS
		m.rack = [for (c in "dogsqzvx".split("")) new rackgrid.TileSpec(c, 1)];
		var i = m.info([0, 1, 2, 3]);
		assert(i.valid && i.arch == Swarm && i.pack && i.n == 2, "DOGS is a valid pack of 2: " + i.n);
		var i2 = m.info([0, 1, 2]);
		assert(i2.valid && i2.arch == Swarm && !i2.pack && i2.n == 1, "DOG is a single");
		assert(!m.info([4, 5, 6]).valid, "QZV is not a word");
		// adjacency: two ANIMAL units side by side buff each other
		var b = new Board();
		b.shelf[0] = new Unit("dog", Swarm, ["ANIMAL", "CANINE"], 1, true, 10);
		b.shelf[1] = new Unit("cat", Support, ["ANIMAL", "SOFT"], 1, true, 10);
		b.shelf[3] = new Unit("rat", Swarm, ["ANIMAL"], 1, true, 10);
		assert(b.adjMult(b.shelf[0], 0) == 1 + ShelfConfig.adjTagBonus, "tag neighbour buff");
		assert(b.adjMult(b.shelf[3], 3) == 1, "no neighbour, no buff");
		// wall redirect: shelf attack aimed at the strongest unit lands on an adjacent wall
		var b2 = new Board();
		b2.shelf[2] = new Unit("cannon", Turret, ["METAL"], 1, true, 20);
		b2.shelf[3] = new Unit("wall", Wall, ["STONE"], 1, true, 8);
		assert(b2.shelfTarget() == 3, "WALL beside the target takes the hit");
		b2.shelf[3] = null;
		assert(b2.shelfTarget() == 2, "no wall, the turret takes it");
		var f = b2.clone();
		assert(f.shelfTarget() == 2, "clone keeps the shelf");
		// noise: a complaint enrages and resets
		var b3 = new Board();
		b3.noise = 9;
		var inf:WordInfo = {
			valid: true, reason: "", word: "boom", len: 4, bangs: 0, arch: Shell, noun: null, pack: false, n: 1, power: 1, noiseDelta: 3
		};
		b3.play(inf, 0);
		assert(b3.complaints == 1 && b3.enemies[0].rage >= 1 && b3.noise == ShelfConfig.noiseAfterComplaint + ShelfConfig.ambientNoise, "complaint at the threshold");
		// forecast does not change the real board
		var m2 = new ShelfModel(dict);
		m2.rack = [for (c in "dogsqzvx".split("")) new rackgrid.TileSpec(c, 1)];
		var hp = m2.board.enemies[0].hp;
		var fc = m2.forecast(m2.info([0, 1, 2, 3]), 2);
		assert(m2.board.enemies[0].hp == hp && m2.board.shelf[2] == null && m2.board.turn == 1, "forecast leaves the board alone");
		assert(fc.hpBefore.length == 2, "forecast lists the enemies");
		Sys.println("rules checks passed");
	}

	// ---- bots ----
	static function counts(m:ShelfModel):Map<String, Array<Int>>
	{
		var c = new Map<String, Array<Int>>();
		for (i in 0...m.rack.length)
			if (m.rack[i] != null)
			{
				var l = m.rack[i].letter;
				if (!c.exists(l))
					c.set(l, []);
				c.get(l).push(i);
			}
		return c;
	}

	/** Rack indices spelling w, or null. **/
	static function spell(m:ShelfModel, w:String, c:Map<String, Array<Int>>):Null<Array<Int>>
	{
		var used = new Map<String, Int>();
		var out = [];
		for (k in 0...w.length)
		{
			var l = w.charAt(k);
			var u = used.exists(l) ? used.get(l) : 0;
			var a = c.get(l);
			if (a == null || u >= a.length)
				return null;
			out.push(a[u]);
			used.set(l, u + 1);
		}
		return out;
	}

	static function candidates(m:ShelfModel, sample:Bool):Array<Array<Int>>
	{
		var c = counts(m);
		var out = [];
		var seen = new Map<String, Bool>();
		var pool = ShelfData.allSpawnWords();
		for (w in pool)
		{
			var s = spell(m, w, c);
			if (s != null && w.length >= 3)
			{
				out.push(s);
				seen.set(w, true);
			}
		}
		// plain shells: scan a slice of the dictionary
		var start = Std.random(words.length);
		for (k in 0...60000)
		{
			var w = words[(start + k) % words.length];
			if (w.length < 3 || w.length > 8 || seen.exists(w))
				continue;
			var s = spell(m, w, c);
			if (s != null)
			{
				out.push(s);
				seen.set(w, true);
				if (out.length > 400)
					break;
			}
		}
		return out;
	}

	static function randomTurn(m:ShelfModel)
	{
		var cs = candidates(m, true);
		if (cs.length == 0)
		{
			m.shush();
			return;
		}
		var pick = cs[Std.random(cs.length)];
		m.castWord(pick, Std.random(ShelfConfig.slots));
	}

	/** reckless: ignores Noise completely (no complaint penalty, loves long words and "!"). **/
	static function greedyTurn(m:ShelfModel, reckless:Bool)
	{
		var cs = candidates(m, true);
		var bestScore = -1e9;
		var bestIdx:Null<Array<Int>> = null;
		var bestSlot = 0;
		var c = counts(m);
		for (idxs in cs)
		{
			var variants = [idxs];
			if (c.exists("!") && (reckless || Std.random(2) == 0))
				variants.push(idxs.concat([c.get("!")[0]]));
			for (v in variants)
			{
				var inf = m.info(v);
				if (!inf.valid)
					continue;
				var slots = inf.arch == Shell ? [0] : [for (s in 0...ShelfConfig.slots) s];
				for (s in slots)
				{
					var f = m.forecast(inf, s);
					var dmg = 0.0;
					for (k in 0...f.enemies.length)
						dmg += Math.min(f.hpBefore[k], f.hpBefore[k] - f.enemies[k].hp);
					var sc = dmg + 0.8 * (f.libAfter - f.libBefore) - (f.complaint && !reckless ? 7 : 0) + (f.waveCleared ? 10 : 0);
					if (f.state == Lost)
						sc -= 200;
					if (f.state == Won)
						sc += 200;
					if (inf.arch != Shell)
						sc += 0.4 * inf.power * ShelfConfig.spawnScale * (ShelfData.info(inf.arch).life - 1) * f.adj;
					if (sc > bestScore)
					{
						bestScore = sc;
						bestIdx = v;
						bestSlot = s;
					}
				}
			}
		}
		if (bestIdx == null)
			m.shush();
		else
		{
			var inf = m.info(bestIdx);
			stats.push(inf.arch == Shell ? 0.0 : 1.0);
			powers.push(inf.power);
			m.castWord(bestIdx, bestSlot);
		}
	}
}
