extends FinisherAct
## The Last Waltz (Contessa Volante): a chandelier comes down on its chain and turns over the
## contestant while pale couples dance round the edge; crystals fly off it at the nearest enemies, then
## the chain lets go.

const CRYSTALS: Array[int] = [6, 8, 10, 12]
const DOWN := 0.3
const FLIGHT := 0.28
const SNAP := 1.08
const CRASH := 1.24
const HANG := -92.0
const GOLD := Color(0.86, 0.66, 0.28)
const GLASS := Color(0.78, 0.9, 1.0)
const GHOST := Color(0.82, 0.72, 1.0)


func plan(targets: Array[Vector2]) -> void:
	first = 0.52
	last = 1.0
	plan_marks(targets, CRYSTALS[f.tier], 30.0, 0.4, GLASS)
	plan_big(CRASH, 0.6, GOLD)


func fx(at: Vector2) -> void:
	for i in f._marks.size():
		if f._due("crystal%d" % i, mark_at(i)):
			f._chips(at + f._marks[i], 9, [Color.WHITE, GLASS, GHOST])
	if f._due("crash", CRASH):
		dust(at, 18, 120.0)
		var glass: Array[Color] = [Color.WHITE, GLASS, Color(GLASS, 0.0)]
		ring_burst(at, 44, glass, 2.6, false)
		for i in 22:
			f._glow.emit(at + floor_dir() * 12.0, floor_dir() * f._rng.randf_range(40.0, 120.0), 0.7, 2.0, 0.6, FxParticles.EMBER,
				{"z": 6.0, "vz": f._rng.randf_range(50.0, 140.0), "gravity": 220.0, "drag": 1.0})
	if f.tier >= 2 and f._due("candles", CRASH + ECHO):
		# The candles go up after it.
		for i in 26:
			var out := Vector2.from_angle(TAU * float(i) / 26.0) * Vector2(1.0, 0.55)
			f._glow.emit(at + out * 12.0, out * f.radius * 1.4, 0.5, 4.0, 1.5, FxParticles.FIRE, {"z": 2.0, "vz": 15.0, "gravity": -20.0, "drag": 2.8})


func _height() -> float:
	if f._t < SNAP:
		return lerpf(-230.0, HANG, 1.0 - pow(1.0 - ramp(0.0, DOWN), 3.0))
	return lerpf(HANG, -6.0, pow(ramp(SNAP, CRASH - SNAP), 2.0))


func draw() -> void:
	var glow := ramp(0.1, 0.25) * (1.0 - ramp(CRASH, 0.15))
	PixelBrush.disc(f, Vector2.ZERO, f.radius * 0.5, f.radius * 0.5 * PixelBrush.ISO, Color(1.0, 0.85, 0.5, 0.13 * glow))
	shadow(Vector2.ZERO, 26.0 * clampf(1.0 + _height() / 240.0, 0.2, 1.0), ramp(0.0, DOWN) * (1.0 - ramp(1.45, 0.2)))
	wave(ramp(CRASH, 0.35), GOLD.lightened(0.3), 3.0)
	wave(ramp(CRASH + 0.07, 0.35), GLASS)
	for i in 6:
		_draw_couple(i, glow)
	for i in f._marks.size():
		_draw_crystal(i)
	_draw_chandelier(_height(), 1.0 - ramp(1.48, 0.15))


