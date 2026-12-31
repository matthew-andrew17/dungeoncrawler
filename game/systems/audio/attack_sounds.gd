class_name AttackSounds
extends RefCounted
## Which cue every attack makes. An attack sounds like what it looks like, so the tables are keyed by the looks:
## a class's swing by `fx`, a buff by `aura`, a dodge by `wake` (AttackLook), a mob's blow by its `strike`, its
## throw by its `shot` (EnemyDefinition). The cues are in SoundBank.CUES, made by audio/attack_sfx.py. Pure.

## params.fx -> the swing. No two share one.
const SWINGS := {
	&"steel": &"swing", &"clang": &"swing_chair", &"knuckle": &"swing_fist", &"crush": &"swing_hammer",
	&"longsword": &"swing_broad", &"cleave": &"swing_cleave", &"reave": &"swing_reave", &"flourish": &"swing_flourish",
	&"finale": &"swing_finale", &"lance": &"swing_lance",
	&"fang": &"swing_fang", &"backstab": &"swing_backstab", &"shade": &"swing_shade", &"filch": &"swing_filch", &"flip": &"swing_kick",
	&"palm": &"swing_palm", &"flurry": &"swing_flurry", &"iron": &"swing_iron", &"sway": &"swing_slosh", &"needle": &"swing_needle",
	&"chord": &"swing_lute", &"drum": &"swing_drum",
}
const AURAS := {
	&"roar": &"aura_roar", &"water": &"potion", &"scope": &"aura_scope", &"blood": &"aura_blood", &"pulse": &"aura_blood",
	&"stone": &"aura_stone", &"ward": &"aura_ward", &"petals": &"aura_breath", &"glow": &"aura_breath", &"spotlight": &"aura_lamp",
	&"smoke": &"aura_smoke", &"wind": &"aura_wind", &"venom": &"aura_venom", &"song": &"aura_song",
}
const WAKES := {
	&"dust": &"dodge", &"ghost": &"dodge_shade", &"shade": &"dodge_shade", &"grave": &"dodge_shade", &"arcane": &"dodge_arcane",
	&"fire": &"dodge_fire", &"rock": &"dodge_stone", &"gold": &"dodge_coins", &"coins": &"dodge_coins", &"notes": &"dodge_notes",
	&"paper": &"dodge_paper", &"steel": &"dodge_steel", &"wind": &"dodge_wind", &"chi": &"dodge_wind", &"slosh": &"dodge_slosh",
	&"leaves": &"dodge_leaves", &"blood": &"dodge_heavy",
}
## A projectile's params.style -> what leaving the hand sounds like.
const STYLES := {
	&"missile": &"cast_arcane", &"orb": &"cast_arcane", &"wisp": &"cast_grave", &"rock": &"cast_stone", &"note": &"cast_note",
	&"page": &"cast_page", &"knife": &"throw_knife", &"coin": &"cast_coins", &"needle": &"throw_knife", &"panda": &"call_beasts",
}
const DELIVERIES := {&"trap": &"set_trap", &"remote_charge": &"set_trap", &"remote_view": &"scry", &"summon": &"call_beasts"}
## Everything else by what it's made of: the first tag a skill has.
const TAGS: Array[Array] = [["thrown", &"throw"], ["fire", &"cast"], ["unarmed", &"cast_chi"], ["bleed", &"cast_blood"], ["sound", &"cast_note"],
	["earth", &"cast_stone"], ["arcane", &"cast_grave"]]
## Skills whose tags don't tell.
const SKILLS := {&"chi_blast": &"cast_chi", &"midas_touch": &"cast_coins", &"caltrops": &"set_trap", &"raise_dead": &"cast_grave"}

## EnemyDefinition.strike -> the blow.
const STRIKES := {
	&"bite": &"mob_bite", &"claw": &"mob_claw", &"sting": &"mob_sting", &"stab": &"mob_stab", &"slash": &"mob_slash", &"blunt": &"mob_blunt",
	&"stone": &"mob_stone", &"wood": &"mob_wood", &"leaves": &"mob_leaves", &"paper": &"mob_paper", &"ooze": &"mob_ooze",
	&"ember": &"mob_ember", &"spirit": &"mob_spirit",
}
## Melee styles that are heard for how they move rather than for what lands (the hit itself has its own sound).
const MOVES := {&"charge": &"mob_run", &"skid": &"mob_slide", &"rebound": &"mob_run", &"spin": &"mob_whirl", &"vortex": &"mob_whirl", &"whistle": &"mob_whistle",
	&"swoop": &"mob_flap", &"scuttle": &"mob_scuttle"}
