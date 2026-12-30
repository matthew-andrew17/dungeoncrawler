class_name ShopCatalog
extends RefCounted
## Green Room shop stock: services and consumables (ITEMS), skill licenses for the generic skills,
## and a few rolled pieces of gear per floor (roll_stock). Selling pays Item.sell_value in full.
## Pure data plus price maths. Names and descriptions are the System AI's (it stocks the shop).

## max: the most a contestant can hold (0 = no limit / instant service). show: only that show's Green Rooms sell it.
## doubles: each one the same contestant buys on a floor costs twice the last.
const ITEMS: Array[Dictionary] = [
	{"id": "potion", "name": "Healing Potion", "base": 8, "per_depth": 2, "max": 0, "family": Potions.HEAL,
		"text": "Restores health. The size depends on how deep we are."},
	{"id": "mana_potion", "name": "Mana Potion", "base": 7, "per_depth": 2, "max": 0, "family": Potions.MANA,
		"text": "Restores mana. The size depends on how deep we are."},
	{"id": "crate", "name": "Overnight Sponsor Crate", "base": 110, "per_depth": 25, "max": 0, "show": &"velocorp", "doubles": true,
		"text": "A Silver box, delivered now; open it on the Loot Boxes tab. Each one you order on the same floor costs twice as much as the last. Chad calls that momentum."},
	{"id": "scout", "name": "Location Scout", "base": 50, "per_depth": 10, "max": 0, "show": &"gravemark",
		"text": "Draws the rest of this floor on your map, exit included. The scout went round it once with the lights off and has asked not to go again."},
	{"id": "expedite", "name": "Expedited Filing", "base": 70, "per_depth": 15, "max": 0, "show": &"bureau",
		"text": "One contract on this floor's Form 7B gets stamped as done, whether it is or not. It pays at the stairs like the others. This isn't a bribe, because there's a form for it."},
	{"id": "bandolier", "name": "Bandolier", "base": 60, "per_depth": 10, "max": PotionBelt.MAX_ROWS - PotionBelt.BASE_ROWS, "season": true,
		"text": "+1 row on your potion belt: one more bottle behind every button, for the rest of the season. It's popular with people who plan ahead, and with people who bleed a lot."},
	{"id": "patch_up", "name": "Full-Service Patch-Up", "base": 10, "per_depth": 4, "max": 0,
		"text": "Restores all health, right now. The medic went to a weekend course. Most of one."},
	{"id": "extension", "name": "Contractual Extension", "base": 15, "per_depth": 3, "max": 0,
		"text": "+60 seconds on the strike timer. The crew is paid by the hour; I am not."},
	{"id": "insurance", "name": "Bailout Insurance", "base": 120, "per_depth": 25, "max": 2,
		"text": "+1 Sponsor Bailout: one more revive when you inevitably die. Premiums are non-refundable."},
	{"id": "retrieval", "name": "Corpse Retrieval Service", "base": 40, "per_depth": 20, "max": 0, "corpse_runs": true,
		"text": "We fetch your corpse and everything on it. Priced by depth, capped at what you carry. Handling is rough; the corpse won't mind."},
	{"id": "reroll", "name": "Focus Group Reroll", "base": 20, "per_depth": 5, "max": LevelUpOffers.MAX_REROLLS,
		"text": "+1 reroll: at your next level-up, throw out the whole hand and get a new one. The focus group hated the first one too."},
	{"id": "banish", "name": "Standards & Practices Ban", "base": 30, "per_depth": 5, "max": LevelUpOffers.MAX_BANISHES,
		"text": "+1 banish: strike one level-up card from the rest of the season and draw a replacement. Legal has the paperwork."},
]
## The workshop, in campaign hubs and a season's Green Rooms: things worth saving up for. `prices` runs out when
## there's nothing left to buy; `per_level` prices by the character's level instead. A season ends sooner than a
## campaign, so it can have its own `season_prices` and `season_text`; `campaign` rows are for hubs only (a
## season's Bandolier is on the Services tab).
const WORKSHOP: Array[Dictionary] = [
	{"id": "satchel", "name": "Bigger Satchel", "prices": [220, 520], "season_prices": [120, 280],
		"season_text": "+3 bag slots for the rest of the season. It's the same bag with less of a grip on reality.",
		"text": "+3 bag slots, for good. It's the same bag with less of a grip on reality."},
	{"id": "belt", "name": "Bandolier", "prices": [180, 450], "campaign": true,
		"text": "+1 row on your potion belt: one more bottle behind every button, for good. For contestants who plan ahead, or bleed ahead."},
	{"id": "retrain", "name": "Amended Paperwork", "per_level": 25,
		"text": "Every attribute point you've spent comes back, to spend again. Skills you know stay known. I'll say it was a clerical error. It was: you."},
]
## Refitting a worn item (Item.refit): its price for the first refit; each later one costs that much more again.
const REFIT_BASE := 25
const REFIT_PER_VALUE := 2.0
## How far the first hub's workshop can take an item, and how much further each later hub can.
const REFIT_FIRST_HUB := 3
const REFIT_PER_HUB := 2
## A season's workshop: one refit on floor 1, and one more every this many floors.
const REFIT_SEASON_FLOORS := 2
## Every shop also shows off a few Rare or better pieces, at SHOWCASE_MARKUP times the shelf price, and fills its
## shelves again for gold (base + per_depth, doubling until the next floor, or the party's next trip).
const SHOWCASE := 2
const SHOWCASE_MARKUP := 2.0
const SHOWCASE_EPIC_DEPTH := 4
const RESTOCK_BASE := 40
const RESTOCK_PER_DEPTH := 10
const EXTENSION_SECONDS := 60.0
## Gear costs this many times what the Concierge pays for it.
const GEAR_MARKUP := 4.0
const GEAR_STOCK := 6
## The first few stock slots are weapons (leaning to the party's families); the rest is anything.
const GEAR_WEAPONS := 2
## Skill license price: base + per_depth * (depth - 1).
const LICENSE_BASE := 45
const LICENSE_PER_DEPTH := 10


