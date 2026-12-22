class_name LookFx
extends Node2D
## Base of the short-lived attack pictures (SwingFx, HitFx, CastFx, AuraFx): a clock, a cosmetic RNG of its own
## (never a gameplay stream) and pixel shapes that keep to the art grid like PixelBrush.

var kind: StringName = &""
var color := Color.WHITE
var life := 0.3
var rng := RandomNumberGenerator.new()
## Seconds between redraws (0: every frame). A crowd's blows are drawn on twos, like the sprites they belong to.
var redraw_every := 0.0
var _t := 0.0
var _redraw_in := 0.0


func _ready() -> void:
	rng.seed = hash([Vector2i(global_position), kind])
	_begin()


## Particles thrown as it starts.
func _begin() -> void:
	pass


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	_redraw_in -= delta
	if _redraw_in <= 0.0:
		_redraw_in = maxf(0.0, _redraw_in + redraw_every)
		queue_redraw()


## 0 as it starts, 1 as it goes.
func progress() -> float:
	return clampf(_t / life, 0.0, 1.0)


static func ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


## Colours fading out from white-hot through `c` to nothing, for FxParticles.
static func ramp(c: Color) -> Array[Color]:
	return [Color(c.lightened(0.6), 1.0), Color(c, 1.0), Color(c.darkened(0.35), 0.0)]


## A burst of particles from `at` (local), fanned about `dir` by `spread` radians.
func spray(at: Vector2, dir: Vector2, count: int, spread: float, speed: float, colors: Array[Color], opts: Dictionary = {}) -> void:
	var world := _world()
	if world == null:
		return
	var fx := FxParticles.make(world, bool(opts.get("glow", false)))
	fx.pixel = true
	for i in count:
		var out := dir.rotated(rng.randf_range(-spread, spread)) * Vector2(1.0, 0.75)
		fx.emit(global_position + at, out * speed * rng.randf_range(0.4, 1.0), float(opts.get("time", 0.4)) * rng.randf_range(0.7, 1.2),
			float(opts.get("size", 2.0)), float(opts.get("end", 1.0)), colors, {"z": float(opts.get("z", 0.0)),
			"vz": float(opts.get("vz", 40.0)) * rng.randf_range(0.5, 1.2), "gravity": float(opts.get("gravity", 260.0)),
			"drag": 1.5, "shape": opts.get("shape", FxParticles.Shape.SQUARE)})


## The node the particles live in: they stay behind when whoever threw them moves on.
func _world() -> Node:
	var up := get_parent()
	return up.get_parent() if up is Actor else up


# --- Pixel shapes -------------------------------------------------------------------------------------

func px(p: Vector2, c: Color, size: int = 1) -> void:
	draw_rect(Rect2(p.floor(), Vector2(size, size)), c)


## A blade's path: a crescent from angle a0 to a1, thin at the tail and `width` thick near the head. `edge` (white
## for steel) along the outside, `c` through the body, dark inside. `squash` flattens it toward the floor.
func crescent(r: float, width: float, a0: float, a1: float, c: Color, alpha: float = 1.0, squash: float = 0.85, at: Vector2 = Vector2.ZERO,
		edge: Color = Color.WHITE) -> void:
	var span := a1 - a0
	if absf(span) < 0.05 or alpha <= 0.02:
		return
	# A big one is drawn in bigger pixels: a third of the rectangles.
	var cell := 3 if width > 20.0 else 2
	var steps := maxi(3, int(absf(span) * r / (cell * 0.8)))
	# This runs hundreds of times a frame in a big fight: colours that don't change along the sweep are worked out
	# once, and the squares go straight to draw_rect.
	var square := Vector2(cell, cell)
	var light := c.lightened(0.35)
	var dark := c.darkened(0.45)
	for i in steps + 1:
		var u := float(i) / steps
		var thick := width * pow(u, 0.8) * (1.0 if u < 0.88 else lerpf(1.0, 0.35, (u - 0.88) / 0.12))
		var d := Vector2.from_angle(a0 + span * u)
		var rows := maxi(1, int(thick / cell))
		for j in rows + 1:
			var f := float(j) / maxf(1.0, rows)
			var tone := Color(edge, alpha * (0.35 + 0.65 * u)) if j == 0 else Color(light.lerp(dark, f), alpha * (0.25 + 0.65 * u) * (1.0 - 0.45 * f))
			var out := r - j * cell
			draw_rect(Rect2((at + Vector2(d.x * out, d.y * out * squash)).floor(), square), tone)


## A straight stroke that tapers to both ends.
func stroke(a: Vector2, b: Vector2, width: float, c: Color, edge: Color = Color.WHITE) -> void:
	var n := maxi(1, int(a.distance_to(b)))
	var side := (b - a).normalized().orthogonal()
	for i in n + 1:
		var u := float(i) / n
		var half := width * 0.5 * sin(PI * clampf(u, 0.04, 0.96))
		var p := a.lerp(b, u)
		for j in range(-int(half), int(half) + 1):
			px(p + side * j, edge if absi(j) <= int(half * 0.35) else c)


func jagged(a: Vector2, b: Vector2, sway: float, bends: int, c: Color, w: int = 1) -> void:
	var side := (b - a).orthogonal().normalized()
	var last := a
	for i in range(1, bends + 1):
		var p := a.lerp(b, float(i) / bends) + side * (sway if i % 2 == 0 else -sway) * (0.0 if i == bends else 1.0)
		PixelBrush.line(self, last, p, c, w)
		last = p


## A quaver.
func note(at: Vector2, c: Color, flip: bool = false) -> void:
	var o := at.floor()
	draw_rect(Rect2(o, Vector2(3, 2)), c)
	draw_rect(Rect2(o + Vector2(2, -6), Vector2(1, 6)), c)
	draw_rect(Rect2(o + Vector2(3, -6 if not flip else -4), Vector2(2, 1)), c)
	draw_rect(Rect2(o + Vector2(4, -5 if not flip else -3), Vector2(1, 2)), c)


func coin(at: Vector2, spin: float) -> void:
	var w := maxf(1.0, roundf(absf(cos(spin)) * 4.0))
	draw_rect(Rect2(at.floor() - Vector2(floorf(w * 0.5), 2), Vector2(w, 4)), Color(0.55, 0.36, 0.08))
	draw_rect(Rect2(at.floor() - Vector2(floorf(w * 0.5), 1), Vector2(w, 2)), Color(1.0, 0.86, 0.35))


## A four-pointed glint.
func glint(at: Vector2, r: float, c: Color) -> void:
	var o := at.floor()
	for i in range(-int(r), int(r) + 1):
		var a := c.a * (1.0 - absf(i) / (r + 1.0))
		px(o + Vector2(i, 0), Color(c, a))
		px(o + Vector2(0, i), Color(c, a))
	px(o, Color(1, 1, 1, c.a))
