class_name Boss
extends EnemyBase
## Season-finale bosses (the Regional Manager, the VP of Synergy, Lady Hollowmere, the Ossuary
## Curator). Each picks from its definition's boss_moves:
##  - slam: a ring around it.        - cleave: a wide circle in front of it.
##  - charge: a long lane.           - barrage: lobs scattered around the target.
##  - line: a thin marked lane, then a fast piercing shot down it.
## On top of those, every boss has a signature: a multi-stage attack no other boss has (BossSignature,
## EnemyDefinition.signature). It shows a short version of it now and then in phase 1; phase 2 (half
## health) makes it faster on its feet and opens with the whole routine. Only the Regional Manager calls an
## all-hands meeting, with interns and memos.
## The big moves are telegraphed, like layoffs, and each boss shouts them in its show's voice.
## Every boss also has a quick, light, unannounced swipe for anyone hugging it (not in boss_moves).

enum Move { SLAM, CHARGE, CLEAVE, BARRAGE, LINE, SWIPE, SIGNATURE }
const MOVE_IDS := {Move.SLAM: &"slam", Move.CHARGE: &"charge", Move.CLEAVE: &"cleave", Move.BARRAGE: &"barrage", Move.LINE: &"line",
	Move.SWIPE: &"swipe", Move.SIGNATURE: &"signature"}
## Per-boss shout per move (show voice). Bosses without an entry stay quiet.
const SHOUTS := {
	&"regional_manager": {&"slam": "PERFORMANCE REVIEW!", &"charge": "DEADLINE!", &"line": "CC: EVERYONE!", &"signature": "MINUTES OF THE LAST MEETING!"},
	&"vp_of_synergy": {&"slam": "RESTRUCTURE!", &"charge": "PIVOT!", &"cleave": "RIGHT-SIZING!", &"barrage": "ACTION ITEMS!",
		&"signature": "NEXT SLIDE!"},
	&"dock_master": {&"slam": "OVERWEIGHT!", &"charge": "COMING THROUGH!", &"cleave": "MIND THE ARM!", &"signature": "FREIGHT IN!"},
	&"gordon_reach_truck": {&"charge": "BEEP. BEEP. BEEP.", &"barrage": "SOME ASSEMBLY REQUIRED!", &"line": "FORKS UP!",
		&"signature": "THREE-POINT TURN!"},
	&"lady_hollowmere": {&"cleave": "OUT OF MY HOUSE!", &"barrage": "RETURN TO SENDER!", &"line": "INITIAL HERE!", &"signature": "SIGN ON THE LINE!"},
	&"ossuary_curator": {&"slam": "TICK!", &"cleave": "TOCK!", &"line": "YOU ARE OVERDUE!", &"signature": "WIND ME!"},
	&"topiary_dragon": {&"cleave": "SWISH!", &"charge": "CRASH!", &"line": "SNIP!", &"signature": "THE HEDGE STIRS!"},
	&"the_gravy": {&"slam": "SLAP!", &"barrage": "SECOND HELPINGS!", &"charge": "GLORP!", &"signature": "GLUG. GLUG."},
	&"the_great_file": {&"slam": "SEE ATTACHED!", &"line": "PLEASE FIND ENCLOSED!", &"barrage": "LOOSE LEAVES!", &"signature": "RECALL ALL COPIES!"},
	&"clerk_of_records": {&"slam": "APPROVED!", &"line": "DENIED!", &"signature": "STAND IN THE BOX PROVIDED!"},
	&"warden_ashby": {&"charge": "STAND WHERE YOU ARE!", &"cleave": "BOARD PROPERTY!", &"barrage": "LOOSE!", &"signature": "FETCH THEM!"},
	&"threshing_engine": {&"charge": "CHUGGA-CHUGGA!", &"cleave": "WHUMP!", &"barrage": "BALES OUT!", &"line": "CLATTER!", &"signature": "BRINGING IN THE SHEAVES!"},
	&"mr_penstock": {&"slam": "MIND THE PIPES!", &"cleave": "RIGHTY-TIGHTY!", &"barrage": "VENTING!", &"signature": "PRESSURE'S UP!"},
}

