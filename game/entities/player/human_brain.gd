class_name HumanBrain
extends BotBrain
## A bot held to what a person can do, for balance playtests (`--human[=casual|regular|expert]`,
## `dev.gd -- playtest`). It only knows what the fog has shown it, takes a moment to react to an attack and
## sometimes misses it (less often once it has met that attack a few times), aims a little off, backs away when
## hurt, looks for healing, explores, and does its shopping, box opening and gear changes between fights.
## The smoke suites keep the plain BotBrain, so their seeds play as before.

## What sets one kind of player apart. react: seconds before an attack registers (and its spread); miss: chance
## an unfamiliar attack never does; aim_error: radians off, one standard deviation; drink_at: health share that
## makes them reach for a potion; fumble: seconds between wanting one and drinking it; retreat_at: health share
## where they back off; explores: share of the floor seen before they head for the exit.
const SKILLS := {
	&"casual": {"react": 0.42, "spread": 0.10, "miss": 0.40, "aim_error": 0.16, "drink_at": 0.35, "fumble": 0.8,
		"retreat_at": 0.25, "explores": 0.8, "skill_gap": 1.6},
	&"regular": {"react": 0.30, "spread": 0.07, "miss": 0.22, "aim_error": 0.09, "drink_at": 0.42, "fumble": 0.45,
		"retreat_at": 0.35, "explores": 0.85, "skill_gap": 0.9},
	&"expert": {"react": 0.21, "spread": 0.04, "miss": 0.08, "aim_error": 0.04, "drink_at": 0.45, "fumble": 0.25,
		"retreat_at": 0.4, "explores": 0.9, "skill_gap": 0.55},
}
const DEFAULT_SKILL := &"regular"
## Each time an attacker has been met, the chance of missing its tell shrinks by this factor, down to a floor.
const FAMILIARITY := 0.93
const FAMILIAR_FLOOR := 0.35
## A tell that hasn't threatened for this long is over; the next one is read afresh.
const TELL_FORGET := 0.25
## A missed attack that is still there after this long gets a second look (standing hazards).
const SECOND_LOOK := 0.8
## Seconds a shot is off when they step out of its line, and when they dodge. One that follows is let come closer: it
## would only turn after them.
const SHOT_STEP := 1.1
const SHOT_DODGE := 0.24
const SEEKER_STEP := 0.8
const SEEKER_DODGE := 0.55
## How far from a shot's line is clear of it, and how far round one that follows can still turn.
const SHOT_CLEAR := 11.0
const SEEKER_CONE := 1.3
const RETREAT_TIME := 1.6
const RETREAT_REST := 3.0
const FIGHT_RADIUS := 170.0
const HEALTH_SEEK := 260.0
## Seconds it keeps after an orb or bottle it set out for, however the way there winds.
const KEEP_AFTER := 30.0
## Healing bottles they like to leave the Green Room with, before the gold goes on gear.
const HEALING_STOCK := 4
const CRATE_SEEK := 70.0
const CHEST_SEEK := 220.0
const CHORE_GAP := 0.6
const EXPLORE_INTERVAL := 0.8
## Unseen floor cells around an edge of the known map that make it worth a walk.
const FRONTIER_WORTH := 3
const STUCK_TIME := 2.5
## Seconds of being turned back by a sweeping hazard before it runs past, how fast that wears off, and the run.
const PATIENCE := 3.0
const PATIENCE_BACK := 0.2
const RUN_PAST_TIME := 2.0
const STUCK_DISTANCE := 10.0
## How long it goes after one enemy without getting to it before trying something else.
const QUARRY_TIME := 9.0
## An enemy that is this close gets dealt with, whoever it was after.
const TOO_CLOSE := 110.0
## How far off a quest's route an enemy seen earlier is worth going back for.
const DETOUR := 320.0
const NOWHERE := Vector2.INF
## Seconds left on the strike clock that send them straight for a known exit.
const HURRY_AT := 40.0
## Gold in hand, as a multiple of the price, before they'd order a crate or pay for new stock.
const CRATE_SPARE := 1.5
const RESTOCK_SPARE := 5

## Times each kind of attacker has been met this run (kept across floors: every floor makes a new brain).
static var met := {}

