class_name BossSignature
extends Node2D
## A boss's own multi-stage attack (EnemyDefinition.signature): no two bosses share one. The boss
## starts it (Boss.Move.SIGNATURE), a short version (tier 1) in phase 1 and the whole thing (tier 2) from
## half health. It lives in the World beside the boss and ends on its own clock, or early when the boss
## is stunned or dies.
##
## Subclasses say what hurts, where and when (`hits_at`), so the same rule drives the damage, the bots
## (`escape`) and the tests; they paint the warning on the floor (`_paint`) and move their BossPieces
## (`_step`). Every stage is marked on the floor before it bites and always leaves somewhere to stand.

const GROUP := &"boss_signatures"
const DIR := "res://entities/enemies/signatures"
## EnemyDefinition.SIGNATURES id -> its script in DIR.
const KINDS := {
	&"all_hands": "all_hands",
	&"pie_chart": "pie_chart",
	&"freight": "freight",
	&"reach_truck": "reach_truck",
	&"dotted_line": "dotted_line",
	&"clockwork": "clockwork",
	&"hedge_rings": "hedge_rings",
	&"down_the_sink": "down_the_sink",
	&"approved_box": "approved_box",
	&"recall": "recall",
	&"the_hunt": "the_hunt",
	&"the_harvest": "the_harvest",
	&"water_hammer": "water_hammer",
}
## One contestant is hit at most this often by the same signature.
const HIT_GAP := 0.7
## Share of the boss's normal hit each touch deals.
const DAMAGE := 0.75
## The arena assumed when a boss fights without gates (campaign woods, tests): cells a side.
const OPEN_ARENA := 13
## Cues that run as long as the stage they belong to.
const LONG_SOUNDS: Array[StringName] = [&"sig_freight", &"sig_pen", &"sig_clockwork"]
const WARN := Color(1.0, 0.16, 0.1)
const SAFE := Color(0.35, 0.95, 0.55)
## Bots: the steps they try to get out.
const ESCAPE_STEPS: Array[float] = [16.0, 32.0, 52.0, 76.0, 104.0]

var boss: Boss
var map: ArenaMap
## 1 = the short version (phase 1), 2 = the whole routine (phase 2).
var tier := 1
var rng: RandomNumberGenerator
var t := 0.0
var duration := 3.0
## True when the boss stands (or drives) through the whole routine; false when it goes back to
## walking and swiping while the routine runs on its own.
var roots_boss := true
## The arena in cells, and its outline in world space (floor paint is cut to it).
var bounds := Rect2i()
var clip: PackedVector2Array = []
var hit_share := DAMAGE
## Bots: how many seconds ahead they read the floor.
var look_ahead := 1.1
var _origin := Vector2.ZERO
var _ex := Vector2(16, 8)
var _ey := Vector2(-16, 8)
var _floor: Node2D
var _hitbox: Hitbox
var _rehit := {}
var _pieces: Array[Node2D] = []
var _escape_at := -1.0
var _escape := {}
var _sounding := {}


static func create(p_boss: Boss, p_tier: int) -> BossSignature:
	var file: String = KINDS.get(p_boss.definition.signature, "")
	if file == "":
		return null
	# Loaded by path: preloading scripts that extend this one would be a cycle.
	var s := (load("%s/%s.gd" % [DIR, file]) as GDScript).new() as BossSignature
	s.boss = p_boss
	s.map = p_boss.map
	s.tier = p_tier
	s.rng = Rng.stream(&"ai")
	return s


func _ready() -> void:
	add_to_group(GROUP)
	_measure_arena()
	_hitbox = Hitbox.new()
	_hitbox.occluder_mask = 0
	add_child(_hitbox)
	_hitbox.setup(Faction.ENEMY, 1.0)
	_floor = Node2D.new()
	_floor.draw.connect(func() -> void: _paint(_floor))
	SkillZone.ground_layer(boss.world).add_child(_floor)
	_begin()