const SLAM_RADIUS := 52.0
const SLAM_TELEGRAPH := 0.85
const SLAM_ACTIVE := 0.15
const CHARGE_TELEGRAPH := 0.75
const CHARGE_SPEED := 300.0
const CHARGE_TIME := 0.5
const CHARGE_MIN := 70.0
const CHARGE_MAX := 230.0
const VOLLEY_COUNT := 6
const VOLLEY_RING := 72.0
const VOLLEY_FLIGHT := 0.9
const VOLLEY_RADIUS := 18.0
const VOLLEY_DAMAGE := 0.6
const SUMMON_COUNT := 3
const MAX_MINIONS := 5
const PHASE_TWO_AT := 0.5
const PHASE_TWO_SPEED := 0.25
const PHASE_TWO_TELEGRAPH := 0.85
const KNOCKBACK_TAKEN := 0.15
const CLEAVE_REACH := 34.0
const CLEAVE_RADIUS := 34.0
const CLEAVE_TELEGRAPH := 0.75
const BARRAGE_TELEGRAPH := 0.8
const BARRAGE_COUNT := 5
const BARRAGE_COUNT_TWO := 8
const BARRAGE_SPREAD := 56.0
const BARRAGE_MAX := 200.0
const LINE_TELEGRAPH := 0.95
const LINE_MAX := 230.0
const LINE_SPEED := 420.0
const LINE_WIDTH := 5.0
const LINE_DAMAGE := 0.8
## The swipe: reach past the body, wind-up, share of a hit, how often, and its short recovery.
const SWIPE_REACH := 14.0
const SWIPE_RADIUS := 16.0
const SWIPE_TELEGRAPH := 0.12
const SWIPE_DAMAGE := 0.4
const SWIPE_COOLDOWN := 2.5
const SWIPE_RECOVER := 0.35
## The signature: its wind-up, how often it comes (phase 1 / 2, counted from when it ends), when the
## first one comes, and the breather after a routine the boss stood through.
const SIGNATURE_TELEGRAPH := 0.45
const SIGNATURE_FIRST := 7.0
const SIGNATURE_EVERY := 15.0
const SIGNATURE_EVERY_TWO := 9.0
const SIGNATURE_RECOVER := 1.1

var phase: int = 1
## Summoned in phase 2 (set by FloorBuilder), with the floor's depth scaling (x health, y damage).
var minion_def: EnemyDefinition
var minion_scale := Vector2.ONE
var _move: Move = Move.SLAM
var _charge_dir := Vector2.RIGHT
## How far this charge can go before a wall (measured when the charge is telegraphed).
var _charge_reach := CHARGE_SPEED * CHARGE_TIME
## Barrage: where the lobs will land (picked at the wind-up so the markers are honest).
var _barrage_spots: PackedVector2Array = []
var _signature: BossSignature = null
var _signature_timer := SIGNATURE_FIRST
var _rooted := false
var _submerged := false
var _swipe_timer := 0.0
var _minions: Array[EnemyBase] = []


func _ready() -> void:
	super()
	add_to_group("bosses")


func apply_knockback(impulse: Vector2) -> void:
	super(impulse * KNOCKBACK_TAKEN)


func _physics_process(delta: float) -> void:
	super(delta)
	if _signature != null and target == null:
		_end_signature()
	if ai == AI.DEAD or target == null or is_stunned():
		return
	_swipe_timer -= delta
	if phase == 1 and health.current <= health.max_health * PHASE_TWO_AT:
		_enter_phase_two()
	if _live_signature() == null:
		_signature_timer -= delta


## Bosses don't wander; they wait in their rooms.
func _wander(_delta: float) -> Vector2:
	return Vector2.ZERO


func _enter_phase_two() -> void:
	phase = 2
	_signature_timer = 0.0
	stats.add_modifier(Modifier.new(StatBlock.MOVE_SPEED, Modifier.Kind.MORE, PHASE_TWO_SPEED, &"phase"))
	if world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -40), definition.phase_title + "!", Color(1.0, 0.4, 0.3), 12, 1.6))
	EventBus.boss_phase_changed.emit(self, phase)