## Whether the Green Room stocks this row: the Retrieval Service only with corpse runs on, Bailout
## Insurance only with them off (a corpse run spends no Bailouts), and a `show`'s own service only on that show.
static func stocked(item: Dictionary, corpse_runs: bool, campaign: bool = false, show: StringName = &"") -> bool:
	if item.has("show") and (campaign or item.show != show):
		return false
	if bool(item.get("corpse_runs", false)):
		return corpse_runs
	if campaign and (item.id == "extension" or item.has("season")):
		return false  # no strike clock in the campaign, and its Bandolier is the workshop's
	return not (corpse_runs and item.id == "insurance")


static func find(id: String) -> Dictionary:
	for item in ITEMS:
		if item.id == id:
			return item
	return {}


## The potion a row sells at this depth (Potions id), or &"" for everything else.
static func potion_sold(item: Dictionary, depth: int) -> StringName:
	return Potions.at_depth(item.family, depth) if item.has("family") else &""


static func workshop_item(id: String) -> Dictionary:
	for item in WORKSHOP:
		if item.id == id:
			return item
	return {}


## The WORKSHOP rows on sale in a campaign hub or in a season's Green Room.
static func workshop_rows(campaign: bool) -> Array[Dictionary]:
	return WORKSHOP.filter(func(row: Dictionary) -> bool: return campaign or not row.get("campaign", false))


static func workshop_text(row: Dictionary, campaign: bool) -> String:
	return str(row.text if campaign else row.get("season_text", row.text))


## What the workshop charges this build for a WORKSHOP row; 0 = nothing (left) to sell them.
static func workshop_price(id: String, build: CharacterBuild, mult: float = 1.0, campaign: bool = true) -> int:
	var item := workshop_item(id)
	if id == "retrain":
		return 0 if build.trained.is_empty() else maxi(1, roundi(int(item.per_level) * build.levels_banked * mult))
	var owned := {"satchel": build.satchels, "belt": build.belts}
	var prices: Array = item.get("prices", []) if campaign else item.get("season_prices", [])
	var next := int(owned.get(id, 0))
	return maxi(1, roundi(int(prices[next]) * mult)) if next < prices.size() else 0


static func refit_price(item: Item, mult: float = 1.0) -> int:
	return maxi(1, roundi((REFIT_BASE + item.sell_value() * REFIT_PER_VALUE) * (item.refit + 1) * mult))


## The most refits hub number `hub` (0 = the first) can put on an item.
static func refit_cap(hub: int) -> int:
	return mini(Item.REFIT_MAX, REFIT_FIRST_HUB + REFIT_PER_HUB * maxi(0, hub))