## Styles whose first blow meets the floor.
const SLAMS: Array[StringName] = [&"slam", &"quake", &"shatter", &"fissure", &"stakes", &"roots"]
## Styles that start by leaving the floor.
const LEAPS: Array[StringName] = [&"pounce", &"hops", &"drop"]
## EnemyDefinition.shot -> the throw.
const SHOTS := {
	&"letter": &"shot_paper", &"form": &"shot_paper", &"script": &"shot_paper", &"rag": &"shot_cloth", &"leaf": &"shot_wood",
	&"straw": &"shot_wood", &"plank": &"shot_wood", &"parcel": &"shot_crate", &"plate": &"shot_plate", &"slate": &"shot_plate",
	&"stinger": &"shot_sting", &"web": &"shot_web", &"coal": &"shot_coal", &"grease": &"shot_wet", &"sludge": &"shot_wet",
	&"ink": &"shot_wet", &"meatball": &"shot_wet", &"water": &"shot_wet", &"cobble": &"shot_crate",
}
## Ranged styles that throw nothing from the table above.
const SHOT_STYLES := {
	&"ricochet": &"shot_spark", &"boomerang": &"shot_plate", &"seeker": &"shot_wisp", &"firewall": &"shot_coal", &"spiral": &"shot_shred",
	&"toll": &"shot_bell", &"weave": &"shot_moth", &"stitch": &"shot_nails", &"sinkhole": &"shot_sinkhole",
}
## How a boss's move sounds (BossMoves `sound`). A signature brings its own (BossSignature.sound).
const BOSS_MOVES := {&"slam": &"boss_slam", &"charge": &"boss_charge", &"swing": &"boss_swing", &"throw": &"boss_throw"}


static func boss_move(id: StringName) -> StringName:
	return BOSS_MOVES.get(BossMoves.of(id).get("sound", &"swing") if id != &"signature" else &"", &"")


## One blow of a class's or a weapon's melee attack.
static func swing(def: SkillDefinition) -> StringName:
	return SWINGS.get(_look(def, "fx"), &"swing") if def else &"swing"


## What using a skill sounds like. A melee skill is silent here: each of its blows is heard as it goes (swing).
static func skill(def: SkillDefinition) -> StringName:
	if def == null:
		return &"cast"
	if SKILLS.has(def.id):
		return SKILLS[def.id]
	match def.delivery:
		&"strike", &"melee_combo":
			return &""
		&"dodge", &"dash":
			return WAKES.get(_look(def, "wake"), &"dodge")
		&"buff":
			return AURAS.get(_look(def, "aura"), &"cast")
	if DELIVERIES.has(def.delivery):
		return DELIVERIES[def.delivery]
	if def.tags.has("bow"):
		return &"bow"
	var style := _look(def, "style")
	if STYLES.has(style):
		return STYLES[style]
	for row: Array in TAGS:
		if def.tags.has(row[0]):
			return row[1]
	return &"cast_arcane"


## One blow or volley of a mob's attack; `beat` counts them from 0. Some are two sounds at once.
static func mob(def: EnemyDefinition, style: StringName, beat: int = 0) -> Array[StringName]:
	if EnemyDefinition.RANGED_STYLES.has(style):
		return [SHOT_STYLES.get(style, SHOTS.get(def.shot, &"enemy_shot"))]
	if MOVES.has(style):
		return [MOVES[style]]
	var blow: StringName = STRIKES.get(def.strike, &"enemy_swing")
	if beat == 0:
		if SLAMS.has(style):
			return [&"mob_slam", blow]
		if style in LEAPS:
			return [&"enemy_swing"]  # up it goes; the landing is the blow
		if style == &"burrow":
			return [&"mob_dig"]
		if style == &"reel":
			return [&"mob_chain"]
	return [&"mob_slam", blow] if style in [&"burrow", &"drop"] else [blow]


static func _look(def: SkillDefinition, key: String) -> StringName:
	return StringName(str(def.params.get(key, "")))