func _chase(delta: float) -> Vector2:
	var to_target := target.global_position - global_position
	var dist := to_target.length()
	facing = to_target.normalized()
	if _swipe_timer <= 0.0 and dist <= body_radius + SWIPE_REACH:
		_swipe_timer = SWIPE_COOLDOWN
		_move = Move.SWIPE
		_charge_dir = facing
		_set_ai(AI.TELEGRAPH)
		return Vector2.ZERO
	# While its routine runs on without it, it only walks and swipes: one thing to read at a time.
	if _live_signature() != null:
		return _steer_to(target.global_position, delta)
	if _attack_cooldown <= 0.0 and _signature_timer <= 0.0 and knows(Move.SIGNATURE):
		_move = Move.SIGNATURE
		_set_ai(AI.TELEGRAPH)
		return Vector2.ZERO
	if _attack_cooldown <= 0.0:
		var picks := move_candidates(dist, map.has_line_of_sight(global_position, target.global_position, body_radius))
		if not picks.is_empty():
			_move = picks[Rng.stream(&"ai").randi() % picks.size()]
			_charge_dir = facing
			_set_ai(AI.TELEGRAPH)
			return Vector2.ZERO
	return _steer_to(target.global_position, delta)


## The move it is on (MOVE_IDS).
func move_id() -> StringName:
	return MOVE_IDS[_move]


func knows(move: Move) -> bool:
	if move == Move.SIGNATURE:
		return definition != null and definition.signature != &""
	if definition == null or definition.boss_moves.is_empty():
		return move == Move.SLAM or move == Move.CHARGE
	return definition.boss_moves.has(MOVE_IDS[move])


## The moves this boss could start at this distance (close: slam/cleave; ranged needs line of sight).
func move_candidates(dist: float, sight: bool) -> Array[Move]:
	var picks: Array[Move] = []
	if dist <= SLAM_RADIUS * 0.9:
		for m: Move in [Move.SLAM, Move.CLEAVE]:
			if knows(m):
				picks.append(m)
		return picks
	if not sight:
		return picks
	if knows(Move.CHARGE) and dist >= CHARGE_MIN and dist <= CHARGE_MAX:
		picks.append(Move.CHARGE)
	if knows(Move.BARRAGE) and dist <= BARRAGE_MAX:
		picks.append(Move.BARRAGE)
	if knows(Move.LINE) and dist >= CHARGE_MIN and dist <= LINE_MAX:
		picks.append(Move.LINE)
	return picks


func _telegraph_duration() -> float:
	if _move == Move.SWIPE:
		return SWIPE_TELEGRAPH
	if _move == Move.SIGNATURE:
		return SIGNATURE_TELEGRAPH
	var base: float = {Move.SLAM: SLAM_TELEGRAPH, Move.CHARGE: CHARGE_TELEGRAPH, Move.CLEAVE: CLEAVE_TELEGRAPH,
		Move.BARRAGE: BARRAGE_TELEGRAPH, Move.LINE: LINE_TELEGRAPH}[_move]
	return base * (PHASE_TWO_TELEGRAPH if phase == 2 else 1.0)


func _begin_telegraph() -> void:
	if _move != Move.SWIPE:
		_shout()
	match _move:
		Move.CHARGE:
			_charge_reach = _reach(CHARGE_SPEED * CHARGE_TIME)
		Move.LINE:
			_charge_reach = _reach(LINE_MAX)
		Move.BARRAGE:
			_barrage_spots = PackedVector2Array([target.global_position])
			var rng := Rng.stream(&"ai")
			for i in (BARRAGE_COUNT_TWO if phase == 2 else BARRAGE_COUNT) - 1:
				var spot := target.global_position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(18.0, BARRAGE_SPREAD)
				if map.layout.is_walkable(map.world_to_cell(spot)):
					_barrage_spots.append(spot)


## How far along _charge_dir we can go (up to max_dist) before a wall.
func _reach(max_dist: float) -> float:
	return reach_from(global_position, _charge_dir, max_dist)


func reach_from(from: Vector2, dir: Vector2, max_dist: float) -> float:
	var step := 8.0
	var d := step
	while d <= max_dist:
		if not map.has_line_of_sight(from, from + dir * d, body_radius):
			return maxf(0.0, d - step)
		d += step
	return max_dist


func _shout() -> void:
	if world == null or definition == null:
		return
	var line: String = SHOUTS.get(definition.id, {}).get(MOVE_IDS[_move], "")
	if line != "":
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -52), line, definition.color.lightened(0.5), 8, 1.0))


func _attack_duration() -> float:
	match _move:
		Move.CHARGE: return CHARGE_TIME
		Move.BARRAGE: return 0.3
		Move.LINE: return 0.12
		Move.SIGNATURE: return _signature.duration if _live_signature() != null and _signature.roots_boss else 0.4
	return SLAM_ACTIVE


