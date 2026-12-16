package shelf;

import rackgrid.RackGridConfig;
import rackgrid.RackGridDictionary;
import rackgrid.TileSpec;
import shelf.ShelfData.Arch;
import shelf.ShelfData.EnemySpec;
import shelf.ShelfData.IntentSpec;
import shelf.ShelfData.Noun;

enum BattleState
{
	Fighting;
	Won;
	Lost;
}

/** What a spelled word would be, before anything happens. **/
typedef WordInfo =
{
	var valid:Bool;
	/** Why it is not valid (empty when it is). **/
	var reason:String;
	/** The letters only, '!' tiles left out. **/
	var word:String;
	var len:Int;
	var bangs:Int;
	var arch:Arch;
	var noun:Null<Noun>;
	/** A plural of a listed noun: spawns a pack. **/
	var pack:Bool;
	/** Units in the spawn (1 for a single, 2 to 8 for a pack). **/
	var n:Int;
	/** The word's power: tile points plus length bonus, times the '!' bonus. **/
	var power:Float;
	var noiseDelta:Int;
}

/** A unit (single or pack) standing in one shelf slot. **/
class Unit
{
	public var word:String;
	public var arch:Arch;
	public var tags:Array<String>;
	public var n:Int;
	public var single:Bool;
	/** Output per turn at full strength, before neighbours and Noise. **/
	public var basePower:Float;
	public var hp:Float;
	public var maxHp:Float;
	public var age:Int = 0;
	public var life:Int;

	public function new(word:String, arch:Arch, tags:Array<String>, n:Int, single:Bool, basePower:Float)
	{
		this.word = word;
		this.arch = arch;
		this.tags = tags;
		this.n = n;
		this.single = single;
		this.basePower = basePower;
		var a = ShelfData.info(arch);
		life = a.life;
		maxHp = Math.max(1, basePower * a.hp * (single ? 1.0 : 1.0));
		hp = maxHp;
	}

	public function targetable():Bool
		return ShelfData.info(arch).hp > 0;

	/** Units still standing in a pack. **/
	public function alive():Int
	{
		if (hp <= 0)
			return 0;
		return Std.int(Math.min(n, Math.ceil(hp / (maxHp / n) - 0.0001)));
	}

	public function frac():Float
		return alive() / n;

	public function hasTag(t:String):Bool
		return tags.indexOf(t) >= 0;

	public function clone():Unit
	{
		var u = new Unit(word, arch, tags, n, single, basePower);
		u.hp = hp;
		u.maxHp = maxHp;
		u.age = age;
		u.life = life;
		return u;
	}
}

class Enemy
{
	public var name:String;
	public var hp:Float;
	public var maxHp:Float;
	public var intents:Array<IntentSpec>;
	public var idx:Int = 0;
	public var rage:Int = 0;
	public var stunned:Bool = false;

	public function new(spec:EnemySpec)
	{
		name = spec.name;
		hp = spec.hp;
		maxHp = spec.hp;
		intents = spec.intents;
	}

	public function intent():IntentSpec
		return intents[idx % intents.length];

	/** Damage this enemy's current intent deals, with rage. **/
	public function dmg():Int
		return Math.round(intent().dmg * (1 + rage * ShelfConfig.enrageStep));

	public function clone():Enemy
	{
		var e = new Enemy({name: name, hp: Std.int(maxHp), intents: intents});
		e.hp = hp;
		e.idx = idx;
		e.rage = rage;
		e.stunned = stunned;
		return e;
	}
}

/** What a cast would do, worked out on a copy of the board. **/
typedef Forecast =
{
	var enemies:Array<Enemy>;
	/** Each enemy's HP before the cast (same order as enemies). **/
	var hpBefore:Array<Float>;
	var libBefore:Float;
	var libAfter:Float;
	var noiseBefore:Int;
	var noiseAfter:Int;
	var complaint:Bool;
	var rowdy:Bool;
	var waveCleared:Bool;
	var state:BattleState;
	var log:Array<String>;
	/** Output multiplier a new unit would get from its neighbours (1 = none). **/
	var adj:Float;
}

/**
 * The battlefield: shelf, enemies, Library HP and Noise. Pure rules, no rendering, and cloneable so a cast can be
 * played on a copy to show a forecast. Resolution is deterministic: there are no dice in combat.
 **/
