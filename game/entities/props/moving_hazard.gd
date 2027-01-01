class_name MovingHazard
extends Node2D
## A moving hazard guarding a puzzle step (FloorPlan.hazards, QuestLog `hazards`): it sweeps to and fro
## between two cells on a fixed rhythm (driven by floor time, so a seed always plays the same), hurting
## contestants it touches. Its path is painted on the floor (HazardTrack) and it has a clear shape, so you
## time your crossing. It also hits enemies that are hunting someone (lure them in), but not idle ones, so
## a pack standing in a room isn't ground down before you arrive. Bots steer around it ("hazards" group).
## Looks: QuestLog.HAZARD_LOOKS.

const RADIUS := 12.0
const KNOCKBACK := 140.0
## Seconds per full swing there and back, per cell of path.
const SECONDS_PER_CELL := 0.45
const HIT_COOLDOWN := 0.8
## Pixels the sludge skip rolls between pictures.
const SKIP_STEP := 4.0
## Look -> its name in a death notice (one per QuestLog.HAZARD_LOOKS; the campaign scenario checks).
const NAMES := {"blade": "swinging blade", "cart": "runaway cart", "polisher": "floor polisher", "cleaver": "swinging cleaver",
	"mower": "lawnmower", "forklift": "forklift", "skip": "runaway sludge skip", "wrecking": "wrecking ball",
	"censer": "swinging censer", "log": "swinging log", "bale": "rolling bale",
	"wagon": "empty evacuation wagon"}

var a := Vector2.ZERO
var b := Vector2.ZERO
var look := "blade"
var phase := 0.0
var period := 3.0
var damage := 10.0
var _t := 0.0
var _rehit := 0.0
var _hitbox: Hitbox
## Hits on enemies: resolved by hand (only hunting ones), with their own cooldowns.
var _enemy_hitbox: Hitbox
var _enemy_rehit := {}


func setup(p_a: Vector2, p_b: Vector2, cells: float, p_look: String, p_phase: float, p_damage: float) -> MovingHazard:
	a = p_a
	b = p_b
	look = p_look
	phase = p_phase
	period = maxf(2.4, cells * SECONDS_PER_CELL * 2.0)
	damage = p_damage
	position = at(0.0)
	return self


## Where it is `t` seconds into the floor: an eased swing between a and b.
func at(t: float) -> Vector2:
	var k := 0.5 - 0.5 * cos(TAU * (t / period + phase))
	return a.lerp(b, k)


func _ready() -> void:
	add_to_group("moving_hazards")
	add_to_group("hazards")
	_hitbox = Hitbox.new()
	_hitbox.occluder_mask = 0
	add_child(_hitbox)
	_hitbox.setup(Faction.ENEMY, RADIUS)
	_enemy_hitbox = Hitbox.new()
	_enemy_hitbox.occluder_mask = 0
	add_child(_enemy_hitbox)
	_enemy_hitbox.setup(Faction.PLAYER, RADIUS)


## What the death notice calls it.
func display_name() -> String:
	return str(NAMES.get(look, "moving part"))


## The bot hazard interface (BotBrain._threat): always live, never urgent; bots just keep clear.
func is_telegraphing() -> bool:
	return true


func telegraph_progress() -> float:
	return 0.0


func danger_zone() -> Dictionary:
	return {"position": global_position, "radius": RADIUS + 4.0, "lingering": true}


func _physics_process(delta: float) -> void:
	_t += delta
	position = at(_t)
	_rehit -= delta
	if _rehit <= 0.0:
		_rehit = HIT_COOLDOWN
		var spec := DamageSpec.new(damage, KNOCKBACK)
		spec.hitstop = 0.03
		spec.shake = 1.5
		spec.source = self
		_hitbox.activate(spec)
	_hit_enemies(delta)
	queue_redraw()


