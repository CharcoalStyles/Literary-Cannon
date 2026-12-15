package rackgrid;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;

/** Draws one tile. Reused for the rack, the grid and the drag ghost. **/
class TileView extends FlxSpriteGroup
{
	public var size:Int;

	var border:FlxSprite;
	var bg:FlxSprite;
	var letterText:FlxText;
	var pointsText:FlxText;
	var badgeText:FlxText;
	var hitsText:FlxText;

	public function new(size:Int)
	{
		super(0, 0);
		this.size = size;
		border = new FlxSprite(-5, -5);
		border.makeGraphic(size + 10, size + 10, 0xffffe066);
		border.visible = false;
		add(border);
		bg = new FlxSprite(0, 0);
		bg.makeGraphic(size, size, 0xffffffff);
		add(bg);
		var ls = Std.int(size * 0.5);
		letterText = new FlxText(0, 0, size, "", ls);
		letterText.setFormat(null, ls, 0xff000000, CENTER);
		letterText.y = size * 0.5 - letterText.height * 0.5;
		add(letterText);
		var ps = Std.int(Math.max(14, size * 0.17));
		pointsText = new FlxText(0, 0, size - 6, "", ps);
		pointsText.setFormat(null, ps, 0xff333333, RIGHT);
		pointsText.y = size - pointsText.height - 2;
		add(pointsText);
		badgeText = new FlxText(4, 2, size - 8, "", ps);
		badgeText.setFormat(null, ps, 0xff3a2a00, LEFT);
		add(badgeText);
		hitsText = new FlxText(4, 0, size - 8, "", ps);
		hitsText.setFormat(null, ps, 0xffb00020, LEFT);
		hitsText.y = size - hitsText.height - 2;
		add(hitsText);
	}

	public static function colourFor(t:TileSpec):Int
		return switch (t.kind)
		{
			case Normal: 0xfffff0f0;
			case Bonus: 0xffffd95a;
			case Triple: 0xffc9a6ff;
			case Mult: 0xffff9a80;
		}

	public static function badgeFor(t:TileSpec):String
		return switch (t.kind)
		{
			case Normal: "";
			case Bonus: "+" + RackGridConfig.bonusFlat;
			case Triple: "x" + RackGridConfig.tripleFactor + " tile";
			case Mult: "x" + RackGridConfig.multFactor + " word";
		}

	public function setTile(t:Null<TileSpec>)
	{
		visible = t != null;
		if (t == null)
			return;
		bg.color = colourFor(t);
		letterText.text = t.letter.toUpperCase();
		pointsText.text = Std.string(t.points);
		badgeText.text = badgeFor(t);
		setHits(0);
	}

	var sel:Bool = false;
	var pin:Bool = false;

	public function setSelected(b:Bool)
	{
		sel = b;
		updateBorder();
	}

	/** A pre-placed special: darker gold edge, cannot be moved. **/
	public function setPinned(b:Bool)
	{
		pin = b;
		updateBorder();
	}

	function updateBorder()
	{
		border.visible = sel || pin;
		border.color = sel ? 0xffffe066 : 0xff8a6a00;
	}

	/** Number of words this tile has been counted in so far (junction feedback). **/
	public function setHits(n:Int)
	{
		hitsText.text = n > 0 ? "in " + n : "";
		hitsText.color = n >= 8 ? 0xffd00000 : (n >= 4 ? 0xffb05000 : 0xff305080);
	}

	/** Highlight while this tile is part of the word being revealed. **/
	public function lit(on:Bool, t:Null<TileSpec>)
	{
		if (t == null)
			return;
		bg.color = on ? 0xff7fc4ff : colourFor(t);
	}
}
