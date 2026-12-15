package rackgrid;

import rackgrid.RackGridConfig.TileKind;

/** A letter piece. Lives in the bag, rack or a slot. Special tiles are letters with a kind. **/
class TileSpec
{
	public var letter:String;
	public var points:Int;
	public var kind:TileKind;

	public function new(letter:String, points:Int, kind:TileKind = Normal)
	{
		this.letter = letter;
		this.points = points;
		this.kind = kind;
	}

	public function isSpecial():Bool
		return kind != Normal;
}
