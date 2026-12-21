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
var _clue_said := false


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
	_point_bots.call_deferred()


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
		_point_bots()
	var near := _player_near(LABEL_RADIUS)
	var lit := p.is_lit(index)
	if is_done() or p.solved:
		_prompt.text = ""
	elif not is_available():
		_prompt.text = "NEEDS: %s" % needs_text().to_upper() if _player_near(USE_RADIUS) else ""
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
	if near and not _clue_said and is_available() and str(step.get("clue", "")) != "":
		_clue_said = true
		for s in _siblings():
			s._clue_said = true
		_nag(str(step.clue))
	queue_redraw()


## This part was worked (Interact, stepping on a plate, or a scenario check). True when the step got done.
func press(by: Node) -> bool:
	var p := state()
	if p == null or is_done() or not is_available():
		return false
	match p.press(index):
		QuestPuzzle.Result.SOLVED:
			_point_bots()
			return tracker.complete(step_id, by)
		QuestPuzzle.Result.RESET:
			EventBus.prop_sounded.emit(&"puzzle_fail", global_position)
			_last_nag = -100.0
			_nag(str(step.get("fail", "Wrong order. Everything resets. The mechanism thanks you for your interest.")))
		QuestPuzzle.Result.PROGRESS:
			EventBus.prop_sounded.emit(&"puzzle_step", global_position)
			EventBus.announcer_line.emit("%s: done. %d of %d." % [part_name, p.lit.size(), p.count])
	_point_bots()
	return false


## Bots and the "go here" hint head for the part to work next.
func _point_bots() -> void:
	if tracker == null or not is_inside_tree():
		return
	var p := state()
	var next := p.next_part() if p else -1
	for s in _siblings():
		if s.index == maxi(next, 0):
			tracker.positions[step_id] = s.global_position


func _draw() -> void:
	var p := state()
	var lit := p != null and p.is_lit(index)
	var live := is_available() and not lit
	if live:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		FastDraw.disc(self, Vector2.ZERO, 14.0, Color(GLOW, 0.08 + 0.06 * sin(_t * 2.5)))
		draw_set_transform(Vector2.ZERO)
	var on := Color(1.0, 0.75, 0.3) if lit else Color(0.35, 0.33, 0.3)
	match str(step.get("look", "lever")):
		"plate", "reader":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
			FastDraw.disc(self, Vector2.ZERO, 11.0, OUTLINE)
			FastDraw.disc(self, Vector2.ZERO, 10.0, Color("6c675e") if not lit else Color("a8925a"))
			FastDraw.disc(self, Vector2.ZERO, 6.0, on)
			draw_set_transform(Vector2.ZERO)
			if str(step.look) == "reader":
				_box(Rect2(-3, -14, 6, 10), Color("3a3d44"))
				draw_rect(Rect2(-2, -12, 4, 2), Color(0.3, 1.0, 0.5) if lit else Color(1.0, 0.25, 0.2))
		"brazier":
			_shadow(8.0)
			_box(Rect2(-1, -12, 2, 12), Color("4a4640"))
			_box(Rect2(-6, -16, 12, 4), Color("5a554c"))
			if lit:
				var h := 6.0 + 2.0 * sin(_t * 9.0 + index)
				draw_colored_polygon(PackedVector2Array([Vector2(-4, -16), Vector2(4, -16), Vector2(0, -16 - h)]), Color(1.0, 0.55, 0.15))
				draw_colored_polygon(PackedVector2Array([Vector2(-2, -16), Vector2(2, -16), Vector2(0, -16 - h * 0.6)]), Color(1.0, 0.9, 0.5))
		"stamp":
			_shadow(10.0)
			_box(Rect2(-9, -8, 18, 8), Color("6b4f34"))
			_box(Rect2(-5, -10, 10, 2), Color(0.95, 0.94, 0.88))
			var y := -12.0 if not lit else -10.0
			_box(Rect2(-2, y - 6, 4, 6), Color("2c2c30"))
			if lit:
				draw_rect(Rect2(-3, -10, 6, 1), Color(0.8, 0.15, 0.15))
		"valve":
			_shadow(8.0)
			_box(Rect2(-1, -10, 2, 10), Color("5a5d63"))
			var a := _t * 0.0 + (PI * 0.5 if lit else 0.0)
			for k in 4:
				var d := Vector2.from_angle(a + k * PI * 0.5) * 5.0
				draw_line(Vector2(0, -12), Vector2(0, -12) + Vector2(d.x, d.y * 0.5), Color("b33a2a") if not lit else Color("3aa05a"), 2.0)
		_:
			_shadow(8.0)
			_box(Rect2(-6, -6, 12, 6), Color("5a554c"))
			var tip := Vector2(5, -16) if lit else Vector2(-5, -16)
			draw_line(Vector2(0, -6), tip, Color("2a2824"), 2.0)
			FastDraw.disc(self, tip, 2.0, on)
	if lit:
		FastDraw.disc(self, Vector2(0, -24), 1.5, Color(GLOW, 0.9))
