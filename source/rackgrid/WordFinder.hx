package rackgrid;

typedef FoundWord =
{
	var word:String;
	/** Slot indices in spelling order (the best-scoring path when a word can be spelled several ways). **/
	var path:Array<Int>;
	var score:Int;
	/** Sum of tile points (with Triple applied). **/
	var tilePoints:Int;
	var flat:Int;
	var lengthBonus:Int;
	var mult:Int;
}

/**
 * Boggle-style scoring pass. Finds every distinct dictionary word of minWordLength+ letters that can be traced through
 * neighbouring slots (diagonals if enabled) without reusing a slot, and scores each one.
 * A tile in several words is counted in each of them, which is what makes junctions valuable.
 * Pure data in, pure data out: no rendering.
 **/
class WordFinder
{
	public static function neighbours(size:Int, i:Int, diagonals:Bool):Array<Int>
	{
		var out = [];
		var c = i % size;
		var r = Std.int(i / size);
		for (dr in -1...2)
			for (dc in -1...2)
			{
				if (dr == 0 && dc == 0)
					continue;
				if (!diagonals && dr != 0 && dc != 0)
					continue;
				var nc = c + dc;
				var nr = r + dr;
				if (nc >= 0 && nc < size && nr >= 0 && nr < size)
					out.push(nr * size + nc);
			}
		return out;
	}

	public static function lengthBonusFor(len:Int):Int
	{
		var t = RackGridConfig.lengthBonus;
		if (len < t.length)
			return t[len];
		return t[t.length - 1] + (len - (t.length - 1)) * RackGridConfig.lengthBonusPerExtra;
	}

	/** Score one path. tiles[i] is the tile at slot i (null for an empty or lost slot). **/
	public static function scorePath(tiles:Array<Null<TileSpec>>, path:Array<Int>):FoundWord
	{
		var pts = 0;
		var flat = 0;
		var mult = 1;
		var word = "";
		for (i in path)
		{
			var t = tiles[i];
			word += t.letter;
			switch (t.kind)
			{
				case Normal:
					pts += t.points;
				case Bonus:
					pts += t.points;
					flat += RackGridConfig.bonusFlat;
				case Triple:
					pts += t.points * RackGridConfig.tripleFactor;
				case Mult:
					pts += t.points;
					mult *= RackGridConfig.multFactor;
			}
		}
		var lb = lengthBonusFor(path.length);
		return {
			word: word,
			path: path.copy(),
			score: (pts + flat + lb) * mult,
			tilePoints: pts,
			flat: flat,
			lengthBonus: lb,
			mult: mult
		};
	}

	/** All distinct words in the grid, in no particular order. **/
	public static function find(tiles:Array<Null<TileSpec>>, size:Int, dict:RackGridDictionary):Array<FoundWord>
	{
		var best:Map<String, FoundWord> = new Map();
		var nb = [for (i in 0...size * size) neighbours(size, i, RackGridConfig.diagonals)];
		var used = [for (i in 0...size * size) false];
		var path:Array<Int> = [];

		function walk(i:Int, prefix:String)
		{
			var w = prefix + tiles[i].letter;
			if (!dict.hasPrefix(w))
				return;
			used[i] = true;
			path.push(i);
			if (path.length >= RackGridConfig.minWordLength && dict.exists(w))
			{
				var f = scorePath(tiles, path);
				var old = best.get(w);
				if (old == null || f.score > old.score)
					best.set(w, f);
			}
			for (n in nb[i])
				if (!used[n] && tiles[n] != null)
					walk(n, w);
			path.pop();
			used[i] = false;
		}

		for (i in 0...size * size)
			if (tiles[i] != null)
				walk(i, "");
		return [for (f in best) f];
	}
}
