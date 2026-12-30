class_name WeaponTrick
extends RefCounted
## What a biome weapon does that no other weapon does (ItemBaseDefinition.trick): a few extras folded into the
## params of whatever attack it is swung with, a class's signature included, so a Monk's rat traps snap on Open Hand.
## Skills are not touched. Pure; the riders themselves are HitRiders' and HitEffects'.

## Extras that add to what the attack already does.
const ADDED: Array[String] = ["wounded", "crowd_bonus", "far_bonus", "held_bonus", "fresh", "execute", "flank",
	"mana_per_hit", "heal_per_hit", "wall_slam", "carom", "kindle", "fourth_root", "fourth_stun", "chain", "pierce", "splinter"]
## Lasting effects: the stronger of the two counts, they don't stack.
const LASTING: Array[String] = ["burn_dps", "burn_time", "bleed_dps", "bleed_time", "slow", "slow_time"]
## Only a shot can do these; only a swing can shove someone or drag them in.
const SHOTS_ONLY: Array[String] = ["chain", "pierce", "splinter"]
const SWINGS_ONLY: Array[String] = ["pull", "wall_slam", "carom"]


## The attack's params with the trick in them. Fold a combo step after merging it, or its own numbers win.
static func folded(params: Dictionary, trick: Dictionary) -> Dictionary:
	if trick.is_empty():
		return params
	var p := params.duplicate()
	for key: String in trick:
		var amount := float(trick[key])
		if key == "pull":
			p["knockback"] = -absf(float(p.get("knockback", 0.0))) * amount
		elif LASTING.has(key):
			p[key] = maxf(float(p.get(key, 0.0)), amount)
		elif key in ["chain", "pierce", "splinter"]:
			p[key] = int(p.get(key, 0)) + int(amount)
		else:
			p[key] = float(p.get(key, 0.0)) + amount
	return p


## One plain sentence per trick, for item cards.
static func describe(trick: Dictionary) -> String:
	var out := PackedStringArray()
	var against := {}
	for key: String in trick:
		var v := float(trick[key])
		var pct := roundi(v * 100.0)
		match key:
			"pull": out.append("Drags enemies towards you instead of pushing them away.")
			"wounded": out.append("Up to +%d%% damage, the more hurt you are." % pct)
			"crowd_bonus": out.append("+%d%% damage for each enemy close to you after the first." % pct)
			"far_bonus": out.append("Up to +%d%% damage, the further away they are." % pct)
			"held_bonus": out.append("+%d%% damage to anyone slowed, rooted or stunned." % pct)
			"fresh": out.append("+%d%% damage to anyone still unhurt." % pct)
			"execute": out.append("+%d%% damage to anyone nearly dead." % pct)
			"flank": out.append("+%d%% damage from behind." % pct)
			"mana_per_hit": out.append("Gives back %s mana for each enemy hit." % String.num(v, 1).trim_suffix(".0"))
			"heal_per_hit": out.append("Heals %d%% of your health for each enemy hit." % maxi(1, pct))
			"wall_slam": out.append("Anyone knocked into a wall takes +%d%% damage and is stunned." % pct)
			"carom": out.append("Anyone knocked into others hurts them too, for %d%%." % pct)
			"kindle": out.append("Hits on someone already burning flare up for %d%% around them." % pct)
			"fourth_root": out.append("Every fourth hit holds them in place for %s s. Not bosses." % String.num(v, 1))
			"fourth_stun": out.append("Every fourth hit stuns for %s s. Not bosses." % String.num(v, 1))
			"chain": out.append("Shots jump on to one more enemy.")
			"pierce": out.append("Shots go through the first enemy they hit.")
			"splinter": out.append("Shots burst into %d on the first thing they hit." % int(v))
			"burn_dps": out.append("Sets them alight for %d s." % int(trick.get("burn_time", 2.0)))
			"bleed_dps": out.append("Leaves them bleeding for %d s." % int(trick.get("bleed_time", 3.0)))
			"slow": out.append("Slows them by %d%%." % pct)
			_:
				if key.begins_with(HitRiders.AGAINST):
					var kind := key.trim_prefix(HitRiders.AGAINST)
					against[pct] = (against.get(pct, []) as Array) + [kind]
	for pct: int in against:
		out.append("+%d%% damage to %s enemies." % [pct, " and ".join(PackedStringArray(against[pct]))])
	return " ".join(out)


## Problems with a trick on a weapon whose own attack is `ranged` or not.
static func validate(trick: Dictionary, ranged: bool) -> PackedStringArray:
	var errors := PackedStringArray()
	for key: Variant in trick:
		var k := str(key)
		if not (k == "pull" or ADDED.has(k) or LASTING.has(k) or HitRiders.DAMAGE.has(k)):
			errors.append("unknown trick '%s'" % k)
		elif float(trick[key]) <= 0.0:
			errors.append("trick '%s' must be more than 0" % k)
		elif (SHOTS_ONLY if not ranged else SWINGS_ONLY).has(k):
			errors.append("trick '%s' does nothing on this kind of attack" % k)
	for pair: Array in [["burn_dps", "burn_time"], ["bleed_dps", "bleed_time"], ["slow", "slow_time"]]:
		if trick.has(pair[0]) != trick.has(pair[1]):
			errors.append("trick needs both %s and %s" % pair)
	return errors
