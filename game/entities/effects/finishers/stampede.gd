extends FinisherAct
## Walkies (Madame Pawlova): a pet carrier lands beside the contestant, rattles and bursts open;
## each pet runs down an enemy of its own. Then Duchess, who is far too big for the carrier, bounds in.

const PETS: Array[int] = [6, 8, 10, 12]
const SPOT := Vector2(-44, -8)
const LAND := 0.18
const OPEN := 0.36
const RUN := 0.3
const DUCHESS := 1.22
const COATS: Array[Color] = [Color(0.86, 0.66, 0.42), Color(0.95, 0.94, 0.9), Color(0.36, 0.33, 0.38), Color(0.95, 0.6, 0.28), Color(0.62, 0.6, 0.66)]
const BLUSH := Color(1.0, 0.75, 0.62)


func plan(targets: Array[Vector2]) -> void:
	first = OPEN + RUN
	last = 1.06
	plan_marks(targets, PETS[f.tier], 30.0, 0.4, BLUSH)
	plan_big(DUCHESS, 0.6, Color(1.0, 0.85, 0.6))


func fx(at: Vector2) -> void:
	if f._due("carrier", LAND):
		dust(at + SPOT, 10, 45.0)
	if f._due("open", OPEN):
		f._chips(at + SPOT + Vector2(14, 0), 10, [Color(0.75, 0.77, 0.82), Color(0.85, 0.4, 0.45)])
	for i in f._marks.size():
		var land := mark_at(i)
		if f._t > land - RUN and f._t < land and f._due("paws%d_%d" % [i, int(f._t * 14.0)], 0.0):
			f._dust.emit(at + _path(i, 1.0 - (land - f._t) / RUN), Vector2.ZERO, 0.35, 2.5, 5.0, FxParticles.DUST, {"z": 1.0, "vz": 8.0})
		if f._due("pounce%d" % i, land):
			f._chips(at + f._marks[i], 7, [COATS[i % COATS.size()], Color(0.95, 0.9, 0.8)])
	if f._due("duchess", DUCHESS):
		dust(at, 30, 190.0)
	if f.tier >= 2 and f._due("bark", DUCHESS + ECHO):
		var bark: Array[Color] = [Color.WHITE, BLUSH, Color(BLUSH, 0.0)]
		ring_burst(at, 34, bark, 2.6, true)


## From the carrier door to its enemy, on a bend.
func _path(i: int, k: float) -> Vector2:
	var from := SPOT + Vector2(16, 2)
	var to := f._marks[i]
	return from.lerp(to, k) + (to - from).orthogonal().normalized() * sin(k * PI) * (hash01(i) - 0.5) * 40.0


func draw() -> void:
	wave(ramp(DUCHESS, 0.35), BLUSH, 3.0)
	if f.tier >= 2:
		for j in 3:
			wave(ramp(DUCHESS + ECHO + 0.04 * j, 0.25), Color.WHITE, 1.0)
	_draw_carrier()
	for i in f._marks.size():
		var land := mark_at(i)
		if f._t < land - RUN:
			continue
		var k := (f._t - (land - RUN)) / RUN
		if k < 1.0:
			var p := _path(i, k)
			var ahead := _path(i, k + 0.05)
			f._ring(f._marks[i], 12.0 - 5.0 * k, Color(BLUSH, 0.7 * k), 1.0)
			_draw_pet(p, i, -1.0 if ahead.x < p.x else 1.0, absf(sin(f._t * 16.0 + i)) * 7.0 + (12.0 * sin(clampf((k - 0.7) / 0.3, 0.0, 1.0) * PI)), 1.0)
		else:
			# Sat on the evidence, pleased, then gone.
			var fade := 1.0 - ramp(1.4, 0.2)
			if fade > 0.0:
				_draw_pet(f._marks[i], i, 1.0 if i % 2 else -1.0, absf(sin(f._t * 10.0 + i)) * 2.0, fade)
	_draw_duchess()


