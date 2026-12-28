class_name PushCrate
extends QuestObject
## Something heavy that belongs on a floor plate (a `push` quest step, CratePuzzle): lean on it and it slides
## one cell away from you along the floor grid. Solid for everyone but shots go over it, so it also makes a
## barricade. All the crates of a step share one CratePuzzle; the step is done when each is on its own plate.
## A `beam` step's blocker is one as well: it has no plate, and coming to rest only moves the light.

## How long you lean before it gives.
const LEAN_TIME := 0.16
const SLIDE_TIME := 0.22
const RADIUS := 8.0
## Further than this from its middle, nobody is leaning on it.
const CONTACT := RADIUS + 8.5
## How squarely you have to stand behind it, and push at it (cosines).
const SQUARE := 0.8
const PUSH_DOT := 0.55

## How far out a bot walks round one.
const BOT_ORBIT := 18.0

var index := 0
var part_name := ""
var look := &""
## True for the thing standing in a `beam` step's light.
var in_light := false
var puzzle: CratePuzzle
var map: ArenaMap
var _lean := 0.0
var _lean_dir := Vector2i.ZERO
var _from := Vector2.ZERO
var _slide := 1.0
var _clue_said := false
var _bot_leans := false


func setup_crate(p_step: Dictionary, p_index: int, p_puzzle: CratePuzzle, p_map: ArenaMap) -> PushCrate:
	index = p_index
	puzzle = p_puzzle
	map = p_map
	setup_step(map.cell_to_world(puzzle.crates[index]), p_step)
	in_light = str(step.get("kind", "")) == "beam"
	part_name = str(step.blocker.name) if in_light else str((step.get("parts", []) as Array)[index])
	look = StringName(str((step.blocker if in_light else step).get("look", "archive_box")))
	name = "Push_%s_%d" % [step_id, index]
	return self


func _ready() -> void:
	super._ready()
	add_to_group("push_crates")
	_prompt.position = Vector2(0, -36)
	var body := StaticBody2D.new()
	# PITS stops walkers (contestants too) and not shots.
	body.collision_layer = Layers.PITS | Layers.PROPS
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	body.add_child(shape)
	add_child(body)
	map.set_cell_blocked(puzzle.crates[index], true)
	if index == 0 and tracker and not in_light:
		tracker.guides[step_id] = bot_goal


## The world direction of one cell along `dir`.
func _way(dir: Vector2i) -> Vector2:
	return map.cell_to_world(puzzle.crates[index] + dir) - map.cell_to_world(puzzle.crates[index])


func _physics_process(delta: float) -> void:
	_t += delta
	if _slide < 1.0:
		_slide = minf(1.0, _slide + delta / SLIDE_TIME)
		position = _from.lerp(map.cell_to_world(puzzle.crates[index]), 1.0 - pow(1.0 - _slide, 2.0))
		if _slide >= 1.0:
			_settle()
	elif not is_done():
		_feel_push(delta)
	var near := _player_near(LABEL_RADIUS)
	if is_done():
		_prompt.text = ""
	elif near and not is_available():
		_prompt.text = "NEEDS: %s" % needs_text().to_upper() if _player_near(USE_RADIUS) else ""
	else:
		_prompt.text = ("PUSH: %s" % part_name.to_upper() if _player_near(USE_RADIUS) and not puzzle.is_home(index) else part_name.to_upper()) if near else ""
		if near and is_available() and not _clue_said and str(step.get("clue", "")) != "":
			for n in get_tree().get_nodes_in_group("push_crates"):
				if (n as PushCrate).step_id == step_id:
					(n as PushCrate)._clue_said = true
			_nag(str(step.clue))
	queue_redraw()


## Somebody walking into it from squarely behind, for LEAN_TIME.
func _feel_push(delta: float) -> void:
	var leaning := Vector2i.ZERO
	var by: PlayerCharacter = null
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc == null or pc.input.move.length() < 0.3 or pc.global_position.distance_to(global_position) > CONTACT:
			continue
		var to_me := (global_position - pc.global_position).normalized()
		for d in CratePuzzle.DIRS:
			var w := _way(d).normalized()
			if to_me.dot(w) >= SQUARE and pc.input.move.normalized().dot(w) >= PUSH_DOT:
				leaning = d
				by = pc
	if leaning == Vector2i.ZERO or leaning != _lean_dir:
		_lean = 0.0
	_lean_dir = leaning
	if leaning == Vector2i.ZERO:
		return
	_lean += delta
	if _lean >= LEAN_TIME:
		_lean = 0.0
		shove(leaning, by)


