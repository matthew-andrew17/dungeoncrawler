extends FinisherAct
## The End (Miss Margin): a book the size of a barn door lands behind the contestant and falls open,
## the words come off the page at the nearest enemies, and then it shuts.

const LETTERS: Array[int] = [6, 8, 10, 12]
const TEXT := "ONCEUPONATIME"
const SPOT := Vector2(0, -24)
const LAND := 0.22
const OPEN := 0.4
const FLIGHT := 0.3
const SHUT := 1.26
const PAPER := Color(0.95, 0.9, 0.76)
const COVER := Color(0.5, 0.14, 0.18)
const GILT := Color(0.9, 0.72, 0.32)
const WORD := Color(0.62, 0.5, 1.0)
const HALF := 44.0
const TALL := 58.0


func plan(targets: Array[Vector2]) -> void:
	first = OPEN + 0.26
	last = 1.06
	plan_marks(targets, LETTERS[f.tier], 30.0, 0.4, WORD)
	plan_big(SHUT, 0.6, PAPER)


func fx(at: Vector2) -> void:
	if f._due("land", LAND):
		dust(at + SPOT, 16, 80.0)
	for i in f._marks.size():
		if f._due("word%d" % i, mark_at(i)):
			f._chips(at + f._marks[i], 9, [Color(0.12, 0.08, 0.2), WORD, PAPER])
	if f._due("shut", SHUT):
		dust(at, 18, 170.0)
	for blow in bigs():
		if f._due("pages%d" % blow, SHUT + ECHO * blow):
			var page: Array[Color] = [PAPER, PAPER.darkened(0.12), Color(PAPER, 0.0)]
			for i in 26:
				var out := floor_dir()
				f._dust.emit(at + SPOT * 0.5 + out * 14.0, out * f._rng.randf_range(60.0, 210.0), f._rng.randf_range(0.7, 1.1), 4.5, 4.0, page,
					{"z": 14.0, "vz": f._rng.randf_range(40.0, 140.0), "gravity": 160.0, "drag": 1.8, "shape": FxParticles.Shape.FLAKE,
					"spin": f._rng.randf_range(-10.0, 10.0), "shadow": true})


func draw() -> void:
	for blow in bigs():
		wave(ramp(SHUT + ECHO * blow, 0.35), PAPER if blow == 0 else WORD, 3.0)
	_draw_book()
	for i in f._marks.size():
		_draw_letter(i)
	if f._t >= SHUT:
		# The last line, set across the floor.
		var a := ramp(SHUT + 0.02, 0.05) * (1.0 - ramp(1.52, 0.16))
		_type(Vector2(0, 40), "THE END", 22, Color(PAPER, a), Color(0.1, 0.05, 0.15, a))


func _type(at: Vector2, text: String, size: int, c: Color, edge: Color) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := (at - Vector2(w * 0.5, 0)).round()
	f.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, edge)
	f.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _draw_letter(i: int) -> void:
	var land := mark_at(i)
	var k := (f._t - (land - FLIGHT)) / FLIGHT
	if k <= 0.0:
		return
	var m := f._marks[i].round()
	var glyph := TEXT[i % TEXT.length()]
	if k < 1.0:
		# Peels off its page, hangs a moment, then goes.
		var from := SPOT + Vector2((hash01(i) - 0.5) * HALF * 1.5, -TALL * (0.35 + 0.4 * hash01(i + 9)))
		var p := from.lerp(m + Vector2(0, -4), k * k) + Vector2(0, -sin(k * PI) * 26.0)
		f._ring(m, 13.0 - 6.0 * k, Color(WORD, 0.8 * k), 1.0)
		shadow(m, 6.0 * k, k)
		_type(p, glyph, 14 + int(10.0 * k), Color(0.97, 0.94, 1.0), Color(0.2, 0.1, 0.4))
	else:
		var fade := 1.0 - ramp(land + 0.2, 0.2)
		if fade > 0.0:
			_type(m + Vector2(0, 5), glyph, 24, Color(0.12, 0.06, 0.24, fade), Color(WORD, 0.8 * fade))


## The book standing up behind the contestant: covers, gilt corners, a block of pages with lines of
## print, one page turning, a ribbon. It drops shut, opens, and shuts for good at SHUT.
func _draw_book() -> void:
	var fade := 1.0 - ramp(1.52, 0.16)
	if fade <= 0.0:
		return
	var drop := ramp(0.0, LAND)
	var open := smoothstep(0.0, 1.0, ramp(LAND, OPEN - LAND)) * (1.0 - pow(ramp(SHUT - 0.1, 0.1), 2.0))
	var c := (SPOT + Vector2(0, -210.0 * (1.0 - drop * drop))).round()
	var half := roundf(lerpf(9.0, HALF, open))
	shadow(SPOT + Vector2(0, 2), half + 6.0, drop * fade)
	var cover := Color(COVER, fade)
	var paper := Color(PAPER, fade)
	for side: float in [-1.0, 1.0]:
		# Each half leans back as it opens: the outer edge sits a little higher.
		for x in int(half) + 1:
			var lean := roundf(float(x) / HALF * 7.0)
			var col := c.x + side * x - (1.0 if side < 0.0 else 0.0)
			var y := c.y - TALL - lean
			rect(col, y - 3, 1, TALL + 6, Color(OUTLINE, fade))
			rect(col, y - 2, 1, TALL + 4, cover if x < int(half) - 1 else cover.darkened(0.3))
			if open > 0.15 and x < int(half) - 4:
				var shade := 0.32 * (1.0 - clampf(x / 9.0, 0.0, 1.0)) + (0.08 if side > 0.0 else 0.0)
				rect(col, y + 1, 1, TALL - 3, paper.darkened(shade))
				if x > 5 and x < int(half) - 8:
					for row in 9:
						# Print: ragged lines with gaps where the words have left.
						if row == 0 and x < 14:
							continue
						if hash01(int(x / 4) + row * 57 + (500 if side > 0.0 else 0)) > 0.22:
							rect(col, y + 7 + row * 5, 1, 2, Color(0.25, 0.18, 0.28, 0.75 * fade))
			elif open <= 0.15:
				rect(col, y + 4, 1, 1, Color(GILT, fade))
				rect(col, y + TALL - 6, 1, 1, Color(GILT, fade))
		var tip := c + Vector2(side * half, -TALL - roundf(half / HALF * 7.0))
		for corner: float in [0.0, TALL - 3.0]:
			rect(tip.x - (0.0 if side < 0.0 else 5.0), tip.y + corner - 1, 6, 5, Color(GILT, fade))
	# The leaf that keeps turning.
	if open > 0.9:
		var turn := fmod(f._t * 4.0, 1.0)
		var reach := cos(turn * PI) * (HALF - 6.0)
		var steps := int(absf(reach))
		for x in steps:
			var g := float(x) / maxf(1.0, steps)
			var y := c.y - TALL - 7.0 * absf(reach) / HALF * g - sin(turn * PI) * 10.0 * g
			rect(c.x + signf(reach) * x, y, 1, TALL - 4, Color(paper.darkened(0.12 * (1.0 - g)), 0.95 * fade))
	rect(c.x - 1, c.y - TALL - 1, 2, TALL + 3, Color(OUTLINE, fade))
	PixelBrush.line(f, c + Vector2(3, -TALL * 0.5), c + Vector2(5, 7), Color(0.85, 0.2, 0.25, fade), 3)
