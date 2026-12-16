package shelf;

enum Arch
{
	Swarm;
	Bruiser;
	Flyer;
	Turret;
	Bomb;
	Wall;
	Support;
	Zone;
	/** Not a noun in the list: fires as a plain shell at the front enemy. **/
	Shell;
}

typedef ArchInfo =
{
	var name:String;
	/** Turns on the shelf (a Bomb's fuse counts: it blasts at the end of the next turn, then goes). **/
	var life:Int;
	/** Unit HP as a multiple of its power. 0 means it cannot be targeted. **/
	var hp:Float;
	/** Noise this archetype adds to the word. **/
	var noise:Int;
	var pop:String;
	var colour:Int;
	var blurb:String;
}

typedef Noun =
{
	var word:String;
	var arch:Arch;
	var tags:Array<String>;
}

typedef IntentSpec =
{
	var label:String;
	var dmg:Int;
	/** true: aims at the shelf (strongest unit, a WALL beside it takes the hit). false: aims at the Library. **/
	var shelf:Bool;
}

typedef EnemySpec =
{
	var name:String;
	var hp:Int;
	var intents:Array<IntentSpec>;
}

/** Static data: archetypes, the curated noun list, and enemies and waves. **/
class ShelfData
{
	public static function info(a:Arch):ArchInfo
		return switch (a)
		{
			case Swarm: {name: "SWARM", life: 2, hp: 0.8, noise: 1, pop: "CHOMP!", colour: 0xffd9a05b, blurb: "pack spreads hits over all enemies; a single hits the front"};
			case Bruiser: {name: "BRUISER", life: 2, hp: 1.6, noise: 1, pop: "SMASH!", colour: 0xffc0504d, blurb: "hits the front enemy; a single also staggers it (skips its next move)"};
			case Flyer: {name: "FLYER", life: 2, hp: 0.6, noise: 0, pop: "SWOOP!", colour: 0xff6fb7e0, blurb: "hits the back enemy, past the front line"};
			case Turret: {name: "TURRET", life: 3, hp: 1.0, noise: 1, pop: "PEW!", colour: 0xffa0a0a8, blurb: "hits the weakest enemy; +10% each turn it stays (a single +25%)"};
			case Bomb: {name: "BOMB", life: 2, hp: 0, noise: 2, pop: "BOOM!", colour: 0xffe8743b, blurb: "fuse: blasts every enemy at the end of NEXT turn, then leaves"};
			case Wall: {name: "WALL", life: 3, hp: 1.5, noise: 0, pop: "CLANG!", colour: 0xff8c7a5b, blurb: "soaks Library hits and shelf hits aimed at its neighbours"};
			case Support: {name: "SUPPORT", life: 2, hp: 0, noise: -2, pop: "AWW!", colour: 0xff7bc47f, blurb: "FOOD heals the Library; ANIMAL distracts the front enemy; else heals less"};
			case Zone: {name: "ZONE", life: 3, hp: 0, noise: 0, pop: "SIZZLE!", colour: 0xffb084cc, blurb: "hurts every enemy each turn"};
			case Shell: {name: "SHELL", life: 0, hp: 0, noise: 0, pop: "PEW!", colour: 0xffcccccc, blurb: "not a listed noun: hits the front enemy once"};
		}

