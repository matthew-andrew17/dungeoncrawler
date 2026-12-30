class_name HitRiders
extends RefCounted
## What makes one contestant attack behave unlike another (player attack review 2026-12-22): extras a skill's
## params, or one combo step, can put on a hit. This is the pure half: which params are riders, how they change
## the damage, and what they are worth on paper (BalanceSim). What happens once a hit has landed is HitEffects.
##
## Damage riders (each adds its share of the hit, under a condition):
##   wounded       at most this much more, the closer the attacker is to death (Reaving Swing)
##   crowd_bonus   per enemy around the attacker beyond the first, CROWD_MAX at most (Crowd Pleaser)
##   far_bonus     at most this much more, the further away the target stands (Long Draw)
##   held_bonus    against anything slowed, rooted or stunned (Barbed Shot)
##   execute       against anything under EXECUTE_BELOW of its health (Headshot)
##   flank         from behind (Shiv, Shadow Step)
##   fresh         against anything still at (nearly) full health (Barcode Wand)
##   against_<creature type>   against what it's made of, on top of Damage.TYPE_CHART (biome weapons)
## Landing riders (HitEffects):
##   steal         gold per hit, PICKS_MAX times per enemy        mana_per_hit   mana back per enemy hit
##   heal_per_hit  share of max health back per enemy hit         wall_slam      share, if the shove ends at a wall
##   carom         share, to everyone the shoved body runs into   pressure       points; PRESSURE_FULL of them burst
##   pop           bursts whatever pressure is there, per point   mark           seconds your animals favour it
##   kindle        share, as a burst, if the target is already burning
##   pin           seconds it can't move or hit back (bosses don't care)
##   fourth_root / fourth_stun   the same, on every NTHth hit (biome weapons)
##   rupture       everything a bleed or a poison had left to do, at once, times this (Side Effects)
##   kill_reset    a kill with it takes the skill off cooldown (Final Notice, Exit Wound)

const DAMAGE: Array[String] = ["wounded", "crowd_bonus", "far_bonus", "held_bonus", "execute", "flank", "fresh",
	"against_flesh", "against_undead", "against_spirit", "against_construct", "against_paper", "against_wood", "against_ooze"]
const AGAINST := "against_"
const LANDING: Array[String] = ["steal", "mana_per_hit", "heal_per_hit", "wall_slam", "carom", "pressure", "pop", "mark", "kindle", "pin",
	"fourth_root", "fourth_stun", "rupture", "kill_reset"]
const NTH := 4
const CROWD_RADIUS := 46.0
const CROWD_MAX := 4
const FAR_FROM := 60.0
const FAR_FULL := 240.0
const EXECUTE_BELOW := 0.35
const FRESH_ABOVE := 0.95
## Dot of the enemy's facing with the line of the blow: above this, it landed on its back.
const BEHIND_DOT := 0.3
const PRESSURE_FULL := 5
## A full set of pressure points bursts for this many times the hit that filled it.
const PRESSURE_BURST := 1.5
const PICKS_MAX := 3


static func from_params(p: Dictionary) -> Dictionary:
	var out := {}
	for key in DAMAGE + LANDING:
		if float(p.get(key, 0.0)) > 0.0:
			out[key] = float(p[key])
	return out


## Damage multiplier for a hit. `at`: hurt (share of health the attacker is missing), crowd (enemies around them),
## distance, held, target_health (share left), behind, type (the creature type).
static func multiplier(riders: Dictionary, at: Dictionary) -> float:
	var m := 1.0
	m += float(riders.get("wounded", 0.0)) * clampf(float(at.get("hurt", 0.0)), 0.0, 1.0)
	m += float(riders.get("crowd_bonus", 0.0)) * clampi(int(at.get("crowd", 1)) - 1, 0, CROWD_MAX)
	m += float(riders.get("far_bonus", 0.0)) * clampf((float(at.get("distance", 0.0)) - FAR_FROM) / (FAR_FULL - FAR_FROM), 0.0, 1.0)
	if bool(at.get("held", false)):
		m += float(riders.get("held_bonus", 0.0))
	if float(at.get("target_health", 1.0)) <= EXECUTE_BELOW:
		m += float(riders.get("execute", 0.0))
	if float(at.get("target_health", 1.0)) >= FRESH_ABOVE:
		m += float(riders.get("fresh", 0.0))
	if bool(at.get("behind", false)):
		m += float(riders.get("flank", 0.0))
	if str(at.get("type", "")) != "":
		m += float(riders.get(AGAINST + str(at.type), 0.0))
	return m


static func is_behind(blow: Vector2, target_facing: Vector2) -> bool:
	return blow.normalized().dot(target_facing.normalized()) > BEHIND_DOT


## How far a shove carries someone (Actor's knockback wears off at `friction`).
static func shove_distance(knockback: float, friction: float) -> float:
	return knockback * knockback / (2.0 * friction)


## The damage line for a skill whose whole hit is `full`: one number, or its blows when it lands several (Flurry).
static func damage_text(p: Dictionary, full: float) -> String:
	var swings := int(p.get("swings", 1))
	if swings <= 1:
		return "~%d" % roundi(full)
	var each := roundi(full * float(p.get("swing_share", 1.0)))
	if p.has("finish"):
		return "%d x ~%d, then ~%d" % [swings - 1, each, roundi(full * float((p.finish as Dictionary).share))]
	return "%d x ~%d" % [swings, each]


## Every hit one cast lands on a target that stays put, in shares of the skill's damage: echoes, repeat pulses,
## several swings, a pool left behind. Conditional riders count for nothing here.
static func hits_share(p: Dictionary) -> float:
	var share := 0.0
	for pulse: Dictionary in p.get("pulses", []):
		share += float(pulse.get("share", 1.0))
	if share <= 0.0:
		share = 1.0
	var swings := float(p.get("swings", 1.0))
	if p.has("finish"):
		# The last swing has a share of its own.
		share *= float(p.get("swing_share", 1.0)) * (swings - 1.0) + float((p.finish as Dictionary).share)
	else:
		share *= float(p.get("swing_share", 1.0)) * swings
	if p.has("echo"):
		share += float((p.echo as Dictionary).get("share", 0.0))
	if p.has("beat"):
		# A buff that hits on its own, for as long as it lasts (War Drums).
		share = float((p.beat as Dictionary).get("share", 1.0)) * floorf(float(p.get("duration", 0.0)) / float((p.beat as Dictionary).every))
	if p.has("collapse"):
		share += float((p.collapse as Dictionary).share)
	if p.has("hops"):
		share *= float(p.hops)
	if bool(p.get("returns", false)):
		share *= 2.0
	return share