## The most refits a season's workshop can put on an item, by floor: 1 on floor 1, 2 on floor 3, and so on.
static func season_refit_cap(depth: int) -> int:
	return clampi(1 + (maxi(1, depth) - 1) / REFIT_SEASON_FLOORS, 1, Item.REFIT_MAX)


static func restock_price(depth: int, restocks: int, mult: float = 1.0) -> int:
	return maxi(1, roundi((RESTOCK_BASE + RESTOCK_PER_DEPTH * depth) * pow(2.0, restocks) * mult))


## A shop's showcase: SHOWCASE pieces, Rare or better, one of them Epic once the road is deep enough.
static func roll_showcase(rng: RandomNumberGenerator, depth: int, bases: Array, affixes: Array, families: Array,
		klasses: Array = [], biome: StringName = &"") -> Array[Item]:
	var out: Array[Item] = []
	for i in SHOWCASE:
		var floor_rarity := Item.Rarity.EPIC if i == 0 and depth >= SHOWCASE_EPIC_DEPTH else Item.Rarity.RARE
		var item := LootRoller.roll(rng, depth, _weighted_pool(rng, bases, klasses), affixes, families, 0.0, floor_rarity, [], biome)
		if item:
			out.append(item)
	return out


static func price(item: Dictionary, depth: int, mult: float = 1.0) -> int:
	return maxi(1, roundi((int(item.base) + int(item.per_depth) * maxi(0, depth - 1)) * mult))


static func gear_price(item: Item, mult: float = 1.0) -> int:
	return maxi(1, roundi(item.sell_value() * GEAR_MARKUP * mult))


static func license_price(depth: int, mult: float = 1.0) -> int:
	return maxi(1, roundi((LICENSE_BASE + LICENSE_PER_DEPTH * maxi(0, depth - 1)) * mult))


## The floor's gear: GEAR_STOCK items, every other one Uncommon or better, the first GEAR_WEAPONS
## of them weapons. `klasses` are the party's class ids: bases tagged with one of them (class_affinity)
## are twice as likely to be stocked, so each class's kit items show up in the shop more often. `biome` is the
## set the shop is on: its own weapons are on the shelf too.
static func roll_stock(rng: RandomNumberGenerator, depth: int, bases: Array, affixes: Array, families: Array,
		klasses: Array = [], biome: StringName = &"") -> Array[Item]:
	var weapons := bases.filter(func(b: ItemBaseDefinition) -> bool: return b.slot == &"weapon")
	var out: Array[Item] = []
	for i in GEAR_STOCK:
		var pool := weapons if i < GEAR_WEAPONS else bases
		var item := LootRoller.roll(rng, depth, _weighted_pool(rng, pool, klasses), affixes, families, 0.0,
			Item.Rarity.UNCOMMON if i % 2 == 0 else Item.Rarity.COMMON, [], biome)
		if item:
			out.append(item)
	return out


## The stock pool with each class's own kit items duplicated (so they roll twice as often).
static func _weighted_pool(rng: RandomNumberGenerator, pool: Array, klasses: Array) -> Array:
	if klasses.is_empty():
		return pool
	var out: Array = pool.duplicate()
	for b: ItemBaseDefinition in pool:
		for k in klasses:
			if b.class_affinity.has(StringName(str(k))) and rng.randf() < 0.5:
				out.append(b)
	return out


static func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var seen := {}
	for item in WORKSHOP:
		if str(item.get("name", "")) == "" or str(item.get("text", "")) == "" or not (item.has("prices") or item.has("per_level")):
			errors.append("workshop item %s: needs a name, text and prices or per_level" % item.get("id", "?"))
	for item in ITEMS:
		for key: String in ["id", "name", "text", "base", "per_depth", "max"]:
			if not item.has(key):
				errors.append("shop item %s: missing %s" % [item.get("id", "?"), key])
		if seen.has(item.get("id")):
			errors.append("shop item %s: duplicate id" % item.id)
		seen[item.get("id")] = true
		if int(item.get("base", 0)) < 1 or int(item.get("per_depth", 0)) < 0:
			errors.append("shop item %s: base price must be >= 1 and per_depth >= 0" % item.get("id"))
		if item.has("show") and not ResourceLoader.exists("res://data/orgs/%s.tres" % item.show):
			errors.append("shop item %s: no show called %s" % [item.get("id"), item.show])
	return errors
