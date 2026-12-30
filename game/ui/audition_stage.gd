class_name AuditionStage
extends Control
## The Casting Call's stage: the contestant under a spotlight, dressed as they are now with the class's collar
## and weapon, standing a moment and then going through that class's own main attack (its poses and weapon
## motion from AttackLook, so what you see is what you get). The class's logo hangs on the curtain behind them.
## Cosmetic only; runs while the tree is paused.

const SPRITE_SCALE := 4.0
const REST_TIME := 0.9
const STEP_TIME := 0.42
## How long after its last step the performer holds before standing easy again.
const HOLD_TIME := 0.25
const FOLD := 14.0
const FLOOR_H := 38.0

var _sprite: ActorSprite
var _weapon_layer: Node2D
var _build: CharacterBuild
var _outfit := Color.WHITE
var _logo: StringName = &""
var _accent := Color.WHITE
var _weapon := ""
var _params := {}
var _glow := Color.WHITE
var _steps := 1
var _time := 0.0


func setup(build: CharacterBuild, outfit: Color) -> AuditionStage:
	_build = build
	_outfit = outfit
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


## Puts a class on the stage. `weapon` overrides its starting weapon (a promotion keeps the one in hand).
func show_class(def: ClassDefinition, logo: StringName, weapon: String = "") -> void:
	_logo = logo
	_accent = def.accent
	var skill := GameContent.skill(def.starting_attack(GameContent.item_bases()))
	_params = skill.params if skill else {}
	_glow = skill.color if skill else def.accent
	_weapon = weapon if weapon != "" else str(PlayerCharacter.WEAPON_LOOKS.get(def.starting_weapon, _params.get("weapon", "")))
	_steps = clampi((_params.get("combo", [0]) as Array).size(), 1, 4)
	_time = 0.0
	if _sprite == null:
		_sprite = ActorSprite.create(&"contestant")
		if _sprite == null:
			return
		add_child(_sprite)
		_weapon_layer = Node2D.new()
		_weapon_layer.draw.connect(_draw_weapon)
		add_child(_weapon_layer)
	var look := ContestantLook.for_build(_build, _outfit, GameContent.item_bases())
	look.accent = def.accent
	_sprite.set_look(look)
	_sprite.scale = Vector2(look.width, look.height) * SPRITE_SCALE
	_sprite.set_facing(Vector2(1, 0.5))
	_pose()
	queue_redraw()


func _feet() -> Vector2:
	return Vector2(roundf(size.x * 0.46), size.y - FLOOR_H * 0.5)


func _process(delta: float) -> void:
	if _sprite == null or not is_visible_in_tree():
		return
	_time += delta
	if _time >= REST_TIME + _steps * STEP_TIME + HOLD_TIME:
		_time = 0.0
	_pose()


func _step() -> int:
	return clampi(int((_time - REST_TIME) / STEP_TIME), 0, _steps - 1)


## Progress through the current step, 0..1; -1 while standing.
func _progress() -> float:
	if _time < REST_TIME:
		return -1.0
	return clampf((_time - REST_TIME - _step() * STEP_TIME) / STEP_TIME, 0.0, 1.0)


func _pose() -> void:
	_sprite.position = _feet()
	_weapon_layer.position = _feet()
	var t := _progress()
	if t < 0.0:
		_sprite.play(&"idle")
		_sprite.advance(get_process_delta_time())
	elif _params.has("fx"):
		_sprite.show_progress(AttackLook.pose(_params, _step()), t)
	elif _params.has("pose"):
		_sprite.show_progress(StringName(str(_params.pose)), t)
	else:
		_sprite.play(&"idle")
		_sprite.advance(get_process_delta_time())
	_weapon_layer.queue_redraw()


## The weapon in the front hand: at rest like the paper doll's, and through the step's motion in an attack.
func _draw_weapon() -> void:
	if _sprite == null:
		return
	var s := _sprite.scale.x
	var hand := _sprite.hand_anchor()
	var t := _progress()
	if WeaponArt.BOW_LOOKS.has(_weapon):
		_draw_bow(hand, s, t)
		return
	var staff := PlayerCharacter.STAFF_LOOKS.has(_weapon)
	var angle := -PI * 0.5 + 0.25 if staff else PI * 0.5 - 0.9
	var reach := -4.0
	var kick := 0.0
	if t >= 0.0 and _params.has("fx"):
		var arc := float(PlayerCharacter.SWING_ARCS.get(_weapon, 1.0))
		# Slow to coil, quick through the blow, then settling.
		var blow := smoothstep(0.3, 0.6, t)
		match AttackLook.motion(_params, _step()):
			&"swing":
				angle = lerpf(-arc, arc, blow) * (1.0 if _step() % 2 == 0 else -1.0)
			&"chop":
				angle = lerpf(-arc - 0.6, 0.6, blow)
			&"thrust":
				angle = 0.05
				reach = lerpf(-7.0, -3.0, blow)
			_:
				angle = 0.1
	elif t >= 0.0:
		kick = 1.0 - absf(t * 2.0 - 1.0)
		_draw_shot(hand, s, t)
	if WeaponArt.FIST_LOOKS.has(_weapon):
		reach = -5.0  # a wrapped fist is drawn 5 px out: over the hand, not beyond it
	_weapon_layer.draw_set_transform(hand + Vector2.from_angle(angle) * reach * s, angle, Vector2(s, s))
	WeaponArt.draw_held(_weapon_layer, _weapon, kick, _glow)
	_weapon_layer.draw_set_transform(Vector2.ZERO)


