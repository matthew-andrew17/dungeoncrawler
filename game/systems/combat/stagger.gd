class_name Stagger
extends RefCounted
## When a hit knocks an enemy off its stride (playtest 2026-12-30), and for how long. A hit's power is its shove plus
## the share of the target's health it takes; the target's poise is what that has to beat. Pure rules: EnemyBase
## does the reeling.

## Poise by body radius: vermin, people, big lads, brutes.
const VERMIN := 70.0
const PERSON := 110.0
const BIG := 170.0
const BRUTE := 260.0
const CONSTRUCT := 1.2
const LEADER := 1.25
## What taking all of the target's health at once is worth, next to the shove.
const DAMAGE_WEIGHT := 120.0
const CRIT := 1.25
## Mid-swing (the wind-up is over), its own weight carries it.
const COMMITTED := 1.6
## After reeling it stands this much firmer for STEADY_TIME, so nobody is held by a string of light hits.
const STEADY := 2.2
const STEADY_TIME := 1.2
## Attack types that stagger better than an edge or a point does.
const TYPE_FORCE := {&"blunt": 1.2, &"blast": 1.3}
## A shove from this up is a knockback worth telling people about (about 25 pixels).
const KNOCKBACK := 210.0
## How an attack reads on its skill card: the poise it beats on a hit worth TYPICAL_SHARE of somebody's health.
const RATINGS := {VERMIN: "Light", PERSON: "Solid", BIG: "Heavy", BRUTE: "Massive"}
const TYPICAL_SHARE := 0.3
const TIME_MIN := 0.2
const TIME_PER_RATIO := 0.13
const TIME_MAX := 0.5


## How hard a hit has to be to stagger this enemy; INF: never (bosses).
static func poise(def: EnemyDefinition, leads: bool = false) -> float:
	if def.behavior == &"boss":
		return INF
	var base := def.poise
	if base <= 0.0:
		var r := def.body_radius
		base = VERMIN if r < 6.0 else (PERSON if r < 7.0 else (BIG if r < 8.0 else BRUTE))
		if def.creature_type == &"construct":
			base *= CONSTRUCT
	return base * (LEADER if leads else 1.0)


## `force`: how good this attack is at it (force_of).
static func power(shove: float, damage: float, max_health: float, crit: bool, force: float = 1.0) -> float:
	return force * (shove + DAMAGE_WEIGHT * clampf(damage / maxf(1.0, max_health), 0.0, 1.0)) * (CRIT if crit else 1.0)


## Seconds of reeling for a hit of this power; 0: it doesn't notice.
static func seconds(hit_power: float, p_poise: float) -> float:
	if hit_power < p_poise:
		return 0.0
	return clampf(TIME_MIN + TIME_PER_RATIO * (hit_power / maxf(1.0, p_poise) - 1.0), TIME_MIN, TIME_MAX)


## How well an attack staggers: the class's own knack, the kind of damage, and the attack's `stagger` param.
static func force_of(class_force: float, damage_type: StringName, p: Dictionary) -> float:
	return class_force * float(TYPE_FORCE.get(damage_type, 1.0)) * float(p.get("stagger", 1.0))


## How far an enemy flies from the same shove: small ones further, brutes hardly.
static func shove_taken(def: EnemyDefinition) -> float:
	return 1.3 if def.body_radius < 6.0 else (0.6 if def.body_radius >= 8.0 else 1.0)


## The hardest shove in an attack: its own, its best combo step's or its finishing blow's.
static func shove_of(p: Dictionary) -> float:
	var best := absf(float(p.get("knockback", 0.0)))
	for step: Dictionary in p.get("combo", []):
		best = maxf(best, absf(float(step.get("knockback", 0.0))))
	var last: Variant = p.get("finish")
	if last is Dictionary:
		best = maxf(best, absf(float((last as Dictionary).get("knockback", 0.0))))
	return best


## "Light", "Solid", "Heavy" or "Massive"; "" when it staggers nobody (no shove at all, or too little).
static func rating(p: Dictionary, damage_type: StringName, class_force: float = 1.0) -> String:
	var shove := shove_of(p)
	var out := ""
	if shove < 1.0:
		return out
	var hit := power(shove, TYPICAL_SHARE, 1.0, false, force_of(class_force, damage_type, p))
	for firm: float in RATINGS:
		if hit >= firm:
			out = RATINGS[firm]
	return out
