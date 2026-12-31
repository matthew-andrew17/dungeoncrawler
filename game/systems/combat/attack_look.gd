class_name AttackLook
extends RefCounted
## How each contestant attack looks (visual review 2026-12-22): a skill's `params.fx` names a row here. Pure data
## and lookups, so the tests can check that no two classes attack with the same look. The body poses are painted
## in art/make_slice.py, the trail is drawn by SwingFx, the mark on whoever is hit by HitFx. Never gameplay.
##
## poses   the body per combo step (the last one repeats)
## motion  how the held weapon travels, per step: swing (side to side), chop (overhead, down), thrust, hold
## trail   what the blow leaves in the air (SwingFx)
## hit     what it leaves on the target (HitFx)
## flip    optional: the last blows are thrown in the air (Flurry). A somersault starting `blows` before the last one,
##         `height` pixels up, coming down on the last one. LONG_FLURRY blows or more: a blow earlier, twice round.

const POSES: Array[StringName] = [&"attack", &"stab", &"smash", &"low", &"punch", &"cross", &"palm", &"kick", &"strum",
	&"shout", &"ground", &"guard", &"flip", &"land"]
const MOTIONS: Array[StringName] = [&"swing", &"chop", &"thrust", &"hold"]

const KINDS := {
	# Plain weapons: honest, unglamorous.
	&"clang": {"poses": [&"attack", &"attack", &"smash"], "motion": [&"swing", &"swing", &"chop"], "trail": &"plate", "hit": &"clang"},
	&"knuckle": {"poses": [&"punch", &"cross"], "motion": [&"hold"], "trail": &"jab", "hit": &"thump"},
	&"steel": {"poses": [&"attack"], "motion": [&"swing"], "trail": &"crescent", "hit": &"cut"},
	&"crush": {"poses": [&"attack", &"smash"], "motion": [&"swing", &"chop"], "trail": &"crush", "hit": &"crack"},
	# Fighter.
	&"longsword": {"poses": [&"attack", &"low", &"attack"], "motion": [&"swing"], "trail": &"broad", "hit": &"cut"},
	&"cleave": {"poses": [&"low"], "motion": [&"swing"], "trail": &"cleave", "hit": &"cut"},
	&"reave": {"poses": [&"low", &"attack", &"smash"], "motion": [&"swing", &"swing", &"chop"], "trail": &"claws", "hit": &"gore"},
	&"flourish": {"poses": [&"attack", &"low", &"attack"], "motion": [&"swing"], "trail": &"ribbon", "hit": &"star"},
	&"finale": {"poses": [&"smash"], "motion": [&"chop"], "trail": &"pillar", "hit": &"star"},
	&"lance": {"poses": [&"stab"], "motion": [&"thrust"], "trail": &"lance", "hit": &"pierce"},
	# Rogue.
	&"fang": {"poses": [&"stab", &"low", &"attack"], "motion": [&"thrust", &"swing", &"swing"], "trail": &"slivers", "hit": &"slit"},
	&"backstab": {"poses": [&"smash"], "motion": [&"chop"], "trail": &"fang", "hit": &"slit"},
	&"shade": {"poses": [&"low", &"stab"], "motion": [&"swing", &"thrust"], "trail": &"smoke", "hit": &"shade"},
	&"filch": {"poses": [&"low", &"stab", &"low"], "motion": [&"swing", &"thrust", &"swing"], "trail": &"hook", "hit": &"coins"},
	&"flip": {"poses": [&"kick", &"low", &"kick"], "motion": [&"hold", &"swing", &"hold"], "trail": &"arc_kick", "hit": &"ring"},
	# Monk.
	&"palm": {"poses": [&"palm", &"punch", &"palm"], "motion": [&"hold"], "trail": &"gust", "hit": &"ring"},
	&"flurry": {"poses": [&"kick", &"cross", &"kick", &"punch", &"kick", &"cross", &"kick"], "motion": [&"hold"], "trail": &"fists", "hit": &"thump",
		"flip": {"blows": 2, "height": 26.0}},
	&"iron": {"poses": [&"punch", &"cross", &"smash"], "motion": [&"hold"], "trail": &"piston", "hit": &"crack"},
	&"sway": {"poses": [&"cross", &"punch", &"smash"], "motion": [&"hold"], "trail": &"slosh", "hit": &"splash"},
	&"needle": {"poses": [&"stab", &"cross", &"stab"], "motion": [&"hold"], "trail": &"needles", "hit": &"points"},
	# Bard.
	&"chord": {"poses": [&"strum", &"strum", &"smash"], "motion": [&"swing", &"swing", &"chop"], "trail": &"waves", "hit": &"note"},
	&"drum": {"poses": [&"smash"], "motion": [&"chop"], "trail": &"pound", "hit": &"thump"},
}