class Board
{
	public var shelf:Array<Null<Unit>> = [];
	public var enemies:Array<Enemy> = [];
	public var wave:Int = 0;
	public var libHp:Float;
	public var noise:Int = 0;
	public var turn:Int = 1;
	public var state:BattleState = Fighting;
	public var complaints:Int = 0;
	public var log:Array<String> = [];
	public var waveJustCleared:Bool = false;
	var rowdy:Bool = false;

	public function new()
	{
		libHp = ShelfConfig.libraryHp;
		for (i in 0...ShelfConfig.slots)
			shelf.push(null);
		loadWave(0);
	}

	public function clone():Board
	{
		var b = new Board();
		b.shelf = [for (u in shelf) u == null ? null : u.clone()];
		b.enemies = [for (e in enemies) e.clone()];
		b.wave = wave;
		b.libHp = libHp;
		b.noise = noise;
		b.turn = turn;
		b.state = state;
		b.complaints = complaints;
		return b;
	}

	public function waveCount():Int
		return ShelfData.waves.length;

	function loadWave(i:Int)
	{
		wave = i;
		enemies = [for (s in ShelfData.waves[i]) new Enemy(s)];
	}

	// ---- adjacency ----
	public function neighbours(slot:Int):Array<Int>
	{
		var out = [];
		if (slot > 0)
			out.push(slot - 1);
		if (slot < shelf.length - 1)
			out.push(slot + 1);
		return out;
	}

	/** Neighbour slots whose unit shares a tag with u. **/
	public function tagMatches(u:Unit, slot:Int):Array<Int>
	{
		var out = [];
		for (n in neighbours(slot))
		{
			var o = shelf[n];
			if (o == null || o == u)
				continue;
			for (t in u.tags)
				if (o.hasTag(t))
				{
					out.push(n);
					break;
				}
		}
		return out;
	}

	public function fortified(u:Unit, slot:Int):Bool
	{
		if (u.arch != Turret)
			return false;
		for (n in neighbours(slot))
			if (shelf[n] != null && shelf[n].arch == Wall)
				return true;
		return false;
	}

	/** Output multiplier from neighbours: shared tags and a WALL beside a TURRET. **/
	public function adjMult(u:Unit, slot:Int):Float
	{
		var tag = Math.min(ShelfConfig.adjTagCap, tagMatches(u, slot).length * ShelfConfig.adjTagBonus);
		return 1 + tag + (fortified(u, slot) ? ShelfConfig.wallTurretBonus : 0);
	}

	/** Total output this turn: power x neighbours x Noise (rowdy) x pack strength x turret ramp. **/
	public function output(u:Unit, slot:Int):Float
	{
		var ramp = 1.0;
		if (u.arch == Turret)
			ramp += u.age * (u.single ? 0.25 : 0.10);
		return u.basePower * u.frac() * adjMult(u, slot) * (rowdy ? 1 + ShelfConfig.rowdyBonus : 1) * ramp;
	}

	public function isRowdy():Bool
		return noise >= ShelfConfig.rowdyAt;

	// ---- targets ----
	function front():Null<Enemy>
		return enemies.length > 0 ? enemies[0] : null;

	function back():Null<Enemy>
		return enemies.length > 0 ? enemies[enemies.length - 1] : null;

	function weakest():Null<Enemy>
	{
		var best:Null<Enemy> = null;
		for (e in enemies)
			if (best == null || e.hp < best.hp)
				best = e;
		return best;
	}

	/** The slot an enemy's shelf attack lands on (a WALL beside the strongest unit takes it instead), or -1 if nothing can be hit. **/
	public function shelfTarget():Int
	{
		var best = -1;
		var bestV = -1.0;
		for (i in 0...shelf.length)
		{
			var u = shelf[i];
			if (u == null || !u.targetable())
				continue;
			var v = u.basePower * u.frac();
			if (v > bestV)
			{
				bestV = v;
				best = i;
			}
		}
		if (best < 0)
			return -1;
		if (shelf[best].arch != Wall)
			for (n in neighbours(best))
				if (shelf[n] != null && shelf[n].arch == Wall)
					return n;
		return best;
	}

	// ---- damage ----
	function hurtEnemy(e:Enemy, d:Float)
	{
		e.hp -= d;
	}

	function hitUnit(slot:Int, d:Float)
	{
		var u = shelf[slot];
		if (u == null)
			return;
		u.hp -= d;
		if (u.hp <= 0)
		{
			log.push(u.word.toUpperCase() + " is shelved for good.");
			shelf[slot] = null;
		}
	}