func _measure_arena() -> void:
	_origin = map.cell_to_world(Vector2i.ZERO)
	_ex = map.cell_to_world(Vector2i(1, 0)) - _origin
	_ey = map.cell_to_world(Vector2i(0, 1)) - _origin
	var arena := get_tree().get_first_node_in_group(BossArena.GROUP) as BossArena
	if arena and arena.boss == boss:
		bounds = arena.rect
	else:
		bounds = Rect2i(map.world_to_cell(boss.global_position) - Vector2i.ONE * (OPEN_ARENA / 2), Vector2i.ONE * OPEN_ARENA)
	var a := Vector2(bounds.position) - Vector2(0.5, 0.5)
	var b := Vector2(bounds.end) - Vector2(0.5, 0.5)
	clip = PackedVector2Array([from_grid(a), from_grid(Vector2(b.x, a.y)), from_grid(b), from_grid(Vector2(a.x, b.y))])


## World point -> cell coordinates with fractions (a cell's centre is a whole number), and back.
func to_grid(p: Vector2) -> Vector2:
	var d := p - _origin
	var det := _ex.x * _ey.y - _ex.y * _ey.x
	return Vector2((d.x * _ey.y - d.y * _ey.x) / det, (_ex.x * d.y - _ex.y * d.x) / det)


func from_grid(g: Vector2) -> Vector2:
	return _origin + _ex * g.x + _ey * g.y


func is_floor(p: Vector2) -> bool:
	var cell := map.world_to_cell(p)
	return bounds.has_point(cell) and map.layout.is_walkable(cell)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(boss) or not boss.is_alive():
		cancel()
		return
	t += delta
	if t >= duration:
		cancel()
		return
	_step(delta)
	for id: int in _rehit.keys():
		_rehit[id] = float(_rehit[id]) - delta
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc == null or pc.safe or float(_rehit.get(pc.get_instance_id(), 0.0)) > 0.0:
			continue
		if hits_at(pc.global_position, t):
			_hit(pc)
	_floor.queue_redraw()


func _hit(pc: PlayerCharacter) -> void:
	var spec := boss.signature_spec(hit_share)
	_tune(spec)
	_hitbox.global_position = push_from(pc.global_position)
	_hitbox.spec = spec
	if Combat.apply_hit(_hitbox, pc.hurtbox) != null:
		_rehit[pc.get_instance_id()] = HIT_GAP


## Ends it: everything it put in the room goes with it.
func cancel() -> void:
	if is_queued_for_deletion():
		return
	_finish()
	queue_free()


func _exit_tree() -> void:
	for cue: StringName in _sounding:
		AudioDirector.stop_sfx(cue)
	for p in _pieces:
		if is_instance_valid(p):
			p.queue_free()
	if is_instance_valid(_floor):
		_floor.queue_free()


func piece(look: StringName, at: Vector2, shadow: float = 9.0) -> BossPiece:
	var p := BossPiece.new().setup(look, at, shadow)
	keep(p)
	return p


## Adds a node to the World and frees it with the signature.
func keep(node: Node2D) -> void:
	boss.world.add_child(node)
	_pieces.append(node)


## Something landing: the routine's own cue where it lands, and a shake.
func thump(at: Vector2, cue: StringName, shake: float = 2.5) -> void:
	sound(cue, at)
	GameFeel.shake(shake)


## One of the routine's own cues (sig_* in SoundBank). A long one is cut when the routine ends.
func sound(cue: StringName, at: Vector2, pitch: float = 1.0) -> void:
	AudioDirector.sfx(cue, at, pitch)
	if cue in LONG_SOUNDS:
		_sounding[cue] = true


## The bots' way out: {} when standing still is fine for now, else {"move": direction, "urgent": bool}.
func escape(from: Vector2, speed: float) -> Dictionary:
	if absf(t - _escape_at) < 0.08 and _escape.get("from", Vector2.INF).distance_to(from) < 12.0:
		return _escape.out
	_escape_at = t
	_escape = {"from": from, "out": _find_escape(from, maxf(speed, 1.0))}
	return _escape.out


