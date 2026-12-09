package playtests;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;

class Btn extends FlxSpriteGroup
{
	var bg:FlxSprite;
	var w:Int;
	var h:Int;
	var cb:() -> Void;

	/** Toggle look: green when on. **/
	public var on:Bool = false;

	public function new(x:Float, y:Float, w:Int, h:Int, label:String, cb:() -> Void)
	{
		super(x, y);
		this.w = w;
		this.h = h;
		this.cb = cb;
		bg = new FlxSprite(0, 0);
		bg.makeGraphic(w, h, 0xffffffff);
		bg.color = 0xff3a506b;
		add(bg);
		var t = new FlxText(0, 0, w, label, 24);
		t.setFormat(null, 24, 0xffffffff, CENTER);
		t.y = (h - t.height) / 2;
		add(t);
	}

	public function setCb(f:() -> Void)
		cb = f;

	function over():Bool
		return FlxG.mouse.x >= x && FlxG.mouse.x <= x + w && FlxG.mouse.y >= y && FlxG.mouse.y <= y + h;

	override public function update(elapsed:Float)
	{
		super.update(elapsed);
		var o = over();
		bg.color = on ? (o ? 0xff3fa36b : 0xff2e8b57) : (o ? 0xff5c7fa8 : 0xff3a506b);
		if (o && FlxG.mouse.justPressed && cb != null)
			cb();
	}
}

/** A column of tweakable values: label, current value, and - / + buttons. **/
class Panel extends FlxGroup
{
	var x:Float;
	var y:Float;
	var cy:Float;
	var values:Array<{txt:FlxText, fn:() -> String}> = [];
	var hints:Array<FlxText> = [];

	public function new(x:Float, y:Float)
	{
		super();
		this.x = x;
		this.y = y;
		cy = y;
	}

	public function header(label:String)
	{
		var t = new FlxText(x, cy, 0, label, 28);
		t.setFormat(null, 28, 0xffffd24a, LEFT);
		add(t);
		cy += 44;
	}

	/** onDelta gets -1 or +1. **/
	public function row(label:String, value:() -> String, onDelta:Int->Void)
	{
		var l = new FlxText(x, cy + 4, 330, label, 22);
		l.setFormat(null, 22, 0xffffffff, LEFT);
		add(l);
		var v = new FlxText(x + 340, cy + 4, 200, value(), 22);
		v.setFormat(null, 22, 0xff9fe0ff, CENTER);
		add(v);
		values.push({txt: v, fn: value});
		add(new Btn(x + 550, cy, 40, 36, "-", () -> onDelta(-1)));
		add(new Btn(x + 600, cy, 40, 36, "+", () -> onDelta(1)));
		cy += 46;
	}

	public function button(label:String, cb:() -> Void)
	{
		add(new Btn(x, cy, 330, 38, label, cb));
		cy += 48;
	}

	/** Small explanatory line under the previous row. Toggle with showHints. **/
	public function hint(text:String)
	{
		var t = new FlxText(x, cy - 6, 760, text, 16);
		t.setFormat(null, 16, 0xff8da0b3, LEFT);
		add(t);
		hints.push(t);
		cy += 28;
	}

	public function showHints(b:Bool)
	{
		for (h in hints)
			h.visible = b;
	}

	public function gap(px:Float = 16)
		cy += px;

	override public function update(elapsed:Float)
	{
		super.update(elapsed);
		for (v in values)
			v.txt.text = v.fn();
	}
}
