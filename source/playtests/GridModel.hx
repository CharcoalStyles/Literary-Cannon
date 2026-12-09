package playtests;

import flixel.FlxG;
import utils.LetterDetails;

/** One slot in the grid. A lost slot has no tile (the tile goes with it: an assumption, glossary Q2 is still open). **/
class Slot
{
	public var lost:Bool = false;
	public var letter:String = "a";
	public var points:Int = 1;
	public var bonus:Int = 0; // flat points added by a special tile
	public var mult:Int = 1; // multiplier added by a modifier (scatter V1)
	public var special:Bool = false; // a special tile or modifier landed here

	public function new() {}

	public function base():Int
		return points + bonus;

	/** Tile value with its own multiplier applied (tile mode). **/
	public function value():Int
		return base() * mult;
}

/** Pure data: a size x size grid of slots, adjacency and loss/repair. No rendering. **/
class GridModel
{
	public var size:Int;
	public var slots:Array<Slot> = [];

	var bag:Array<LetterDetails>;

	public function new(size:Int, bag:Array<LetterDetails>)
	{
		this.bag = bag;
		resize(size);
	}

	public function resize(n:Int)
	{
		size = n;
		slots = [for (i in 0...n * n) new Slot()];
		fill();
	}

	public function randomTile():LetterDetails
		return bag[FlxG.random.int(0, bag.length - 1)];

	public function pointsFor(letter:String):Int
	{
		for (l in bag)
			if (l.letter == letter)
				return l.points;
		return 1;
	}

	/** New random tiles in every surviving slot (a fresh page). Lost slots stay lost. **/
	public function fill()
	{
		for (s in slots)
			if (!s.lost)
				setRandom(s);
	}

	function setRandom(s:Slot)
	{
		var t = randomTile();
		s.letter = t.letter;
		s.points = t.points;
		s.bonus = 0;
		s.mult = 1;
		s.special = false;
	}

	public function liveIndices():Array<Int>
		return [for (i in 0...slots.length) if (!slots[i].lost) i];

	public function lostIndices():Array<Int>
		return [for (i in 0...slots.length) if (slots[i].lost) i];

	public function liveCount():Int
		return liveIndices().length;

	public function lostCount():Int
		return lostIndices().length;

	public function adjacent(a:Int, b:Int, diagonals:Bool):Bool
	{
		if (a == b)
			return false;
		var dc = Std.int(Math.abs(a % size - b % size));
		var dr = Std.int(Math.abs(Math.floor(a / size) - Math.floor(b / size)));
		if (dc > 1 || dr > 1)
			return false;
		return diagonals || dc + dr == 1;
	}

	/** Returns how many slots were actually lost. **/
	public function loseRandom(n:Int):Int
	{
		var live = liveIndices();
		FlxG.random.shuffle(live);
		var k = Std.int(Math.min(n, live.length));
		for (i in 0...k)
			slots[live[i]].lost = true;
		return k;
	}

	/** Returns how many slots were actually repaired. **/
	public function repairRandom(n:Int):Int
	{
		var lost = lostIndices();
		FlxG.random.shuffle(lost);
		var k = Std.int(Math.min(n, lost.length));
		for (i in 0...k)
		{
			var s = slots[lost[i]];
			s.lost = false;
			setRandom(s);
		}
		return k;
	}

	public function overwrite(i:Int, letter:String, bonus:Int)
	{
		var s = slots[i];
		s.letter = letter;
		s.points = pointsFor(letter);
		s.bonus = bonus;
		s.mult = 1;
		s.special = true;
	}
}
