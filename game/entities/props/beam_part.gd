class_name BeamPart
extends QuestObject
## A piece of a `beam` quest step (BeamPuzzle): the lamp, a mirror you turn a quarter with Interact, or the
## target. They share one BeamPuzzle. The lamp draws the light, which only burns while the step is in play
## (and stays on once it's done), so what a turn did is there to see at once.

const LAMP := -1
const EYE := -2
## A mirror can't be turned again this soon, so two contestants at one mirror don't undo each other.
const TURN_TIME := 0.25
const LIGHT := Color(1.0, 0.93, 0.65)
## How high above the floor the light runs.
const HEIGHT := Vector2(0, -11)

## Which mirror this is, or LAMP / EYE.
var index := 0
var part_name := ""
var puzzle: BeamPuzzle
var map: ArenaMap
var _turned := 0.0
var _beam: Node2D
## The light as last traced: world points and whether it reached the target.
var _points := PackedVector2Array()
var _clue_said := false


func setup_part(p_step: Dictionary, p_index: int, p_puzzle: BeamPuzzle, p_map: ArenaMap) -> BeamPart:
	index = p_index
	puzzle = p_puzzle
	map = p_map
	var cell := puzzle.lamp if index == LAMP else (puzzle.eye if index == EYE else puzzle.mirrors[index])
	setup_step(map.cell_to_world(cell), p_step)
	if index >= 0:
		part_name = str((step.get("parts", []) as Array)[index])
	name = "Beam_%s_%s" % [step_id, "lamp" if index == LAMP else ("eye" if index == EYE else str(index))]
	return self


func _ready() -> void:
	super._ready()
	add_to_group("beam_parts")
	if index == LAMP:
		_beam = Node2D.new()
		_beam.name = "Light"
		_beam.z_index = 1
		_beam.draw.connect(_draw_beam)
		add_child(_beam)
		if tracker:
			tracker.guides[step_id] = bot_goal
	retrace()


func is_lit() -> bool:
	return is_done() or is_available()


## Light goes wherever you could walk or see over: only walls stop it.
func _clear(cell: Vector2i) -> bool:
	return map.layout.is_walkable(cell) or map.layout.is_pit(cell)


func retrace() -> bool:
	var light := puzzle.trace(_clear)
	_points.clear()
	for c: Vector2i in light.points:
		_points.append(map.cell_to_world(c))
	return bool(light.hit)


func _physics_process(delta: float) -> void:
	_t += delta
	_turned = maxf(0.0, _turned - delta)
	if _beam:
		_beam.visible = is_lit()
		_beam.queue_redraw()
	queue_redraw()
	if index == LAMP:
		return
	var near := _player_near(LABEL_RADIUS)
	if is_done() or near == null:
		_prompt.text = ""
		return
	if index == EYE:
		_prompt.text = str(step.get("target", "the target")).to_upper()
		return
	var close := _player_near(USE_RADIUS)
	if close and is_available():
		_prompt.text = "[%s] TURN: %s" % [Keybinds.short_label(&"interact"), part_name.to_upper()]
		if close.input.interact_pressed and get_tree().get_first_node_in_group("modal_prompt") == null:
			turn(close)
	elif close:
		_prompt.text = "NEEDS: %s" % needs_text().to_upper()
	else:
		_prompt.text = part_name.to_upper()
	if is_available() and not _clue_said and str(step.get("clue", "")) != "":
		for p in _pieces():
			p._clue_said = true
		_nag(str(step.clue))


func _pieces() -> Array[BeamPart]:
	var out: Array[BeamPart] = []
	for n in get_tree().get_nodes_in_group("beam_parts"):
		if (n as BeamPart).step_id == step_id:
			out.append(n)
	return out


## Turns this mirror a quarter (Interact, or a scenario check). True when that solved it.
func turn(by: Node) -> bool:
	if index < 0 or _turned > 0.0 or is_done() or not is_available():
		return false
	_turned = TURN_TIME
	puzzle.turn(index)
	if refresh(get_tree(), step_id, by):
		return true
	EventBus.prop_sounded.emit(&"puzzle_step", global_position)
	return false


## Follows a step's light again after a mirror turned or its blocker moved. True when that solved it.
static func refresh(tree: SceneTree, id: String, by: Node) -> bool:
	var lamp: BeamPart = null
	for n in tree.get_nodes_in_group("beam_parts"):
		if (n as BeamPart).step_id == id and (n as BeamPart).index == LAMP:
			lamp = n
	if lamp == null or not lamp.retrace() or lamp.is_done():
		return false
	lamp.puzzle.finish()
	return lamp.tracker.complete(id, by)


## Where a bot goes next (QuestTracker.guides): whatever stands in the light, then the first mirror that isn't right.
func bot_goal(from: Vector2) -> Dictionary:
	if puzzle.blocker and not puzzle.blocker.solved():
		for n in get_tree().get_nodes_in_group("push_crates"):
			if (n as PushCrate).step_id == step_id:
				return (n as PushCrate).bot_goal(from)
	var i := puzzle.next_mirror()
	return {"position": map.cell_to_world(puzzle.mirrors[i]) if i >= 0 else from, "interact": i >= 0}


