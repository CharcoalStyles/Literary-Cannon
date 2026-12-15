package rackgrid;

typedef FoundWord =
{
	var word:String;
	/** Slot indices in spelling order (the best-scoring spot when a word appears in several places). **/
	var path:Array<Int>;
	var score:Int;
	/** Sum of tile points (with Triple applied). **/
	var tilePoints:Int;
	var flat:Int;
	var lengthBonus:Int;
	var mult:Int;
}

/**
 * Scoring pass. Finds every distinct dictionary word of minWordLength+ letters lying along a row or column and scores each one.
 * A tile in several words is counted in each of them, which is what makes junctions valuable.
 * Pure data in, pure data out: no rendering.
 **/
class WordFinder
{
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

	/**
	 * All distinct words in the grid, in no particular order. Words run along a row (left to right) or down a column (top to
	 * bottom) through an unbroken run of tiles: no diagonals, no turns, no skipped slots. Every dictionary word of
	 * minWordLength+ letters inside a run scores, so sub-words of a longer run count too (RAIN and TRAIN in "train").
	 * A word spelled in two places scores once, at its best-scoring spot.
	 **/
	public static function find(tiles:Array<Null<TileSpec>>, size:Int, dict:RackGridDictionary):Array<FoundWord>
	{
		var best:Map<String, FoundWord> = new Map();
		var minLen = RackGridConfig.minWordLength;

		function line(idx:Array<Int>)
		{
			var i = 0;
			while (i < idx.length)
			{
				if (tiles[idx[i]] == null)
				{
					i++;
					continue;
				}
				var j = i;
				while (j < idx.length && tiles[idx[j]] != null)
					j++;
				// the unbroken run is idx[i...j]; try every stretch of minLen or more inside it
				for (a in i...j)
					for (b in a + minLen...j + 1)
					{
						var path = idx.slice(a, b);
						var w = [for (k in path) tiles[k].letter].join("");
						if (!dict.exists(w))
							continue;
						var f = scorePath(tiles, path);
						var old = best.get(w);
						if (old == null || f.score > old.score)
							best.set(w, f);
					}
				i = j;
			}
		}

		for (r in 0...size)
			line([for (c in 0...size) r * size + c]);
		for (c in 0...size)
			line([for (r in 0...size) r * size + c]);
		return [for (f in best) f];
	}
}