var skill: StringName = DEFAULT_SKILL
## Tells read, missed: PlaytestLog reports them.
var tells := 0
var tells_missed := 0
var _p: Dictionary = SKILLS[DEFAULT_SKILL]
var _now := 0.0
## instance id -> {at: when it registers, missed, last: last time it threatened, until: second look}
var _tells := {}
## Enemies seen: instance id -> last known position.
var _sightings := {}
## The enemy it has made up its mind about (instance id, 0 = none), how much longer it keeps at that, and the
## ones it gave up on until they come for it.
var _quarry := 0
var _quarry_left := 0.0
var _given_up := {}
var _aim_off := 0.0
var _aim_wander := 0.0
var _drink_in := -1.0
var _retreat_left := 0.0
var _retreat_rest := 0.0
var _strafe := 1.0
var _strafe_left := 0.0
var _chore_left := 0.0
var _chore_now := false
var _explore_goal := NOWHERE
var _explore_left := 0.0
var _explore_dull := {}
var _explored := 0.0
var _shopped := false
var _stuck_at := Vector2.ZERO
var _stuck_for := 0.0
## Seconds spent backing away from a sweeping hazard, and how long is left of running past it.
var _held_up := 0.0
## The orb or bottle it set out for (instance id): the walk there may start by going away from it.
var _after := 0
var _after_since := 0.0
## The ones it gave up on.
var _dull_pickups := {}
var _run_past := 0.0
var _unstick := 0.0
var _unstick_dir := Vector2.ZERO
var _smashing: Node2D = null
var _smash_left := 0.0
var _smash_done := {}


func setup(p_skill: StringName, p_seed: int) -> HumanBrain:
	skill = p_skill if SKILLS.has(p_skill) else DEFAULT_SKILL
	_p = SKILLS[skill]
	_rng.seed = p_seed
	return self


func think(me: Node2D, delta: float, out: Dictionary) -> void:
	var player := me as PlayerCharacter
	if player == null:
		return
	_now += delta
	if not player.is_alive():
		_drink_in = -1.0
		super.think(me, delta, out)
		return
	_look_around(player)
	_drink(player, delta, out)
	var blue := _column_of(player, Potions.MANA)
	if blue >= 0 and player.mana.ratio() < MANA_POTION_AT and player.pouring_mana() <= 0.0 and _uses_mana(player):
		out[String(Keybinds.BELT[blue])] = true
	_plan(player, delta, out)
	_shake_loose(player, delta, out)


func _plan(player: PlayerCharacter, delta: float, out: Dictionary) -> void:
	var danger := _find_danger(player) if avoids_danger else {}
	if _lose_patience(danger, delta):
		danger = {}
	if not danger.is_empty():
		_step_out(player, danger, out)
		return
	var mate := _downed_mate(player)
	if mate:
		var gap := player.global_position.distance_to(mate.global_position)
		out.move = _move_toward(player, mate.global_position, delta) if gap > PlayerCharacter.REVIVE_RADIUS * 0.5 else Vector2.ZERO
		return
	var enemy := _choose_enemy(player, delta)
	if enemy:
		_smashing = null
		_fight(player, enemy, delta, out)
		return
	_between_fights(player, delta, out)


## In a lane too narrow to go round, a sweeping hazard would turn it back for ever: after a while a person
## runs for it and takes the bump if it comes.
func _lose_patience(danger: Dictionary, delta: float) -> bool:
	if _run_past > 0.0:
		_run_past -= delta
		return bool(danger.get("sweeps", false))
	if danger.get("sweeps", false):
		_held_up += delta
	else:
		_held_up = maxf(0.0, _held_up - delta * PATIENCE_BACK)
	if _held_up >= PATIENCE:
		_held_up = 0.0
		_run_past = RUN_PAST_TIME
	return false


func _step_out(player: PlayerCharacter, danger: Dictionary, out: Dictionary) -> void:
	var way: Vector2
	if danger.has("move"):
		way = danger.move
	else:
		way = player.global_position - (danger.position as Vector2)
		if way.length_squared() < 0.01:
			way = Vector2.RIGHT.rotated(_rng.randf() * TAU)
		if danger.has("dir"):
			var side: Vector2 = (danger.dir as Vector2).orthogonal()
			way = side * (1.0 if way.dot(side) >= 0.0 else -1.0)
	out.move = way.normalized()
	out.dodge = bool(danger.urgent) and player.can_dodge()


# --- What it knows ---

## Remembers where enemies in sight are, and forgets one it went to look for that isn't there any more.
func _look_around(player: PlayerCharacter) -> void:
	var gone := _sightings.duplicate()
	for node in player.get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e == null or not e.is_alive():
			continue
		var id := e.get_instance_id()
		gone.erase(id)
		if in_sight(e):
			_sightings[id] = e.global_position
		elif _sightings.has(id) and player.global_position.distance_to(_sightings[id]) < 28.0:
			_sightings.erase(id)
	for id: int in gone:
		_sightings.erase(id)