func _begin_attack() -> void:
	if _move == Move.SIGNATURE:
		_start_signature()
		return
	var spec := _make_spec()
	match _move:
		Move.SLAM:
			spec.shake = 4.0
			attack_hitbox.position = Vector2(0, -4)
			attack_hitbox.set_radius(SLAM_RADIUS)
		Move.CLEAVE:
			spec.shake = 3.0
			attack_hitbox.position = _charge_dir * CLEAVE_REACH + Vector2(0, -6)
			attack_hitbox.set_radius(CLEAVE_RADIUS)
		Move.SWIPE:
			spec.amount *= SWIPE_DAMAGE
			attack_hitbox.position = _charge_dir * (body_radius + SWIPE_REACH * 0.5) + Vector2(0, -6)
			attack_hitbox.set_radius(SWIPE_RADIUS)
		Move.CHARGE:
			attack_hitbox.position = Vector2(0, -8)
			attack_hitbox.set_radius(body_radius + 4.0)
		Move.BARRAGE:
			_barrage(spec)
			return
		Move.LINE:
			spec.amount *= LINE_DAMAGE
			world.add_child(SkillProjectile.new().setup(Faction.ENEMY, global_position + _charge_dir * body_radius, _charge_dir, spec,
				{"speed": LINE_SPEED, "range": maxf(_charge_reach, 20.0), "radius": LINE_WIDTH, "pierce": 99, "style": "bolt"},
				definition.color.lightened(0.4)))
			return
	attack_hitbox.activate(spec)


func _barrage(spec: DamageSpec) -> void:
	spec.amount *= VOLLEY_DAMAGE
	for spot in _barrage_spots:
		world.add_child(LobbedProjectile.new().setup(Faction.ENEMY, global_position + Vector2(0, -24), spot,
			VOLLEY_FLIGHT, VOLLEY_RADIUS, spec, definition.color.lightened(0.3)))


func _attack_update(delta: float) -> Vector2:
	if _move == Move.SIGNATURE:
		return _signature.boss_velocity(delta) if _live_signature() != null and _signature.roots_boss else Vector2.ZERO
	return _charge_dir * CHARGE_SPEED if _move == Move.CHARGE else Vector2.ZERO


func _recover_duration() -> float:
	if _move == Move.SIGNATURE:
		return SIGNATURE_RECOVER if _rooted else SWIPE_RECOVER
	return SWIPE_RECOVER if _move == Move.SWIPE else super()


## A swipe doesn't hold back the big moves.
func _cooldown_after_attack() -> float:
	return _attack_cooldown if _move == Move.SWIPE else super()


func _end_attack() -> void:
	super()
	# A stamping boss (pool_slow, the Clerk of Records) leaves its mark: a sticky patch that slows.
	if _move == Move.SLAM and definition.pool_slow > 0.0:
		var mark := _make_spec()
		mark.amount *= 0.1
		mark.knockback = 0.0
		mark.status = {"slow": definition.pool_slow, "slow_time": 1.0}
		SkillZone.ground_layer(get_parent()).add_child(SkillZone.new().setup(Faction.ENEMY, global_position, PackedVector2Array(),
			SLAM_RADIUS * 0.7, 3.5, 0.6, mark, definition.color.darkened(0.3)))
	if _move == Move.SLAM and phase == 2 and definition.signature == &"all_hands":
		volley(VOLLEY_COUNT, VOLLEY_RING)


func _live_signature() -> BossSignature:
	if _signature != null and (not is_instance_valid(_signature) or _signature.is_queued_for_deletion()):
		_signature = null
	return _signature


func _start_signature() -> void:
	_end_signature()
	_signature_timer = SIGNATURE_EVERY_TWO if phase == 2 else SIGNATURE_EVERY
	_signature = BossSignature.create(self, phase)
	_rooted = _signature != null and _signature.roots_boss
	if _signature:
		world.add_child(_signature)


func _end_signature() -> void:
	if _live_signature() != null:
		_signature.cancel()
	_signature = null


## One touch of the signature: a share of the boss's normal hit.
func signature_spec(share: float) -> DamageSpec:
	var spec := _make_spec()
	spec.amount *= share
	return spec


## Out of sight and out of reach under the floor (the Gravy), or back.
func set_submerged(on: bool) -> void:
	health.shielded = on
	if sprite:
		sprite.visible = not on
	_submerged = on


## A finisher that stuns the boss breaks its routine off.
func _on_stunned() -> void:
	super()
	_end_signature()


func _on_died() -> void:
	_end_signature()
	super()


