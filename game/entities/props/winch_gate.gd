class_name WinchGate
extends Node2D
## The gate a windlass lifts (QuestTarget, a `use` step with `gate`): the hubs' oak arch in the wall by the exit, with a
## hurdle across it that slides up as the drum turns. Only a picture of the way on: the exit in front of it is the
## Stairs, which wait on the quest. Painted by art/quest_prop_art.py in three layers.

const SHEET: Texture2D = preload("res://assets/sprites/winch_gate.png")
const FRAME := CampaignGate.FRAME
const ANCHOR := CampaignGate.ANCHOR
const HALF_WIDTH := CampaignGate.HALF_WIDTH
## The hurdle in its layer: its left edge, how wide, how tall; how far up it goes (its foot stays in sight).
const HURDLE := Rect2(27, 0, 44, 52)
const RISE := 38.0

## 0 shut, 1 open.
var lift := 0.0:
	set(to):
		if to != lift:
			lift = to
			for strip in _strips:
				strip.queue_redraw()
## The walls either side of it (GateWings.KINDS).
var wings: StringName = &""
var _strips: Array[Node] = []


func setup(p_position: Vector2, p_wings: StringName = &"") -> WinchGate:
	position = p_position
	wings = p_wings
	name = "WinchGate"
	y_sort_enabled = true
	var strips := StandingStrips.new().setup(-GateWings.STRIPS, GateWings.STRIPS, GateWings.ground.bind(false), _paint)
	add_child(strips)
	_strips = strips.get_children()
	add_child(_make_body())
	return self


## Where the rope goes over the arch (world position).
func pulley() -> Vector2:
	return global_position + Vector2(HALF_WIDTH - 8.0, (HALF_WIDTH - 8.0) * 0.5 - 50.0)


func _paint(strip: StandingStrips.Strip) -> void:
	GateWings.paint(strip, wings, false)
	StandingStrips.draw_slice(strip, SHEET, Rect2(Vector2.ZERO, FRAME), -ANCHOR)
	# The hurdle a column at a time: each slides up behind the arch, and what would stick out over the top isn't drawn.
	var up := roundf(RISE * lift)
	for i in int(HURDLE.size.x):
		var x := HURDLE.position.x + i - ANCHOR.x
		if x < strip.x0 or x >= strip.x1:
			continue
		var top := floorf(x * 0.5) - HURDLE.size.y
		var column := Rect2(FRAME.x + HURDLE.position.x + i, ANCHOR.y + top + up, 1, HURDLE.size.y - up)
		strip.draw_texture_rect_region(SHEET, Rect2(x, top, 1, column.size.y), column)
	StandingStrips.draw_slice(strip, SHEET, Rect2(Vector2(FRAME.x * 2.0, 0), FRAME), -ANCHOR)


func _make_body() -> StaticBody2D:
	var back := Vector2(CampaignGate.DEPTH, -CampaignGate.DEPTH * 0.5)
	var a := Vector2(-HALF_WIDTH, -HALF_WIDTH * 0.5)
	var shape := ConvexPolygonShape2D.new()
	shape.points = PackedVector2Array([a, -a, -a + back, a + back])
	var node := CollisionShape2D.new()
	node.shape = shape
	var body := StaticBody2D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.add_child(node)
	return body