static func in_sight(e: EnemyBase) -> bool:
	return e.fog_visibility > 0.5


## The nearest enemy in sight. Never the ones the fog hides, unlike the smoke-test bot.
func _nearest_enemy(player: PlayerCharacter) -> EnemyBase:
	var reach := _reach_before_boss(player)
	var map := _map(player)
	var best: EnemyBase = null
	var best_d := INF
	for node in player.get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e == null or not e.is_alive() or not in_sight(e) or BossArena.held_shut(player.get_tree(), e.global_position):
			continue
		if map and not reach.is_empty() and not reach.has(map.layout.nearest_walkable(map.world_to_cell(e.global_position))):
			continue
		var d := player.global_position.distance_to(e.global_position)
		# People finish what they started: a wounded enemy looks closer than it is.
		d *= 0.6 + 0.4 * float(e.health.current) / float(maxi(1, e.health.max_health))
		if d < best_d:
			best_d = d
			best = e
	return best


## Sticks with one enemy instead of turning round for every other one that peeks past a corner. Null when the one
## it is after is out of sight and nothing in sight is close or coming.
func _choose_enemy(player: PlayerCharacter, delta: float) -> EnemyBase:
	var near := _nearest_enemy(player)
	var chosen := instance_from_id(_quarry) as EnemyBase if _quarry != 0 and is_instance_id_valid(_quarry) else null
	if chosen == null or not _sightings.has(_quarry) or not chosen.is_alive():
		_quarry = 0
	elif near == null or near == chosen or (player.global_position.distance_to(near.global_position) > TOO_CLOSE and near.target == null):
		if not in_sight(chosen) or player.global_position.distance_to(chosen.global_position) > TOO_CLOSE:
			_quarry_left -= delta
		if _quarry_left > 0.0:
			return chosen if in_sight(chosen) else null
		_given_up[_quarry] = true
		_quarry = 0
	if near and (near.target != null or not _given_up.has(near.get_instance_id())):
		_pursue(near.get_instance_id())
		return near
	return null


func _pursue(id: int) -> void:
	if id != _quarry:
		_quarry = id
		_quarry_left = QUARRY_TIME


## What the plain bot looks out for, and then what is in the air: it used to walk into every straight or homing shot, so
## the Marsh Wisp's lights did half of all damage in its reports (2026-12-30).
func _find_danger(player: PlayerCharacter) -> Dictionary:
	var danger := super._find_danger(player)
	if not danger.is_empty():
		return danger
	var soonest := INF
	for node in player.get_tree().get_nodes_in_group(SkillProjectile.ENEMY_SHOTS):
		var shot := node as SkillProjectile
		var follows := shot.homing > 0.0
		var due := shot_due(player.global_position - shot.global_position, shot.direction, shot.speed, shot.radius, follows)
		# It is seen when it is thrown, not when it is time to move: by then it would be too late to react.
		if due < INF and _reads(shot) and due < soonest and due < (SEEKER_STEP if follows else SHOT_STEP):
			soonest = due
			danger = {"position": shot.global_position, "dir": shot.direction, "urgent": due < (SEEKER_DODGE if follows else SHOT_DODGE)}
	return danger


## Seconds until a shot is on you (`to_you` from it), or INF when it will miss.
static func shot_due(to_you: Vector2, direction: Vector2, speed: float, radius: float, follows: bool) -> float:
	var ahead := to_you.dot(direction)
	if ahead <= 0.0:
		return INF
	if follows:
		return to_you.length() / maxf(1.0, speed) if absf(direction.angle_to(to_you)) < SEEKER_CONE else INF
	return ahead / maxf(1.0, speed) if absf(to_you.cross(direction)) <= radius + SHOT_CLEAR else INF


## An attack registers `react` seconds after it starts to threaten, or not at all.
func _reads(threat: Node) -> bool:
	var id := threat.get_instance_id()
	var tell: Dictionary = _tells.get(id, {})
	if tell.is_empty() or _now - float(tell.last) > TELL_FORGET or (tell.missed and _now >= float(tell.until)):
		var kind := _kind_of(threat)
		var seen := int(met.get(kind, 0))
		met[kind] = seen + 1
		tell = {"at": _now + maxf(0.12, _rng.randfn(_p.react, _p.spread)), "until": _now + SECOND_LOOK,
			"missed": _rng.randf() < miss_chance(_p.miss, seen)}
		tells += 1
		tells_missed += 1 if tell.missed else 0
		_tells[id] = tell
	tell.last = _now
	return not tell.missed and _now >= float(tell.at)


