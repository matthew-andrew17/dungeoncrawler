class_name ShotArt
extends RefCounted
## What a mob throws, drawn for a flying shot and a lobbed one alike (EnemyDefinition.shot): a stapled reply, a
## stinger, a returned parcel. Every one keeps a bright edge so it reads on a dark floor.

const KINDS: Array[StringName] = [&"letter", &"leaf", &"rag", &"stinger", &"grease", &"parcel", &"slate", &"straw", &"plank",
	&"web", &"ink", &"coal", &"sludge", &"plate", &"meatball", &"form", &"script",
	&"skull", &"gravy", &"bolt", &"bale", &"water", &"cobble", &"pigeon", &"coin"]


## `c` where it is, `dir` where it's going, `age` seconds in flight, `r` its size.
static func draw(ci: CanvasItem, kind: StringName, c: Vector2, dir: Vector2, age: float, r: float, color: Color) -> void:
	var turn := age * 13.0
	match kind:
		&"letter":
			# An envelope, going over and over: REPLY ALL.
			var w := 4.0 + 2.0 * absf(cos(turn * 0.7))
			_box(ci, c, w, 4.0, Color(0.96, 0.95, 0.9), Color(0.2, 0.3, 0.5))
			PixelBrush.line(ci, c + Vector2(-w + 1.0, -3), c, Color(0.45, 0.5, 0.65))
			PixelBrush.line(ci, c + Vector2(w - 1.0, -3), c, Color(0.45, 0.5, 0.65))
			PixelBrush.dot(ci, c + Vector2(-1, -1), Color(0.9, 0.2, 0.2), 2)
		&"form":
			_box(ci, c, 4.0, 5.0, Color(0.96, 0.96, 0.9), Color(0.25, 0.4, 0.35))
			for i in 3:
				PixelBrush.line(ci, c + Vector2(-2, -3 + i * 2), c + Vector2(2 - i, -3 + i * 2), Color(0.4, 0.5, 0.5))
			PixelBrush.dot(ci, c + Vector2(1, 2), Color(0.85, 0.2, 0.2), 2)
		&"script":
			# A script, pages flapping off the brad.
			var flap := absf(sin(turn)) * 5.0
			_box(ci, c, 4.0, 5.0, Color(0.97, 0.95, 0.88), Color(0.3, 0.25, 0.5))
			PixelBrush.line(ci, c + Vector2(-4, -5), c + Vector2(2.0, -5.0 - flap), Color(1, 1, 1), 2)
			PixelBrush.line(ci, c + Vector2(-2, -1), c + Vector2(2, -1), Color(0.8, 0.2, 0.25))
			PixelBrush.line(ci, c + Vector2(-2, 2), c + Vector2(1, 2), Color(0.4, 0.35, 0.5))
		&"leaf", &"stinger":
			var along := (Vector2.from_angle(dir.angle() + turn * 0.8) if kind == &"leaf" else dir) * (r + 2.0)
			var body := Color(0.4, 0.62, 0.22) if kind == &"leaf" else Color(0.16, 0.12, 0.06)
			PixelBrush.line(ci, c - along, c + along, Color(0.1, 0.1, 0.05), 4)
			PixelBrush.line(ci, c - along * 0.8, c + along * 0.6, body, 3)
			PixelBrush.line(ci, c - along * 0.7, c + along, Color(0.85, 1.0, 0.5) if kind == &"leaf" else Color(1.0, 0.85, 0.2), 1)
			if kind == &"stinger":
				PixelBrush.dot(ci, c + along, Color(1, 1, 1), 2)
		&"rag":
			# A scrap of dust sheet with ideas of its own.
			var last := c + dir * 4.0
			for i in 5:
				var p := c + dir * (1.0 - i * 4.0) + dir.orthogonal() * sin(turn - i * 1.1) * (1.0 + i)
				PixelBrush.line(ci, last, p, Color(0.45, 0.45, 0.55, 0.9 - i * 0.12), 6 - i)
				PixelBrush.line(ci, last, p, Color(0.93, 0.93, 0.9, 0.95 - i * 0.12), maxi(1, 4 - i))
				last = p
			PixelBrush.dot(ci, c + dir * 2.0 + Vector2(-2, -1), Color(0.1, 0.1, 0.15))
			PixelBrush.dot(ci, c + dir * 2.0 + Vector2(1, -1), Color(0.1, 0.1, 0.15))
		&"grease", &"sludge", &"ink":
			var ink := kind == &"ink"
			var tone := Color(0.16, 0.18, 0.42) if ink else (Color(0.9, 0.82, 0.56) if kind == &"grease" else color)
			for i in 3:
				var lag := c - dir * (3.0 + 4.0 * i) + Vector2(0, sin(turn * 1.4 + i * 2.0) * 2.0)
				PixelBrush.disc(ci, lag, r * (0.75 - 0.2 * i), r * (0.7 - 0.2 * i), tone.darkened(0.2))
			var wob := 0.8 * sin(turn * 1.5)
			PixelBrush.disc(ci, c, r + 1.0 + wob, r + 1.0 - wob, tone.darkened(0.55))
			PixelBrush.disc(ci, c, r + wob, r - wob, tone)
			PixelBrush.dot(ci, c + Vector2(-2, -2), Color(0.75, 0.8, 1.0) if ink else tone.lightened(0.65), 2)
		&"parcel":
			_box(ci, c, 5.0, 4.0 + absf(sin(turn)), Color(0.76, 0.56, 0.34), Color(0.3, 0.2, 0.1))
			PixelBrush.line(ci, c + Vector2(-4, 0), c + Vector2(4, 0), Color(0.93, 0.85, 0.66), 1)
			PixelBrush.dot(ci, c + Vector2(1, -3), Color(0.9, 0.2, 0.2), 2)
		&"slate":
			# The governess's correction: a slate with today's line on it, and the chill it carries.
			for i in 3:
				PixelBrush.disc(ci, c - dir * (5.0 + 4.0 * i), 4.0 - i, 4.0 - i, Color(0.62, 0.45, 0.95, 0.4 - i * 0.1))
			_box(ci, c, 5.0, 4.0, Color(0.16, 0.17, 0.24), Color(0.68, 0.5, 0.3))
			PixelBrush.line(ci, c + Vector2(-3, -1), c + Vector2(3, -1), Color(0.95, 0.95, 1.0))
			PixelBrush.line(ci, c + Vector2(-3, 1), c + Vector2(1, 1), Color(0.95, 0.95, 1.0))
		&"straw":
			# A bale's worth, badly tied.
			for i in 5:
				var d := Vector2.from_angle(turn * 0.6 + i * 0.32) * (6.0 - absf(i - 2))
				PixelBrush.line(ci, c - d, c + d, Color(0.95, 0.8, 0.38) if i % 2 == 0 else Color(0.66, 0.5, 0.2), 1)
			PixelBrush.disc(ci, c, 2.0, 2.0, Color(0.5, 0.2, 0.16))
		&"plank":
			var d := Vector2.from_angle(turn * 0.8) * 8.0
			PixelBrush.line(ci, c - d, c + d, Color(0.25, 0.16, 0.08), 5)
			PixelBrush.line(ci, c - d * 0.92, c + d * 0.92, Color(0.78, 0.6, 0.36), 3)
			PixelBrush.dot(ci, c + d * 0.7, Color(0.85, 0.87, 0.9), 1)
			PixelBrush.dot(ci, c - d * 0.7, Color(0.85, 0.87, 0.9), 1)
		&"web":
			for i in 4:
				var d := Vector2.from_angle(turn * 0.4 + i * PI / 4.0) * (r + 3.0)
				PixelBrush.line(ci, c - d, c + d, Color(0.86, 0.9, 0.98, 0.85))
			PixelBrush.ring(ci, c, r + 1.0, Color(0.95, 0.97, 1.0))
			PixelBrush.disc(ci, c, 2.0, 2.0, Color(1, 1, 1))
		&"coal":
			PixelBrush.flame(ci, c + Vector2(0, 3), r * 1.8, r * 3.2, age * 14.0, 0.95)
			PixelBrush.disc(ci, c, r, r, Color(0.2, 0.1, 0.08))
			PixelBrush.dot(ci, c + Vector2(-2, 0), Color(1.0, 0.6, 0.15), 2)
			PixelBrush.dot(ci, c + Vector2(1, -2), Color(1.0, 0.85, 0.4), 1)
		&"plate":
			var h := 1.0 + 4.0 * absf(sin(turn * 0.8))
			PixelBrush.disc(ci, c, 6.0, h + 1.0, Color(0.3, 0.34, 0.5))
			PixelBrush.disc(ci, c, 5.0, h, Color(0.94, 0.95, 0.98))
			PixelBrush.disc(ci, c, 3.0, maxf(0.0, h - 2.0), Color(0.6, 0.7, 0.9))
		&"meatball":
			PixelBrush.blob(ci, c, r + 1.5, Color(0.55, 0.3, 0.17))
			PixelBrush.dot(ci, c + Vector2(-2, -2), Color(0.85, 0.55, 0.35), 2)
			PixelBrush.dot(ci, c + Vector2.from_angle(turn) * 2.0, Color(0.3, 0.14, 0.08), 1)
			PixelBrush.dot(ci, c - dir * 6.0 + Vector2(0, 2), Color(0.72, 0.16, 0.08), 2)
		&"skull":
			# The Curator's: it looks at you, whichever way up it is.
			var up := Vector2.from_angle(turn * 0.6)
			PixelBrush.disc(ci, c, r + 1.0, r + 1.0, Color(0.14, 0.11, 0.14))
			PixelBrush.disc(ci, c, r, r, Color(0.93, 0.9, 0.78))
			PixelBrush.disc(ci, c + up * r * 0.75, r * 0.6, r * 0.5, Color(0.84, 0.8, 0.66))
			for s: float in [-1.0, 1.0]:
				PixelBrush.disc(ci, c + up.orthogonal() * s * r * 0.42 + up * r * 0.1, r * 0.28, r * 0.28, Color(0.14, 0.06, 0.08))
				PixelBrush.dot(ci, c + up.orthogonal() * s * r * 0.42 + up * r * 0.1, Color(1.0, 0.7, 0.25), 1)
		&"gravy":
			PixelBrush.blob(ci, c, r + 2.0 + sin(turn), Color(0.46, 0.27, 0.12))
			PixelBrush.disc(ci, c - dir * 7.0, r * 0.6, r * 0.5, Color(0.36, 0.2, 0.09))
			PixelBrush.dot(ci, c + Vector2(-2, -3), Color(0.86, 0.62, 0.36), 2)
		&"bolt":
			# A crossbow bolt coming down, fletching up.
			var d := Vector2(dir.x * 0.4, 1.0).normalized() * 8.0
			PixelBrush.line(ci, c - d, c + d, Color(0.12, 0.08, 0.06), 4)
			PixelBrush.line(ci, c - d, c + d * 0.7, Color(0.62, 0.42, 0.24), 2)
			PixelBrush.line(ci, c + d * 0.6, c + d, Color(0.92, 0.94, 1.0), 2)
			PixelBrush.line(ci, c - d + Vector2(-2, 0), c - d + Vector2(2, 0), Color(0.82, 0.2, 0.2), 2)
		&"bale":
			# Round, rolling, tied twice.
			PixelBrush.disc(ci, c, r + 1.0, r + 1.0, Color(0.28, 0.18, 0.08))
			PixelBrush.disc(ci, c, r, r, Color(0.86, 0.68, 0.3))
			PixelBrush.disc(ci, c + Vector2(-2, -2), r * 0.7, r * 0.7, Color(0.95, 0.8, 0.42))
			for i in 3:
				var d := Vector2.from_angle(turn * 0.5 + i * TAU / 3.0)
				PixelBrush.line(ci, c + d * r * 0.25, c + d.rotated(0.9) * r * 0.85, Color(0.6, 0.43, 0.18), 2)
		&"water":
			for i in 3:
				PixelBrush.disc(ci, c - dir * 5.0 * i, r - i, r - i, Color(0.4, 0.75, 0.9, 0.9 - i * 0.25))
			PixelBrush.disc(ci, c, r * 0.6, r * 0.6, Color(0.93, 1.0, 1.0))
		&"cobble":
			# A cobblestone, still with some street on it.
			PixelBrush.disc(ci, c, r + 1.0, r + 1.0, Color(0.14, 0.13, 0.17))
			PixelBrush.disc(ci, c, r, r, Color(0.5, 0.51, 0.58))
			PixelBrush.disc(ci, c + Vector2(-1, -1), r * 0.55, r * 0.5, Color(0.76, 0.78, 0.85))
			PixelBrush.dot(ci, c + Vector2.from_angle(turn) * r * 0.7, Color(0.24, 0.2, 0.18), 2)
		&"pigeon":
			# A pigeon, on business.
			var flap := sin(age * 26.0) * 5.0
			var side := dir.orthogonal()
			for s: float in [-1.0, 1.0]:
				PixelBrush.line(ci, c, c + side * s * 6.0 - dir * 2.0 + Vector2(0, -flap), Color(0.12, 0.12, 0.18), 4)
				PixelBrush.line(ci, c, c + side * s * 6.0 - dir * 2.0 + Vector2(0, -flap), Color(0.72, 0.76, 0.86), 2)
			PixelBrush.line(ci, c - dir * 5.0, c + dir * 3.0, Color(0.12, 0.12, 0.18), 5)
			PixelBrush.line(ci, c - dir * 5.0, c + dir * 3.0, Color(0.55, 0.6, 0.72), 3)
			PixelBrush.disc(ci, c + dir * 4.0, 2.0, 2.0, Color(0.36, 0.55, 0.52))
			PixelBrush.dot(ci, c + dir * 6.0, Color(1.0, 0.65, 0.2), 2)
		&"coin":
			# A gold crown the size of a saucer, spinning.
			var w := maxf(1.0, r * absf(cos(turn * 0.8)))
			PixelBrush.disc(ci, c, w + 1.0, r + 1.0, Color(0.35, 0.2, 0.05))
			PixelBrush.disc(ci, c, w, r, Color(0.96, 0.76, 0.24))
			if w > 2.0:
				PixelBrush.disc(ci, c, w * 0.55, r * 0.55, Color(1.0, 0.93, 0.6))


static func _box(ci: CanvasItem, c: Vector2, w: float, h: float, fill: Color, edge: Color) -> void:
	var o := (c - Vector2(w, h)).round()
	var s := (Vector2(w, h) * 2.0).round()
	ci.draw_rect(Rect2(o - Vector2.ONE, s + Vector2(2, 2)), edge)
	ci.draw_rect(Rect2(o, s), fill)