## A pair of late guests turning round each other on their way round the floor.
func _draw_couple(i: int, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var a := TAU * float(i) / 6.0 + f._t * 1.5
	var p := (Vector2(cos(a), sin(a) * PixelBrush.ISO) * f.radius * 0.8 + Vector2(0, roundf(sin(f._t * 12.0 + i) * 1.5))).round()
	var turn := cos(f._t * 9.0 + i * 1.3)
	var c := Color(GHOST, 0.62 * alpha)
	var lead := p + Vector2(roundf(4.0 * turn), 0)
	var partner := p - Vector2(roundf(4.0 * turn), 0)
	# The gown: a bell that sways behind the turn.
	for y in 11:
		var w := 1.5 + y * 0.55
		rect(partner.x - w - turn * y * 0.15, partner.y - 11 + y, w * 2.0, 1, c)
	rect(partner.x - 1, partner.y - 16, 3, 5, c)
	PixelBrush.disc(f, partner + Vector2(0, -18), 2.0, 2.0, c)
	# The tailcoat.
	rect(lead.x - 2, lead.y - 16, 4, 9, Color(c.darkened(0.45), c.a))
	rect(lead.x - 2, lead.y - 7, 1, 7, Color(c.darkened(0.45), c.a))
	rect(lead.x + 1, lead.y - 7, 1, 7, Color(c.darkened(0.45), c.a))
	PixelBrush.disc(f, lead + Vector2(0, -18), 2.0, 2.0, c)
	PixelBrush.line(f, lead + Vector2(0, -14), partner + Vector2(0, -14), c)


func _draw_crystal(i: int) -> void:
	var land := mark_at(i)
	var k := (f._t - (land - FLIGHT)) / FLIGHT
	var m := f._marks[i].round()
	if k <= 0.0:
		return
	if k >= 1.0:
		# Stuck in the floor, catching the light.
		var fade := 1.0 - ramp(land + 0.25, 0.2)
		if fade > 0.0:
			_shard(m, Vector2(0, 1), fade)
		return
	# Flung off the turning rim: a curl on the way out.
	var from := Vector2(cos(TAU * hash01(i)) * 26.0, HANG + 14.0)
	var side := (m - from).orthogonal().normalized() * sin(k * PI) * (14.0 if i % 2 == 0 else -14.0)
	var p := from.lerp(m, k * k) + side
	f._ring(m, 12.0 - 6.0 * k, Color(GLASS, 0.7 * k), 1.0)
	PixelBrush.line(f, p, p - (m - from).normalized() * 12.0, Color(GLASS, 0.5))
	_shard(p, (m - from).normalized(), 1.0)


func _shard(tip: Vector2, dir: Vector2, alpha: float) -> void:
	PixelBrush.line(f, tip, tip - dir * 12.0, Color(OUTLINE, alpha), 5)
	PixelBrush.line(f, tip - dir, tip - dir * 11.0, Color(GLASS.darkened(0.2), alpha), 3)
	PixelBrush.line(f, tip - dir * 2.0, tip - dir * 9.0, Color(1, 1, 1, alpha), 1)


## Two brass hoops of candles hung with crystal, turning on a chain.
func _draw_chandelier(y: float, fade: float) -> void:
	if fade <= 0.0:
		return
	var c := Vector2(0, roundf(y))
	var out := Color(OUTLINE, fade)
	var gold := Color(GOLD, fade)
	if f._t < SNAP:
		for j in 26:
			PixelBrush.dot(f, c + Vector2(-1 + j % 2, -32 - j * 7), Color(0.55, 0.5, 0.45), 2)
			rect(c.x - 1, c.y - 37 - j * 7, 2, 4, Color(0.35, 0.32, 0.32))
	var squash := 1.0 - 0.5 * ramp(CRASH, 0.08)
	PixelBrush.line(f, c + Vector2(0, -32) * squash, c + Vector2(0, 4), out, 6)
	PixelBrush.line(f, c + Vector2(0, -31) * squash, c + Vector2(0, 3), gold, 4)
	PixelBrush.line(f, c + Vector2(-1, -31) * squash, c + Vector2(-1, 3), gold.lightened(0.4), 1)
	for hoop in 2:
		var rx := 30.0 if hoop == 0 else 17.0
		var h := c + Vector2(0, -6.0 if hoop == 0 else roundf(-21.0 * squash))
		var ry := roundf(rx * 0.36)
		var arms := 8 if hoop == 0 else 6
		for front in 2:
			if front == 1:
				PixelBrush.ring(f, h + Vector2(0, 1), rx + 1.0, out, 3)
				PixelBrush.ring(f, h, rx, gold, 2)
				PixelBrush.ring(f, h + Vector2(0, -1), rx, gold.lightened(0.35), 1)
			for j in arms:
				var a := TAU * float(j) / arms + f._t * 3.0 * (1.0 if hoop == 0 else -1.0)
				if (sin(a) >= 0.0) != (front == 1):
					continue
				var p := (h + Vector2(cos(a) * rx, sin(a) * rx * PixelBrush.ISO)).round()
				PixelBrush.line(f, h + Vector2(0, 5), p, gold.darkened(0.3), 1)
				rect(p.x - 2, p.y - 7, 5, 8, out)
				rect(p.x - 1, p.y - 6, 3, 6, Color(0.96, 0.92, 0.8, fade))
				PixelBrush.flame(f, p + Vector2(0, -6), 4.0, 8.0, f._t * 24.0 + j, fade)
				# The drops: swinging out with the turn.
				PixelBrush.line(f, p + Vector2(0, 2), p + Vector2(roundf(cos(a) * 2.0), 8), Color(GLASS, fade), 2)
				PixelBrush.dot(f, p + Vector2(roundf(cos(a) * 2.0), 9), Color(1, 1, 1, fade), 2)
	PixelBrush.blob(f, c + Vector2(0, 6), 4.0, Color(GLASS, fade))