static func miss_chance(base: float, times_met: int) -> float:
	return base * maxf(FAMILIAR_FLOOR, pow(FAMILIARITY, times_met))


static func _kind_of(threat: Node) -> String:
	if threat is EnemyBase and (threat as EnemyBase).definition:
		return String((threat as EnemyBase).definition.id)
	if threat is SkillProjectile:
		var shot := threat as SkillProjectile
		return "shot:%s" % (shot.thing if shot.thing != &"" else shot.style)
	return String((threat.get_script() as Script).get_global_name())


# --- Healing ---

func _drink(player: PlayerCharacter, delta: float, out: Dictionary) -> void:
	var column := _healing_column(player)
	if column < 0:
		_drink_in = -1.0
		return
	if _drink_in < 0.0:
		_drink_in = maxf(0.1, _rng.randfn(_p.fumble, float(_p.fumble) * 0.3))
	_drink_in -= delta
	if _drink_in <= 0.0:
		out[String(Keybinds.BELT[column])] = true
		_drink_in = -1.0


## The belt column a person would reach for now, or -1: the purple one when it's desperate, otherwise a red one
## unless what is already pouring in will do.
func _healing_column(player: PlayerCharacter) -> int:
	if _health(player) < REJUV_AT:
		var purple := _column_of(player, Potions.REJUV)
		if purple >= 0:
			return purple
	var coming := float(player.health.current + player.pouring_health()) / float(maxi(1, player.health.max_health))
	return _column_of(player, Potions.HEAL) if coming <= float(_p.drink_at) else -1


static func _column_of(player: PlayerCharacter, family: StringName) -> int:
	for i in PotionBelt.COLUMNS:
		if player.belt.family_of(i) == family:
			return i
	return -1


## Healing drinks carried, red and purple.
static func healing_in_hand(player: PlayerCharacter) -> int:
	return player.belt.count(Potions.HEAL) + player.belt.count(Potions.REJUV)


static func _health(player: PlayerCharacter) -> float:
	return float(player.health.current) / float(maxi(1, player.health.max_health))


# --- Fighting ---

func _fight(player: PlayerCharacter, enemy: EnemyBase, delta: float, out: Dictionary) -> void:
	var to_enemy := enemy.global_position - player.global_position
	var distance := to_enemy.length()
	_aim(to_enemy, delta, out)
	_retreat_rest = maxf(0.0, _retreat_rest - delta)
	var crowd := _count_enemies_near(player.global_position, 90.0)
	if _retreat_left <= 0.0 and _retreat_rest <= 0.0 and crowd > 0 and _health(player) < float(_p.retreat_at):
		_retreat_left = RETREAT_TIME
	if player.safe:
		out.move = _move_toward(player, enemy.global_position, delta)
		return
	if player.hype.is_full() and not player.finisher_locked() and player.finisher_contract() != null and crowd >= 2:
		_finisher_toggle = not _finisher_toggle
		out.finisher = _finisher_toggle
	if _retreat_left > 0.0:
		_retreat_left -= delta
		if _retreat_left <= 0.0:
			_retreat_rest = RETREAT_REST
		_back_off(player, delta, out)
		return
	if _use_skills(player, enemy, distance, out):
		_skill_wait = maxf(_skill_wait, float(_p.skill_gap)) if _skill_wait > 0.0 else 0.0
		out.move = Vector2.ZERO
		return
	if player.basic_def().delivery == &"projectile":
		_shoot(player, enemy, to_enemy, delta, out)
		return
	if distance <= ATTACK_RANGE:
		out.attack = true
		return
	out.move = _move_toward(player, enemy.global_position, delta)


func _aim(to_enemy: Vector2, delta: float, out: Dictionary) -> void:
	_aim_wander -= delta
	if _aim_wander <= 0.0:
		_aim_wander = _rng.randf_range(0.25, 0.6)
		_aim_off = _rng.randfn(0.0, _p.aim_error)
	out.aim = to_enemy.rotated(_aim_off)
	out.aim_distance = to_enemy.length() * (1.0 + _aim_off * 0.5)


