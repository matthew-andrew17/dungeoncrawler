class_name FinisherAct
extends RefCounted
## One finisher style in a file of its own (Finisher.ACTS). The Finisher keeps the clock, the hits, the
## letterbox and the particle layers; an act says what hits where and when (plan), throws the particles
## (fx) and draws the picture (draw). Most acts are "marks, then the big one": a blow for each of the
## nearest enemies between FIRST and LAST, then the whole ring at BIG.

const OUTLINE := Color(0.06, 0.04, 0.05)
## A second, smaller big one follows this much later from sponsorship tier 2.
const ECHO := 0.16

var f: Finisher
## When the first and the last mark land, and how many marks there are.
var first := 0.5
var last := 1.0
var count := 0


func setup(finisher: Finisher) -> void:
	f = finisher


## Fills in the hits (f._hit) and marks (f._marks).
func plan(_targets: Array[Vector2]) -> void:
	pass


## Particles on the move's beats; at is the contestant's spot in the world.
func fx(_at: Vector2) -> void:
	pass


func draw() -> void:
	pass


## A blow for each of the n nearest enemies (scattered when there aren't that many).
func plan_marks(targets: Array[Vector2], n: int, blow_radius: float, mult: float, color: Color) -> void:
	count = n
	for i in n:
		var p := f._target_or_scatter(targets, i, n, 0.35, 0.9)
		f._marks.append(p)
		f._hit(mark_at(i), p, blow_radius, mult, color)


## The whole ring, and its echo from tier 2.
func plan_big(at: float, mult: float, color: Color) -> void:
	f._hit(at, Vector2.ZERO, f.radius, mult, color)
	if f.tier >= 2:
		f._hit(at + ECHO, Vector2.ZERO, f.radius, 0.1, color.lightened(0.3))


func bigs() -> int:
	return 2 if f.tier >= 2 else 1


func mark_at(i: int) -> float:
	return lerpf(first, last, float(i) / float(maxi(1, count - 1)))


## 0 at start, 1 after length seconds.
func ramp(start: float, length: float) -> float:
	return clampf((f._t - start) / length, 0.0, 1.0)


## A random direction along the floor.
func floor_dir() -> Vector2:
	return Vector2.from_angle(f._rng.randf() * TAU) * Vector2(1.0, 0.55)


## Same number every time for the same i: jitter for drawing without touching the move's dice.
static func hash01(i: int) -> float:
	return fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)


## A puff of dust rolling out from a landing.
func dust(at: Vector2, n: int, speed: float) -> void:
	for i in n:
		var out := floor_dir()
		f._dust.emit(at + out * 8.0, out * speed * f._rng.randf_range(0.6, 1.2), 0.55, 4.0, 10.0, FxParticles.DUST,
			{"z": 1.0, "vz": 8.0, "drag": 3.0})


## A ring of particles racing out over the floor to the edge of the reach.
func ring_burst(at: Vector2, n: int, ramp_colors: Array[Color], size: float, glow: bool) -> void:
	for i in n:
		var out := Vector2.from_angle(TAU * float(i) / n + f._rng.randf() * 0.1) * Vector2(1.0, 0.55)
		(f._glow if glow else f._dust).emit(at + out * 12.0, out * f.radius * f._rng.randf_range(1.5, 2.1), 0.6, size, size * 0.5,
			ramp_colors, {"z": 2.0, "vz": f._rng.randf_range(8.0, 40.0), "gravity": 60.0, "drag": 2.6, "shape": FxParticles.Shape.SQUARE})


func rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	f.draw_rect(Rect2(Vector2(x, y).round(), Vector2(w, h).round()), c)


## A flat box with a one pixel outline, lit from the left.
func box(x: float, y: float, w: float, h: float, c: Color) -> void:
	rect(x - 1, y - 1, w + 2, h + 2, Color(OUTLINE, c.a))
	rect(x, y, w, h, c)
	rect(x, y, 1, h, c.lightened(0.25))
	rect(x + w - 2, y, 2, h, c.darkened(0.25))


func shadow(p: Vector2, rx: float, strength: float) -> void:
	PixelBrush.disc(f, p, rx, rx * PixelBrush.ISO, Color(0, 0, 0, 0.32 * strength))


## A ring running out over the floor from the contestant.
func wave(k: float, c: Color, width: float = 2.0) -> void:
	if k > 0.0 and k < 1.0:
		f._ring(Vector2.ZERO, f.radius * k, Color(c, 0.85 * (1.0 - k)), width)