	function hitLibrary(d:Float)
	{
		var left = d;
		for (i in 0...shelf.length)
		{
			var u = shelf[i];
			if (left <= 0)
				break;
			if (u != null && u.arch == Wall)
			{
				var soak = Math.min(left, u.hp);
				left -= soak;
				u.hp -= soak;
				log.push(u.word.toUpperCase() + " soaks " + Math.round(soak) + ".");
				if (u.hp <= 0)
				{
					log.push(u.word.toUpperCase() + " collapses.");
					shelf[i] = null;
				}
			}
		}
		if (left > 0)
		{
			libHp -= left;
			log.push("Library takes " + Math.round(left) + ".");
		}
	}

	// ---- a turn ----
	function applyNoise(delta:Int)
	{
		noise = Std.int(Math.max(0, noise + delta));
		if (noise >= ShelfConfig.noiseMax)
		{
			complaints++;
			for (e in enemies)
				e.rage++;
			noise = ShelfConfig.noiseAfterComplaint;
			log.push("THE LIBRARY COMPLAINS! Every enemy is enraged.");
		}
	}

	/** Cast a word: a shell hits the front enemy now; a spawn goes on the shelf at slot (replacing what stood there). Then the turn resolves. **/
	public function play(info:WordInfo, slot:Int)
	{
		log = [];
		rowdy = isRowdy();
		if (rowdy)
			log.push("Rowdy! Everything hits " + Math.round(ShelfConfig.rowdyBonus * 100) + "% harder.");
		if (info.arch == Shell)
		{
			var f = front();
			if (f != null)
			{
				var d = info.power * ShelfConfig.shellScale * (rowdy ? 1 + ShelfConfig.rowdyBonus : 1);
				hurtEnemy(f, d);
				log.push(info.word.toUpperCase() + " hits " + f.name + " for " + Math.round(d) + ".");
			}
		}
		else
		{
			if (shelf[slot] != null)
				log.push(shelf[slot].word.toUpperCase() + " is shuffled off the shelf.");
			var bp = info.power * ShelfConfig.spawnScale * (info.pack ? 1.0 : ShelfConfig.singleBonus);
			shelf[slot] = new Unit(info.word, info.arch, info.noun.tags, info.n, !info.pack, bp);
			log.push(info.word.toUpperCase() + (info.pack ? " x" + info.n : "") + " takes slot " + (slot + 1) + ".");
		}
		applyNoise(info.noiseDelta);
		endTurn();
	}

	/** Pass: noise falls, enemies still act. (The model redraws the rack.) **/
	public function shush()
	{
		log = [];
		rowdy = isRowdy();
		applyNoise(-ShelfConfig.shushNoise);
		log.push("Shhh. Noise falls.");
		endTurn();
	}

	function endTurn()
	{
		waveJustCleared = false;
		unitsAct();
		enemies = [for (e in enemies) if (e.hp > 0) e];
		if (enemies.length == 0)
		{
			waveJustCleared = true;
			log.push("Wave cleared!");
			if (wave + 1 >= waveCount())
				state = Won;
			else
				loadWave(wave + 1);
		}
		else
			enemiesAct();
		for (i in 0...shelf.length)
		{
			var u = shelf[i];
			if (u == null)
				continue;
			u.age++;
			u.life--;
			if (u.life <= 0)
			{
				log.push(u.word.toUpperCase() + (u.arch == Bomb ? " has gone off." : " leaves.") );
				shelf[i] = null;
			}
		}
		if (state == Fighting && ShelfConfig.ambientNoise != 0)
			applyNoise(ShelfConfig.ambientNoise);
		if (libHp <= 0 && state == Fighting)
			state = Lost;
		turn++;
	}