const LONG_FLURRY := 7

## Marks left by things that aren't swings: a projectile's style or an element. Same drawings (HitFx).
const SHOT_HITS := {&"arrow": &"pierce", &"missile": &"arcane", &"orb": &"arcane", &"wisp": &"grave", &"rock": &"crack", &"shard": &"crack",
	&"note": &"note", &"page": &"paper", &"knife": &"slit",
	&"coin": &"coins", &"needle": &"points"}
## What gathers at the hand as a spell or a shot leaves it (CastFx).
const SHOT_CASTS := {&"missile": &"arcane", &"orb": &"arcane", &"wisp": &"grave", &"rock": &"rubble", &"note": &"note", &"page": &"paper",
	&"ball": &"fire"}

## The body behind a skill that isn't a swing, by delivery, unless its params name a `pose`.
const DELIVERY_POSES := {&"buff": &"shout", &"nova": &"ground", &"fissure": &"ground", &"summon": &"ground", &"lob": &"attack",
	&"zone": &"ground", &"trap": &"ground", &"barrage": &"shout"}

## What rises round someone who buffs themselves (AuraFx): `params.aura`.
const AURAS: Array[StringName] = [&"roar", &"water", &"scope", &"blood", &"stone", &"ward", &"petals", &"spotlight", &"smoke", &"wind", &"pulse",
	&"venom", &"glow", &"song"]
## What a dodge or a dash leaves behind (DashFx): `params.wake`.
const WAKES: Array[StringName] = [&"dust", &"ghost", &"shade", &"arcane", &"fire", &"grave", &"rock", &"gold", &"coins", &"notes", &"paper", &"steel",
	&"wind", &"slosh", &"leaves", &"chi", &"blood"]

## What a barrage brings down (SkyStrike): `params.sky`. Arrow Rain, Arcane Storm, Meteor, Rockslide, The Bell.
const SKIES: Array[StringName] = [&"arrow", &"star", &"meteor", &"rock", &"bell"]

static func of(params: Dictionary) -> Dictionary:
	return KINDS.get(StringName(str(params.get("fx", ""))), KINDS[&"steel"])


static func pose(params: Dictionary, step: int) -> StringName:
	return _at(of(params).poses, step)


static func motion(params: Dictionary, step: int) -> StringName:
	return _at(of(params).motion, step)


## How the somersault in this attack goes, if it has one: {} or `from` (the blow it leaves the ground on, as that one
## lands), `turns`, `height` and `time` (seconds in the air, until the last blow lands).
static func flip(params: Dictionary, steps: Array) -> Dictionary:
	var row: Dictionary = of(params).get("flip", {})
	if row.is_empty():
		return {}
	var twice := steps.size() >= LONG_FLURRY
	var from := maxi(0, steps.size() - 1 - int(row.blows) - (1 if twice else 0))
	var time := 0.0
	for i in range(from, steps.size() - 1):
		time += float(steps[i].active) + float(steps[i].recovery) + float(steps[i + 1].windup)
	return {"from": from, "turns": 2 if twice else 1, "height": float(row.height) * (1.25 if twice else 1.0), "time": time}


static func _at(list: Array, step: int) -> StringName:
	return list[mini(step, list.size() - 1)]


## Problems with the look a skill asks for (SkillDefinition.validate).
static func validate(delivery: StringName, params: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if delivery in [&"melee_combo", &"strike"] and not KINDS.has(StringName(str(params.get("fx", "")))):
		out.append("needs an fx from AttackLook.KINDS")
	if delivery == &"buff" and not AURAS.has(StringName(str(params.get("aura", "")))):
		out.append("needs an aura from AttackLook.AURAS")
	if delivery in [&"dodge", &"dash"] and not WAKES.has(StringName(str(params.get("wake", "")))):
		out.append("needs a wake from AttackLook.WAKES")
	return out
