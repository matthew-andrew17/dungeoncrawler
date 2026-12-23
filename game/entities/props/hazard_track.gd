class_name HazardTrack
extends Node2D
## The painted path of a MovingHazard on the floor: a dashed hazard-yellow line with end stops, so the
## sweep reads before anything moves. The Sewers' skip runs on rails instead, let into the paving with a
## stop at each end. Static: drawn once.

## Looks that run on rails, and how far short of the last cells' middles they turn round (cells), clear of the stops.
const RAILS: Array[String] = ["skip"]
const RAIL_INSET := 0.35

var a := Vector2.ZERO
var b := Vector2.ZERO
var look := ""
## Cells from a to b.
var cells := 0


func setup(p_a: Vector2, p_b: Vector2, p_look := "", p_cells := 0) -> HazardTrack:
	a = p_a
	b = p_b
	look = p_look
	cells = p_cells
	return self


func _draw() -> void:
	if RAILS.has(look) and cells > 0:
		_draw_rails()
		return
	var len := a.distance_to(b)
	var dir := (b - a) / maxf(len, 1.0)
	var d := 0.0
	while d < len:
		draw_line(a + dir * d, a + dir * minf(d + 6.0, len), Color(0.95, 0.75, 0.15, 0.45), 2.0)
		d += 10.0
	for end: Vector2 in [a, b]:
		draw_set_transform(end, 0.0, Vector2(1.0, 0.5))
		FastDraw.ring(self, Vector2.ZERO, 6.0, Color(0.95, 0.75, 0.15, 0.6), 1.0)
		draw_set_transform(Vector2.ZERO)


func _draw_rails() -> void:
	var along_x := (b.x - a.x) * (b.y - a.y) > 0.0
	for i in cells + 1:
		var at := a.lerp(b, float(i) / cells)
		SewerWorks.draw(self, SewerWorks.RAIL, absi(hash(Vector2i(at))) % 3 + (0 if along_x else 3), at)
	# The stop's "far" picture is the end further down the screen.
	var low := a if a.y < b.y else b
	var high := b if a.y < b.y else a
	SewerWorks.draw(self, SewerWorks.FIXED, 0 if along_x else 2, low)
	SewerWorks.draw(self, SewerWorks.FIXED, 1 if along_x else 3, high)
