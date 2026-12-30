class_name DamageSpec
extends RefCounted
## What an attack wants to do, before the target's defenses are applied.

var amount: float = 0.0
var damage_type: StringName = &"physical"
var crit_chance: float = 0.0
var crit_multiplier: float = 1.5
var knockback: float = 0.0
## How well it staggers for its power (Stagger.force_of); 1 = as hard as it hits.
var stagger: float = 1.0
var hitstop: float = 0.0
var shake: float = 0.0
## Damage multiplier against targets that haven't noticed anyone yet (sneak attacks); 1 = none.
var ambush_multiplier: float = 1.0
## Status effects applied on hit (Actor.apply_status keys: burn_dps/burn_time, slow/slow_time, root_time).
var status: Dictionary = {}
## HitRiders of this attack (contestants only): conditional damage and what happens when it lands.
var riders: Dictionary = {}
## Attacker credited for the hit (may be freed later; check with is_instance_valid).
var source: Node = null
## The skill it came from (contestants only), for riders that touch its cooldown.
var skill: StringName = &""
## An ally's hit: credited to its owner, but sponsors can tell (ShowTracker ally_kill).
var by_ally: bool = false


func _init(p_amount: float = 0.0, p_knockback: float = 0.0) -> void:
	amount = p_amount
	knockback = p_knockback


## A shallow copy (hit powers adjust a copy: a melee spec is shared by every target it hits).
func copy() -> DamageSpec:
	var c := DamageSpec.new(amount, knockback)
	c.damage_type = damage_type
	c.crit_chance = crit_chance
	c.crit_multiplier = crit_multiplier
	c.stagger = stagger
	c.hitstop = hitstop
	c.shake = shake
	c.ambush_multiplier = ambush_multiplier
	c.status = status.duplicate()
	c.riders = riders.duplicate()
	c.by_ally = by_ally
	c.skill = skill
	# The attacker may have died (and been freed) while its shot was in the air.
	c.source = source if is_instance_valid(source) else null
	return c


## A follow-up to this attack (an echo, a splinter, a slam): `k` of the damage, no riders of its own.
func share(k: float) -> DamageSpec:
	var c := copy()
	c.amount = amount * k
	c.hitstop = 0.0
	c.ambush_multiplier = 1.0
	c.riders = {}
	return c
