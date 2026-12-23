extends FinisherAct
## The Encore (Lady Decibel): two speaker stacks drop either side of the contestant and every beat rolls
## out through the whole room; then the bass comes in. No aimed blows at all: the bigger the crowd, the
## better it plays.

const BEATS: Array[int] = [4, 5, 6, 7]
const LAND := 0.22
const DROP := 1.24
const PINK := Color(1.0, 0.35, 0.6)
const GOLD := Color(1.0, 0.82, 0.35)
const STACKS: Array[Vector2] = [Vector2(-52, -6), Vector2(52, -6)]


func plan(_targets: Array[Vector2]) -> void:
	first = 0.4
	last = 1.02
	count = BEATS[f.tier]
	for i in count:
		f._hit(mark_at(i), Vector2.ZERO, f.radius, 0.12, PINK if i % 2 == 0 else GOLD)
	plan_big(DROP, 0.55, PINK)


func fx(at: Vector2) -> void:
	if f._due("land", LAND):
		for s in STACKS:
			dust(at + s, 10, 55.0)
	for i in count:
		if f._due("beat%d" % i, mark_at(i)):
			# The floor jumps: grit thrown up all over the reach.
			for j in 16:
				var out := floor_dir() * f.radius * sqrt(f._rng.randf())
				f._dust.emit(at + out, Vector2.ZERO, 0.35, 1.8, 1.2, FxParticles.DUST, {"z": 1.0, "vz": 60.0, "gravity": 340.0, "shape": FxParticles.Shape.SQUARE})
	for blow in bigs():
		if f._due("drop%d" % blow, DROP + ECHO * blow):
			var hot: Array[Color] = [Color.WHITE, PINK if blow == 0 else GOLD, Color(PINK, 0.0)]
			ring_burst(at, 46, hot, 3.0, true)
	if f._due("jets", DROP):
		for s in STACKS:
			for j in 16:
				f._glow.emit(at + s + Vector2(f._rng.randf_range(-6.0, 6.0), -2.0), Vector2(f._rng.randf_range(-18.0, 18.0), 0.0), f._rng.randf_range(0.4, 0.7), 4.5, 1.2,
					FxParticles.FIRE, {"z": 56.0, "vz": f._rng.randf_range(80.0, 170.0), "gravity": -10.0, "drag": 1.2})


## 1 on the beat, falling to 0 before the next.
func _thump() -> float:
	var out := 0.0
	for i in count:
		var age := f._t - mark_at(i)
		if age >= 0.0:
			out = maxf(out, 1.0 - age / 0.09)
	if f._t >= DROP:
		out = maxf(out, 1.0 - (f._t - DROP) / 0.2)
	return clampf(out, 0.0, 1.0)


func draw() -> void:
	var fade := 1.0 - ramp(1.48, 0.15)
	var on := ramp(LAND, 0.12) * fade
	# Two spotlights crossing on the performer.
	for side: float in [-1.0, 1.0]:
		var sway := sin(f._t * 5.0) * 14.0 * side
		f.draw_colored_polygon(PackedVector2Array([Vector2(side * 90.0 - 3, -220), Vector2(side * 90.0 + 3, -220), Vector2(sway + 24, 0), Vector2(sway - 24, 0)]),
			Color(PINK if side < 0.0 else GOLD, 0.12 * on))
		PixelBrush.disc(f, Vector2(sway, 0), 24.0, 12.0, Color(PINK if side < 0.0 else GOLD, 0.2 * on))
	for i in count:
		var k := ramp(mark_at(i), 0.34)
		var c := PINK if i % 2 == 0 else GOLD
		wave(k, c, 3.0)
		wave(k * 0.82, c.lightened(0.4), 1.0)
	for blow in bigs():
		for j in 3:
			wave(ramp(DROP + ECHO * blow + 0.05 * j, 0.34), Color.WHITE if j == 0 else PINK, 3.0 - j)
	_draw_meter(on)
	for s in STACKS:
		_draw_stack(s, fade)


## The level meter on the floor's front edge: bars that jump with the beat.
func _draw_meter(alpha: float) -> void:
	if alpha <= 0.0:
		return
	var thump := _thump()
	for j in 24:
		var a := PI * (float(j) + 0.5) / 24.0
		var p := Vector2(cos(a), sin(a) * PixelBrush.ISO) * f.radius
		var h := 2 + int((2.0 + 9.0 * hash01(j + int(f._t * 12.0) * 31)) * (0.35 + 0.65 * thump))
		for y in h:
			var c := Color(0.4, 1.0, 0.6) if y < 5 else (GOLD if y < 8 else PINK)
			rect(p.x - 2, p.y - y * 2, 4, 1, Color(c, 0.8 * alpha))


## A stack: two cabinets, a horn on top, cones that punch out on the beat.
func _draw_stack(spot: Vector2, fade: float) -> void:
	if fade <= 0.0:
		return
	var drop := ramp(0.0, LAND)
	var thump := _thump()
	var c := (spot + Vector2(0, -200.0 * (1.0 - drop * drop) - roundf(2.0 * thump))).round()
	shadow(spot + Vector2(0, 2), 19.0, drop * fade)
	var cab := Color(0.2, 0.18, 0.23, fade)
	box(c.x - 15, c.y - 27, 30, 28, cab)
	box(c.x - 13, c.y - 50, 26, 22, cab.lightened(0.05))
	for corner: float in [-15.0, 12.0]:
		rect(c.x + corner, c.y - 27, 3, 3, Color(0.75, 0.75, 0.8, fade))
		rect(c.x + corner, c.y - 2, 3, 3, Color(0.75, 0.75, 0.8, fade))
	_cone(c + Vector2(0, -13), 11.0, thump, fade)
	_cone(c + Vector2(-5, -39), 6.0, thump, fade)
	_cone(c + Vector2(7, -39), 4.0, thump, fade)
	rect(c.x - 11, c.y - 48, 6, 1, Color(PINK, fade))
	# The horn: flared, brass, pointed at the back row.
	for y in 9:
		var half := 3.0 + y * 1.1
		rect(c.x - half - 1, c.y - 52 - y, half * 2.0 + 2, 1, Color(OUTLINE, fade))
		rect(c.x - half, c.y - 52 - y, half * 2.0, 1, Color(GOLD.darkened(0.3 - 0.03 * y), fade))
	PixelBrush.disc(f, c + Vector2(0, -61), 13.0, 4.0, Color(OUTLINE, fade))
	PixelBrush.disc(f, c + Vector2(0, -61), 11.0, 3.0, Color(GOLD.darkened(0.55), fade))


func _cone(p: Vector2, r: float, thump: float, fade: float) -> void:
	var rr := r + roundf(1.5 * thump)
	PixelBrush.disc(f, p, rr + 1.0, rr + 1.0, Color(0.6, 0.6, 0.66, fade))
	PixelBrush.disc(f, p, rr, rr, Color(0.08, 0.07, 0.09, fade))
	PixelBrush.disc(f, p + Vector2(0, 1), rr * 0.72, rr * 0.72, Color(0.3, 0.27, 0.33, fade))
	PixelBrush.disc(f, p, rr * 0.4, rr * 0.4, Color(PINK.lerp(Color.WHITE, thump) if thump > 0.1 else Color(0.5, 0.46, 0.55), fade))