## Keeps its distance and sidesteps between shots, backing off from whatever gets close.
func _shoot(player: PlayerCharacter, enemy: EnemyBase, to_enemy: Vector2, delta: float, out: Dictionary) -> void:
	var distance := to_enemy.length()
	var reach := float(player.basic_params().range) * 0.8
	if distance > reach or not _has_clear_shot(player, enemy.global_position):
		out.attack = player.state == PlayerCharacter.State.DRAW
		out.move = _move_toward(player, enemy.global_position, delta)
		return
	out.attack = not (player.basic_params().has("charge_time") and player.state == PlayerCharacter.State.DRAW and player.draw_charge() >= 1.0)
	_strafe_left -= delta
	if _strafe_left <= 0.0:
		_strafe_left = _rng.randf_range(0.6, 1.5)
		_strafe = [-1.0, 0.0, 1.0][_rng.randi() % 3]
	var move := to_enemy.normalized().orthogonal() * _strafe * 0.6
	if distance < reach * 0.45:
		move -= to_enemy.normalized()
	out.move = _if_open(player, move)


## Away from everything close, toward healing on the ground if there is some.
func _back_off(player: PlayerCharacter, delta: float, out: Dictionary) -> void:
	var orb := _nearest_health(player)
	if orb:
		out.move = _move_toward(player, orb.global_position, delta)
		return
	var away := Vector2.ZERO
	for node in player.get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e and e.is_alive() and in_sight(e):
			var from := player.global_position - e.global_position
			if from.length() < FIGHT_RADIUS:
				away += from.normalized() / maxf(12.0, from.length())
	var best := Vector2.ZERO
	if away != Vector2.ZERO:
		for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
			best = _if_open(player, away.normalized().rotated(turn))
			if best != Vector2.ZERO:
				break
	out.move = best
	if best == Vector2.ZERO:
		out.attack = true  # Cornered: fight.


## The move, or zero when a wall, pit or piece of furniture is right there.
func _if_open(player: PlayerCharacter, move: Vector2) -> Vector2:
	if move == Vector2.ZERO:
		return move
	var map := _map(player)
	var ahead := player.global_position + move.normalized() * 26.0
	var open := map == null or map.has_line_of_sight(player.global_position, ahead, player.body_radius,
		Layers.WORLD | Layers.PITS | Layers.PROPS | Layers.PROP_FOOTPRINT)
	return move if open else Vector2.ZERO


# --- Between fights ---

func _between_fights(player: PlayerCharacter, delta: float, out: Dictionary) -> void:
	_chore_left -= delta
	_chore_now = _chore_left <= 0.0
	if _chore_now:
		_chore_left = CHORE_GAP
		_manage_build(player)
	if _health(player) < 0.7:
		var orb := _nearest_health(player)
		if orb:
			out.move = _move_toward(player, orb.global_position, delta)
			return
		if _cast_heal(player, out):
			return
	var bottle := _nearest_health(player, Pickup.POTION)
	if bottle:
		out.move = _move_toward(player, bottle.global_position, delta)
		return
	var item := _nearest_item(player)
	if item and _is_known(player, item.global_position):
		out.move = _move_toward(player, item.global_position, delta)
		return
	if _smash(player, delta, out):
		return
	var stairs := player.get_tree().get_first_node_in_group("stairs") as Stairs
	var exit_known := stairs != null and _is_known(player, stairs.global_position)
	if exit_known and _in_a_hurry(player) and _can_leave(player, stairs):
		_take_exit(player, stairs, delta, out)
		return
	if _health(player) < 0.5 and healing_in_hand(player) == 0 and _visit_shop(player, delta, out):
		return
	# Someone who was just here and stepped out of sight: go and look.
	# With a quest under way, only if it's not far off the route.
	var seen := _last_sighting(player)
	var busy := QuestTracker.of(player.get_tree())
	if seen != NOWHERE and (busy == null or busy.exit_open() or player.global_position.distance_to(seen) < DETOUR):
		out.move = _move_toward(player, seen, delta)
		return
	if _follow_quest(player, delta, out):
		return
	if (_explored < float(_p.explores) or not exit_known or _wants_shop(player)) and _explore(player, delta, out):
		return
	if not _shopped and _visit_shop(player, delta, out):
		return
	_shopped = true
	if stairs and _can_leave(player, stairs):
		_take_exit(player, stairs, delta, out)
		return
	# The exit is still shut: see the rest of the floor, then the boss, then whatever is left.
	if _explore(player, delta, out):
		return
	var last := stairs.locked_by as Node2D if stairs and stairs.is_locked() else super._nearest_enemy(player) as Node2D
	if last:
		out.move = _move_toward(player, last.global_position, delta)
	elif stairs:
		_take_exit(player, stairs, delta, out)


func _can_leave(player: PlayerCharacter, stairs: Stairs) -> bool:
	var quest := QuestTracker.of(player.get_tree())
	return not stairs.is_locked() and (quest == null or quest.exit_open())


