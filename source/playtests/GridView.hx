package playtests;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import flixel.text.FlxText;

/** Draws a GridModel and lets the player build a Path with the mouse (click adjacent tiles, or drag). **/
class GridView extends FlxGroup
{
	public var model:GridModel;
	public var path:Array<Int> = [];
	public var diagonals:Bool = true;
	/** false: a multiplier multiplies its own tile. true: multipliers on the Path multiply the whole word total. **/
	public var multWord:Bool = false;

	var ox:Float;
	var oy:Float;
	var cell = 104;
	var gap = 8;
	var bgs:Array<FlxSprite> = [];
	var letters:Array<FlxText> = [];
	var pts:Array<FlxText> = [];
	var orders:Array<FlxText> = [];
	var lastHover = -1;

	public function new(x:Float, y:Float, model:GridModel)
	{
		super();
		ox = x;
		oy = y;
		setModel(model);
	}

	public function setModel(m:GridModel)
	{
		model = m;
		for (o in members)
			if (o != null)
				o.destroy();
		clear();
		bgs = [];
		letters = [];
		pts = [];
		orders = [];
		path = [];
		cell = m.size <= 5 ? 104 : (m.size == 6 ? 90 : 78);
		for (i in 0...m.size * m.size)
		{
			var px = ox + (i % m.size) * (cell + gap);
			var py = oy + Math.floor(i / m.size) * (cell + gap);
			var bg = new FlxSprite(px, py);
			bg.makeGraphic(cell, cell, 0xffffffff);
			add(bg);
			bgs.push(bg);
			var l = new FlxText(px, py + cell * 0.2, cell, "", 44);
			l.setFormat(null, 44, 0xff000000, CENTER);
			add(l);
			letters.push(l);
			var p = new FlxText(px, py + cell - 26, cell - 6, "", 18);
			p.setFormat(null, 18, 0xff333333, RIGHT);
			add(p);
			pts.push(p);
			var o = new FlxText(px + 4, py + 2, 0, "", 18);
			o.setFormat(null, 18, 0xffb00000, LEFT);
			add(o);
			orders.push(o);
		}
		refresh();
	}

	public function clearPath()
	{
		path = [];
		refresh();
	}

	public function word():String
		return [for (i in path) model.slots[i].letter].join("");

	function sumAndMult():{sum:Int, mult:Int}
	{
		var sum = 0;
		var mult = 1;
		for (i in path)
		{
			var sl = model.slots[i];
			if (multWord)
			{
				sum += sl.base();
				mult *= sl.mult;
			}
			else
				sum += sl.value();
		}
		return {sum: sum, mult: mult};
	}

	public function score():Int
	{
		var r = sumAndMult();
		return r.sum * r.mult;
	}

	public function scoreText():String
	{
		var r = sumAndMult();
		return r.mult > 1 ? r.sum + " x" + r.mult + " = " + (r.sum * r.mult) : Std.string(r.sum);
	}

	public function refresh()
	{
		for (i in 0...model.slots.length)
		{
			var s = model.slots[i];
			var n = path.indexOf(i);
			var bg = bgs[i];
			if (s.lost)
			{
				bg.color = 0xff1a1a1a;
				letters[i].text = "";
				pts[i].text = "";
				orders[i].text = "";
				continue;
			}
			bg.color = n == path.length - 1 && n >= 0 ? 0xff5aa8ff : (n >= 0 ? 0xff9fd3ff : (s.mult > 1 ? 0xffffb060 : (s.special ? 0xffffe27a : 0xfffff0f0)));
			letters[i].text = s.letter.toUpperCase();
			var v = multWord ? s.base() : s.value();
			pts[i].text = (s.mult > 1 ? "x" + s.mult + " " : "") + (s.bonus > 0 ? "+" + s.bonus + " " : "") + v;
			orders[i].text = n >= 0 ? Std.string(n + 1) : "";
		}
	}

	function hoverIndex():Int
	{
		var dx = FlxG.mouse.x - ox;
		var dy = FlxG.mouse.y - oy;
		if (dx < 0 || dy < 0)
			return -1;
		var c = Math.floor(dx / (cell + gap));
		var r = Math.floor(dy / (cell + gap));
		if (c >= model.size || r >= model.size)
			return -1;
		if (dx - c * (cell + gap) > cell || dy - r * (cell + gap) > cell)
			return -1;
		return r * model.size + c;
	}

	override public function update(elapsed:Float)
	{
		super.update(elapsed);
		var h = hoverIndex();
		var press = FlxG.mouse.justPressed;
		if (h >= 0 && !model.slots[h].lost && (press || (FlxG.mouse.pressed && h != lastHover)))
		{
			var len = path.length;
			if (len >= 2 && h == path[len - 2])
				path.pop(); // backtrack
			else if (path.indexOf(h) >= 0)
			{
				if (press && h == path[len - 1])
					path.pop(); // click the last tile to undo it
			}
			else if (len == 0 || model.adjacent(path[len - 1], h, diagonals))
				path.push(h);
			else if (press)
				path = [h]; // click somewhere non-adjacent: start a new Path
			refresh();
		}
		lastHover = h;
	}
}