## The routine is one long attack: the sprite holds its wind-up pose instead of one slow-motion swing.
func _update_sprite(delta: float) -> void:
	if ai != AI.ATTACK or _move != Move.SIGNATURE:
		super(delta)
		return
	sprite.set_facing(facing)
	sprite.play(&"windup")
	sprite.advance(delta * 0.6)
	sprite.set_flash(1.0 if _flash > 0.0 else 0.0)
	sprite.show_status(self)


## A ring of memos lobbed around the desk, one of them at the target; each shows its landing marker for the whole flight.
func volley(count: int, ring: float) -> void:
	var offset := (target.global_position - global_position).angle() if target else Rng.stream(&"ai").randf() * TAU
	for i in count:
		var spot := global_position + Vector2.from_angle(offset + TAU * i / count) * ring
		if not map.layout.is_walkable(map.world_to_cell(spot)):
			continue
		var spec := _make_spec()
		spec.amount *= VOLLEY_DAMAGE
		world.add_child(LobbedProjectile.new().setup(Faction.ENEMY, global_position + Vector2(0, -20), spot,
			VOLLEY_FLIGHT, VOLLEY_RADIUS, spec, Color(0.95, 0.95, 0.85)))


## Calls the set's rank and file in through portals (the Regional Manager's interns), up to MAX_MINIONS.
func summon() -> void:
	if minion_def == null:
		return
	var alive: Array[EnemyBase] = []
	for m: Variant in _minions:
		if is_instance_valid(m) and (m as EnemyBase).is_alive():
			alive.append(m)
	_minions = alive
	var rng := Rng.stream(&"ai")
	for i in mini(SUMMON_COUNT, MAX_MINIONS - _minions.size()):
		var spot := global_position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 50.0)
		if not map.layout.is_walkable(map.world_to_cell(spot)):
			continue
		var portal := SpawnPortal.new().setup(spot, minion_def.color, 0.8)
		portal.finished.connect(_spawn_minion.bind(spot))
		world.add_child(portal)


func _spawn_minion(spot: Vector2) -> void:
	if not is_alive():
		return
	var minion := EnemyFactory.create(minion_def, world, map, spot)
	minion.always_aggro = true
	minion.set_level(level, level_gap)
	world.add_child(minion)
	minion.scale_for_depth(minion_scale.x, minion_scale.y)
	_minions.append(minion)


func charge_length() -> float:
	return _charge_reach + body_radius


## Pending attack area for bots and UI. The charge is a lane, so it carries a direction (dodge sideways).
func danger_zone() -> Dictionary:
	# A signature marks its own ground (BossSignature.escape tells the bots the way out).
	if _move == Move.SIGNATURE:
		return {}
	match _move:
		Move.SLAM:
			return {"position": global_position, "radius": SLAM_RADIUS}
		Move.CLEAVE:
			return {"position": global_position + _charge_dir * CLEAVE_REACH, "radius": CLEAVE_RADIUS}
		Move.SWIPE:
			return {"position": global_position + _charge_dir * (body_radius + SWIPE_REACH * 0.5), "radius": SWIPE_RADIUS}
		Move.BARRAGE:
			# The lobs show their own markers once thrown; until then, warn around the target spot.
			var center: Vector2 = _barrage_spots[0] if not _barrage_spots.is_empty() else global_position
			return {"position": center, "radius": BARRAGE_SPREAD + VOLLEY_RADIUS}
		Move.LINE:
			return {"position": global_position + _charge_dir * _charge_reach * 0.5, "radius": _charge_reach * 0.5 + LINE_WIDTH,
				"dir": _charge_dir}
	return {"position": global_position + _charge_dir * charge_length() * 0.5, "radius": charge_length() * 0.5 + body_radius,
		"dir": _charge_dir}


func _wants_redraw() -> bool:
	return true


