extends FinisherAct
## Peer Review (Doctor Ampersand): a brass coil unfolds behind the contestant and hums; the arc jumps
## from the coil to the nearest enemy and on down the queue, then the whole thing overloads.

const LINKS: Array[int] = [6, 8, 10, 12]
const SPOT := Vector2(-40, -14)
const TOP := Vector2(-40, -78)
const RISE := 0.28
const OVERLOAD := 1.18
const ARC := Color(0.5, 1.0, 0.92)
const VIOLET := Color(0.72, 0.5, 1.0)
const BRASS := Color(0.84, 0.62, 0.3)
const COPPER := Color(0.78, 0.4, 0.22)


func plan(targets: Array[Vector2]) -> void:
	first = 0.46
	last = 1.0
	plan_marks(targets, LINKS[f.tier], 30.0, 0.4, ARC)
	plan_big(OVERLOAD, 0.6, VIOLET)


func fx(at: Vector2) -> void:
	var spark: Array[Color] = [Color.WHITE, ARC, Color(VIOLET, 0.0)]
	if f._due("land", RISE):
		dust(at + SPOT, 9, 45.0)
	if f._t < OVERLOAD and f._due("hum%d" % int(f._t * 24.0), 0.0) and f._t > RISE:
		f._glow.emit(at + SPOT, Vector2(f._rng.randf_range(-60.0, 60.0), 0.0), 0.3, 1.8, 0.6, spark, {"z": 62.0, "vz": 30.0, "gravity": 160.0})
	for i in f._marks.size():
		if f._due("link%d" % i, mark_at(i)):
			for j in 12:
				f._glow.emit(at + f._marks[i], floor_dir() * f._rng.randf_range(40.0, 110.0), 0.4, 2.0, 0.6, spark,
					{"z": 8.0, "vz": f._rng.randf_range(20.0, 110.0), "gravity": 260.0, "shape": FxParticles.Shape.STREAK})
	for blow in bigs():
		if f._due("over%d" % blow, OVERLOAD + ECHO * blow):
			ring_burst(at, 44, spark, 2.8, true)


func draw() -> void:
	var fade := 1.0 - ramp(1.38, 0.15)
	var charge := ramp(RISE, first - RISE)
	shadow(SPOT + Vector2(0, 2), 20.0, ramp(0.0, RISE) * fade)
	if f._t < first:
		# The charge: a dotted meter closing round the reach.
		for j in 40:
			if float(j) / 40.0 < f._t / first:
				var a := TAU * float(j) / 40.0 - PI * 0.5
				PixelBrush.dot(f, Vector2(cos(a), sin(a) * PixelBrush.ISO) * f.radius, Color(ARC, 0.8), 2)
	_draw_machine(fade, charge)
	# The chain: every link so far stays lit, the newest burns brightest.
	for i in f._marks.size():
		var age := f._t - mark_at(i)
		if age < -0.03 or f._t > OVERLOAD + 0.1:
			continue
		var from := TOP if i == 0 else f._marks[i - 1] + Vector2(0, -8)
		var to := f._marks[i] + Vector2(0, -8)
		var hot := 1.0 - clampf(age / 0.16, 0.0, 1.0)
		_bolt(from, to, i, 0.4 + 0.6 * hot, 3 if hot > 0.0 else 1)
		if hot > 0.0:
			PixelBrush.disc(f, f._marks[i], 14.0 * hot, 7.0 * hot, Color(ARC, 0.4 * hot))
		f._ring(f._marks[i], 7.0 + 2.0 * sin(f._t * 40.0 + i), Color(ARC, 0.5), 1.0)
	for blow in bigs():
		var k := ramp(OVERLOAD + ECHO * blow, 0.3)
		if k > 0.0 and k < 1.0:
			wave(k, VIOLET if blow == 0 else ARC, 3.0)
			for j in 9:
				var a := TAU * (float(j) + hash01(j + blow * 9)) / 9.0
				_bolt(TOP.lerp(Vector2(0, -8), k), Vector2(cos(a), sin(a) * PixelBrush.ISO) * f.radius, j * 7 + blow, 1.0 - k, 3)


