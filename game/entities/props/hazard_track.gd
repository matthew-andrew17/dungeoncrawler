class_name HazardTrack
extends Node2D
## The painted path of a MovingHazard on the floor: a dashed hazard-yellow line with end stops, so the
## sweep reads before anything moves. Static: drawn once.

var a := Vector2.ZERO
var b := Vector2.ZERO


func setup(p_a: Vector2, p_b: Vector2) -> HazardTrack:
	a = p_a
	b = p_b
	return self


func _draw() -> void:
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
