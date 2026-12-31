class_name PuzzlePart
extends QuestObject
## One part of a puzzle quest step (QuestLog `sequence` / `timed`): a lever, brazier, rubber stamp, valve,
## pressure plate or badge reader. All the parts of a step share one QuestPuzzle; the first part to be
## built (index 0) owns it and finishes the step. Sequence parts take Interact; timed parts are plates you
## step on. A wrong pull resets the lot (and says so); a timed run that runs out does too.

const PLATE_RADIUS := 11.0

var index := 0
var part_name := ""
## The puzzle every part of this step shares (made by part 0, found by the rest through the group).
var puzzle: QuestPuzzle
var _was_on := false


func setup_part(p_position: Vector2, p_step: Dictionary, p_index: int) -> PuzzlePart:
	setup_step(p_position, p_step)
	index = p_index
	var names: Array = step.get("parts", [])
	part_name = str(names[index]) if index < names.size() else "part %d" % (index + 1)
	name = "Puzzle_%s_%d" % [step_id, index]
	return self


func _ready() -> void:
	super._ready()
	add_to_group("puzzle_parts")
	if index == 0:
		puzzle = QuestPuzzle.from_step(step)
		if is_done():
			puzzle.solved = true
		if tracker:
			tracker.guides[step_id] = bot_goal
			tracker.spots[step_id] = places_left


func _siblings() -> Array[PuzzlePart]:
	var out: Array[PuzzlePart] = []
	for n in get_tree().get_nodes_in_group("puzzle_parts"):
		var p := n as PuzzlePart
		if p and p.step_id == step_id:
			out.append(p)
	return out


func _board() -> PuzzlePart:
	if index == 0:
		return self
	for p in _siblings():
		if p.index == 0:
			return p
	return null


func state() -> QuestPuzzle:
	var b := _board()
	return b.puzzle if b else null


func is_timed() -> bool:
	return str(step.get("kind", "")) == "timed"


func _physics_process(delta: float) -> void:
	_t += delta
	var p := state()
	if p == null:
		return
	if index == 0 and p.tick(delta) == QuestPuzzle.Result.RESET:
		EventBus.prop_sounded.emit(&"puzzle_fail", global_position)
		_nag(str(step.get("fail", "Too slow. The plates have reset. They are very patient. You are being timed.")))
	_prompt.icon = &""
	var near := _player_near(LABEL_RADIUS)
	var lit := p.is_lit(index)
	if is_done() or p.solved:
		_prompt.text = ""
	elif not is_available():
		_prompt.text = "NEEDS: %s" % needs_text().to_upper() if _player_near(USE_RADIUS) else ""
		_show_needed()
	elif is_timed():
		var on := _player_near(PLATE_RADIUS)
		if on and not _was_on:
			press(on)
		_was_on = on != null
		var left := p.time_left()
		_prompt.text = ("%s %ds" % [part_name.to_upper(), ceili(left)]) if left > 0.0 and near else (part_name.to_upper() if near else "")
	else:
		var close := _player_near(USE_RADIUS)
		if close and not lit:
			_prompt.text = "[%s] %s: %s" % [Keybinds.short_label(&"interact"), str(step.get("verb", "use")).to_upper(), part_name.to_upper()]
			if close.input.interact_pressed and get_tree().get_first_node_in_group("modal_prompt") == null:
				press(close)
		else:
			_prompt.text = part_name.to_upper() if near else ""
	if near and is_available() and not is_done():
		tracker.read_clue(step_id)
	queue_redraw()


## This part was worked (Interact, stepping on a plate, or a scenario check). True when the step got done.
func press(by: Node) -> bool:
	var p := state()
	if p == null or is_done() or not is_available():
		return false
	match p.press(index):
		QuestPuzzle.Result.SOLVED:
			return tracker.complete(step_id, by)
		QuestPuzzle.Result.RESET:
			EventBus.prop_sounded.emit(&"puzzle_fail", global_position)
			_last_nag = -100.0
			_nag(str(step.get("fail", "Wrong order. Everything resets. The mechanism thanks you for your interest.")))
		QuestPuzzle.Result.PROGRESS:
			EventBus.prop_sounded.emit(&"puzzle_step", global_position)
			EventBus.announcer_line.emit("%s: done. %d of %d." % [part_name, p.lit.size(), p.count])
	return false


## Where a bot goes next (QuestTracker.guides): the part to work next. Bots know the order; the map doesn't say.
func bot_goal(_from: Vector2) -> Dictionary:
	var next := puzzle.next_part()
	for s in _siblings():
		if s.index == maxi(next, 0):
			return {"position": s.global_position, "interact": not is_timed()}
	return {}


## The parts still to work, for the map (QuestTracker.spots), top of the screen first.
func places_left() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for s in _siblings():
		if not puzzle.is_lit(s.index):
			out.append(s.global_position)
	out.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y if a.y != b.y else a.x < b.x)
	return out


func _draw() -> void:
	var p := state()
	var lit := is_done() or (p != null and p.is_lit(index))
	var live := is_available() and not lit
	if live:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		FastDraw.disc(self, Vector2.ZERO, 14.0, Color(GLOW, 0.08 + 0.06 * sin(_t * 2.5)))
		draw_set_transform(Vector2.ZERO)
	_draw_fixture(str(step.get("look", "lever")), lit, index)
	if lit and str(step.get("look", "")) != "sun_lamp":
		FastDraw.disc(self, Vector2(0, -24), 1.5, Color(GLOW, 0.9))
