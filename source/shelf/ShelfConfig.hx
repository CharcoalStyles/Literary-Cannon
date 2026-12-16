package shelf;

/**
 * Every tunable number for the Noise + shelf prototype. Change a value, rebuild, play.
 * Letter points, the length bonus table and the vowel rule are shared with the rack + grid prototype (RackGridConfig).
 **/
class ShelfConfig
{
	// ---- Rack and spelling ----
	public static var rackSize:Int = 8;
	public static var minWordLength:Int = 3;
	/** '!' tiles in the bag. Spelled into a word they add power and noise (the word is looked up without them). **/
	public static var bangTiles:Int = 2;
	/** Each '!' in a word multiplies its power by (1 + this). **/
	public static var bangPower:Float = 0.5;
	public static var bangNoise:Int = 2;

	// ---- Shelf ----
	/** Slots on the shelf (replaces the old 6-unit cap). Neighbours are the slots either side. **/
	public static var slots:Int = 6;
	/** Each neighbour sharing a tag adds this much to a unit's output. **/
	public static var adjTagBonus:Float = 0.25;
	/** Most a unit can gain from tag neighbours. **/
	public static var adjTagCap:Float = 0.5;
	/** A TURRET with a WALL beside it is fortified: extra output. **/
	public static var wallTurretBonus:Float = 0.25;

	// ---- Power ----
	/** Output of a spawn per turn is word power times this (tune spawns against plain shells). **/
	public static var spawnScale:Float = 1.0;
	/** A singular noun is one big unit: power times this. **/
	public static var singleBonus:Float = 1.25;
	/** Plain shell (word not in the noun list) damage = word power times this, to the front enemy. **/
	public static var shellScale:Float = 1.3;
	/** Support healing = output times this. **/
	public static var healFactor:Float = 0.6;
	/** Zone damage per turn to every enemy = output times this. **/
	public static var zoneFactor:Float = 0.5;

	// ---- Noise ----
	/** At this much Noise the Library complains. **/
	public static var noiseMax:Int = 10;
	/** From this much Noise your units and shells hit harder (a loud word is a gamble with a payoff). **/
	public static var rowdyAt:Int = 7;
	public static var rowdyBonus:Float = 0.2;
	/** Noise after a complaint (the librarian shushes the room). **/
	public static var noiseAfterComplaint:Int = 4;
	/** Each complaint adds one rage stack to every enemy: damage times (1 + stacks * this). **/
	public static var enrageStep:Float = 0.5;
	/** Noise change by word length (index = letters). Longer than the table uses the last entry plus one per extra letter. **/
	public static var lengthNoise:Array<Int> = [0, 0, 0, -1, 0, 1, 2, 3, 4];
	/** Noise the room adds by itself at the end of every turn (enemies are not quiet). 0 turns it off. **/
	public static var ambientNoise:Int = 1;
	/** Passing (Shush) lowers Noise by this, redraws the rack, and still costs the turn. **/
	public static var shushNoise:Int = 3;

	// ---- Battle ----
	public static var libraryHp:Int = 40;
}