func _find_escape(from: Vector2, speed: float) -> Dictionary:
	var first := _first_hit(from, Vector2.ZERO, 0.0, speed)
	if first < 0.0:
		return {}
	var best := Vector2.ZERO
	var best_score := first
	for d in ESCAPE_STEPS:
		for i in 16:
			var dir := Vector2.from_angle(TAU * i / 16.0)
			if not is_floor(from + dir * d) or not map.has_line_of_sight(from, from + dir * d, 5.0):
				continue
			var hit := _first_hit(from, dir, d, speed)
			if hit < 0.0:
				return {"move": dir, "urgent": false}
			if hit > best_score:
				best_score = hit
				best = dir
	return {"move": best, "urgent": first < 0.2}


## Seconds until a walk of `dist` along `dir` (then standing there) is hit; -1 = not within the look-ahead.
func _first_hit(from: Vector2, dir: Vector2, dist: float, speed: float) -> float:
	var span := look_ahead + dist / speed
	var s := 0.05
	while s < span:
		if hits_at(from + dir * minf(dist, speed * s), t + s):
			return s
		s += 0.07
	return -1.0


# --- for the subclasses ---

## Sets the routine up: picks its geometry and its `duration`.
func _begin() -> void:
	pass


## Whether someone standing at `p` is being hit at `time` seconds into the routine. Used for now and
## for the near future (bots), so it must not depend on `t` more than it has to.
func hits_at(_p: Vector2, _time: float) -> bool:
	return false


func _step(_delta: float) -> void:
	pass


func _paint(_ci: Node2D) -> void:
	pass


## Last words: put the boss back the way it was.
func _finish() -> void:
	pass


## Adjusts the hit (a slow, a harder knock).
func _tune(_spec: DamageSpec) -> void:
	pass


## Where the knockback comes from.
func push_from(_p: Vector2) -> Vector2:
	return boss.global_position


## How the boss moves while the routine drives it (roots_boss).
func boss_velocity(_delta: float) -> Vector2:
	return Vector2.ZERO


# --- paint helpers (world coordinates; the floor layer sits at the origin) ---

func fill(ci: Node2D, poly: PackedVector2Array, color: Color) -> void:
	for part in Geometry2D.intersect_polygons(poly, clip):
		if part.size() >= 3 and not Geometry2D.triangulate_polygon(part).is_empty():
			ci.draw_colored_polygon(part, color)


func edge(ci: Node2D, poly: PackedVector2Array, color: Color, width: float = 1.0) -> void:
	for part in Geometry2D.intersect_polygons(poly, clip):
		if part.size() >= 3:
			part.append(part[0])
			ci.draw_polyline(part, color, width)


## A slice of a disc or of a ring (r0 > 0), as a polygon.
static func slice(at: Vector2, a0: float, a1: float, r1: float, r0: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(3, ceili(absf(a1 - a0) / 0.16))
	for i in n + 1:
		pts.append(at + Vector2.from_angle(lerpf(a0, a1, float(i) / n)) * r1)
	if r0 <= 0.0:
		pts.append(at)
	else:
		for i in n + 1:
			pts.append(at + Vector2.from_angle(lerpf(a1, a0, float(i) / n)) * r0)
	return pts


static func lane(a: Vector2, b: Vector2, half: float) -> PackedVector2Array:
	var side := (b - a).normalized().orthogonal() * half
	return PackedVector2Array([a + side, b + side, b - side, a - side])


static func to_lane(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


## Lettering stamped flat on the floor.
func stencil(ci: Node2D, at: Vector2, text: String, color: Color, size: int = 16) -> void:
	var font := Term.font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_set_transform(at, 0.0, Vector2(1.0, 0.6))
	ci.draw_string(font, Vector2(-w * 0.5, size * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	ci.draw_set_transform(Vector2.ZERO)


## 0..1 through a warning that ends at `at` and lasts `lead` seconds; 0 before it starts.
func warn(at: float, lead: float) -> float:
	return clampf((t - (at - lead)) / lead, 0.0, 1.0)
