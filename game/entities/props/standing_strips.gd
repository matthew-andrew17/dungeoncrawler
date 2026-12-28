class_name StandingStrips
extends Node2D
## Something wide drawn in upright strips, each sorted by the ground under that part of it. One node has one place in
## the y-sort, so a house or a gate that runs across the screen at a slant used to cover whoever stood next to its far
## half (playtest 2026-12-27: "windows render over character"). In strips, whoever is in front of the wall beside
## them is in front of the picture too. The owner paints each strip: `paint.call(strip)`, in the owner's own coordinates.

## Half a floor tile: a strip then never reaches over the wall tile next to its own.
const WIDTH := 16.0


class Strip:
	extends Node2D
	## The slice of the owner's picture this one shows: from x0 to x1, in the owner's coordinates.
	var x0 := 0.0
	var x1 := 0.0
	var paint: Callable

	func _draw() -> void:
		# Drawn in the owner's coordinates, wherever the strip itself stands.
		draw_set_transform(-position)
		paint.call(self)


## Fills [from_x, to_x) with strips. `ground.call(x)` is the y of the front of its footprint at x.
func setup(from_x: float, to_x: float, ground: Callable, paint: Callable) -> StandingStrips:
	name = "Strips"
	y_sort_enabled = true
	var x := from_x
	while x < to_x:
		var strip := Strip.new()
		strip.x0 = x
		strip.x1 = minf(x + WIDTH, to_x)
		strip.paint = paint
		# The far end of its bit of wall, so it never covers someone standing against the wall; just past the
		# middle of its own wall tile, so it does cover that.
		strip.position = Vector2(x, minf(float(ground.call(strip.x0)), float(ground.call(strip.x1))) + 0.5)
		add_child(strip)
		x += WIDTH
	return self


## A strip of a texture: `region` drawn with its top left corner at `at`.
static func draw_slice(strip: Strip, texture: Texture2D, region: Rect2, at: Vector2) -> void:
	var from := maxf(strip.x0, at.x)
	var to := minf(strip.x1, at.x + region.size.x)
	if to > from:
		strip.draw_texture_rect_region(texture, Rect2(from, at.y, to - from, region.size.y),
			Rect2(region.position.x + from - at.x, region.position.y, to - from, region.size.y))


## A filled polygon cut to the strip; `uvs` (optional) are carried along the cuts.
static func draw_shape(strip: Strip, points: PackedVector2Array, color: Color, uvs := PackedVector2Array(), texture: Texture2D = null) -> void:
	var cut := clip(points, uvs, strip.x0, strip.x1)
	var pts: PackedVector2Array = cut[0]
	if pts.size() < 3:
		return
	strip.draw_polygon(pts, PackedColorArray([color]), cut[1], texture)


static func draw_stroke(strip: Strip, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	if a.x > b.x:
		var swap := a
		a = b
		b = swap
	if b.x < strip.x0 or a.x >= strip.x1:
		return
	var run := b.x - a.x
	if run < 0.01:
		strip.draw_line(a, b, color, width)
		return
	strip.draw_line(a.lerp(b, clampf((strip.x0 - a.x) / run, 0.0, 1.0)), a.lerp(b, clampf((strip.x1 - a.x) / run, 0.0, 1.0)), color, width)


## A convex polygon (and its uvs) between two upright lines: [points, uvs].
static func clip(points: PackedVector2Array, uvs: PackedVector2Array, x0: float, x1: float) -> Array:
	var pts := points
	var tex := uvs
	for side: Array in [[x0, 1.0], [x1, -1.0]]:
		var edge: float = side[0]
		var keep: float = side[1]
		var out := PackedVector2Array()
		var out_uv := PackedVector2Array()
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			var a_in := (a.x - edge) * keep >= 0.0
			var b_in := (b.x - edge) * keep >= 0.0
			if a_in:
				out.append(a)
				if not tex.is_empty():
					out_uv.append(tex[i])
			if a_in != b_in:
				var t := (edge - a.x) / (b.x - a.x)
				out.append(a.lerp(b, t))
				if not tex.is_empty():
					out_uv.append(tex[i].lerp(tex[(i + 1) % tex.size()], t))
		pts = _tidy(out, out_uv)
		tex = out_uv
	return [pts, tex]


## Drops doubled corners (a cut exactly through one), which can't be triangulated.
static func _tidy(pts: PackedVector2Array, uvs: PackedVector2Array) -> PackedVector2Array:
	for i in range(pts.size() - 1, -1, -1):
		if pts.size() > 1 and pts[i].distance_squared_to(pts[(i + 1) % pts.size()]) < 0.0001:
			pts.remove_at(i)
			if not uvs.is_empty():
				uvs.remove_at(i)
	return pts