	function unitsAct()
	{
		for (i in 0...shelf.length)
		{
			var u = shelf[i];
			if (u == null || enemies.length == 0)
				continue;
			var out = output(u, i);
			switch (u.arch)
			{
				case Swarm:
					if (u.single)
					{
						hurtEnemy(front(), out);
						log.push(u.word.toUpperCase() + " hits " + front().name + " for " + Math.round(out) + ".");
					}
					else
					{
						// each unit takes the next enemy in turn, so hits spread evenly
						var per = out / u.alive();
						var alive = [for (e in enemies) e];
						for (k in 0...u.alive())
							hurtEnemy(alive[k % alive.length], per);
						log.push(u.word.toUpperCase() + " swarm: " + Math.round(per) + " each, spread over " + Std.int(Math.min(alive.length, u.alive())) + ".");
					}
				case Bruiser:
					var f = front();
					hurtEnemy(f, out);
					log.push(u.word.toUpperCase() + " hits " + f.name + " for " + Math.round(out) + ".");
					if (u.single)
					{
						f.stunned = true;
						log.push(f.name + " is staggered.");
					}
				case Flyer:
					var b = back();
					hurtEnemy(b, out);
					log.push(u.word.toUpperCase() + " swoops on " + b.name + " for " + Math.round(out) + ".");
				case Turret:
					var w = weakest();
					hurtEnemy(w, out);
					log.push(u.word.toUpperCase() + " shoots " + w.name + " for " + Math.round(out) + ".");
				case Bomb:
					if (u.age >= 1)
					{
						for (e in enemies)
							hurtEnemy(e, out);
						log.push(u.word.toUpperCase() + " BLASTS everyone for " + Math.round(out) + "!");
					}
				case Wall:
				case Support:
					if (u.hasTag("FOOD") || !u.hasTag("ANIMAL"))
					{
						var h = out * ShelfConfig.healFactor * (u.hasTag("FOOD") ? 1.0 : 0.7);
						libHp = Math.min(ShelfConfig.libraryHp, libHp + h);
						log.push(u.word.toUpperCase() + " restores " + Math.round(h) + " to the Library.");
					}
					else
					{
						var f = front();
						f.stunned = true;
						log.push(u.word.toUpperCase() + " distracts " + f.name + ".");
					}
				case Zone:
					var d = out * ShelfConfig.zoneFactor;
					for (e in enemies)
						hurtEnemy(e, d);
					log.push(u.word.toUpperCase() + " hurts everyone for " + Math.round(d) + ".");
				case Shell:
			}
			enemies = [for (e in enemies) if (e.hp > 0) e];
		}
	}

	function enemiesAct()
	{
		for (e in enemies)
		{
			if (e.stunned)
			{
				e.stunned = false;
				log.push(e.name + " loses its turn.");
				continue;
			}
			var it = e.intent();
			var d = e.dmg();
			if (it.shelf)
			{
				var s = shelfTarget();
				if (s >= 0)
				{
					log.push(e.name + " attacks slot " + (s + 1) + " for " + d + ".");
					hitUnit(s, d);
				}
				else
				{
					log.push(e.name + " finds an empty shelf and bites the Library for " + d + ".");
					hitLibrary(d);
				}
			}
			else
			{
				log.push(e.name + " hits the Library for " + d + ".");
				hitLibrary(d);
			}
			e.idx++;
		}
	}
}

/** The whole battle: rack, bag, and the Board. **/
class ShelfModel
{
	public var dict:RackGridDictionary;
	public var board:Board;
	public var rack:Array<Null<TileSpec>> = [];
	public var bag:Array<TileSpec> = [];
	public var discard:Array<TileSpec> = [];

	public function new(dict:RackGridDictionary)
	{
		this.dict = dict;
		newBattle();
	}

	public function newBattle()
	{
		board = new Board();
		bag = [];
		discard = [];
		for (l in RackGridConfig.letters)
			for (i in 0...l.count)
				bag.push(new TileSpec(l.letter, l.points));
		for (i in 0...ShelfConfig.bangTiles)
			bag.push(new TileSpec("!", 0));
		shuffle(bag);
		rack = [for (i in 0...ShelfConfig.rackSize) null];
		refillRack();
	}

	public static function shuffle<T>(a:Array<T>)
	{
		var i = a.length;
		while (i > 1)
		{
			var j = Std.random(i);
			i--;
			var t = a[i];
			a[i] = a[j];
			a[j] = t;
		}
	}

	function isVowel(t:TileSpec):Bool
		return RackGridConfig.vowels.indexOf(t.letter) >= 0;

	public function rackVowels():Int
	{
		var n = 0;
		for (t in rack)
			if (t != null && isVowel(t))
				n++;
		return n;
	}

	function draw(wantVowel:Bool):Null<TileSpec>
	{
		if (bag.length == 0 && discard.length > 0)
		{
			bag = discard;
			discard = [];
			shuffle(bag);
		}
		if (bag.length == 0)
			return null;
		if (wantVowel)
			for (i in 0...bag.length)
				if (isVowel(bag[i]))
					return bag.splice(i, 1)[0];
		return bag.pop();
	}

	public function refillRack()
	{
		var empties = [for (i in 0...rack.length) if (rack[i] == null) i];
		var left = empties.length;
		for (i in empties)
		{
			var deficit = RackGridConfig.minRackVowels - rackVowels();
			rack[i] = draw(deficit > 0 && left <= deficit);
			left--;
		}
	}