## A pet by number: pug, poodle, cat, goose, tortoise (who gets there anyway).
func _draw_pet(at: Vector2, i: int, face: float, hop: float, alpha: float) -> void:
	var p := at.round()
	var coat := Color(COATS[i % COATS.size()], alpha)
	var out := Color(OUTLINE, alpha)
	shadow(p, 6.0, alpha)
	p.y -= roundf(hop)
	var stride := roundf(sin(f._t * 34.0 + i) * 2.0)
	match i % 5:
		3:  # goose
			_part(p, face, -5, -9, 10, 6, Color(0.96, 0.96, 0.94, alpha), out)
			_part(p, face, 3, -17, 3, 10, Color(0.96, 0.96, 0.94, alpha), out)
			_part(p, face, 6, -16, 4, 2, Color(1.0, 0.6, 0.15, alpha), out)
			_part(p, face, -7 , -11, 4, 3, Color(0.85, 0.85, 0.85, alpha), out)
			PixelBrush.dot(f, p + Vector2(4 * face, -16), out)
			for leg: float in [-1.0 + stride, 2.0 - stride]:
				rect(p.x + leg, p.y - 3, 1, 3, Color(1.0, 0.6, 0.15, alpha))
		4:  # tortoise
			PixelBrush.disc(f, p + Vector2(0, -5), 7.0, 5.0, out)
			PixelBrush.disc(f, p + Vector2(0, -5), 6.0, 4.0, Color(0.42, 0.5, 0.24, alpha))
			PixelBrush.disc(f, p + Vector2(-1, -6), 3.0, 2.0, Color(0.66, 0.7, 0.36, alpha))
			_part(p, face, 6, -6, 4, 4, Color(0.7, 0.72, 0.45, alpha), out)
			for leg: float in [-5.0, 3.0]:
				rect(p.x + leg, p.y - 2, 2, 2, Color(0.7, 0.72, 0.45, alpha))
		_:
			for leg: float in [-5.0 + stride, -2.0 - stride, 2.0 + stride, 4.0 - stride]:
				rect(p.x + leg * face - 1, p.y - 4, 2, 4, out)
			_part(p, face, -6, -9, 11, 5, coat, out)
			_part(p, face, 3, -14, 7, 6, coat, out)
			if i % 5 == 2:  # cat: pointed ears, a tail straight up
				_part(p, face, -8, -17, 2, 9, coat, out)
				for ear: float in [4.0, 8.0]:
					rect(p.x + ear * face - 1, p.y - 17, 2, 3, coat)
			elif i % 5 == 1:  # poodle: pom-poms
				PixelBrush.blob(f, p + Vector2(6 * face, -16), 4.0, coat)
				PixelBrush.blob(f, p + Vector2(-8 * face, -12), 2.5, coat)
				PixelBrush.blob(f, p + Vector2(2 * face, -8), 3.5, coat)
			else:  # pug: a dark muzzle and a curl of tail
				_part(p, face, 8, -11, 2, 3, coat.darkened(0.65), out)
				rect(p.x + 4 * face - 1, p.y - 15, 2, 3, coat.darkened(0.5))
				PixelBrush.dot(f, p + Vector2(-7 * face, -11), coat, 2)
			PixelBrush.dot(f, p + Vector2(7 * face, -12), out)


## An outlined block at (x, y) that flips with the way the pet faces.
func _part(p: Vector2, face: float, x: float, y: float, w: float, h: float, c: Color, out: Color) -> void:
	var left := p.x + (x if face > 0.0 else -x - w)
	rect(left - 1, p.y + y - 1, w + 2, h + 2, out)
	rect(left, p.y + y, w, h, c)
	rect(left, p.y + y, w, 1, Color(c.lightened(0.25), c.a))


func _draw_carrier() -> void:
	var fade := 1.0 - ramp(1.42, 0.2)
	var drop := ramp(0.0, LAND)
	var c := (SPOT + Vector2(0, -190.0 * (1.0 - drop * drop))).round()
	if f._t > LAND and f._t < OPEN:
		# Something inside would like a word.
		c += Vector2(roundf(sin(f._t * 80.0) * 2.0), -roundf(absf(sin(f._t * 50.0)) * 2.0))
	var shell := Color(0.85, 0.38, 0.45, fade)
	shadow(SPOT + Vector2(0, 2), 19.0, drop * fade)
	box(c.x - 16, c.y - 12, 32, 12, shell.darkened(0.2))
	box(c.x - 14, c.y - 24, 28, 12, Color(0.94, 0.9, 0.86, fade))
	rect(c.x - 16, c.y - 13, 32, 2, Color(OUTLINE, fade))
	box(c.x - 6, c.y - 29, 12, 3, shell)
	for j in 3:
		rect(c.x - 11 + j * 5, c.y - 20, 3, 5, Color(0.25, 0.2, 0.24, fade))
	# The door end: barred until it isn't.
	box(c.x + 6, c.y - 21, 10, 19, Color(0.12, 0.09, 0.12, fade))
	if f._t < OPEN:
		for j in 3:
			rect(c.x + 7 + j * 3, c.y - 21, 1, 19, Color(0.78, 0.8, 0.86, fade))
		if f._t > LAND:
			for j in 2:
				PixelBrush.dot(f, c + Vector2(8 + j * 4, -12), Color(1.0, 0.95, 0.4), 2)
	else:
		box(c.x + 17, c.y - 21, 3, 19, Color(0.78, 0.8, 0.86, fade))


