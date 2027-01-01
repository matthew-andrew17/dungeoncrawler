class_name Boss
extends EnemyBase
## The bosses. Each has ordinary attacks nobody else has (EnemyDefinition.boss_moves, all data in BossMoves):
## planted beats, rushes, volleys and shots; this script plays them, draws their warnings and tells the bots.
## On top of those, every boss has a signature: a multi-stage attack no other boss has (BossSignature,
## EnemyDefinition.signature). It shows a short version of it now and then in phase 1; phase 2 (half
## health) makes it faster on its feet, changes how it looks and opens with the whole routine. Only the Regional
## Manager calls an all-hands meeting, with interns and memos.
## The big moves are telegraphed, like layoffs, and each boss shouts them in its show's voice.
## Every boss also has a quick, light, unannounced swipe for anyone hugging it (not in boss_moves).

## The two things a boss does that aren't in BossMoves.
const SWIPE := &"swipe"
const SIGNATURE := &"signature"
## Per-boss shout per move (show voice). Bosses without an entry stay quiet.
const SHOUTS := {
	&"regional_manager": {&"desk_slam": "PERFORMANCE REVIEW!", &"deadline": "DEADLINE!", &"circle_back": "LET'S CIRCLE BACK!", &"signature": "MINUTES OF THE LAST MEETING!"},
	&"vp_of_synergy": {&"right_sizing": "RIGHT-SIZING!", &"pivot": "PIVOT!", &"action_items": "ACTION ITEMS!", &"signature": "NEXT SLIDE!"},
	&"dock_master": {&"overweight": "OVERWEIGHT!", &"scale_arm": "MIND THE ARM!", &"coming_through": "COMING THROUGH!", &"signature": "FREIGHT IN!"},
	&"gordon_reach_truck": {&"beep": "BEEP. BEEP. BEEP.", &"flat_packs": "SOME ASSEMBLY REQUIRED!", &"forks_up": "FORKS UP!",
		&"signature": "THREE-POINT TURN!"},
	&"lady_hollowmere": {&"show_out": "OUT OF MY HOUSE!", &"return_to_sender": "RETURN TO SENDER!", &"excuse_me": "DO EXCUSE ME!", &"signature": "SIGN ON THE LINE!"},
	&"ossuary_curator": {&"tick_tock": "TICK. TOCK.", &"chime": "BONG!", &"overdue": "YOU ARE OVERDUE!", &"signature": "WIND ME!"},
	&"topiary_dragon": {&"tail_lash": "SWISH!", &"thorn_breath": "SNIP!", &"pounce": "CRASH!", &"signature": "THE HEDGE STIRS!"},
	&"the_gravy": {&"slaps": "SLAP! SLAP!", &"second_helpings": "SECOND HELPINGS!", &"glorp": "GLORP!", &"signature": "GLUG. GLUG."},
	&"the_great_file": {&"drawers": "SEE ATTACHED!", &"enclosed": "PLEASE FIND ENCLOSED!", &"loose_leaves": "LOOSE LEAVES!", &"signature": "RECALL ALL COPIES!"},
	&"clerk_of_records": {&"approved": "APPROVED! APPROVED!", &"denied": "DENIED!", &"citations": "CITED!", &"signature": "STAND IN THE BOX PROVIDED!"},
	&"warden_ashby": {&"stand_there": "STAND WHERE YOU ARE!", &"board_property": "BOARD PROPERTY!", &"loose": "LOOSE!", &"signature": "FETCH THEM!"},
	&"threshing_engine": {&"threshing": "WHUMP! WHUMP!", &"let_off_steam": "HISSSS!", &"bales_out": "BALES OUT!", &"full_steam": "CHUGGA-CHUGGA!", &"signature": "BRINGING IN THE SHEAVES!"},
	&"mr_penstock": {&"mind_the_pipes": "MIND THE PIPES!", &"righty_tighty": "RIGHTY-TIGHTY!", &"hose_down": "HOSE DOWN!", &"signature": "PRESSURE'S UP!"},
	&"the_founder": {&"cut_the_ribbon": "SNIP!", &"step_down": "MIND THE STEP!", &"foundation_stones": "I LAY THIS STONE!", &"pigeons": "COO!", &"signature": "I DECLARE THIS SQUARE OPEN!"},
	&"chair_calloway": {&"motion_carried": "CARRIED!", &"golden_handshake": "THANK YOU FOR YOUR SERVICE!", &"dividend": "YOUR SHARE!", &"any_objections": "ANY OBJECTIONS?",
		&"signature": "NOTICE TO QUIT!"},
}

## A volley of memos after the Regional Manager's desk slam (and his all-hands).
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
## Time a beat that aims late stands marked before it lands.
const BEAT_PLANT := 0.45
const LEAP_HEIGHT := 90.0
## A rush that leaves a trail drops a patch this often (px), this wide.
const TRAIL_EVERY := 22.0
const TRAIL_RADIUS := 15.0
const PATCH_SLOW := 0.4
const RUSH_DAMAGE := 1.0
const SPLINTER_DAMAGE := 0.4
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
## At half health it stops, changes, and everyone gets a moment to look.
const CHANGE_TELEGRAPH := 1.0
const SIGNATURE_FIRST := 7.0
const SIGNATURE_EVERY := 15.0
const SIGNATURE_EVERY_TWO := 9.0
const SIGNATURE_RECOVER := 1.1

