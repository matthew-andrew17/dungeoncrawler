class_name ItemPowers
extends RefCounted
## The signature powers of Celebrity uniques: one small, deterministic hook each (pure; unit tested).
## `powers` is the list of signature ids a contestant is wearing (CharacterBuild.powers()). Every
## signature is read in exactly one place:
##   screech, cursed_ladle, tenure, scrutiny, grave_dust, kneepads -> Combat.apply_hit
##   encore                                                         -> PlayerCharacter.on_kill
##   cold_hands                                                     -> PlayerCharacter.on_struck
##   residuals_clause                                               -> PlayerCharacter.collect_pickup

const IDS: Array[StringName] = [&"screech", &"encore", &"tenure", &"scrutiny", &"grave_dust", &"kneepads",
	&"residuals_clause", &"cursed_ladle", &"cold_hands"]
## screech: every Nth landed hit stuns for this long.
const SCREECH_EVERY := 4
const SCREECH_STUN := 0.4
## tenure: damage per floor past the first, capped.
const TENURE_PER_FLOOR := 0.03
const TENURE_MAX := 0.15
## scrutiny: extra damage on ambush hits.
const SCRUTINY_AMBUSH := 0.35
## grave_dust: bonus damage to undead, and the price paid against flesh.
const GRAVE_UNDEAD := 0.25
const GRAVE_FLESH_TAKEN := 0.10
## cursed_ladle: the soup.
const LADLE_STATUS := {"burn_dps": 3.0, "burn_time": 3.0, "slow": 0.25, "slow_time": 2.0}
## cold_hands: what laying a hand on you does to somebody.
const COLD_STATUS := {"slow": 0.4, "slow_time": 2.5}
## residuals_clause: health restored by a gold pickup.
const CLAUSE_HEAL := 2.0


## Multiplier on damage you deal (tenure, scrutiny, grave_dust).
static func hit_multiplier(powers: Array, depth: int, ambush: bool, creature_type: StringName) -> float:
	var mult := 1.0
	if powers.has(&"tenure"):
		mult += minf(TENURE_MAX, TENURE_PER_FLOOR * maxi(0, depth - 1))
	if powers.has(&"scrutiny") and ambush:
		mult += SCRUTINY_AMBUSH
	if powers.has(&"grave_dust") and creature_type == &"undead":
		mult += GRAVE_UNDEAD
	return mult


## Multiplier on damage you take (grave_dust: flesh bites harder).
static func taken_multiplier(powers: Array, attacker_creature_type: StringName) -> float:
	if powers.has(&"grave_dust") and attacker_creature_type == &"flesh":
		return 1.0 + GRAVE_FLESH_TAKEN
	return 1.0


## Statuses your hit adds. `hits_landed` counts this hit (1 = the first): screech and the ladle.
static func hit_status(powers: Array, hits_landed: int) -> Dictionary:
	var out := {}
	if powers.has(&"screech") and hits_landed > 0 and hits_landed % SCREECH_EVERY == 0:
		out["stun_time"] = SCREECH_STUN
	if powers.has(&"cursed_ladle"):
		out.merge(LADLE_STATUS)
	return out


## kneepads: the first hit of the floor is ignored; `already_used` says it was.
static func ignores_hit(powers: Array, already_used: bool) -> bool:
	return powers.has(&"kneepads") and not already_used


## cold_hands: what an enemy that has just hit you catches.
static func struck_status(powers: Array) -> Dictionary:
	return COLD_STATUS if powers.has(&"cold_hands") else {}


## encore: a kill resets the dodge.
static func resets_dodge_on_kill(powers: Array) -> bool:
	return powers.has(&"encore")


## residuals_clause: health a gold pickup restores.
static func gold_heal(powers: Array) -> float:
	return CLAUSE_HEAL if powers.has(&"residuals_clause") else 0.0