func _draw_beam() -> void:
	var flicker := 0.9 + 0.1 * sin(_t * 11.0)
	for i in _points.size() - 1:
		var a := _points[i] - position + HEIGHT
		var b := _points[i + 1] - position + HEIGHT
		_beam.draw_line(a - HEIGHT, b - HEIGHT, Color(LIGHT, 0.12 * flicker), 7.0)
		_beam.draw_line(a, b, Color(LIGHT, 0.22 * flicker), 5.0)
		_beam.draw_line(a, b, Color(LIGHT, 0.55 * flicker), 2.0)
		_beam.draw_line(a, b, Color(1.0, 1.0, 0.95, 0.9), 1.0)
	if _points.size() > 1:
		var tip := _points[-1] - position + HEIGHT
		FastDraw.disc(_beam, tip, 4.0 + flicker, Color(LIGHT, 0.35))
		FastDraw.disc(_beam, tip, 2.0, Color(1.0, 1.0, 0.95, 0.9))


func _draw() -> void:
	_shadow(8.0)
	var office := str(step.get("look", "mirror")) == "projector"
	match index:
		LAMP:
			if office:
				_box(Rect2(-6, -8, 2, 8), Color("4a4d55"))
				_box(Rect2(4, -8, 2, 8), Color("4a4d55"))
				_box(Rect2(-8, -15, 16, 7), Color("8b8f98"))
				_box(Rect2(-3, -19, 7, 3), Color("3a3d44"))
			else:
				_box(Rect2(-1, -8, 2, 8), BRASS_DARK)
				_box(Rect2(-4, -16, 8, 8), BRASS)
				_box(Rect2(-2, -19, 4, 2), BRASS_DARK)
			FastDraw.disc(self, HEIGHT, 2.5, LIGHT if is_lit() else Color(0.25, 0.23, 0.2))
		EYE:
			var on := is_done()
			if office:
				_box(Rect2(-1, -8, 2, 8), Color("4a4d55"))
				_box(Rect2(-6, -17, 12, 9), Color("3a3d44"))
				FastDraw.disc(self, Vector2(0, -12), 3.0, Color(0.3, 1.0, 0.5) if on else Color(0.55, 0.12, 0.12))
			else:
				_box(Rect2(-5, -7, 10, 7), Color("7d776c"))
				FastDraw.disc(self, Vector2(0, -13), 7.0, OUTLINE)
				FastDraw.disc(self, Vector2(0, -13), 6.0, BRASS if on else Color("6c675e"))
				for k in 8:
					var d := Vector2.from_angle(k * TAU / 8.0)
					draw_line(Vector2(0, -13) + d * 3.0, Vector2(0, -13) + d * 5.0, Color(1.0, 0.95, 0.7) if on else Color("3a372f"), 1.0)
				FastDraw.disc(self, Vector2(0, -13), 2.0, Color(1.0, 0.95, 0.7) if on else Color("3a372f"))
		_:
			_draw_mirror(office)


## The two ways a mirror passes light are ticked on the floor; the glass shows its face, its back or its edge.
func _draw_mirror(office: bool) -> void:
	var t := puzzle.turns[index]
	var frame := Color("8b8f98") if office else BRASS
	if is_available():
		for k in [t, (t + 1) % 4]:
			var d: Vector2i = BeamPuzzle.DIRS[k]
			var w := Vector2((d.x - d.y) * 16.0, (d.x + d.y) * 8.0).normalized()
			draw_line(w * 8.0, w * 14.0, Color(LIGHT, 0.75), 2.0)
	_box(Rect2(-1, -7, 2, 7), frame.darkened(0.4))
	_box(Rect2(-4, -1, 8, 1), frame.darkened(0.4))
	var wide := 6.0 * (1.0 - 0.6 * _turned / TURN_TIME)
	var glass := Color("cfe6f2")
	match t:
		0:  # its good side towards the camera
			_box(Rect2(-wide, -18, wide * 2.0, 11), frame)
			draw_rect(Rect2(-wide + 1, -17, wide * 2.0 - 2, 9), glass)
			draw_line(Vector2(-2, -10), Vector2(2, -16), Color.WHITE, 1.0)
		2:  # its back
			_box(Rect2(-wide, -18, wide * 2.0, 11), frame)
			draw_rect(Rect2(-wide + 1, -17, wide * 2.0 - 2, 9), Color("3b322c"))
			draw_line(Vector2(-wide + 1, -17), Vector2(wide - 1, -8), frame.darkened(0.3), 1.0)
		_:  # edge on, the glass on the left (1) or the right (3)
			var side := -1.0 if t == 1 else 1.0
			_box(Rect2(-1.5, -18, 3, 11), frame)
			draw_rect(Rect2(0.5 if side > 0 else -2.5, -17, 2, 9), glass)