var phase: int = 1
## Summoned in phase 2 (set by FloorBuilder), with the floor's depth scaling (x health, y damage).
var minion_def: EnemyDefinition
var minion_scale := Vector2.ONE
## The move it is on: a BossMoves id, SWIPE or SIGNATURE. Its data as of this phase is in _plan.
var _move: StringName = SWIPE
var _plan := {}
var _aim := Vector2.RIGHT
## Beats of the move under way: {from, aim, locked, landed} each (world), landed < 0 until it lands.
var _beats: Array[Dictionary] = []
## Runs of a rush: {from, dir, reach, at, time, locked, hit}, and where the last one stopped.
var _runs: Array[Dictionary] = []
var _run := -1
var _shed := 0
var _trail_from := Vector2.ZERO
## A volley: where the first throws land (picked at the wind-up so the markers are honest), and how many are out.
var _spots: PackedVector2Array = []
var _thrown := 0
var _again := false
var _last_move: StringName = &""
## Half health has just struck: its first routine starts from a longer, louder wind-up.
var _changing := false
## Held from the start, so half health doesn't stop to load it.
var _worn_texture: Texture2D
var _signature: BossSignature = null
var _signature_timer := SIGNATURE_FIRST
var _rooted := false
var _submerged := false
var _swipe_timer := 0.0
var _minions: Array[EnemyBase] = []


func _ready() -> void:
	super()
	add_to_group("bosses")
	if sprite and SpriteMeta.SHEETS.has(worn_sheet()):
		_worn_texture = load(str(SpriteMeta.SHEETS[worn_sheet()].path))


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
	_changing = true
	_signature_timer = 0.0
	stats.add_modifier(Modifier.new(StatBlock.MOVE_SPEED, Modifier.Kind.MORE, PHASE_TWO_SPEED, &"phase"))
	if world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -40), definition.phase_title + "!", Color(1.0, 0.4, 0.3), 12, 1.6))
	_wear_phase()
	EventBus.boss_phase_changed.emit(self, phase)


## Its look from half health on (art/boss_art.py).
func worn_sheet() -> StringName:
	return StringName("%s_2" % definition.sprite)


## Puts the second-phase sheet on: the coat's off, the wire shows, the boiler's alight.
func _wear_phase() -> void:
	if _worn_texture == null:
		return
	sprite.setup(worn_sheet())
	sprite.set_facing(facing)


func _chase(delta: float) -> Vector2:
	var to_target := target.global_position - global_position
	var dist := to_target.length()
	facing = to_target.normalized()
	if _swipe_timer <= 0.0 and dist <= body_radius + SWIPE_REACH:
		_swipe_timer = SWIPE_COOLDOWN
		begin_move(SWIPE)
		return Vector2.ZERO
	# While its routine runs on without it, it only walks and swipes: one thing to read at a time.
	if _live_signature() != null:
		return _steer_to(target.global_position, delta)
	if _attack_cooldown <= 0.0 and _signature_timer <= 0.0 and knows(SIGNATURE):
		begin_move(SIGNATURE)
		return Vector2.ZERO
	if _attack_cooldown <= 0.0:
		var picks := move_candidates(dist, map.has_line_of_sight(global_position, target.global_position, body_radius))
		if not picks.is_empty():
			begin_move(picks[Rng.stream(&"ai").randi() % picks.size()])
			return Vector2.ZERO
	return _steer_to(target.global_position, delta)


## The move it is on.
func move_id() -> StringName:
	return _move


func knows(move: StringName) -> bool:
	if move == SIGNATURE:
		return definition != null and definition.signature != &""
	return definition != null and definition.boss_moves.has(move)


## The moves this boss could start at this distance.
func move_candidates(dist: float, sight: bool) -> Array[StringName]:
	var picks: Array[StringName] = []
	for id in definition.boss_moves:
		if BossMoves.fits(BossMoves.of(id, phase), dist, sight):
			picks.append(id)
	# Not the same one twice running when there's a choice.
	if picks.size() > 1:
		picks.erase(_last_move)
	return picks


## Starts a move's wind-up now (also the scenarios' way in).
func begin_move(move: StringName) -> void:
	_move = move
	_aim = facing
	if move != SWIPE and move != SIGNATURE:
		_last_move = move
	_set_ai(AI.TELEGRAPH)


func _telegraph_duration() -> float:
	if _move == SWIPE:
		return SWIPE_TELEGRAPH
	if _move == SIGNATURE:
		return SIGNATURE_TELEGRAPH if not _changing else CHANGE_TELEGRAPH
	return float(BossMoves.of(_move, phase).tell) * (PHASE_TWO_TELEGRAPH if phase == 2 else 1.0)


func _begin_telegraph() -> void:
	_clear_move()
	if _move == SWIPE:
		return
	_shout()
	if _move == SIGNATURE:
		return
	_plan = BossMoves.of(_move, phase)
	var goal := target.global_position if is_instance_valid(target) else global_position + _aim * 60.0
	_aim = (goal - global_position).normalized() if goal.distance_to(global_position) > 1.0 else facing
	match BossMoves.mode(_plan):
		&"beats":
			for b: Dictionary in _plan.beats:
				_beats.append(_new_mark(b, goal))
			# The hitbox only finds who is near; BossMoves decides who is hit.
			attack_hitbox.position = Vector2.ZERO
			attack_hitbox.set_radius(BossMoves.extent(_plan) + 40.0)
		&"rush":
			var at := 0.0
			for i in int(_plan.rush.get("runs", 1)):
				_runs.append({"at": at, "time": 0.0, "locked": false})
				if i == 0:
					_lock_run(0, goal)
				at += float(_runs[i].time) + float(_plan.rush.get("gap", 0.0))
		&"lobs":
			_spots = _lob_spots(goal)