func _hit_enemies(delta: float) -> void:
	for id: int in _enemy_rehit.keys():
		_enemy_rehit[id] = float(_enemy_rehit[id]) - delta
		if float(_enemy_rehit[id]) <= 0.0:
			_enemy_rehit.erase(id)
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.hurtbox == null:
			continue
		if _enemy_rehit.has(e.get_instance_id()) or not e.is_hunting():
			continue
		if e.global_position.distance_to(global_position) > RADIUS + 6.0:
			continue
		_enemy_rehit[e.get_instance_id()] = HIT_COOLDOWN
		var spec := DamageSpec.new(damage, KNOCKBACK)
		_enemy_hitbox.spec = spec
		Combat.apply_hit(_enemy_hitbox, e.hurtbox)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, RADIUS, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	var steel := Color("c8ccd2")
	var dark := Color("2a2a30")
	match look:
		"blade", "cleaver":
			# Hung from the dark above: the chain, then the blade, tilted with the swing.
			var swing := sin(TAU * (_t / period + phase))
			var tip := Vector2(swing * 6.0, -10)
			draw_line(Vector2(swing * 2.0, -80), tip, Color(0.25, 0.25, 0.28), 1.0)
			if look == "blade":
				draw_colored_polygon(PackedVector2Array([tip + Vector2(-11, -2), tip + Vector2(11, -2), tip + Vector2(6, 6), tip + Vector2(-6, 6)]), dark)
				draw_colored_polygon(PackedVector2Array([tip + Vector2(-10, -1), tip + Vector2(10, -1), tip + Vector2(5, 5), tip + Vector2(-5, 5)]), steel)
			else:
				draw_rect(Rect2(tip + Vector2(-8, -3), Vector2(16, 10)), dark)
				draw_rect(Rect2(tip + Vector2(-7, -2), Vector2(14, 8)), steel)
				draw_rect(Rect2(tip + Vector2(-7, -2), Vector2(14, 2)), Color("6b4f34"))
		"cart":
			draw_rect(Rect2(-10, -16, 20, 13), dark)
			draw_rect(Rect2(-9, -15, 18, 11), Color("6f7782"))
			for i in 3:
				draw_rect(Rect2(-7, -13 + i * 3, 14, 1), Color(0.92, 0.9, 0.82))
			FastDraw.disc(self, Vector2(-6, -2), 2.0, dark)
			FastDraw.disc(self, Vector2(6, -2), 2.0, dark)
		"forklift":
			draw_rect(Rect2(-10, -14, 16, 11), dark)
			draw_rect(Rect2(-9, -13, 14, 9), Color("d9a21b"))
			draw_rect(Rect2(-7, -22, 8, 8), dark)
			draw_rect(Rect2(-6, -21, 6, 6), Color(0.6, 0.75, 0.85, 0.6))
			draw_rect(Rect2(6, -16, 2, 14), dark)
			draw_rect(Rect2(6, -4, 8, 2), steel)
			FastDraw.disc(self, Vector2(-6, -2), 2.5, dark)
			FastDraw.disc(self, Vector2(3, -2), 2.5, dark)
		"skip":
			# The wheels turn, the load slops and the lamps blink with the ground it covers.
			var along_x := (b.x - a.x) * (b.y - a.y) > 0.0
			SewerWorks.draw(self, SewerWorks.SKIP_X if along_x else SewerWorks.SKIP_Y, posmod(floori(position.distance_to(a) / SKIP_STEP), SewerWorks.SKIP_FRAMES))
		"wrecking", "censer", "log":
			var swing2 := sin(TAU * (_t / period + phase))
			var top := Vector2(swing2 * 3.0, -90)
			var at := Vector2(swing2 * 8.0, -12)
			if look == "log":
				draw_line(top + Vector2(-8, 0), at + Vector2(-8, 0), Color(0.45, 0.35, 0.22), 1.0)
				draw_line(top + Vector2(8, 0), at + Vector2(8, 0), Color(0.45, 0.35, 0.22), 1.0)
				draw_rect(Rect2(at + Vector2(-13, -4), Vector2(26, 8)), dark)
				draw_rect(Rect2(at + Vector2(-12, -3), Vector2(24, 6)), Color("6e4a2a"))
				FastDraw.disc(self, at + Vector2(12, 0), 3.0, Color("a07a4a"))
			elif look == "wrecking":
				draw_line(top, at, Color(0.2, 0.2, 0.22), 2.0)
				FastDraw.disc(self, at, 9.0, dark)
				FastDraw.disc(self, at + Vector2(-2, -2), 7.0, Color("4a4d55"))
			else:
				draw_line(top, at, Color("8a6a2a"), 1.0)
				draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -3), at + Vector2(5, -3), at + Vector2(3, 5), at + Vector2(-3, 5)]), Color("b08a3a"))
				FastDraw.disc(self, at + Vector2(0, 1), 2.0, Color(1.0, 0.6, 0.2))
				for k in 3:
					var puff := at + Vector2(sin(_t * 2.0 + k) * 3.0, -6.0 - k * 5.0)
					FastDraw.disc(self, puff, 2.5, Color(0.8, 0.8, 0.8, 0.25))
		"bale":
			# Straw rolled up tight: the coil on its end turns with the ground it covers.
			FastDraw.disc(self, Vector2(0, -9), 11.0, Color("4a3214"))
			FastDraw.disc(self, Vector2(0, -9), 10.0, Color("c99a3e"))
			var turn := global_position.x * 0.09
			for k in 3:
				draw_arc(Vector2(0, -9), 8.0 - k * 2.6, turn + k, turn + k + 4.6, 12, Color("8a6424"), 1.0)
			for k in 5:
				var d := Vector2.from_angle(turn + k * TAU / 5.0)
				draw_line(Vector2(0, -9) + d * 9.0, Vector2(0, -9) + d * 12.0, Color("e6c266"), 1.0)
		"wagon":
			# Nobody is driving it. It rocks on its springs, and it's mirrored for a street that runs the other way.
			var mirrored := (b.x - a.x) * (b.y - a.y) < 0.0
			draw_set_transform(Vector2(0, -absf(sin(_t * 9.0)) * 1.2), sin(_t * 9.0) * 0.03, Vector2(-1.0 if mirrored else 1.0, 1.0))
			PropSprite.draw(self, &"v_wagon", Vector2.ZERO)
			draw_set_transform(Vector2.ZERO)
		"mower":
			draw_rect(Rect2(-9, -10, 18, 8), dark)
			draw_rect(Rect2(-8, -9, 16, 6), Color("4f8a3a"))
			draw_line(Vector2(6, -9), Vector2(10, -22), dark, 1.0)
			var spin := _t * 30.0
			for k in 3:
				var d := Vector2.from_angle(spin + k * TAU / 3.0) * 8.0
				draw_line(Vector2.ZERO, Vector2(d.x, d.y * 0.5), steel, 1.0)
		_:
			draw_set_transform(Vector2(0, -4), 0.0, Vector2(1.0, 0.5))
			FastDraw.disc(self, Vector2.ZERO, 11.0, dark)
			FastDraw.disc(self, Vector2.ZERO, 10.0, Color("b8bcc4"))
			draw_set_transform(Vector2.ZERO)
			draw_line(Vector2(0, -6), Vector2(-4, -24), dark, 2.0)
			draw_rect(Rect2(-8, -26, 8, 2), dark)
