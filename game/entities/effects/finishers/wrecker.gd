extends FinisherAct
## Full Clearance (Thud & Daughters): a wrecking ball swings through the room on its chain and back
## again, the ceiling comes down after it, and then somebody drops the ball.

const BRICKS: Array[int] = [4, 6, 8, 10]
## Each swing: when it enters and how long it takes to cross.
const SWINGS: Array[float] = [0.28, 0.72]
const CROSS := 0.32
const STEPS := 4
const DROP := 1.3
const IRON := Color(0.3, 0.31, 0.36)
const DUST := Color(0.95, 0.8, 0.6)
const BRICK := Color(0.68, 0.32, 0.24)
const PIVOT := Vector2(0, -260)


func plan(targets: Array[Vector2]) -> void:
	first = 0.5
	last = 1.12
	for s in SWINGS.size():
		for j in STEPS:
			var k := (float(j) + 0.5) / STEPS
			f._hit(SWINGS[s] + CROSS * k, _swing(s, k), f.radius * 0.45, 0.15, DUST)
	plan_marks(targets, BRICKS[f.tier], 28.0, 0.2, BRICK.lightened(0.2))
	plan_big(DROP, 0.5, DUST)


## Where the ball is over the floor, k of the way through a swing.
func _swing(s: int, k: float) -> Vector2:
	var side := -1.0 if s == 0 else 1.0
	return Vector2(lerpf(side, -side, k) * f.radius, (-10.0 if s == 0 else 12.0))


func _ball() -> Vector3:
	var t := f._t
	if t < SWINGS[0]:
		var k := t / SWINGS[0]
		return Vector3(-f.radius * lerpf(1.7, 1.0, k * k), -10.0, lerpf(110.0, 34.0, k * k))
	for s in SWINGS.size():
		var k := (t - SWINGS[s]) / CROSS
		if k >= 0.0 and k <= 1.0:
			var p := _swing(s, k)
			return Vector3(p.x, p.y, 6.0 + 28.0 * pow(absf(k * 2.0 - 1.0), 2.0))
	if t < SWINGS[1]:
		# Hanging at the far end of the swing, thinking about it.
		var k := (t - SWINGS[0] - CROSS) / (SWINGS[1] - SWINGS[0] - CROSS)
		var arc := sin(k * PI)
		return Vector3(f.radius * (1.0 + 0.2 * arc), lerpf(-10.0, 12.0, k), 34.0 + 16.0 * arc)
	if t < DROP:
		var k := clampf((t - SWINGS[1] - CROSS) / (DROP - 0.1 - SWINGS[1] - CROSS), 0.0, 1.0)
		var fall := ramp(DROP - 0.1, 0.1)
		return Vector3(-f.radius * (1.0 - smoothstep(0.0, 1.0, k)), lerpf(12.0, -20.0, k), lerpf(34.0, 120.0, sin(k * PI * 0.5)) * (1.0 - fall * fall))
	var bounce := absf(sin(ramp(DROP, ECHO) * PI)) * (22.0 if f.tier >= 2 else 6.0)
	return Vector3(0, -20, bounce)


func fx(at: Vector2) -> void:
	for s in SWINGS.size():
		for j in STEPS:
			var k := (float(j) + 0.5) / STEPS
			if f._due("swing%d_%d" % [s, j], SWINGS[s] + CROSS * k):
				dust(at + _swing(s, k), 7, 90.0)
				f._chips(at + _swing(s, k), 5, [Color(0.5, 0.45, 0.4), BRICK])
	for i in f._marks.size():
		if f._due("brick%d" % i, mark_at(i)):
			f._chips(at + f._marks[i], 9, [BRICK, BRICK.darkened(0.3), Color(0.8, 0.76, 0.7)])
	for blow in bigs():
		if f._due("drop%d" % blow, DROP + ECHO * blow):
			dust(at, 28 - 10 * blow, 200.0)
			var rubble: Array[Color] = [BRICK, Color(0.5, 0.45, 0.4), Color(0.5, 0.45, 0.4, 0.0)]
			ring_burst(at, 30, rubble, 3.4, false)