func _new_mark(beat: Dictionary, goal: Vector2) -> Dictionary:
	var late: bool = beat.get("re_aim", false) or beat.has("creep")
	return {"from": goal if beat.get("on_target", false) else global_position, "aim": _aim, "locked": not late, "landed": -1.0}


func _lob_spots(goal: Vector2) -> PackedVector2Array:
	var lobs: Dictionary = _plan.lobs
	var moving := (target as CharacterBody2D).velocity if target is CharacterBody2D else Vector2.ZERO
	var lead := goal + moving.limit_length(90.0) * (_telegraph_duration() + float(lobs.flight)) * 0.6
	var out := PackedVector2Array()
	for spot in BossMoves.lob_spots(lobs, global_position, goal, lead, Rng.stream(&"ai")):
		if map.layout.is_walkable(map.world_to_cell(spot)):
			out.append(spot)
	return out


## Points a run and measures how far it can go before a wall.
func _lock_run(i: int, goal: Vector2) -> void:
	var rush: Dictionary = _plan.rush
	var run: Dictionary = _runs[i]
	var dir := (goal - global_position).normalized() if goal.distance_to(global_position) > 1.0 else facing
	var most := float(rush.speed) * float(rush.time)
	if i > 0 and rush.get("turn", &"aim") == &"back":
		dir = -(_runs[i - 1].dir as Vector2)
		most = float(_runs[i - 1].reach)
	run.dir = dir
	run.from = global_position
	run.locked = true
	if rush.get("leap", false):
		run.reach = minf(global_position.distance_to(goal), _open_ground(dir, minf(global_position.distance_to(goal), 230.0)))
		run.time = float(rush.time)
	else:
		if rush.has("past"):
			most = minf(most, global_position.distance_to(goal) + float(rush.past))
		run.reach = reach_from(global_position, dir, most)
		run.wall = float(run.reach) < most - 1.0
		run.time = float(run.reach) / maxf(1.0, float(rush.speed))
	_aim = dir
	facing = dir


## How far out along `dir` there is still floor to land on (a leap goes over what's between).
func _open_ground(dir: Vector2, max_dist: float) -> float:
	var d := max_dist
	while d > 0.0 and not map.layout.is_walkable(map.world_to_cell(global_position + dir * d)):
		d -= 8.0
	return maxf(0.0, d)


func _clear_move() -> void:
	_beats.clear()
	_runs.clear()
	_run = -1
	_shed = 0
	_spots = PackedVector2Array()
	_thrown = 0
	_again = false
	_plan = {}
	if sprite:
		sprite.position = Vector2.ZERO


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
	var line: String = SHOUTS.get(definition.id, {}).get(_move, "")
	if line != "":
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -52), line, definition.color.lightened(0.5), 8, 1.0))


func _attack_duration() -> float:
	if _move == SIGNATURE:
		return _signature.duration if _live_signature() != null and _signature.roots_boss else 0.4
	if _move == SWIPE:
		return 0.15
	match BossMoves.mode(_plan):
		&"beats":
			return BossMoves.beats_time(_plan)
		&"rush":
			return _runs_end() + BossMoves.beats_time(_plan)
		&"lobs":
			return float(_plan.lobs.get("gap", 0.0)) * int(_plan.lobs.count) + float(_plan.lobs.get("again", 0.0)) + 0.3
	return float(_plan.shots.get("gap", 0.0)) * int(_plan.shots.count) + 0.3 if _plan.has("shots") else 0.2


## When the last run stops (runs still to be aimed count as their longest).
func _runs_end() -> float:
	var last: Dictionary = _runs[-1]
	return float(last.at) + (float(last.time) if last.locked else float(_plan.rush.time))


func _begin_attack() -> void:
	if _move == SIGNATURE:
		_changing = false
		_start_signature()
		return
	if _move == SWIPE:
		var spec := _make_spec()
		spec.amount *= SWIPE_DAMAGE
		attack_hitbox.position = _aim * (body_radius + SWIPE_REACH * 0.5) + Vector2(0, -6)
		attack_hitbox.set_radius(SWIPE_RADIUS)
		attack_hitbox.activate(spec)
		MobFx.sweep(self, &"blunt", _aim, body_radius + SWIPE_REACH, 0.9, definition.color)


func _attack_update(delta: float) -> Vector2:
	if _move == SIGNATURE:
		return _signature.boss_velocity(delta) if _live_signature() != null and _signature.roots_boss else Vector2.ZERO
	if _move == SWIPE:
		return Vector2.ZERO
	match BossMoves.mode(_plan):
		&"beats":
			return _play_beats(_state_time)
		&"rush":
			return _play_rush()
		&"lobs":
			_play_lobs()
		&"shots":
			_play_shots()
	return Vector2.ZERO


# --- beats ---

func _next_beat() -> int:
	for i in _beats.size():
		if float(_beats[i].landed) < 0.0:
			return i
	return -1


