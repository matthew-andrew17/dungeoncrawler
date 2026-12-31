class_name ClueStone
extends QuestObject
## A thing in the world that shows a sequence puzzle's order (a step's `clue_look`, at `<id>@clue`): the North Lawn's
## sundial. It carries the same signs as the parts, in order, and lights one for each part done. Coming near reads its
## `clue`, which then stays with the step on the HUD.

func _ready() -> void:
	super._ready()
	_prompt.position.y = -56.0
	PropBody.add_to(self, 6.0)


## Parts done so far.
func marks_lit() -> int:
	if is_done():
		return (step.get("parts", []) as Array).size()
	for n in get_tree().get_nodes_in_group("puzzle_parts"):
		var p := n as PuzzlePart
		if p.step_id == step_id and p.index == 0:
			return p.puzzle.lit.size()
	return 0


func _physics_process(delta: float) -> void:
	_t += delta
	var near := _player_near(LABEL_RADIUS) != null
	_prompt.text = str(step.get("clue_look", "")).to_upper() if near and not is_done() else ""
	if near and is_available() and not is_done():
		tracker.read_clue(step_id)
	queue_redraw()


func _draw() -> void:
	_shadow(24.0)
	QuestProps.draw(self, 2, marks_lit())