## Duchess: a hound the height of the contestant twice over. She bounds in from the right, lands on the
## big hit and sits down on whatever is left, wagging.
func _draw_duchess() -> void:
	var start := DUCHESS - 0.26
	if f._t < start:
		return
	var k := ramp(start, 0.26)
	var fade := 1.0 - ramp(1.54, 0.15)
	var c := Vector2(170, -30).lerp(Vector2(40, -4), k) + Vector2(0, -sin(k * PI) * 70.0)
	c = c.round()
	shadow(Vector2(c.x, -2), 26.0, k * fade)
	var coat := Color(0.5, 0.46, 0.5, fade)
	var out := Color(OUTLINE, fade)
	var wag := roundf(sin(f._t * 30.0) * 5.0)
	# She faces left, towards you. Tail, haunches, chest, neck, head.
	PixelBrush.line(f, c + Vector2(22, -14), c + Vector2(34, -30 + wag), out, 6)
	PixelBrush.line(f, c + Vector2(22, -14), c + Vector2(34, -30 + wag), coat, 4)
	for leg: float in [-16.0, -8.0, 12.0, 20.0]:
		var reach := roundf((1.0 - k) * (-10.0 if leg < 0.0 else 10.0))
		PixelBrush.line(f, c + Vector2(leg, -14), c + Vector2(leg + reach, -2), out, 8)
		PixelBrush.line(f, c + Vector2(leg, -14), c + Vector2(leg + reach, -2), coat.darkened(0.15), 6)
		rect(c.x + leg + reach - 5, c.y - 3, 8, 3, Color(0.9, 0.87, 0.84, fade))
	PixelBrush.disc(f, c + Vector2(12, -18), 15.0, 12.0, out)
	PixelBrush.disc(f, c + Vector2(-8, -22), 15.0, 13.0, out)
	PixelBrush.disc(f, c + Vector2(12, -18), 14.0, 11.0, coat.darkened(0.12))
	PixelBrush.disc(f, c + Vector2(-8, -22), 14.0, 12.0, coat)
	PixelBrush.disc(f, c + Vector2(-11, -26), 8.0, 6.0, coat.lightened(0.18))
	PixelBrush.disc(f, c + Vector2(-20, -40), 11.0, 10.0, out)
	PixelBrush.disc(f, c + Vector2(-20, -40), 10.0, 9.0, coat)
	PixelBrush.disc(f, c + Vector2(-22, -43), 5.0, 3.0, coat.lightened(0.22))
	box(c.x - 38, c.y - 41, 12, 8, Color(0.78, 0.74, 0.74, fade))
	rect(c.x - 39, c.y - 42, 4, 4, out)
	if f._t > DUCHESS + ECHO - 0.04 and f.tier >= 2:
		rect(c.x - 37, c.y - 32, 10, 5, out)
	rect(c.x - 33, c.y - 33, 4, 7, Color(1.0, 0.5, 0.55, fade))
	rect(c.x - 25, c.y - 46, 3, 3, Color(1, 1, 1, fade))
	rect(c.x - 25, c.y - 45, 2, 2, out)
	PixelBrush.line(f, c + Vector2(-14, -48), c + Vector2(-10, -34), out, 7)
	PixelBrush.line(f, c + Vector2(-14, -47), c + Vector2(-10, -35), coat.darkened(0.35), 5)
	# The good collar.
	PixelBrush.line(f, c + Vector2(-23, -29), c + Vector2(-9, -31), Color(0.85, 0.3, 0.45, fade), 3)
	PixelBrush.dot(f, c + Vector2(-20, -28), Color(1.0, 0.85, 0.35, fade), 4)
