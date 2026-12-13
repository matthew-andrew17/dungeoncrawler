class_name QuestTrail
extends Node2D
## Footprints on the floor (a quest step's `trail`, FloorPlan.quest_trails): a line of small prints from
## the start to the step's object, shown while the step is in play. Lives on the floor-decal layer.

const INK := Color(0.85, 0.82, 0.7, 0.5)

var step_id := ""
var points: PackedVector2Array = []
var tracker: QuestTracker


func setup(cells: Array, p_step_id: String, map: ArenaMap) -> QuestTrail:
	step_id = p_step_id
	name = "QuestTrail_%s" % step_id
	# Every other cell, so the prints read as a walk rather than a line.
	for i in range(1, cells.size(), 2):
		points.append(map.cell_to_world(cells[i]))
	return self


func _ready() -> void:
	tracker = QuestTracker.of(get_tree())


func _process(_delta: float) -> void:
	var show := tracker != null and tracker.log.is_available(step_id)
	if show != visible:
		visible = show


func _draw() -> void:
	for i in points.size():
		var p := points[i]
		var ahead := points[mini(i + 1, points.size() - 1)] - p if i < points.size() - 1 else p - points[maxi(0, i - 1)]
		var side := ahead.normalized().orthogonal() * 2.0 if ahead.length() > 0.1 else Vector2(2, 0)
		var foot := side if i % 2 == 0 else -side
		draw_rect(Rect2(p + foot + Vector2(-1, -1), Vector2(2, 2)), INK)
		draw_rect(Rect2(p + foot + ahead.normalized() * 2.0 + Vector2(-0.5, -0.5), Vector2(1, 1)), INK)