func draw() -> void:
	var b := _ball()
	var fade := 1.0 - ramp(1.55, 0.14)
	wave(ramp(DROP, 0.35), DUST, 3.0)
	if f._t >= DROP:
		# The floor gives a little.
		for j in 9:
			var a := TAU * (float(j) + hash01(j) * 0.6) / 9.0
			var from := Vector2(cos(a), sin(a) * PixelBrush.ISO) * 14.0
			var to := from * lerpf(1.0, 4.0 + 2.0 * hash01(j + 20), ramp(DROP, 0.1))
			var bend := from.lerp(to, 0.5) + from.orthogonal() * 0.35 * (hash01(j + 40) - 0.5)
			PixelBrush.line(f, from, bend, Color(0.05, 0.03, 0.03, 0.8 * fade), 3)
			PixelBrush.line(f, bend, to, Color(0.05, 0.03, 0.03, 0.8 * fade), 1)
	if f._t < SWINGS[0] + 0.05:
		# The swing's path, chalked on the floor.
		var a := 0.3 + 0.5 * f._t / SWINGS[0]
		for j in 25:
			if j % 2 == 0:
				var x := lerpf(-f.radius, f.radius, float(j) / 24.0)
				rect(x - 3, -34, 6, 2, Color(1.0, 0.8, 0.3, a))
				rect(x - 3, 34, 6, 2, Color(1.0, 0.8, 0.3, a))
	shadow(Vector2(b.x, b.y), 22.0 * clampf(1.0 - b.z / 200.0, 0.3, 1.0), fade)
	for i in f._marks.size():
		_draw_brick(i)
	_draw_ball(Vector2(b.x, b.y - b.z), fade)


func _draw_brick(i: int) -> void:
	var land := mark_at(i)
	var k := (f._t - (land - 0.3)) / 0.3
	if k <= 0.0 or k >= 1.0:
		return
	var m := f._marks[i].round()
	f._ring(m, 12.0 - 5.0 * k, Color(BRICK.lightened(0.3), 0.7 * k), 1.0)
	shadow(m, 7.0 * k, k)
	var c := m + Vector2(roundf(sin(i * 3.0) * 6.0 * (1.0 - k)), -160.0 * (1.0 - k * k))
	# A lump of wall: two courses and the plaster still on it.
	box(c.x - 8, c.y - 12, 16, 12, BRICK)
	rect(c.x - 8, c.y - 7, 16, 1, Color(0.78, 0.72, 0.66))
	rect(c.x - 1, c.y - 12, 1, 5, Color(0.78, 0.72, 0.66))
	rect(c.x + 4, c.y - 6, 1, 6, Color(0.78, 0.72, 0.66))
	rect(c.x - 5, c.y - 6, 1, 6, Color(0.78, 0.72, 0.66))
	rect(c.x - 8, c.y - 12, 5, 3, Color(0.75, 0.8, 0.7))


func _draw_ball(floor_point: Vector2, fade: float) -> void:
	var r := 20.0
	var c := (floor_point + Vector2(0, -r + 2.0)).round()
	# Motion: two fading ghosts behind it while it swings.
	for s in SWINGS.size():
		var k := (f._t - SWINGS[s]) / CROSS
		if k > 0.0 and k < 1.0:
			var back := 1.0 if s == 1 else -1.0
			for g in 3:
				PixelBrush.disc(f, c + Vector2(back * 13.0 * (g + 1), -2.0 * g), r - 3.0 * g, r - 3.0 * g, Color(DUST, 0.2 - 0.05 * g))
	var top := c + Vector2(0, -r - 3)
	var links := int(top.distance_to(PIVOT) / 5.0)
	for j in links:
		var p := top.lerp(PIVOT, float(j) / links)
		PixelBrush.dot(f, p - Vector2(1, 1), Color(OUTLINE, fade), 5 if j % 2 else 4)
		PixelBrush.dot(f, p, Color(IRON.lightened(0.35 if j % 2 else 0.1), fade), 3 if j % 2 else 2)
	box(c.x - 4, c.y - r - 4, 8, 6, Color(IRON.lightened(0.15), fade))
	PixelBrush.disc(f, c, r + 1.0, r + 1.0, Color(OUTLINE, fade))
	PixelBrush.disc(f, c, r, r, Color(IRON.darkened(0.35), fade))
	PixelBrush.disc(f, c + Vector2(-2, -2), r - 3.0, r - 3.0, Color(IRON, fade))
	PixelBrush.disc(f, c + Vector2(-6, -7), 8.0, 7.0, Color(IRON.lightened(0.25), fade))
	PixelBrush.disc(f, c + Vector2(-8, -9), 3.0, 2.5, Color(0.85, 0.88, 0.95, fade))
	# Company colours, chipped by use.
	for x in range(-int(r) + 1, int(r)):
		var y := roundf(sqrt(maxf(0.0, r * r - x * x)) * 0.28) + 2.0
		if (x + 40) % 8 < 4:
			rect(c.x + x, c.y + y, 1, 5, Color(0.95, 0.72, 0.2, fade))
		else:
			rect(c.x + x, c.y + y, 1, 5, Color(0.12, 0.11, 0.12, fade))