func _take_exit(player: PlayerCharacter, stairs: Stairs, delta: float, out: Dictionary) -> void:
	if stairs.is_on_hatch(player.global_position):
		_interact_toggle = not _interact_toggle
		out.interact = _interact_toggle
	if player.global_position.distance_to(stairs.global_position) > 4.0:
		out.move = _move_toward(player, stairs.global_position, delta)


func _in_a_hurry(player: PlayerCharacter) -> bool:
	var director := player.get_tree().get_first_node_in_group("run_director") as RunDirector
	return director != null and director.campaign == null and director.clock.left < HURRY_AT


func _last_sighting(player: PlayerCharacter) -> Vector2:
	if _sightings.has(_quarry):
		return _sightings[_quarry]
	var best := NOWHERE
	var best_id := 0
	var best_d := INF
	var reach := _reach_before_boss(player)
	var map := _map(player)
	for id: int in _sightings:
		var at: Vector2 = _sightings[id]
		if _given_up.has(id) or BossArena.held_shut(player.get_tree(), at):
			continue
		if map and not reach.is_empty() and not reach.has(map.layout.nearest_walkable(map.world_to_cell(at))):
			continue
		var d := player.global_position.distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = at
			best_id = id
	if best_id != 0:
		_pursue(best_id)
	return best


func _nearest_health(player: PlayerCharacter, kind: StringName = Pickup.HEALTH) -> Pickup:
	var best: Pickup = null
	var best_d := HEALTH_SEEK
	for node in player.world.get_children() if player.world else []:
		var orb := node as Pickup
		if orb == null or orb.kind != kind or not _is_known(player, orb.global_position):
			continue
		if kind == Pickup.POTION and player.belt.room_for(orb.potion_id) < 0:
			continue
		var d := player.global_position.distance_to(orb.global_position)
		if _dull_pickups.has(orb.get_instance_id()):
			continue
		if orb.get_instance_id() == _after:
			best = orb
			break
		if d < best_d:
			best_d = d
			best = orb
	if best == null:
		return null
	if best.get_instance_id() != _after:
		_after = best.get_instance_id()
		_after_since = _now
	elif _now - _after_since > KEEP_AFTER:
		_dull_pickups[_after] = true
		return null
	return best


func _cast_heal(player: PlayerCharacter, out: Dictionary) -> bool:
	for i in player.build.slots.size():
		var def := player.slot_def(i)
		if def and def.delivery == &"buff" and float(def.params_at(player.build.rank(def.id)).get("heal", 0.0)) > 0.0 and player.can_cast(def):
			out["skill_%d" % (i + 1)] = true
			return true
	return false


## Chests in sight, and crates close enough to be on the way.
func _smash(player: PlayerCharacter, delta: float, out: Dictionary) -> bool:
	if not is_instance_valid(_smashing) or _smashing.is_queued_for_deletion():
		_smashing = null
		var best_d := INF
		for node in player.get_tree().get_nodes_in_group("breakables"):
			var prop := node as Breakable
			if prop == null or _smash_done.has(prop.get_instance_id()) or not prop.kind in [Breakable.CHEST, Breakable.CRATE] or PropRules.is_barrel(prop.skin):
				continue
			var d := player.global_position.distance_to(prop.global_position)
			if d < best_d and d < (CHEST_SEEK if prop.kind == Breakable.CHEST else CRATE_SEEK) and _is_known(player, prop.global_position):
				best_d = d
				_smashing = prop
		_smash_left = 8.0
	if _smashing == null:
		return false
	_smash_left -= delta
	if _smash_left <= 0.0:
		_smash_done[_smashing.get_instance_id()] = true
		_smashing = null
		return false
	var to := _smashing.global_position - player.global_position
	out.aim = to
	out.aim_distance = to.length()
	if to.length() <= ATTACK_RANGE:
		out.attack = not (player.state == PlayerCharacter.State.DRAW and player.draw_charge() >= 0.3)
	else:
		out.move = _move_toward(player, _smashing.global_position, delta)
	return true


## Level-ups, attribute points and gear, between fights and one thing at a time. Tastes differ: a card is
## picked by kind plus a whim, and every third point or so goes into staying alive.
func _manage_build(player: PlayerCharacter) -> void:
	var offer := player.open_offer()
	if not offer.is_empty():
		var best := 0
		var best_score := -INF
		for i in offer.size():
			var score: float = {"skill": 3.0, "rank": 2.6, "perk": 1.6}.get(str(offer[i].type), 0.0) + _rng.randf() * 1.6
			if score > best_score:
				best_score = score
				best = i
		player.choose_offer(best)
		return
	if player.build.stat_points > 0:
		player.spend_stat_point(StatBlock.VITALITY if _rng.randf() < 0.35 else player.build.class_def().main_attribute())
		return
	for i in player.build.bag.size():
		if _is_upgrade(player, player.build.bag[i]):
			player.build.equip_from_bag(i)
			player.refresh_build()
			return