## Plays the beats up to `time` (seconds since the first could land); returns how it walks between them.
func _play_beats(time: float) -> Vector2:
	var list := BossMoves.beats(_plan)
	var next := _next_beat()
	if next < 0:
		return Vector2.ZERO
	var beat: Dictionary = list[next]
	var mark := _beats[next]
	var left := float(beat.at) - time
	if left > 0.0:
		if beat.has("creep"):
			# It never stops walking: the mark goes with it.
			mark.from = global_position
			mark.aim = _aim
			mark.locked = true
			return _aim * float(beat.creep)
		if mark.locked:
			return Vector2.ZERO
		if is_instance_valid(target):
			var to := target.global_position - global_position
			if to.length() > 1.0:
				_aim = to.normalized()
				facing = _aim
			if left > BEAT_PLANT and beat.has("step") and to.length() > float(beat.get("out", 0.0)):
				return _aim * float(beat.step)
		mark.from = target.global_position if beat.get("on_target", false) and is_instance_valid(target) else global_position
		mark.aim = _aim
		mark.locked = left <= BEAT_PLANT
		return Vector2.ZERO
	_land_beat(next, beat)
	return Vector2.ZERO


func _land_beat(index: int, beat: Dictionary) -> void:
	var mark := _beats[index]
	mark.landed = _state_time
	mark.locked = true
	var from: Vector2 = mark.from
	BossFx.land(world, beat.get("look", &""), beat, from, mark.aim, definition.color)
	var spec := _make_spec()
	spec.amount *= float(beat.share)
	spec.knockback *= float(beat.get("shove", 1.0))
	if beat.get("pull", false):
		spec.knockback = 0.0
	attack_hitbox.spec = spec
	for area in attack_hitbox.get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox == null or hurtbox.faction == faction:
			continue
		var body := hurtbox.get_parent() as Node2D
		var at := body.global_position if body else hurtbox.global_position
		if not MeleePattern.hits(beat, mark.aim, at - from) or attack_hitbox._is_covered(hurtbox):
			continue
		if Combat.apply_hit(attack_hitbox, hurtbox) != null and beat.get("pull", false) and body is Actor:
			var gap := maxf(0.0, at.distance_to(global_position) - body_radius - 14.0)
			(body as Actor).apply_knockback((global_position - at).normalized() * sqrt(2.0 * KNOCKBACK_FRICTION * gap))
	if beat.has("pool"):
		_patch(from + (mark.aim as Vector2) * float(beat.get("out", 0.0)), float(beat.r) * 0.8, float(beat.pool))
	for i in int(beat.get("shards", 0)):
		var shard := _make_spec()
		shard.amount *= SPLINTER_DAMAGE
		_shoot((mark.aim as Vector2).rotated(TAU * (i + 0.5) / float(beat.shards)), shard, {"speed": 130.0, "range": 120.0, "style": "shard"})
	if index == 0 and _move == &"desk_slam" and phase == 2:
		volley(VOLLEY_COUNT, VOLLEY_RING)
	if index > 0 or not _runs.is_empty():
		EventBus.enemy_attacked.emit(self)


## A sticky patch on the floor: it slows, and nibbles.
func _patch(at: Vector2, radius: float, seconds: float) -> void:
	var spec := _make_spec()
	spec.amount *= 0.1
	spec.knockback = 0.0
	spec.status = {"slow": definition.pool_slow if definition.pool_slow > 0.0 else PATCH_SLOW, "slow_time": 1.0}
	SkillZone.ground_layer(world).add_child(SkillZone.new().setup(Faction.ENEMY, at, PackedVector2Array(), radius, seconds, 0.6, spec,
		definition.color.darkened(0.1 if definition.creature_type == &"ooze" else 0.3)))


# --- rushes ---

func _play_rush() -> Vector2:
	var rush: Dictionary = _plan.rush
	if _run >= 0 and _state_time >= float(_runs[_run].at) + float(_runs[_run].time) and not _runs[_run].get("done", false):
		_runs[_run].done = true
		attack_hitbox.deactivate()
		if sprite:
			sprite.position = Vector2.ZERO
		if _run + 1 < _runs.size():
			_runs[_run + 1].at = _state_time + float(rush.get("gap", 0.0))
		if rush.get("leap", false):
			_land_leap()
		elif _runs[_run].get("wall", false):
			GameFeel.shake(3.0)
			if rush.has("daze"):
				_see_stars(float(rush.daze))
				return Vector2.ZERO
	if _run + 1 < _runs.size():
		var next := _runs[_run + 1]
		var left := float(next.at) - _state_time
		if _run < 0 or bool(_runs[_run].get("done", false)):
			if left > BEAT_PLANT * 0.8:
				return Vector2.ZERO
			if not next.locked:
				_lock_run(_run + 1, target.global_position if is_instance_valid(target) else global_position + facing * 60.0)
			if left <= 0.0:
				_start_run(_run + 1)
	if _run >= 0 and not _runs[_run].get("done", false):
		return _run_velocity(_runs[_run])
	# Stopped for good: what it does on arrival. (A leap brings its landing with it.)
	if _run == _runs.size() - 1 and _plan.has("then") and not rush.get("leap", false):
		if _beats.is_empty():
			for b: Dictionary in _plan.then:
				_beats.append(_new_mark(b, global_position))
			attack_hitbox.position = Vector2.ZERO
			attack_hitbox.set_radius(BossMoves.extent(_plan) + 40.0)
		return _play_beats(_state_time - _runs_end())
	return Vector2.ZERO


