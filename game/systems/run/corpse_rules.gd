class_name CorpseRules
extends RefCounted
## Corpse-run death (docs/CAMPAIGN.md "Death: recover your corpse", step C2; prototyped behind
## DevTools.corpse_runs on normal floors). Pure: what a death costs, what the corpse keeps, what the
## Retrieval Service charges, and putting it all back on.
##
## A death leaves a corpse holding everything worn and carried; the contestant wakes at the spawn point in
## a paper gown with a plain starter weapon, minus the System AI's reprinting fee. A second death before the
## corpse is reached makes no new corpse and charges no new fee.

## Share of carried gold the reprinting fee takes.
const FEE_SHARE := 0.25
## The Retrieval Service never charges less than this, and never more than you carry above it.
const RETRIEVAL_MIN := 10


## Whether deaths leave corpses: always in the campaign, behind the dev flag in the roguelike seasons.
static func active() -> bool:
	return DevTools.corpse_runs or CampaignState.current != null


## The reprinting fee for dying with `gold` on you.
static func reprint_fee(gold: int) -> int:
	return maxi(0, floori(gold * FEE_SHARE))


## What the Retrieval Service charges: the list price, but never more than you have (it never strands
## you), and never under RETRIEVAL_MIN.
static func retrieval_price(list_price: int, gold: int) -> int:
	return clampi(list_price, RETRIEVAL_MIN, maxi(RETRIEVAL_MIN, gold))


## Takes everything worn and carried off `build` (ammo stays: the quiver is paperwork, not gear) and dresses
## it in the gown kit: a plain copy of the class's starting weapon (the species' for the unclassed).
## Returns what the corpse holds: {"equipment": {slot: Item}, "bag": [Item], "gown": Item or null}.
static func strip(build: CharacterBuild) -> Dictionary:
	var held := {"equipment": build.equipment.duplicate(), "bag": build.bag.duplicate(), "gown": null}
	build.equipment = {}
	build.bag.clear()
	var base := GameContent.item_bases().get(gown_weapon(build)) as ItemBaseDefinition
	if base:
		var gown := LootRoller.make_basic(base)
		build.equipment[&"weapon"] = gown
		held.gown = gown
	return held


## The base id the gown kit hands out.
static func gown_weapon(build: CharacterBuild) -> StringName:
	if build.has_class() and build.class_def().starting_weapon != &"":
		return build.class_def().starting_weapon
	if build.race_def() and build.race_def().starting_weapon != &"":
		return build.race_def().starting_weapon
	var kit := GameContent.get_class_def(GameContent.UNCLASSED)
	return kit.starting_weapon if kit else &""


## Puts the corpse's things back on `build`. The gown weapon goes back to wardrobe; anything picked up
## in the gown moves to the bag to make room. Whatever doesn't fit stays on the corpse: the returned
## holding (empty "equipment" and "bag" when everything was put back).
static func restore(build: CharacterBuild, held: Dictionary) -> Dictionary:
	var gown := held.get("gown") as Item
	if gown and build.equipped(&"weapon") == gown:
		build.equipment.erase(&"weapon")
	var left := {"equipment": {}, "bag": [], "gown": null}
	var worn: Dictionary = held.get("equipment", {})
	for slot: StringName in worn:
		var found := build.equipped(slot)
		if found:
			if build.bag.size() >= CharacterBuild.BAG_SIZE:
				left.equipment[slot] = worn[slot]
				continue
			build.bag.append(found)
		build.equipment[slot] = worn[slot]
	for item: Item in held.get("bag", []):
		if build.bag.size() < CharacterBuild.BAG_SIZE:
			build.bag.append(item)
		else:
			left.bag.append(item)
	# The weapon stayed behind (bag full): keep the gown one in hand until the next try.
	if build.equipped(&"weapon") == null and gown:
		build.equipment[&"weapon"] = gown
		left.gown = gown
	return left


## A holding as save data (the campaign keeps unrecovered corpses across a quit). The gown weapon
## isn't saved: it's in the player's own record, and restore() bags it when the real weapon comes back.
static func held_to_dict(held: Dictionary) -> Dictionary:
	var worn := {}
	var equipment: Dictionary = held.get("equipment", {})
	for slot: StringName in equipment:
		worn[String(slot)] = (equipment[slot] as Item).to_dict()
	var bag: Array = []
	for item: Item in held.get("bag", []):
		bag.append(item.to_dict())
	return {"equipment": worn, "bag": bag}


## The holding held_to_dict saved.
static func held_from_dict(d: Dictionary) -> Dictionary:
	var held := {"equipment": {}, "bag": [], "gown": null}
	var worn: Variant = d.get("equipment", {})
	if worn is Dictionary:
		for slot: Variant in worn:
			if worn[slot] is Dictionary:
				held.equipment[StringName(str(slot))] = Item.from_dict(worn[slot])
	var bag: Variant = d.get("bag", [])
	if bag is Array:
		for v: Variant in bag:
			if v is Dictionary:
				(held.bag as Array).append(Item.from_dict(v))
	return held


## True when a holding has nothing left in it.
static func is_empty(held: Dictionary) -> bool:
	return (held.get("equipment", {}) as Dictionary).is_empty() and (held.get("bag", []) as Array).is_empty()