	/** Debug: replace the rack with these letters ('!' for a bang tile). Points come from the letter table. **/
	public function setRack(letters:String)
	{
		for (i in 0...rack.length)
		{
			var c = i < letters.length ? letters.charAt(i).toLowerCase() : "";
			if (c == "")
				continue;
			var pts = 0;
			for (l in RackGridConfig.letters)
				if (l.letter == c)
					pts = l.points;
			rack[i] = new TileSpec(c, pts);
		}
	}

	// ---- words ----
	public static function lengthNoise(len:Int):Int
	{
		var t = ShelfConfig.lengthNoise;
		if (len < t.length)
			return t[len];
		return t[t.length - 1] + (len - (t.length - 1));
	}

	/** Look at a spelled word (rack indices in order) without doing anything. **/
	public function info(idxs:Array<Int>):WordInfo
	{
		var letters = "";
		var pts = 0;
		var bangs = 0;
		for (i in idxs)
		{
			var t = rack[i];
			if (t == null)
				continue;
			if (t.letter == "!")
				bangs++;
			else
			{
				letters += t.letter;
				pts += t.points;
			}
		}
		var len = letters.length;
		var r:WordInfo = {
			valid: false,
			reason: "",
			word: letters,
			len: len,
			bangs: bangs,
			arch: Shell,
			noun: null,
			pack: false,
			n: 1,
			power: 0,
			noiseDelta: 0
		};
		if (len < ShelfConfig.minWordLength)
		{
			r.reason = len == 0 ? "Spell a word" : "Too short";
			return r;
		}
		if (!dict.exists(letters))
		{
			r.reason = "Not a word";
			return r;
		}
		r.valid = true;
		var noun = ShelfData.noun(letters);
		if (noun == null)
		{
			noun = ShelfData.pluralOf(letters);
			r.pack = noun != null;
		}
		r.noun = noun;
		if (noun != null)
		{
			r.arch = noun.arch;
			r.n = r.pack ? Std.int(Math.max(2, Math.min(8, Math.ceil(len / 2)))) : 1;
		}
		r.power = (pts + rackgrid.WordFinder.lengthBonusFor(len)) * (1 + bangs * ShelfConfig.bangPower);
		r.noiseDelta = lengthNoise(len) + ShelfData.info(r.arch).noise + bangs * ShelfConfig.bangNoise;
		return r;
	}

	/** Play the word on a copy of the board and report what would happen. slot is ignored for a shell. **/
	public function forecast(info:WordInfo, slot:Int):Forecast
	{
		var b = board.clone();
		var before = [for (e in b.enemies) e.hp];
		var enemies = b.enemies.copy();
		var lib = b.libHp;
		var nb = b.noise;
		var rowdy = b.isRowdy();
		var adj = 1.0;
		if (info.arch != Shell && slot >= 0)
		{
			var tmp = new Unit(info.word, info.arch, info.noun.tags, info.n, !info.pack, 1);
			var saved = b.shelf[slot];
			b.shelf[slot] = tmp;
			adj = b.adjMult(tmp, slot);
			b.shelf[slot] = saved;
		}
		var c0 = b.complaints;
		b.play(info, info.arch == Shell ? 0 : slot);
		return {
			enemies: enemies,
			hpBefore: before,
			libBefore: lib,
			libAfter: b.libHp,
			noiseBefore: nb,
			noiseAfter: b.noise,
			complaint: b.complaints > c0,
			rowdy: rowdy,
			waveCleared: b.waveJustCleared,
			state: b.state,
			log: b.log,
			adj: adj
		};
	}

	/** Cast the word at the given rack indices. Returns false if it is not a legal cast. **/
	public function castWord(idxs:Array<Int>, slot:Int):Bool
	{
		if (board.state != Fighting)
			return false;
		var inf = info(idxs);
		if (!inf.valid)
			return false;
		if (inf.arch != Shell && (slot < 0 || slot >= ShelfConfig.slots))
			return false;
		board.play(inf, slot);
		for (i in idxs)
		{
			discard.push(rack[i]);
			rack[i] = null;
		}
		refillRack();
		return true;
	}

	/** Pass the turn: Noise falls, the whole rack is thrown back and redrawn. **/
	public function shush()
	{
		if (board.state != Fighting)
			return;
		board.shush();
		for (i in 0...rack.length)
			if (rack[i] != null)
			{
				discard.push(rack[i]);
				rack[i] = null;
			}
		refillRack();
	}
}