func _start_run(i: int) -> void:
	_run = i
	_runs[i].at = _state_time
	_trail_from = global_position
	facing = _runs[i].dir
	if i > 0:
		EventBus.enemy_attacked.emit(self)
	if _plan.rush.get("ghost", false) or _plan.rush.get("leap", false):
		if _plan.rush.get("leap", false):
			attack_hitbox.position = Vector2.ZERO
			attack_hitbox.set_radius(BossMoves.extent(_plan) + 40.0)
		return
	var spec := _make_spec()
	spec.amount *= RUSH_DAMAGE if _runs.size() == 1 else 0.75
	attack_hitbox.position = Vector2(0, -8)
	attack_hitbox.set_radius(body_radius + 4.0)
	attack_hitbox.activate(spec)


func _run_velocity(run: Dictionary) -> Vector2:
	var rush: Dictionary = _plan.rush
	var dir: Vector2 = run.dir
	var k := clampf((_state_time - float(run.at)) / maxf(0.01, float(run.time)), 0.0, 1.0)
	if rush.get("leap", false):
		if sprite:
			sprite.position = Vector2(0, -LEAP_HEIGHT * 4.0 * k * (1.0 - k))
		return dir * float(run.reach) / maxf(0.01, float(run.time))
	if rush.has("trail") and global_position.distance_to(_trail_from) >= TRAIL_EVERY:
		_trail_from = global_position
		_patch(global_position, TRAIL_RADIUS, float(rush.trail))
	if rush.has("shed") and _shed < int(rush.shed) and k >= (_shed + 1.0) / (int(rush.shed) + 1.0):
		# Something falls off the side, and then lands.
		var side := dir.orthogonal() * (34.0 if _shed % 2 == 0 else -34.0)
		_shed += 1
		_lob(global_position + side, 0.65, 16.0, 0.5, &"straw", 0.0)
	return dir * float(rush.speed) * (lerpf(0.25, 1.75, k) if rush.get("accel", false) else 1.0)


func _land_leap() -> void:
	var beat: Dictionary = (_plan.then as Array)[0]
	_beats.assign([{"from": global_position, "aim": facing, "locked": true, "landed": -1.0}])
	_land_beat(0, beat)


## Ran into the wall: a moment for everyone to hit it back.
func _see_stars(seconds: float) -> void:
	world.add_child(FloatingText.new().setup(global_position + Vector2(0, -52), "DAZED", Color(1.0, 0.95, 0.5), 10, 1.0))
	_attack_cooldown = _cooldown_after_attack()
	apply_status({"stun_time": seconds / BOSS_STUN_SCALE}, self)


# --- volleys and shots ---

func _play_lobs() -> void:
	var lobs: Dictionary = _plan.lobs
	var gap := float(lobs.get("gap", 0.0))
	var follow: bool = lobs.at == &"follow"
	var total := int(lobs.count) if follow else _spots.size()
	while _thrown < total and _state_time >= gap * _thrown:
		if follow and is_instance_valid(target):
			facing = (target.global_position - global_position).normalized()
		_lob(target.global_position if follow and is_instance_valid(target) else _spots[mini(_thrown, _spots.size() - 1)],
			float(lobs.flight), float(lobs.r), float(lobs.share), lobs.get("thing", &""), float(lobs.get("pool", 0.0)))
		_thrown += 1
	if lobs.has("again") and not _again and _thrown >= total and _state_time >= gap * total + float(lobs.again):
		_again = true
		var middle := _spots[0] if not _spots.is_empty() else global_position
		for spot in BossMoves.second_wave(lobs, global_position, middle, _spots):
			if map.layout.is_walkable(map.world_to_cell(spot)):
				_lob(spot, float(lobs.flight), float(lobs.r), float(lobs.share), lobs.get("thing", &""), 0.0)
		EventBus.enemy_attacked.emit(self)


func _lob(spot: Vector2, flight: float, radius: float, share: float, thing: StringName, pool: float) -> void:
	var spec := _make_spec()
	spec.amount *= share
	var lob := LobbedProjectile.new().setup(Faction.ENEMY, global_position + Vector2(0, -24), spot, flight, radius, spec,
		definition.color.lightened(0.3))
	lob.thing = thing
	if pool > 0.0:
		var sticky := _make_spec()
		sticky.amount *= 0.1
		sticky.knockback = 0.0
		sticky.status = {"slow": PATCH_SLOW, "slow_time": 1.0}
		lob.puddle_time = pool
		lob.puddle_tick = 0.6
		lob.puddle_spec = sticky
	world.add_child(lob)


func _play_shots() -> void:
	var shots: Dictionary = _plan.shots
	var count := int(shots.count)
	var gap := float(shots.get("gap", 0.0))
	while _thrown < count and _state_time >= gap * _thrown:
		var fan := float(shots.get("fan", 0.0))
		var dir := _aim
		if fan >= TAU - 0.01:
			dir = _aim.rotated(TAU * _thrown / count)
		elif count > 1 and fan > 0.0:
			dir = _aim.rotated(fan * (float(_thrown) / (count - 1) - 0.5))
		elif gap > 0.0 and is_instance_valid(target):
			dir = (target.global_position - global_position).normalized()
			facing = dir
		var spec := _make_spec()
		spec.amount *= float(shots.share)
		var params := {"speed": shots.speed, "range": shots.range, "radius": shots.r, "style": shots.get("style", "bolt"), "thing": shots.get("thing", ""),
			"returns": shots.get("returns", false), "bounces": shots.get("bounces", 0), "weave": float(shots.get("weave", 0.0)) * (1.0 if _thrown % 2 == 0 else -1.0)}
		world.add_child(SkillProjectile.new().setup(Faction.ENEMY, global_position + dir * body_radius * 0.6, dir, spec, params, definition.color.lightened(0.3)))
		_thrown += 1


