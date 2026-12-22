class_name ShockRing
extends Node2D
## A wave of sound rolling outward along the floor from whoever rang it (the Chapel Bell's `toll`): it hurts only
## as its front passes, once each. Roll through it, get behind a wall, or be further away than it carries.

const SPEED := 95.0
const THICKNESS := 5.0

var spec: DamageSpec
var reach := 110.0
var color := Color(0.75, 0.9, 0.7)
var _r := 6.0
var _hitbox: Hitbox
var _done := {}


func setup(at: Vector2, p_reach: float, p_spec: DamageSpec, p_color: Color) -> ShockRing:
	position = at
	reach = p_reach
	spec = p_spec
	color = p_color
	return self


func _ready() -> void:
	_hitbox = Hitbox.new()
	add_child(_hitbox)
	_hitbox.setup(Faction.ENEMY, reach + 12.0)
	_hitbox.spec = spec


func _physics_process(delta: float) -> void:
	_r += SPEED * delta
	if _r >= reach:
		queue_free()
		return
	for area in _hitbox.get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox == null or hurtbox.faction == Faction.ENEMY or _done.has(hurtbox.get_instance_id()):
			continue
		var target := hurtbox.get_parent() as Node2D
		if target == null or absf(target.global_position.distance_to(global_position) - _r) > THICKNESS:
			continue
		if _hitbox._is_covered(hurtbox):
			continue
		if Combat.apply_hit(_hitbox, hurtbox) != null:
			_done[hurtbox.get_instance_id()] = true
	queue_redraw()


func _draw() -> void:
	var fade := clampf((reach - _r) / 30.0, 0.0, 1.0)
	draw_arc(Vector2.ZERO, _r, 0.0, TAU, 40, Color(color, 0.85 * fade), 2.0)
	for i in 2:
		var back := _r - 6.0 * (i + 1)
		if back > 2.0:
			draw_arc(Vector2.ZERO, back, 0.0, TAU, 32, Color(color, (0.35 - 0.15 * i) * fade), 1.0)
