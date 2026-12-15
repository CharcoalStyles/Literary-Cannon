package rackgrid;

enum TileKind
{
	Normal;
	/** Adds a flat amount to every word it is part of. **/
	Bonus;
	/** The tile's own letter points are multiplied inside every word it is part of. **/
	Triple;
	/** Multiplies the whole score of every word it is part of. **/
	Mult;
}

/** Which way the player's special tiles reach the board. **/
enum Variant
{
	/** A: specials sit in the bag with the letters and are drawn like any tile. **/
	Standard;
	/** B: every special tile is pre-placed on a random slot at the start of each page; the bag holds only normal letters. **/
	Scattered;
	/** C: the player owns a pool of specials and picks some to be pre-placed as in B; the rest go in the bag. **/
	Picked;
}

typedef LetterSpec =
{
	var letter:String;
	var points:Int;
	var count:Int;
}

typedef SpecialSpec =
{
	var kind:TileKind;
	var count:Int;
}

/**
 * Every tunable number for the rack + grid prototype lives here. Change a value, rebuild, play.
 * (Values are static vars so a debug tool could also change them at runtime.)
 **/
class RackGridConfig
{
	// ---- Variant ----
	public static var variant:Variant = Standard;

	/** How many special tiles the player owns (set to the variant's default by applyVariantDefaults). **/
	public static var specialsOwned:Int = 8;

	/** Variant C: how many of the owned specials the player picks to scatter on the grid. **/
	public static var specialsPicked:Int = 3;

	/** Grid size, specials owned and target score each variant starts with. Edit these to retune a variant. **/
	public static function applyVariantDefaults(v:Variant)
	{
		variant = v;
		switch (v)
		{
			case Standard:
				gridSize = 4;
				specialsOwned = 8;
				targetScore = 220;
			case Scattered:
				gridSize = 6;
				specialsOwned = 6;
				targetScore = 900;
			case Picked:
				gridSize = 6;
				specialsOwned = 8;
				specialsPicked = 3;
				targetScore = 900;
		}
	}

	// ---- Board ----
	/** The grid is gridSize x gridSize slots (4 -> 16 slots). **/
	public static var gridSize:Int = 4;

	/** Tiles in the rack. A placed tile is refilled from the bag straight away. **/
	public static var rackSize:Int = 7;

	// ---- Words ----
	/** Words are unbroken runs of tiles along a row (left to right) or column (top to bottom). Shortest word that scores (also adjustable in game, 3 to 6). **/
	public static var minWordLength:Int = 3;

	// ---- Bag and letter distribution ----
	/** The rack always holds at least this many vowels (when the bag can supply them). **/
	public static var minRackVowels:Int = 2;

	public static var vowels:String = "aeiou";

	/** Normal letter tiles in the starting bag: letter, points per tile, how many copies. (68 tiles) **/
	public static var letters:Array<LetterSpec> = [
		{letter: "a", points: 1, count: 6}, {letter: "b", points: 3, count: 1}, {letter: "c", points: 3, count: 2}, {letter: "d", points: 2, count: 3},
		{letter: "e", points: 1, count: 9}, {letter: "f", points: 4, count: 1}, {letter: "g", points: 2, count: 2}, {letter: "h", points: 4, count: 2},
		{letter: "i", points: 1, count: 5}, {letter: "j", points: 8, count: 1}, {letter: "k", points: 5, count: 1}, {letter: "l", points: 1, count: 3},
		{letter: "m", points: 3, count: 2}, {letter: "n", points: 1, count: 4}, {letter: "o", points: 1, count: 5}, {letter: "p", points: 3, count: 1},
		{letter: "r", points: 1, count: 4}, {letter: "s", points: 1, count: 4}, {letter: "t", points: 1, count: 4}, {letter: "u", points: 1, count: 3},
		{letter: "v", points: 4, count: 1}, {letter: "w", points: 4, count: 1}, {letter: "x", points: 8, count: 1}, {letter: "y", points: 4, count: 1},
		{letter: "z", points: 10, count: 1}
	];

	/** Mix of special tile kinds. The player's specials (specialsOwned of them) cycle through this list in order, so the counts here set the proportions. Each gets a random letter from the table above. **/
	public static var specials:Array<SpecialSpec> = [
		{kind: Bonus, count: 3},
		{kind: Triple, count: 3},
		{kind: Mult, count: 2}
	];

	// ---- Scoring ----
	/** Bonus tile: flat points added to each word it is in. **/
	public static var bonusFlat:Int = 4;

	/** Triple tile: its letter points are multiplied by this inside each word. **/
	public static var tripleFactor:Int = 3;

	/** Mult tile: each word it is in has its score multiplied by this. Several in one word multiply together. **/
	public static var multFactor:Int = 2;

	/** Extra points by word length (index = length). Longer than the table uses the last entry plus lengthBonusPerExtra per letter. **/
	public static var lengthBonus:Array<Int> = [0, 0, 0, 0, 2, 5, 9, 14, 20];

	public static var lengthBonusPerExtra:Int = 8;

	// ---- Battle ----
	/** Pages (attempts) in a battle. Page scores add up toward one target. **/
	public static var pagesPerBattle:Int = 3;

	/** Total score needed within the pages to win. Retune after changing grid size or word length. **/
	public static var targetScore:Int = 220;

	/** Rack discards allowed per page (a discard sends a rack tile away and draws a replacement). **/
	public static var discardsPerPage:Int = 3;

	// ---- Fire ----
	/** true: Fire fills empty slots from the rack (left to right, into slots top to bottom, left to right) and scores. false: scores the grid as it stands. The player can flip this in game. Variant A only: in B and C Fire always scores the grid as it stands. **/
	public static var autoFillOnFire:Bool = true;

	/** Show a running word count and score for the grid as it stands (a playtest aid; the player can flip it). **/
	public static var livePreview:Bool = true;

	// ---- Score reveal pacing (seconds) ----
	/** Only the top this-many words are revealed one at a time; the rest go by in a quick flurry first. **/
	public static var revealBigWords:Int = 10;

	/** How long the flurry of lesser words lasts. **/
	public static var revealFlurrySeconds:Float = 1.4;

	public static var revealFirstDelay:Float = 0.6;
	public static var revealMinDelay:Float = 0.25;
	/** Each big word's delay is the previous delay times this, so the list speeds up. **/
	public static var revealSpeedup:Float = 0.92;
}