## Draw, loose, and the arrow leaves the stage.
func _draw_bow(hand: Vector2, s: float, t: float) -> void:
	var charge := smoothstep(0.0, 0.65, t) if t >= 0.0 and t < 0.7 else 0.0
	var drawing := charge > 0.0
	var a := 0.0 if t >= 0.0 else 0.75
	var xf := Transform2D(a, Vector2(s, s), 0.0, hand - Vector2.from_angle(a) * 4.0 * s)
	var pull := 2.0 + 6.0 * charge if drawing else 0.0
	if WeaponArt.CROSSBOW_LOOKS.has(_weapon):
		WeaponArt.draw_crossbow(_weapon_layer, xf, charge, _weapon)
	else:
		WeaponArt.draw_bow(_weapon_layer, _weapon, xf, charge, drawing, pull)
	if t >= 0.0:
		var x := (6.0 - pull) if drawing else 6.0 + (t - 0.7) * 260.0
		_weapon_layer.draw_set_transform(hand, 0.0, Vector2(s, s))
		_weapon_layer.draw_rect(Rect2(x - 6.0, -0.5, 13, 1), Color("d7ccc8"))
		_weapon_layer.draw_rect(Rect2(x + 7.0, -1.0, 2, 2), Color("eceff1"))
		_weapon_layer.draw_rect(Rect2(x - 7.0, -1.5, 2, 3), Color("d6403a"))
	_weapon_layer.draw_set_transform(Vector2.ZERO)


## A caster's bolt in the skill's own colour: it gathers at the hand, then goes.
func _draw_shot(hand: Vector2, s: float, t: float) -> void:
	var gone := maxf(0.0, t - 0.45)
	var at := hand + Vector2(5.0 + gone * 130.0, -3.0) * s
	var r := (1.0 + 2.2 * minf(t / 0.45, 1.0)) * s
	FastDraw.disc(_weapon_layer, at, r * 1.7, Color(_glow, 0.25))
	FastDraw.disc(_weapon_layer, at, r, _glow)
	FastDraw.disc(_weapon_layer, at, r * 0.5, _glow.lightened(0.7))


func _draw() -> void:
	var night := Color(0.035, 0.03, 0.08)
	var cloth := _accent.lerp(night, 0.8)
	var floor_y := size.y - FLOOR_H
	draw_rect(Rect2(Vector2.ZERO, size), cloth)
	# The curtain's folds: a dark crease and a lit edge each.
	var x := 0.0
	while x < size.x:
		draw_rect(Rect2(x, 0, 4, floor_y), cloth.darkened(0.35))
		draw_rect(Rect2(x + 4, 0, 2, floor_y), cloth.darkened(0.18))
		draw_rect(Rect2(x + 9, 0, 2, floor_y), cloth.lightened(0.07))
		x += FOLD
	draw_rect(Rect2(0, floor_y - 3, size.x, 3), cloth.darkened(0.5))
	# The boards, running toward the camera.
	var wood := Color(0.17, 0.12, 0.13)
	draw_rect(Rect2(0, floor_y, size.x, FLOOR_H), wood)
	draw_rect(Rect2(0, floor_y, size.x, 1), wood.lightened(0.25))
	for i in range(-6, 7):
		var top := size.x * 0.5 + i * 18.0
		draw_line(Vector2(top, floor_y + 1), Vector2(size.x * 0.5 + i * 30.0, size.y), wood.darkened(0.4), 1.0)
	# The logo on the curtain, twice its size.
	var feet := _feet()
	var side := ClassArtMeta.SIZE * 3.0
	ClassLogo.draw_on(self, _logo, Rect2(Vector2(feet.x - side * 0.5, 6).floor(), Vector2(side, side)), Color(1, 1, 1, 0.2))
	# One lamp, from above.
	var light := Color(1.0, 0.96, 0.84)
	for i in 2:
		var spread := 60.0 - i * 14.0
		draw_colored_polygon(PackedVector2Array([Vector2(feet.x - 14 + i * 4, 0), Vector2(feet.x + 14 - i * 4, 0),
			Vector2(feet.x + spread, feet.y), Vector2(feet.x - spread, feet.y)]), Color(light, 0.06))
	for i in 3:
		draw_set_transform(feet, 0.0, Vector2(1.0, 0.26))
		draw_circle(Vector2.ZERO, 62.0 - i * 13.0, Color(light, 0.08 + i * 0.03))
	draw_circle(Vector2.ZERO, 26.0, Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2.ZERO)
