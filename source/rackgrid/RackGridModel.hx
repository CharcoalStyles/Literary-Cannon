package rackgrid;

import rackgrid.WordFinder.FoundWord;

enum BattleState
{
	Placing;
	Won;
	Lost;
}

/** One slot of the grid. A lost slot cannot hold a tile or be walked through (not used in the prototype yet; slot loss and repair will flip this flag). **/
class Slot
{
	public var tile:Null<TileSpec> = null;
	public var lost:Bool = false;
	/** A pre-placed special (variants B and C). Cannot be moved, and leaves the grid when the page ends. **/
	public var pinned:Bool = false;

	public function new() {}
}

typedef PageResult =
{
	/** Words in reveal order (lowest score first, so the big ones land last). **/
	var words:Array<FoundWord>;
	var total:Int;
	/** How many words each slot took part in, for junction highlighting. **/
	var hits:Array<Int>;
}

/**
 * All rules of the rack + grid battle, with no rendering. The view calls placeFromRack / moveInGrid / fire / finishPage
 * and draws whatever the model says. Future systems (slot loss and repair, upgrades, word-to-spawn) hook in at:
 *  - Slot.lost and newBattle() / finishPage() for loss and repair,
 *  - buildLetters() / makeSpecials() for upgrades that add or change tiles,
 *  - PageResult.words for anything that reacts to the words found.
 **/
class RackGridModel
{
	public var dict:RackGridDictionary;
	public var size:Int;
	public var slots:Array<Slot> = [];
	public var rack:Array<Null<TileSpec>> = [];
	public var bag:Array<TileSpec> = [];
	public var discard:Array<TileSpec> = [];

	public var page:Int = 1;
	public var pages:Int;
	public var total:Int = 0;
	public var target:Int;
	public var state:BattleState = Placing;
	public var discardsLeft:Int = 0;
	/** Every special tile the player owns this battle. **/
	public var owned:Array<TileSpec> = [];
	/** Specials that are pre-placed on the grid at the start of each page (variants B and C). **/
	public var pinnedTiles:Array<TileSpec> = [];
	/** Variant C: waiting for the player to pick which specials go on the grid. Call confirmPicks. **/
	public var pickPending:Bool = false;

	public function new(dict:RackGridDictionary)
	{
		this.dict = dict;
		newBattle();
	}

	// ---- setup ----
	public function newBattle()
	{
		size = RackGridConfig.gridSize;
		pages = RackGridConfig.pagesPerBattle;
		target = RackGridConfig.targetScore;
		page = 1;
		total = 0;
		state = Placing;
		discardsLeft = RackGridConfig.discardsPerPage;
		slots = [for (i in 0...size * size) new Slot()];
		discard = [];
		owned = makeSpecials(RackGridConfig.specialsOwned);
		pinnedTiles = [];
		bag = buildLetters();
		rack = [for (i in 0...RackGridConfig.rackSize) null];
		pickPending = false;
		switch (RackGridConfig.variant)
		{
			case Standard:
				bag = bag.concat(owned);
			case Scattered:
				pinnedTiles = owned.copy();
			case Picked:
				pickPending = true;
		}
		if (!pickPending)
			beginPlay();
	}

	function beginPlay()
	{
		shuffle(bag);
		refillRack();
		scatter();
	}

	/** Variant C: choose which owned specials are placed on the grid. The rest join the bag. **/
	public function confirmPicks(picked:Array<TileSpec>)
	{
		if (!pickPending)
			return;
		var n = Std.int(Math.min(RackGridConfig.specialsPicked, owned.length));
		pinnedTiles = picked.slice(0, n);
		for (t in owned)
			if (pinnedTiles.indexOf(t) < 0)
				bag.push(t);
		pickPending = false;
		beginPlay();
	}

	/** Put the pre-placed specials on random free slots. **/
	function scatter()
	{
		var free = [for (i in 0...slots.length) if (!slots[i].lost && slots[i].tile == null) i];
		shuffle(free);
		for (k in 0...Std.int(Math.min(free.length, pinnedTiles.length)))
		{
			slots[free[k]].tile = pinnedTiles[k];
			slots[free[k]].pinned = true;
		}
	}

	/** n special tiles, kinds cycling through RackGridConfig.specials, each with a random letter. **/
	public function makeSpecials(n:Int):Array<TileSpec>
	{
		var kinds = [];
		for (s in RackGridConfig.specials)
			for (i in 0...s.count)
				kinds.push(s.kind);
		var pool = buildLetters();
		return [for (i in 0...n) {
			var base = pool[Std.random(pool.length)];
			new TileSpec(base.letter, base.points, kinds[i % kinds.length]);
		}];
	}