func _draw() -> void:
	if ai == AI.TELEGRAPH and Settings.show_telegraphs():
		var k := telegraph_progress()
		if _move == Move.SLAM or _move == Move.CLEAVE:
			var c := Vector2.ZERO if _move == Move.SLAM else _charge_dir * CLEAVE_REACH
			var r := SLAM_RADIUS if _move == Move.SLAM else CLEAVE_RADIUS
			FastDraw.disc(self, c, r, Color(1.0, 0.15, 0.1, 0.12 + 0.2 * k))
			FastDraw.disc(self, c, r * k, Color(1.0, 0.2, 0.1, 0.25))
			FastDraw.ring(self, c, r, Color(1.0, 0.3, 0.2, 0.9), 1.5)
		elif _move == Move.SIGNATURE:
			FastDraw.ring(self, Vector2.ZERO, body_radius + 4.0 + 14.0 * k, Color(definition.color.lightened(0.4), 1.0 - k), 2.0)
		elif _move == Move.SWIPE:
			var a := _charge_dir.angle()
			draw_arc(_charge_dir * body_radius * 0.5, body_radius + SWIPE_REACH, a - 0.9, a + 0.9, 10, Color(1.0, 0.85, 0.7, 0.4 + 0.5 * k), 2.0)
		elif _move == Move.BARRAGE:
			for spot in _barrage_spots:
				var local := spot - global_position
				FastDraw.disc(self, local, VOLLEY_RADIUS * (0.4 + 0.6 * k), Color(1.0, 0.2, 0.1, 0.18))
				FastDraw.ring(self, local, VOLLEY_RADIUS, Color(1.0, 0.35, 0.25, 0.7), 1.0)
		elif _move == Move.LINE:
			var side := _charge_dir.orthogonal() * LINE_WIDTH
			var tip := _charge_dir * _charge_reach
			draw_colored_polygon(PackedVector2Array([side, tip + side, tip - side, -side]), Color(1.0, 0.15, 0.1, 0.12 + 0.25 * k))
			draw_line(Vector2.ZERO, tip * k, Color(1.0, 0.5, 0.4, 0.9), 1.0)
		else:
			var side := _charge_dir.orthogonal() * (body_radius + 2.0)
			var tip := _charge_dir * charge_length()
			draw_colored_polygon(PackedVector2Array([side, tip + side, tip - side, -side]), Color(1.0, 0.15, 0.1, 0.15 + 0.25 * k))
			var fill := _charge_dir * charge_length() * k
			draw_colored_polygon(PackedVector2Array([side, fill + side, fill - side, -side]), Color(1.0, 0.2, 0.1, 0.3))
			draw_polyline(PackedVector2Array([side, tip + side, tip - side, -side, side]), Color(1.0, 0.3, 0.2, 0.9), 1.0)
	if _submerged:
		return
	_draw_shadow(body_radius + 2.0)
	if sprite:
		if phase == 2:
			_draw_steam(-body_radius * 4.6)
		return
	var suit := definition.color
	if ai == AI.TELEGRAPH and int(_state_time * 16.0) % 2 == 0 and Settings.show_telegraphs():
		suit = Color(1.0, 0.3, 0.25)
	suit = _body_color(suit)
	var skin := _body_color(Color("e0b08a") if phase == 1 else Color("e8806a"))
	var crouch := 3.0 if ai == AI.TELEGRAPH and _move == Move.SLAM else 0.0
	draw_rect(Rect2(-9, -8, 7, 8), suit.darkened(0.4))
	draw_rect(Rect2(2, -8, 7, 8), suit.darkened(0.4))
	draw_rect(Rect2(-13, -30 + crouch, 26, 23), suit)
	draw_colored_polygon(PackedVector2Array([Vector2(-5, -30 + crouch), Vector2(5, -30 + crouch), Vector2(0, -20 + crouch)]), _body_color(Color.WHITE))
	draw_colored_polygon(PackedVector2Array([Vector2(-1.5, -28 + crouch), Vector2(1.5, -28 + crouch), Vector2(2, -16 + crouch), Vector2(0, -13 + crouch), Vector2(-2, -16 + crouch)]), _body_color(Color(0.8, 0.1, 0.15)))
	FastDraw.disc(self, Vector2(0, -36 + crouch), 7.0, skin)
	draw_rect(Rect2(-6, -43 + crouch, 12, 3), _body_color(Color("3a2a1e")))
	FastDraw.disc(self, Vector2(facing.x * 3.0 - 2.5, -37 + crouch + facing.y), 1.2, Color.BLACK)
	FastDraw.disc(self, Vector2(facing.x * 3.0 + 2.5, -37 + crouch + facing.y), 1.2, Color.BLACK)
	if phase == 2:
		_draw_steam(-48.0)


## Phase two: steam off the top of the head.
func _draw_steam(top: float) -> void:
	for i in 3:
		var x := -6.0 + i * 6.0
		var y := top - fmod(_state_time * 14.0 + i * 5.0, 10.0)
		draw_line(Vector2(x, y), Vector2(x + 1.5, y - 3.0), Color(1, 1, 1, 0.6), 1.0)