func _recover_duration() -> float:
	if _move == SIGNATURE:
		return SIGNATURE_RECOVER if _rooted else SWIPE_RECOVER
	return SWIPE_RECOVER if _move == SWIPE else super()


## A swipe doesn't hold back the big moves.
func _cooldown_after_attack() -> float:
	return _attack_cooldown if _move == SWIPE else super()


func _end_attack() -> void:
	super()
	_clear_move()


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
	_clear_move()


func _on_died() -> void:
	_end_signature()
	super()


## A boss's share of the ordinary wind-up glow.
const GLOW := 0.6


## The routine is one long attack: the sprite holds its wind-up pose instead of one slow-motion swing.
func _update_sprite(delta: float) -> void:
	if ai == AI.ATTACK and _move == SIGNATURE:
		sprite.set_facing(facing)
		sprite.play(_pose(&"windup"))
		sprite.advance(delta * 0.6)
		sprite.set_flash(1.0 if _flash > 0.0 else 0.0)
		sprite.show_status(self)
		return
	super(delta)
	# The floor says where; the boss only glows softly as it winds up, so its pose still reads.
	var heat := _heat()
	if heat > 0:
		sprite.set_tint(HEAT_TINTS[heat], HEAT_AMOUNTS[heat] * GLOW)


func _show_windup(delta: float) -> void:
	sprite.play(_pose(&"windup"))
	sprite.advance(delta)


## The sheet's own pose for this move (`windup_slam`, `attack_throw`...), or the plain one.
func _pose(anim: StringName) -> StringName:
	var pose := StringName("%s_%s" % [anim, _plan.get("pose", "slam")]) if not _plan.is_empty() else anim
	return pose if sprite.has_anim(pose) else anim


## Each beat is a swing of its own: up between them, down as they land.
func _show_attack(delta: float) -> void:
	var swing := _pose(&"attack")
	if _move == SWIPE or _plan.is_empty():
		sprite.show_progress(swing, _state_time / maxf(0.01, _attack_duration()))
		return
	if not _beats.is_empty():
		var last := -1.0
		for mark in _beats:
			last = maxf(last, float(mark.landed))
		if last >= 0.0 and _state_time - last < 0.2:
			sprite.show_progress(swing, (_state_time - last) / 0.2)
			return
		if _next_beat() >= 0:
			sprite.play(_pose(&"windup"))
			sprite.advance(delta)
			return
	elif _run >= 0 and _runs[_run].get("done", false) or (_run < 0 and not _runs.is_empty()):
		sprite.play(_pose(&"windup"))
		sprite.advance(delta)
		return
	var part: Dictionary = _plan.get("lobs", _plan.get("shots", {}))
	var gap := float(part.get("gap", 0.0))
	if gap > 0.15:
		sprite.show_progress(swing, fmod(_state_time, gap) / gap)
		return
	sprite.show_progress(swing, clampf(_state_time / 0.2, 0.0, 1.0))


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


## Still about to hurt someone: winding up, or between the beats and runs of a move.
func is_telegraphing() -> bool:
	return super() or (ai == AI.ATTACK and _move != SIGNATURE and _move != SWIPE and (_next_beat() >= 0 or _pending_run() != null))


func telegraph_progress() -> float:
	if ai != AI.ATTACK or _move == SIGNATURE or _move == SWIPE:
		return super()
	var next := _next_beat()
	if next >= 0:
		var from := _runs_end() if not _runs.is_empty() else 0.0
		return clampf(1.0 - (float(BossMoves.beats(_plan)[next].at) + from - _state_time) / 0.5, 0.0, 1.0)
	return 0.8


## Whether someone standing at `p` in `ahead` seconds is caught by the move under way (its beats and runs; what it
## throws marks its own landing). Beats it hasn't aimed yet count as aimed from here.
func hits_at(p: Vector2, ahead: float) -> bool:
	if _plan.is_empty() or not ai in [AI.TELEGRAPH, AI.ATTACK]:
		return false
	var now := (_state_time - _wind_up if ai == AI.TELEGRAPH else _state_time) + ahead
	var start := _runs_end() if not _runs.is_empty() else 0.0
	var list := BossMoves.beats(_plan)
	for i in _beats.size():
		var due := start + float(list[i].at)
		if float(_beats[i].landed) < 0.0 and now > due - 0.06 and now < due + 0.08 \
				and MeleePattern.hits(list[i], _beats[i].aim, p - (_beats[i].from as Vector2)):
			return true
	for run in _runs:
		if not run.locked or run.get("done", false) or now < float(run.at) or now > float(run.at) + float(run.time) + 0.05:
			continue
		var from: Vector2 = run.from
		var stop := from + (run.dir as Vector2) * float(run.reach)
		if _plan.rush.get("leap", false):
			if now > float(run.at) + float(run.time) - 0.06 and p.distance_to(stop) < float(_plan.then[0].r) + MeleePattern.FEET:
				return true
		elif not _plan.rush.get("ghost", false) and p.distance_to(Geometry2D.get_closest_point_to_segment(p, from, stop)) < body_radius + 12.0:
			return true
	return false