## Better than what's worn, and for a weapon, one the class knows how to use.
func _is_upgrade(player: PlayerCharacter, item: Item) -> bool:
	if item.slot == &"weapon" and player.build.has_class() and not player.build.class_def().weapon_families.has(item.family):
		return false
	var worn := player.build.equipped(item.slot)
	return worn == null or item.score() > worn.score()


# --- The Green Room ---

## Walks to the concierge if it has been found, then does one piece of business at a time: boxes, patching
## up, potions, better gear, a skill license, insurance. False when there is nothing (more) to do there.
func _visit_shop(player: PlayerCharacter, delta: float, out: Dictionary) -> bool:
	var tree := player.get_tree()
	var director := tree.get_first_node_in_group("run_director") as RunDirector
	var terminal := tree.get_first_node_in_group("shop_terminals") as ShopTerminal
	if director == null or terminal == null or not _green_room_found(player):
		return false
	var errand := _errand(player, director)
	if errand.is_null():
		return false
	if player.global_position.distance_to(terminal.global_position) > ShopTerminal.USE_RADIUS:
		out.move = _move_toward(player, terminal.global_position, delta)
	elif _chore_now:
		errand.call()
	return true


## There is a Green Room on this floor, it hasn't turned up yet, and there's business to do there.
func _wants_shop(player: PlayerCharacter) -> bool:
	var director := player.get_tree().get_first_node_in_group("run_director") as RunDirector
	return director != null and director.green_room != null and not _shopped and not _green_room_found(player) and not _errand(player, director).is_null()


## The map marks the Green Room once any of it has been seen; so does this.
func _green_room_found(player: PlayerCharacter) -> bool:
	var director := player.get_tree().get_first_node_in_group("run_director") as RunDirector
	var fog := _fog(player)
	if director == null or director.green_room == null or fog == null:
		return director != null and director.green_room != null
	var rect := director.green_room.rect
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if fog.grid.is_explored(Vector2i(x, y)):
				return true
	return false


func _errand(player: PlayerCharacter, director: RunDirector) -> Callable:
	if not player.boxes.is_empty():
		return director.open_box.bind(player, player.boxes[0])
	if _health(player) < 0.75 and player.gold >= director.price(ShopCatalog.find("patch_up"), player):
		return director.buy.bind(player, "patch_up")
	var potion := ShopCatalog.find("potion")
	if healing_in_hand(player) < HEALING_STOCK and player.gold >= director.price(potion, player) \
			and player.belt.room_for(ShopCatalog.potion_sold(potion, director.shop_depth())) >= 0:
		return director.buy.bind(player, "potion")
	var mana_potion := ShopCatalog.find("mana_potion")
	if _uses_mana(player) and player.belt.count(Potions.MANA) == 0 and player.gold >= director.price(mana_potion, player) \
			and player.belt.room_for(ShopCatalog.potion_sold(mana_potion, director.shop_depth())) >= 0:
		return director.buy.bind(player, "mana_potion")
	if player.build.bag.size() < player.build.bag_size():
		for item in director.shop_stock():
			if _is_upgrade(player, item) and player.gold >= director.gear_price(item, player):
				return director.buy_gear.bind(player, item)
	if player.build.free_slot() >= 0 and player.gold >= director.license_price(player):
		for def in director.licenses_for(player):
			if SkillGate.allows(player.build, def.id):
				return director.buy_license.bind(player, def.id)
	var insurance := ShopCatalog.find("insurance")
	if ShopCatalog.stocked(insurance, CorpseRules.active(), director.campaign != null) and player.bailouts < int(insurance.max) \
			and player.gold >= director.price(insurance, player):
		return director.buy.bind(player, "insurance")
	return _spare_change(player, director)


## What's left goes into things that last: refits (the weapon first, then whatever is cheapest), a crate where the
## show sells them, and new stock when there's plenty to spend on it.
func _spare_change(player: PlayerCharacter, director: RunDirector) -> Callable:
	var best: Item = null
	for slot: StringName in Item.SLOTS:
		var item := player.build.equipped(slot)
		if item == null or item.refit >= director.refit_cap() or player.gold < director.refit_price(item, player):
			continue
		if best == null or slot == &"weapon" or (best.slot != &"weapon" and director.refit_price(item, player) < director.refit_price(best, player)):
			best = item
	if best:
		return director.refit.bind(player, best)
	var crate := ShopCatalog.find("crate")
	if director.stocks(crate) and player.gold >= director.price(crate, player) * CRATE_SPARE:
		return director.buy.bind(player, "crate")
	if player.gold >= director.restock_price(player) * RESTOCK_SPARE:
		return director.restock.bind(player)
	return Callable()


