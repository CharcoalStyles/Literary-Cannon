package rackgrid;

/** Word lookup plus a prefix test for pruning the grid search. Needs the word list; no Flixel. **/
class RackGridDictionary
{
	var words:Array<String>;
	var set:Map<String, Bool> = new Map();

	public function new(list:Array<String>)
	{
		words = list;
		var sorted = true;
		for (i in 1...words.length)
			if (words[i - 1] > words[i])
			{
				sorted = false;
				break;
			}
		if (!sorted)
		{
			words = words.copy();
			words.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
		}
		for (w in words)
			set.set(w, true);
	}

	public function exists(w:String):Bool
		return set.exists(w);

	/** true if some word starts with p (binary search for the first word >= p). **/
	public function hasPrefix(p:String):Bool
	{
		var lo = 0;
		var hi = words.length;
		while (lo < hi)
		{
			var mid = (lo + hi) >> 1;
			if (words[mid] < p)
				lo = mid + 1;
			else
				hi = mid;
		}
		return lo < words.length && StringTools.startsWith(words[lo], p);
	}
}