## True when `escape` covers the move under way (beats and runs), so its danger zone adds nothing.
func reads_itself() -> bool:
	return not _beats.is_empty() or not _runs.is_empty()


## The bots' way out of the move under way: see DodgeSense.
func escape(from: Vector2, speed: float) -> Dictionary:
	if _plan.is_empty() or (_beats.is_empty() and _runs.is_empty()):
		return {}
	return DodgeSense.way_out(from, maxf(speed, 1.0), 1.1, hits_at,
		func(p: Vector2) -> bool: return map.layout.is_walkable(map.world_to_cell(p)) and map.has_line_of_sight(from, p, 5.0))


## The run under way, or the one it has just aimed.
func _pending_run() -> Variant:
	for run in _runs:
		if run.locked and not run.get("done", false):
			return run
	return null


## Pending attack area for bots and UI. Lanes carry a direction (dodge sideways).
func danger_zone() -> Dictionary:
	# A signature marks its own ground (BossSignature.escape tells the bots the way out).
	if _move == SIGNATURE:
		return {}
	if _move == SWIPE:
		return {"position": global_position + _aim * (body_radius + SWIPE_REACH * 0.5), "radius": SWIPE_RADIUS}
	var next := _next_beat()
	if next >= 0:
		var mark := _beats[next]
		var from: Vector2 = mark.from
		var toward := target.global_position - from if is_instance_valid(target) else mark.aim as Vector2
		var zone := MeleePattern.zone(BossMoves.beats(_plan)[next], mark.aim, toward)
		zone.position = from + (zone.position as Vector2)
		return zone
	var run: Variant = _pending_run()
	if run != null:
		var from: Vector2 = run.from
		if _plan.rush.get("leap", false):
			return {"position": from + (run.dir as Vector2) * float(run.reach), "radius": float(_plan.then[0].r) + 4.0}
		if _plan.rush.get("ghost", false):
			return {}
		var length := float(run.reach) + body_radius
		return {"position": from + (run.dir as Vector2) * length * 0.5, "radius": length * 0.5 + body_radius, "dir": run.dir}
	if _plan.has("lobs") and not _spots.is_empty():
		# The lobs show their own markers once thrown; until then, warn around the target spot.
		return {"position": _spots[0], "radius": float(_plan.lobs.get("spread", 0.0)) * 0.6 + float(_plan.lobs.r)}
	if _plan.has("shots") and float(_plan.shots.get("fan", 0.0)) < 0.3:
		var length := minf(float(_plan.shots.range), 230.0)
		return {"position": global_position + _aim * length * 0.5, "radius": length * 0.5, "dir": _aim}
	return {}


func _wants_redraw() -> bool:
	return true


const WARN := Color(1.0, 0.15, 0.1)
const WARN_EDGE := Color(1.0, 0.3, 0.2)

func _draw_warning() -> void:
	if ai != AI.TELEGRAPH and ai != AI.ATTACK:
		return
	var k := telegraph_progress() if ai == AI.TELEGRAPH else 1.0
	if ai == AI.TELEGRAPH and _move == SIGNATURE:
		FastDraw.ring(self, Vector2.ZERO, body_radius + 4.0 + 14.0 * k, Color(definition.color.lightened(0.4), 1.0 - k), 2.0)
		return
	if ai == AI.TELEGRAPH and _move == SWIPE:
		var a := _aim.angle()
		draw_arc(_aim * body_radius * 0.5, body_radius + SWIPE_REACH, a - 0.9, a + 0.9, 10, Color(1.0, 0.85, 0.7, 0.4 + 0.5 * k), 2.0)
		return
	if _plan.is_empty():
		return
	_draw_beats()
	for i in _runs.size():
		var run := _runs[i]
		if run.locked and not run.get("done", false):
			_draw_run(run, k if i == 0 else clampf(1.0 - (float(run.at) - _state_time) / (BEAT_PLANT * 0.8), 0.0, 1.0))
	if ai == AI.TELEGRAPH and _plan.has("lobs"):
		for spot in _spots:
			if _plan.lobs.at != &"follow" or spot == _spots[0]:
				var local := spot - global_position
				FastDraw.disc(self, local, float(_plan.lobs.r) * (0.4 + 0.6 * k), Color(WARN, 0.18))
				FastDraw.ring(self, local, float(_plan.lobs.r), Color(WARN_EDGE, 0.7), 1.0)
	if ai == AI.TELEGRAPH and _plan.has("shots"):
		_draw_aim(k)


