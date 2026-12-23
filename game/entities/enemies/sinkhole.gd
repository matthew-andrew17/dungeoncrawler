class_name Sinkhole
extends Node2D
## The Sinkhole Ooze's attack: the floor opens where a contestant stood, drags everyone near it towards the middle,
## then caves in. A ground effect (SkillZone.ground_layer) in the "hazards" group, so bots read it like a trap.

const RADIUS := 44.0
const DRAG := 40.0
const DRAG_TIME := 1.25
## What the cave-in catches: the middle, where the dragging was going.
const CORE := 25.0
const CLOSE_TIME := 0.35

var _spec: DamageSpec
var _color := Color(0.4, 0.3, 0.2)
var _t := 0.0
var _caved := false


func setup(at: Vector2, spec: DamageSpec, color: Color) -> Sinkhole:
	position = at
	_spec = spec
	_color = color
	return self


func _ready() -> void:
	add_to_group("hazards")


func _physics_process(delta: float) -> void:
	_t += delta
	if _t < DRAG_TIME:
		_drag(delta)
	elif not _caved:
		_caved = true
		if not is_instance_valid(_spec.source):
			_spec.source = null
		get_parent().add_child(Explosion.new().setup(Faction.ENEMY, position, CORE, _spec, _color, 0.0))
	if _t >= DRAG_TIME + CLOSE_TIME:
		queue_free()
	queue_redraw()


func _drag(delta: float) -> void:
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc == null or pc.safe or pc.health.is_invulnerable():
			continue
		var to := global_position - pc.global_position
		if to.length() < RADIUS and to.length() > 3.0:
			pc.move_and_collide(to.normalized() * DRAG * delta)


func is_telegraphing() -> bool:
	return not _caved


func telegraph_progress() -> float:
	return clampf(_t / DRAG_TIME, 0.0, 1.0)


func danger_zone() -> Dictionary:
	return {"position": global_position, "radius": RADIUS}


## Rings of floor sliding inward to a dark middle that widens; then it all drops.
func _draw() -> void:
	var k := clampf(_t / DRAG_TIME, 0.0, 1.0)
	var fade := 1.0 - clampf((_t - DRAG_TIME) / CLOSE_TIME, 0.0, 1.0)
	var open := minf(_t / 0.2, 1.0)
	var dirt := _color.darkened(0.35)
	FastDraw.disc(self, Vector2.ZERO, RADIUS * open, Color(dirt, 0.45 * fade))
	for i in 4:
		var slide := fmod(_t * 0.9 + i * 0.25, 1.0)
		var r := RADIUS * open * (1.0 - slide)
		FastDraw.ring(self, Vector2.ZERO, r, Color(_color.lightened(0.25), 0.75 * slide * fade), 1.0)
	FastDraw.disc(self, Vector2.ZERO, CORE * (0.35 + 0.65 * k), Color(0.06, 0.04, 0.05, 0.85 * fade))
	for i in 9:
		# Clods and planks going round and in.
		var slide := fmod(_t * 0.8 + i * 0.29, 1.0)
		var at := Vector2.from_angle(i * 2.1 + slide * 2.4) * RADIUS * open * (1.0 - slide)
		PixelBrush.dot(self, at, Color(_color.lightened(0.1 * (i % 4)), fade), 2 if i % 3 else 3)
	if Settings.show_telegraphs() and not _caved:
		FastDraw.ring(self, Vector2.ZERO, CORE, Color(1.0, 0.35, 0.2, 0.35 + 0.55 * k), 1.0)