## A crooked arc from a to b that re-strikes thirty times a second.
func _bolt(a: Vector2, b: Vector2, key: int, alpha: float, width: int) -> void:
	var steps := maxi(4, int(a.distance_to(b) / 11.0))
	var n := (b - a).orthogonal().normalized()
	var strike := int(f._t * 30.0)
	for glow in 2:
		var p := a
		for j in range(1, steps + 1):
			var off := 0.0 if j == steps else (hash01(key * 101 + strike * 17 + j) - 0.5) * 13.0
			var q := a.lerp(b, float(j) / steps) + n * off
			if glow == 0:
				PixelBrush.line(f, p, q, Color(VIOLET if key % 2 else ARC, 0.55 * alpha), width + 2)
			else:
				PixelBrush.line(f, p, q, Color(1, 1, 1, alpha), maxi(1, width - 1))
			p = q


## The coil: an oak base with a dial, a copper winding, a brass ring on top that glows as it charges.
func _draw_machine(fade: float, charge: float) -> void:
	if fade <= 0.0:
		return
	var up := 1.0 - pow(1.0 - ramp(0.0, RISE), 3.0)
	var b := SPOT
	var shake := roundf(sin(f._t * 90.0) * charge) if f._t < OVERLOAD + 0.1 else 0.0
	box(b.x - 15, b.y - 12, 30, 13, Color(0.42, 0.26, 0.15, fade))
	rect(b.x - 15, b.y - 12, 30, 2, Color(0.6, 0.4, 0.24, fade))
	PixelBrush.disc(f, b + Vector2(-6, -5), 4.0, 4.0, Color(OUTLINE, fade))
	PixelBrush.disc(f, b + Vector2(-6, -5), 3.0, 3.0, Color(0.95, 0.93, 0.85, fade))
	PixelBrush.line(f, b + Vector2(-6, -5), b + Vector2(-6, -5) + Vector2.from_angle(-PI + PI * charge) * 3.0, Color(0.8, 0.1, 0.1, fade))
	for j in 3:
		PixelBrush.dot(f, b + Vector2(3 + j * 4, -6), Color(ARC if charge > 0.3 * j else ARC.darkened(0.7), fade), 2)
	# The column rises out of the base, winding by winding.
	var tall := roundf(44.0 * up)
	rect(b.x - 7 + shake, b.y - 12 - tall, 14, tall, Color(OUTLINE, fade))
	for y in int(tall):
		var c := COPPER if y % 3 else COPPER.darkened(0.45)
		rect(b.x - 6 + shake, b.y - 13 - y, 12, 1, Color(c, fade))
		if y % 3:
			rect(b.x - 5 + shake, b.y - 13 - y, 3, 1, Color(c.lightened(0.4), fade))
	var t := Vector2(b.x + shake, b.y - 18.0 - tall)
	PixelBrush.disc(f, t, 18.0, 8.0, Color(OUTLINE, fade))
	PixelBrush.disc(f, t, 17.0, 7.0, Color(BRASS.darkened(0.2), fade))
	PixelBrush.disc(f, t + Vector2(-2, -2), 13.0, 4.0, Color(BRASS.lightened(0.25), fade))
	PixelBrush.disc(f, t + Vector2(-3, -3), 7.0, 1.5, Color(1.0, 0.95, 0.8, fade))
	if charge > 0.0 and f._t < OVERLOAD + 0.12:
		PixelBrush.ring(f, t, 20.0 + 3.0 * sin(f._t * 30.0), Color(ARC, 0.7 * charge), 1)
		for j in 3:
			var a := hash01(int(f._t * 20.0) * 3 + j) * TAU
			_bolt(t, t + Vector2(cos(a) * 30.0, sin(a) * 18.0 - 4.0), j, 0.7 * charge, 1)