	/** word:ARCHETYPE:TAG,TAG. A small curated list (the full noun list is a later job). **/
	static var raw:Array<String> = [
		// SWARM
		"dog:Swarm:ANIMAL,CANINE", "rat:Swarm:ANIMAL,RODENT", "bee:Swarm:ANIMAL,INSECT", "ant:Swarm:ANIMAL,INSECT", "wasp:Swarm:ANIMAL,INSECT",
		"pigeon:Swarm:ANIMAL,BIRD", "mouse:Swarm:ANIMAL,RODENT", "wolf:Swarm:ANIMAL,CANINE", "sausage:Swarm:FOOD,MEAT", "moth:Swarm:ANIMAL,INSECT",
		"hornet:Swarm:ANIMAL,INSECT", "beetle:Swarm:ANIMAL,INSECT", "spider:Swarm:ANIMAL,INSECT", "ferret:Swarm:ANIMAL,RODENT",
		// BRUISER
		"bear:Bruiser:ANIMAL,BEAST", "ogre:Bruiser:FANTASY,BEAST", "hammer:Bruiser:METAL,WEAPON", "rhino:Bruiser:ANIMAL,BEAST", "anvil:Bruiser:METAL",
		"lion:Bruiser:ANIMAL,BEAST", "tiger:Bruiser:ANIMAL,BEAST", "troll:Bruiser:FANTASY,BEAST", "giant:Bruiser:FANTASY,BEAST", "mace:Bruiser:METAL,WEAPON",
		"boulder:Bruiser:STONE", "dictionary:Bruiser:BOOK,HEAVY", "encyclopedia:Bruiser:BOOK,HEAVY", "gorilla:Bruiser:ANIMAL,BEAST", "walrus:Bruiser:ANIMAL,BEAST",
		// FLYER
		"crow:Flyer:ANIMAL,BIRD", "bat:Flyer:ANIMAL,FLYING", "drone:Flyer:METAL,MACHINE", "dragon:Flyer:FANTASY,FIRE", "owl:Flyer:ANIMAL,BIRD",
		"hawk:Flyer:ANIMAL,BIRD", "kite:Flyer:SOFT,WIND", "eagle:Flyer:ANIMAL,BIRD", "falcon:Flyer:ANIMAL,BIRD", "ghost:Flyer:FANTASY,SPOOKY",
		"vulture:Flyer:ANIMAL,BIRD", "witch:Flyer:FANTASY,SPOOKY", "gull:Flyer:ANIMAL,BIRD",
		// TURRET
		"cactus:Turret:PLANT", "cannon:Turret:METAL,WEAPON", "statue:Turret:STONE", "archer:Turret:WEAPON,PERSON", "sunflower:Turret:PLANT",
		"turret:Turret:METAL,WEAPON", "crossbow:Turret:WOOD,WEAPON", "catapult:Turret:WOOD,WEAPON", "fountain:Turret:STONE,WATER", "sniper:Turret:WEAPON,PERSON",
		"ballista:Turret:WOOD,WEAPON", "gargoyle:Turret:STONE,FANTASY",
		// BOMB
		"grenade:Bomb:EXPLOSIVE,METAL", "volcano:Bomb:FIRE,STONE", "firework:Bomb:EXPLOSIVE,FIRE", "bomb:Bomb:EXPLOSIVE", "dynamite:Bomb:EXPLOSIVE,FIRE",
		"rocket:Bomb:EXPLOSIVE,METAL", "mine:Bomb:EXPLOSIVE,METAL", "cracker:Bomb:EXPLOSIVE,FIRE", "balloon:Bomb:SOFT,EXPLOSIVE",
		// WALL
		"wall:Wall:STONE", "door:Wall:WOOD", "shield:Wall:METAL", "tree:Wall:PLANT,WOOD", "knight:Wall:PERSON,METAL", "hedge:Wall:PLANT",
		"fence:Wall:WOOD", "gate:Wall:WOOD,METAL", "bookcase:Wall:WOOD,BOOK", "barricade:Wall:WOOD", "castle:Wall:STONE", "tower:Wall:STONE",
		"vault:Wall:STONE,METAL",
		// SUPPORT
		"pie:Support:FOOD,SWEET", "nurse:Support:PERSON", "soup:Support:FOOD", "cat:Support:ANIMAL,SOFT", "pillow:Support:SOFT", "tea:Support:FOOD",
		"cake:Support:FOOD,SWEET", "bread:Support:FOOD", "blanket:Support:SOFT", "sofa:Support:SOFT", "cushion:Support:SOFT", "kitten:Support:ANIMAL,SOFT",
		"puppy:Support:ANIMAL,SOFT", "honey:Support:FOOD,SWEET", "cookie:Support:FOOD,SWEET", "muffin:Support:FOOD,SWEET", "teddy:Support:SOFT",
		// ZONE
		"fire:Zone:FIRE", "swamp:Zone:WATER", "storm:Zone:WEATHER,WATER", "fog:Zone:WEATHER,WATER", "sand:Zone:STONE", "glue:Zone:STICKY",
		"mud:Zone:WATER,STICKY", "rain:Zone:WEATHER,WATER", "blizzard:Zone:WEATHER", "lava:Zone:FIRE,STONE", "smoke:Zone:FIRE,WEATHER", "flood:Zone:WATER",
		"acid:Zone:STICKY"
	];

