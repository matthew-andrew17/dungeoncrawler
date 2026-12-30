class_name Potions
extends RefCounted
## Every potion there is. Three families, as in the old dungeon crawlers: healing (red) and mana (blue) in four
## sizes that pour in over a few seconds, and rejuvenation (purple), rare and never sold, which works at once on
## both. Sizes follow the depth, so deeper floors carry bigger bottles. Pure data; the System AI wrote the labels.

const HEAL := &"heal"
const MANA := &"mana"
const REJUV := &"rejuv"
const FAMILIES: Array[StringName] = [HEAL, MANA, REJUV]
const COLORS := {HEAL: Color(1.0, 0.36, 0.4), MANA: Color(0.42, 0.62, 1.0), REJUV: Color(0.8, 0.5, 1.0)}
## Seconds a healing or mana potion takes to pour in, whatever its size (bigger ones pour faster).
const POUR_TIME := 3.0
const SIZES := 4
## A size for every two depths.
const DEPTHS_PER_SIZE := 2
## How often a dropped healing or mana potion is one size below the floor's own.
const SMALLER_CHANCE := 0.25
## From this depth a boss's rejuvenation potion is a full one.
const FULL_REJUV_DEPTH := 6
## Every fresh contestant starts with these.
const STARTING: Array[StringName] = [&"heal_1", &"heal_1"]

## id -> family, size (1..), share of the maximum it restores, what the Concierge refunds for one that won't fit.
const ALL := {
	&"heal_1": {"family": HEAL, "size": 1, "share": 0.25, "value": 6, "name": "Minor Healing Potion",
		"text": "This is the sample size, because the brand would like to see whether you live before it sends you a full one."},
	&"heal_2": {"family": HEAL, "size": 2, "share": 0.35, "value": 9, "name": "Healing Potion",
		"text": "It tastes a little of cherry and mostly of the company that paid to be in here."},
	&"heal_3": {"family": HEAL, "size": 3, "share": 0.45, "value": 12, "name": "Greater Healing Potion",
		"text": "It's the same recipe as the small one, but somebody finally bought a bigger bottle."},
	&"heal_4": {"family": HEAL, "size": 4, "share": 0.6, "value": 16, "name": "Super Healing Potion",
		"text": "Marketing wanted to put a cape on the bottle, and I'm told the meeting about it is still going."},
	&"mana_1": {"family": MANA, "size": 1, "share": 0.35, "value": 5, "name": "Minor Mana Potion",
		"text": "The label says blue raspberry, and nobody in the building has been able to show me one."},
	&"mana_2": {"family": MANA, "size": 2, "share": 0.5, "value": 8, "name": "Mana Potion",
		"text": "It's off-brand, and the real brand has asked me to stop mentioning them."},
	&"mana_3": {"family": MANA, "size": 3, "share": 0.65, "value": 11, "name": "Greater Mana Potion",
		"text": "There's more blue in this one, so your teeth should be back to normal by spring."},
	&"mana_4": {"family": MANA, "size": 4, "share": 0.8, "value": 14, "name": "Super Mana Potion",
		"text": "The label says not to operate machinery after drinking it, which is why I check the cameras when somebody does."},
	&"rejuv_1": {"family": REJUV, "size": 1, "share": 0.35, "value": 20, "name": "Rejuvenation Potion",
		"text": "It works at once, and I've never found anybody who'll admit to making it."},
	&"rejuv_2": {"family": REJUV, "size": 2, "share": 1.0, "value": 45, "name": "Full Rejuvenation Potion",
		"text": "It puts everything back at once, so save it for a bad day. You'll be spoiled for choice."},
}


static func has(id: StringName) -> bool:
	return ALL.has(id)


static func family(id: StringName) -> StringName:
	return ALL[id].family if ALL.has(id) else &""


static func share(id: StringName) -> float:
	return float(ALL[id].share) if ALL.has(id) else 0.0


static func value(id: StringName) -> int:
	return int(ALL[id].value) if ALL.has(id) else 0


static func name_of(id: StringName) -> String:
	return str(ALL[id].name) if ALL.has(id) else "Empty Bottle"


static func text_of(id: StringName) -> String:
	return str(ALL[id].text) if ALL.has(id) else ""


static func color(id: StringName) -> Color:
	return COLORS.get(family(id), Color.WHITE)


## "Restores 35% health over 3 seconds."
static func effect_text(id: StringName) -> String:
	var percent := roundi(share(id) * 100.0)
	match family(id):
		HEAL: return "Restores %d%% health over %d seconds." % [percent, roundi(POUR_TIME)]
		MANA: return "Restores %d%% mana over %d seconds." % [percent, roundi(POUR_TIME)]
		REJUV: return "Restores %d%% health and mana at once." % percent
	return ""


## The size healing and mana potions come in at this depth (1..SIZES).
static func size_at(depth: int) -> int:
	return clampi((maxi(1, depth) + DEPTHS_PER_SIZE - 1) / DEPTHS_PER_SIZE, 1, SIZES)


## The healing or mana potion of the depth's own size: what the Concierge stocks.
static func at_depth(p_family: StringName, depth: int) -> StringName:
	return StringName("%s_%d" % [p_family, size_at(depth)])


## A found one: mostly the depth's own size, now and then the one below.
static func roll(p_family: StringName, depth: int, rng: RandomNumberGenerator) -> StringName:
	var size := size_at(depth)
	if rng.randf() < SMALLER_CHANCE:
		size = maxi(1, size - 1)
	return StringName("%s_%d" % [p_family, size])


## What a boss of this depth carries.
static func boss_potion(depth: int) -> StringName:
	return &"rejuv_2" if depth >= FULL_REJUV_DEPTH else &"rejuv_1"


## "2x Healing Potion", one line per kind, in ALL's order.
static func describe(ids: Array) -> PackedStringArray:
	var lines := PackedStringArray()
	for id: StringName in ALL:
		var n := ids.count(id)
		if n > 0:
			lines.append(name_of(id) if n == 1 else "%dx %s" % [n, name_of(id)])
	return lines