## Slides one cell along `dir` if there's room (leaning on it, or a scenario check).
func shove(dir: Vector2i, _by: Node = null) -> bool:
	if _slide < 1.0 or is_done():
		return false
	if not is_available():
		_nag("It won't move yet. Required first: %s." % needs_text())
		return false
	var to := map.cell_to_world(puzzle.crates[index] + dir)
	for p in PlayerRegistry.get_alive_players():
		if (p as Node2D).global_position.distance_to(to) < RADIUS + 4.0:
			return false
	var was := puzzle.crates[index]
	if not puzzle.push(index, dir):
		return false
	map.set_cell_blocked(was, false)
	map.set_cell_blocked(puzzle.crates[index], true)
	_from = position
	_slide = 0.0
	get_parent().add_child(Puff.new().setup(global_position - _way(dir) * 0.4, Color(0.72, 0.66, 0.56)))
	return true


## It came to rest: a clunk if that's its plate, and the step if that was the last one.
func _settle() -> void:
	if in_light:
		EventBus.prop_sounded.emit(&"puzzle_step", global_position)
		BeamPart.refresh(get_tree(), step_id, _player_near(LABEL_RADIUS))
		return
	if not puzzle.is_home(index):
		return
	EventBus.prop_sounded.emit(&"puzzle_step", global_position)
	if puzzle.solved():
		tracker.complete(step_id, _player_near(LABEL_RADIUS))
	elif puzzle.crates.size() > 1:
		EventBus.announcer_line.emit("%s: in place. %d of %d." % [part_name, puzzle.home_count(), puzzle.crates.size()])


## Where a bot goes next (QuestTracker.guides): behind the crate to push, or on into it once there.
func bot_goal(from: Vector2) -> Dictionary:
	var next := puzzle.next_push()
	if next.is_empty():
		return {}
	for n in get_tree().get_nodes_in_group("push_crates"):
		var c := n as PushCrate
		if c.step_id != step_id or c.index != int(next.crate):
			continue
		var w := c._way(next.dir)
		if c._slide < 1.0:
			return {"position": from, "interact": false}
		var to_crate := c.global_position - from
		# Squarely behind it, then keep leaning even as it slips a little.
		c._bot_leans = to_crate.length() <= w.length() + 4.0 and to_crate.normalized().dot(w.normalized()) >= (SQUARE if c._bot_leans else 0.95)
		if c._bot_leans:
			# It's round, so a push from a little off the middle slides past: steer back behind it while leaning.
			var aside := to_crate - to_crate.project(w)
			return {"position": c.global_position, "interact": false, "push": (w.normalized() + aside * 0.12).normalized()}
		if to_crate.length() <= BOT_ORBIT + 4.0:
			return {"position": c.global_position - w, "interact": false, "push": c._round_to(from, -w)}
		return {"position": c.global_position - w, "interact": false}
	return {}


## Which way a bot this close walks to get round to the crate's `side`: straight at it would only lean on
## the crate. The shorter way round, unless another crate stands there.
func _round_to(from: Vector2, side: Vector2) -> Vector2:
	var off := from - global_position
	var turn := off.angle_to(side)
	var best := Vector2.ZERO
	for way: float in [turn, turn - signf(turn) * TAU]:
		var step_angle := clampf(way, -0.6, 0.6)
		var to := global_position + off.normalized().rotated(step_angle) * BOT_ORBIT
		best = (to - from).normalized()
		var free := true
		for n in get_tree().get_nodes_in_group("push_crates"):
			free = free and (n == self or (n as Node2D).global_position.distance_to(to) > BOT_ORBIT - 4.0)
		if free:
			break
	return best


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 11.0, Color(0, 0, 0, 0.35))
	if is_available() and not puzzle.is_home(index):
		FastDraw.ring(self, Vector2.ZERO, 14.0, Color(BeamPart.LIGHT if in_light else PushPlate.COLORS[index % 3], 0.5 + 0.3 * sin(_t * 2.5)), 1.0)
	draw_set_transform(Vector2.ZERO)
	PropSprite.draw(self, look, Vector2.ZERO)
	if in_light:
		return
	# A tag with its plate's pips.
	PushPlate.draw_pips(self, Vector2(0, -4), index, PushPlate.COLORS[index % 3])