	static var nouns:Map<String, Noun>;
	static var plurals:Map<String, Noun>;

	static function parseArch(s:String):Arch
		return switch (s)
		{
			case "Swarm": Swarm;
			case "Bruiser": Bruiser;
			case "Flyer": Flyer;
			case "Turret": Turret;
			case "Bomb": Bomb;
			case "Wall": Wall;
			case "Support": Support;
			case "Zone": Zone;
			default: Shell;
		}

	static function init()
	{
		if (nouns != null)
			return;
		nouns = new Map();
		plurals = new Map();
		for (r in raw)
		{
			var p = r.split(":");
			nouns.set(p[0], {word: p[0], arch: parseArch(p[1]), tags: p[2].split(",")});
		}
		for (w in nouns.keys())
		{
			var n = nouns.get(w);
			var forms = [];
			if (StringTools.endsWith(w, "s") || StringTools.endsWith(w, "x") || StringTools.endsWith(w, "z") || StringTools.endsWith(w, "ch")
				|| StringTools.endsWith(w, "sh"))
				forms.push(w + "es");
			else if (StringTools.endsWith(w, "y") && "aeiou".indexOf(w.charAt(w.length - 2)) < 0)
				forms.push(w.substr(0, w.length - 1) + "ies");
			else
				forms.push(w + "s");
			if (StringTools.endsWith(w, "f"))
				forms.push(w.substr(0, w.length - 1) + "ves");
			if (StringTools.endsWith(w, "fe"))
				forms.push(w.substr(0, w.length - 2) + "ves");
			if (StringTools.endsWith(w, "man"))
				forms.push(w.substr(0, w.length - 3) + "men");
			if (w == "mouse")
				forms.push("mice");
			for (f in forms)
				if (!nouns.exists(f) && !plurals.exists(f))
					plurals.set(f, n);
		}
	}

	public static function noun(w:String):Null<Noun>
	{
		init();
		return nouns.get(w);
	}

	public static function pluralOf(w:String):Null<Noun>
	{
		init();
		return plurals.get(w);
	}

	/** All words the noun list can spawn (singular and plural). Used by the sim bot. **/
	public static function allSpawnWords():Array<String>
	{
		init();
		var out = [];
		for (k in nouns.keys())
			out.push(k);
		for (k in plurals.keys())
			out.push(k);
		return out;
	}

	// ---- enemies ----
	public static var silverfish:EnemySpec = {name: "Silverfish", hp: 10, intents: [{label: "Nibbles the Library", dmg: 2, shelf: false}]};
	public static var bookworm:EnemySpec = {
		name: "Bookworm",
		hp: 20,
		intents: [{label: "Chews the shelf", dmg: 5, shelf: true}, {label: "Nibbles the Library", dmg: 2, shelf: false}]
	};
	public static var mould:EnemySpec = {
		name: "Mould",
		hp: 16,
		intents: [
			{label: "Spores the Library", dmg: 1, shelf: false},
			{label: "Spores the Library", dmg: 1, shelf: false},
			{label: "BLOOMS on the Library", dmg: 5, shelf: false}
		]
	};
	public static var notice:EnemySpec = {
		name: "Overdue Notice",
		hp: 30,
		intents: [{label: "Fines the Library", dmg: 3, shelf: false}, {label: "Shreds the shelf", dmg: 8, shelf: true}]
	};

	public static var waves:Array<Array<EnemySpec>> = [[silverfish, silverfish], [bookworm, mould], [mould, bookworm, notice]];
}