## Every beat still to come, filling up to the moment it lands; the later ones dimmer.
func _draw_beats() -> void:
	var list := BossMoves.beats(_plan)
	var now := _state_time - _wind_up if ai == AI.TELEGRAPH else _state_time
	if not _runs.is_empty() and not _beats.is_empty():
		now -= _runs_end()
	var next := _next_beat()
	for i in _beats.size():
		var mark := _beats[i]
		if float(mark.landed) >= 0.0 or not mark.locked:
			continue
		var beat: Dictionary = list[i]
		var from: Vector2 = (mark.from as Vector2) - global_position
		var lead := BEAT_PLANT if beat.get("re_aim", false) else _wind_up + float(beat.at)
		var p := clampf(1.0 - (float(beat.at) - now) / maxf(lead, 0.01), 0.0, 1.0)
		var dim := 1.0 if i == next else 0.45
		if beat.kind == &"disc":
			for angle: float in beat.angles:
				var at := from + (mark.aim as Vector2).rotated(angle) * float(beat.get("out", 0.0))
				FastDraw.disc(self, at, float(beat.r), Color(WARN, (0.1 + 0.2 * p) * dim))
				FastDraw.disc(self, at, float(beat.r) * p, Color(WARN, 0.24 * dim))
				FastDraw.ring(self, at, float(beat.r), Color(WARN_EDGE, 0.9 * dim), 1.5)
			continue
		if beat.kind == &"ring":
			var mid := (float(beat.r0) + float(beat.r)) * 0.5
			draw_arc(from, mid, 0.0, TAU, 40, Color(WARN, (0.1 + 0.3 * p) * dim), float(beat.r) - float(beat.r0))
			FastDraw.ring(self, from, float(beat.r), Color(WARN_EDGE, 0.9 * dim), 1.0)
			FastDraw.ring(self, from, float(beat.r0), Color(WARN_EDGE, 0.9 * dim), 1.0)
			continue
		draw_set_transform(from)
		for poly in MeleePattern.outlines(beat, mark.aim):
			draw_colored_polygon(poly, Color(WARN, (0.1 + 0.32 * p) * dim))
			poly.append(poly[0])
			draw_polyline(poly, Color(WARN_EDGE, 0.9 * dim), 1.0)
		draw_set_transform(Vector2.ZERO)


func _draw_run(run: Dictionary, k: float) -> void:
	var from: Vector2 = (run.from as Vector2) - global_position
	var dir: Vector2 = run.dir
	if _plan.rush.get("leap", false):
		var at := from + dir * float(run.reach)
		var r := float(_plan.then[0].r)
		if ai == AI.ATTACK:
			k = clampf((_state_time - float(run.at)) / float(run.time), 0.0, 1.0)
		FastDraw.disc(self, at, r, Color(WARN, 0.12 + 0.2 * k))
		# Its shadow, coming down.
		FastDraw.disc(self, at, r * lerpf(0.95, 0.4, k), Color(0.02, 0.02, 0.04, 0.3))
		FastDraw.ring(self, at, r, Color(WARN_EDGE, 0.9), 1.5)
		return
	var length := float(run.reach) + body_radius
	var side := dir.orthogonal() * (body_radius + 2.0)
	var tip := dir * length
	if _plan.rush.get("ghost", false):
		# Nothing on the way hurts: only the way it's going is shown.
		for i in int(length / 14.0):
			var p := from + dir * (i * 14.0 + 8.0)
			draw_polyline(PackedVector2Array([p - dir * 4.0 + side * 0.35, p, p - dir * 4.0 - side * 0.35]), Color(0.95, 0.8, 0.9, 0.8 * k), 1.0)
		return
	draw_set_transform(from)
	draw_colored_polygon(PackedVector2Array([side, tip + side, tip - side, -side]), Color(WARN, 0.15 + 0.25 * k))
	if ai == AI.TELEGRAPH or float(run.at) > _state_time:
		var fill := dir * length * maxf(k, 0.02)
		draw_colored_polygon(PackedVector2Array([side, fill + side, fill - side, -side]), Color(WARN, 0.3))
	draw_polyline(PackedVector2Array([side, tip + side, tip - side, -side, side]), Color(WARN_EDGE, 0.9), 1.0)
	draw_set_transform(Vector2.ZERO)


## Where the shots will go: a line for each (or the arc they sweep).
func _draw_aim(k: float) -> void:
	var shots: Dictionary = _plan.shots
	var count := int(shots.count)
	var fan := float(shots.get("fan", 0.0))
	var length := minf(float(shots.range), 230.0)
	var lines := count if fan > 0.0 else 1
	for i in lines:
		var turn := TAU * i / count if fan >= TAU - 0.01 else (fan * (float(i) / maxi(1, count - 1) - 0.5) if count > 1 else 0.0)
		var dir := _aim.rotated(turn)
		var side := dir.orthogonal() * maxf(1.5, float(shots.r) * 0.8)
		var tip := dir * minf(length, 60.0 if fan >= TAU - 0.01 else length)
		draw_colored_polygon(PackedVector2Array([side, tip + side * 0.6, tip - side * 0.6, -side]), Color(WARN, 0.1 + 0.2 * k))
		draw_line(dir * body_radius, dir * body_radius + (tip - dir * body_radius) * k, Color(1.0, 0.5, 0.4, 0.8), 1.0)


func _draw() -> void:
	if Settings.show_telegraphs():
		_draw_warning()
	if _submerged:
		return
	_draw_shadow(body_radius + 2.0)
	if sprite:
		return
	var suit := definition.color
	if ai == AI.TELEGRAPH and int(_state_time * 16.0) % 2 == 0 and Settings.show_telegraphs():
		suit = Color(1.0, 0.3, 0.25)
	suit = _body_color(suit)
	var skin := _body_color(Color("e0b08a") if phase == 1 else Color("e8806a"))
	var crouch := 3.0 if ai == AI.TELEGRAPH else 0.0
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