	/** The normal letter tiles. **/
	public function buildLetters():Array<TileSpec>
	{
		var out:Array<TileSpec> = [];
		for (l in RackGridConfig.letters)
			for (i in 0...l.count)
				out.push(new TileSpec(l.letter, l.points));
		return out;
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

	// ---- bag and rack ----
	public function isVowel(t:TileSpec):Bool
		return RackGridConfig.vowels.indexOf(t.letter) >= 0;

	public function rackVowels():Int
	{
		var n = 0;
		for (t in rack)
			if (t != null && isVowel(t))
				n++;
		return n;
	}

	/** Take one tile from the bag, reshuffling the discard in when the bag runs dry. wantVowel prefers a vowel. **/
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
		{
			for (i in 0...bag.length)
				if (isVowel(bag[i]))
					return bag.splice(i, 1)[0];
		}
		return bag.pop();
	}

	/** Fill every empty rack position. A draw is forced to be a vowel whenever the rack could otherwise end below minRackVowels. **/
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

	/** Send a rack tile to the discard and draw a replacement. Limited per page. **/
	public function discardFromRack(rackIdx:Int):Bool
	{
		if (state != Placing || discardsLeft <= 0 || rack[rackIdx] == null)
			return false;
		discard.push(rack[rackIdx]);
		rack[rackIdx] = null;
		discardsLeft--;
		refillRack();
		return true;
	}

	// ---- placing ----
	public function placeFromRack(rackIdx:Int, slotIdx:Int):Bool
	{
		var s = slots[slotIdx];
		if (state != Placing || rack[rackIdx] == null || s.lost || s.tile != null)
			return false;
		s.tile = rack[rackIdx];
		rack[rackIdx] = null;
		refillRack();
		return true;
	}

	/** Move a placed tile to another slot, swapping if that slot is occupied. Placement order never matters. **/
	public function moveInGrid(from:Int, to:Int):Bool
	{
		if (state != Placing || from == to || slots[from].lost || slots[to].lost || slots[from].tile == null || slots[from].pinned || slots[to].pinned)
			return false;
		var t = slots[to].tile;
		slots[to].tile = slots[from].tile;
		slots[from].tile = t;
		return true;
	}

	public function placedCount():Int
	{
		var n = 0;
		for (s in slots)
			if (s.tile != null)
				n++;
		return n;
	}

	public function emptySlotCount():Int
	{
		var n = 0;
		for (s in slots)
			if (s.tile == null && !s.lost)
				n++;
		return n;
	}

	public function isGridFull():Bool
		return emptySlotCount() == 0;

	// ---- scoring ----
	function tilesOnly():Array<Null<TileSpec>>
		return [for (s in slots) s.lost ? null : s.tile];

	public function score():PageResult
	{
		var found = WordFinder.find(tilesOnly(), size, dict);
		found.sort((a, b) -> a.score != b.score ? a.score - b.score : (a.word < b.word ? -1 : 1));
		var hits = [for (s in slots) 0];
		var total = 0;
		for (f in found)
		{
			total += f.score;
			for (i in f.path)
				hits[i]++;
		}
		return {words: found, total: total, hits: hits};
	}

	/** Fire. With autoFill, empty slots are filled from the rack (left to right) into slots top to bottom, left to right. Returns the scored page; call finishPage after revealing it. **/
	public function fire(autoFill:Bool):PageResult
	{
		if (autoFill)
		{
			var ri = 0;
			for (s in slots)
			{
				if (s.lost || s.tile != null)
					continue;
				while (ri < rack.length && rack[ri] == null)
					ri++;
				if (ri >= rack.length)
					break;
				s.tile = rack[ri];
				rack[ri] = null;
			}
			refillRack();
		}
		return score();
	}

	/** Bank the page score, send the grid's tiles to the discard, and move on (or end the battle). **/
	public function finishPage(r:PageResult)
	{
		total += r.total;
		for (s in slots)
			if (s.tile != null)
			{
				if (!s.pinned)
					discard.push(s.tile);
				s.tile = null;
				s.pinned = false;
			}
		if (total >= target)
			state = Won;
		else if (page >= pages)
			state = Lost;
		else
			page++;
		discardsLeft = RackGridConfig.discardsPerPage;
		if (state == Placing)
			scatter();
	}
}