# --- Exploring ---

func _map(player: PlayerCharacter) -> ArenaMap:
	return player.get_tree().get_first_node_in_group("arena_map") as ArenaMap


func _fog(player: PlayerCharacter) -> FogOfWar:
	return player.get_tree().get_first_node_in_group("fog_of_war") as FogOfWar


func _is_known(player: PlayerCharacter, at: Vector2) -> bool:
	var fog := _fog(player)
	var map := _map(player)
	return fog == null or map == null or fog.grid.is_explored(map.world_to_cell(at))


## Walks to the nearest edge of what it has seen. False when nothing worth seeing is left in reach.
func _explore(player: PlayerCharacter, delta: float, out: Dictionary) -> bool:
	var fog := _fog(player)
	var map := _map(player)
	if fog == null or map == null or fog.grid.mode == VisionGrid.Mode.OFF:
		return false
	_explore_left -= delta
	if _explore_goal == NOWHERE or _explore_left <= 0.0:
		_explore_left = EXPLORE_INTERVAL
		_explore_goal = _frontier(player, map, fog.grid)
	if _explore_goal == NOWHERE:
		_explored = 1.0
		return false
	out.move = _move_toward(player, _explore_goal, delta)
	return true


func _frontier(player: PlayerCharacter, map: ArenaMap, grid: VisionGrid) -> Vector2:
	var total := 0
	var known := 0
	for cell in map.layout.walkable_cells():
		if not grid.is_sealed(cell):
			total += 1
			known += 1 if grid.is_explored(cell) else 0
	_explored = float(known) / float(maxi(1, total))
	var start := map.layout.nearest_walkable(map.world_to_cell(player.global_position))
	# Keep going where it was going, as long as there's still something to see there.
	if _explore_goal != NOWHERE:
		var goal := map.world_to_cell(_explore_goal)
		if goal != start and not _explore_dull.has(goal) and unseen_around(map.layout, grid, goal) >= FRONTIER_WORTH:
			return _explore_goal
	var cell := nearest_frontier(map.layout, grid, start, BossArena.held_gates(player.get_tree()), _explore_dull)
	return map.cell_to_world(cell) if cell.x >= 0 else NOWHERE


## The closest explored cell with enough unseen floor around it, walking only over explored floor; (-1, -1) = none.
static func nearest_frontier(layout: ArenaLayout, grid: VisionGrid, start: Vector2i, shut: Array[Vector2i], dull: Dictionary) -> Vector2i:
	var seen := {start: true}
	for c in shut:
		seen[c] = true
	var queue: Array[Vector2i] = [start]
	var at := 0
	while at < queue.size():
		var c := queue[at]
		at += 1
		if c != start and not dull.has(c) and unseen_around(layout, grid, c) >= FRONTIER_WORTH:
			return c
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if not seen.has(n) and layout.is_walkable(n) and grid.is_explored(n):
				seen[n] = true
				queue.append(n)
	return Vector2i(-1, -1)


static func unseen_around(layout: ArenaLayout, grid: VisionGrid, cell: Vector2i) -> int:
	var n := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var c := cell + Vector2i(dx, dy)
			if layout.is_walkable(c) and not grid.is_explored(c) and not grid.is_sealed(c):
				n += 1
	return n


## Pushing at something and getting nowhere: try another direction for a moment, and give up on that corner.
func _shake_loose(player: PlayerCharacter, delta: float, out: Dictionary) -> void:
	if _unstick > 0.0:
		_unstick -= delta
		out.move = _unstick_dir
		return
	if (out.move as Vector2) == Vector2.ZERO or player.global_position.distance_to(_stuck_at) > STUCK_DISTANCE:
		_stuck_at = player.global_position
		_stuck_for = 0.0
		return
	_stuck_for += delta
	if _stuck_for < STUCK_TIME:
		return
	_stuck_for = 0.0
	_unstick = _rng.randf_range(0.4, 0.9)
	_unstick_dir = Vector2.from_angle(_rng.randf() * TAU)
	_path = PackedVector2Array()
	_fetching = null
	var map := _map(player)
	if map and _explore_goal != NOWHERE:
		_explore_dull[map.world_to_cell(_explore_goal)] = true
		_explore_goal = NOWHERE
	_smashing = null
