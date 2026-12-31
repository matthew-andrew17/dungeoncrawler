class_name SwingFx
extends LookFx
## What a contestant's blow leaves in the air, one per swing, in the look its skill asks for (AttackLook.KINDS
## "trail"). It rides along with whoever swings, reaches as far as the hit does, and is gone soon after it.

const AFTER := 0.14
const LANDING_AFTER := 0.34

var dir := Vector2.RIGHT
var side := 1.0
var reach := 24.0
var arc := 1.2
var active := 0.1
var step := 0
var spin := false
## The last blow of a combo is drawn bigger.
var last := false
## The last blow comes down out of the air (AttackLook "flip"): it breaks the floor.
var landing := false


func setup(p_kind: StringName, p_dir: Vector2, p_color: Color, p_reach: float, p_active: float) -> SwingFx:
	kind = p_kind
	dir = p_dir.normalized()
	color = p_color
	reach = p_reach
	active = maxf(0.05, p_active)
	life = active + AFTER
	position = Vector2(0, -8)
	return self


func _begin() -> void:
	z_index = 1
	if landing:
		# On the floor, so under whoever landed. Dust all the way round and bits of floor out of the middle.
		z_index = 0
		show_behind_parent = true
		life = active + LANDING_AFTER
		for i in 10:
			var d := Vector2.from_angle(TAU * i / 10.0)
			spray(Vector2(0, 8) + d * reach * 0.45 * Vector2(1, 0.6), d, 1, 0.3, 110.0, FxParticles.DUST, {"size": 4.0, "end": 8.0,
				"gravity": 10.0, "vz": 8.0, "shape": FxParticles.Shape.PUFF})
		spray(Vector2(0, 6), Vector2.UP, 14, PI, 90.0, [Color(0.62, 0.58, 0.52), Color(0.42, 0.4, 0.38), Color(0.2, 0.2, 0.2, 0.0)],
			{"size": 3.0, "vz": 110.0, "gravity": 320.0, "time": 0.55})
		for i in 8:
			# Sparks off the edge of the shove, not over the one who landed.
			var d := Vector2.from_angle(TAU * i / 8.0 + 0.2)
			spray(d * reach * 0.7 * Vector2(1, 0.8), d, 1, 0.4, 130.0, ramp(color), {"glow": true, "vz": 30.0, "time": 0.3})
		return
	match kind:
		&"claws":
			spray(dir * reach * 0.6, dir.rotated(side * 1.2), 9, 0.7, 130.0, ramp(Color(0.75, 0.05, 0.08)), {"size": 2.0, "time": 0.45})
		&"ribbon":
			spray(dir * reach * 0.7, dir, 7 if not last else 14, 1.4, 70.0, ramp(color), {"glow": true, "gravity": 60.0, "time": 0.6})
		&"smoke":
			spray(dir * reach * 0.5, dir, 7, 0.9, 40.0, [Color(0.3, 0.2, 0.5, 0.7), Color(0.12, 0.08, 0.2, 0.5), Color(0.05, 0.03, 0.1, 0.0)],
				{"size": 4.0, "end": 7.0, "gravity": -20.0, "vz": 8.0, "shape": FxParticles.Shape.PUFF})
		&"slosh":
			spray(dir * reach * 0.6, dir.rotated(side * 0.6), 8, 0.8, 110.0, ramp(Color(0.95, 0.68, 0.25)), {"size": 2.0})
		&"crush", &"pound", &"pillar":
			spray(dir * reach * 0.8 + Vector2(0, 8), Vector2.UP, 10, 1.5, 60.0, FxParticles.DUST, {"size": 4.0, "end": 8.0,
				"gravity": 20.0, "vz": 10.0, "shape": FxParticles.Shape.PUFF})


func _draw() -> void:
	if landing:
		_draw_landing()
		return
	var k := ease_out(_t / active)
	# The tail catches the head up once the blow is spent.
	var gone := clampf((_t - active * 0.5) / (life - active * 0.5), 0.0, 1.0)
	var a := 1.0 - gone * gone
	var base := dir.angle()
	var from := base - side * arc
	var to := base + side * arc
	if spin:
		to = from + side * TAU
	var head := lerpf(from, to, k)
	var tail := lerpf(from, to, clampf(gone * 0.9 + (k - 0.8 if spin else 0.0), 0.0, 1.0))
	match kind:
		&"plate":
			crescent(reach * 0.95, reach * 0.55, maxf(tail, head - 0.9) if side > 0 else minf(tail, head + 0.9), head, Color(0.62, 0.66, 0.7), a * 0.7)
		&"jab":
			_streaks(k, a, 3, 4.0, color)
		&"crescent":
			crescent(reach, reach * 0.3, tail, head, Color(0.7, 0.78, 0.9), a)
		&"broad":
			crescent(reach, reach * 0.42, tail, head, Color(0.55, 0.7, 0.95), a)
			crescent(reach * 0.72, 3.0, tail, head, Color(0.8, 0.88, 1.0), a * 0.5)
		&"cleave":
			crescent(reach, reach * 0.6, tail, head, Color(0.75, 0.82, 1.0), a, 0.62)
			crescent(reach * 1.12, 3.0, tail, head, Color(1, 1, 1), a * 0.6, 0.62)
			glint(Vector2.from_angle(head) * reach * Vector2(1, 0.62), 5.0 * a, Color(1, 1, 1, a))
		&"claws":
			# Three ragged gouges, side by side.
			for i in 3:
				var lag := side * 0.16 * i
				crescent(reach * (1.0 - 0.24 * i), 5.0, tail, head - lag, Color(0.9, 0.1, 0.12), a, 0.85, dir * 2.0 * i)
		&"ribbon":
			crescent(reach, reach * 0.3, tail, head, color, a, 0.7)
			for i in 4:
				var f := lerpf(tail, head, (i + 0.5) / 4.0)
				glint(Vector2.from_angle(f) * (reach + 3.0 * sin(i * 2.6)) * Vector2(1, 0.7), 1.0 + 2.5 * absf(sin(_t * 30.0 + i)), Color(1.0, 0.95, 0.7, a))
		&"lance":
			var tip := dir * maxf(8.0, reach * k)
			stroke(dir * (4.0 + reach * 0.7 * gone), tip, 6.0 * a, Color(color, a))
			# The air parting round the point.
			for i in 2:
				var at := dir * reach * (0.45 + 0.3 * i) * k
				var w := (4.0 + 5.0 * gone) * (1.0 - 0.3 * i)
				PixelBrush.line(self, at - dir * w + dir.orthogonal() * w, at, Color(0.85, 0.94, 1.0, 0.7 * a))
				PixelBrush.line(self, at - dir * w - dir.orthogonal() * w, at, Color(0.85, 0.94, 1.0, 0.7 * a))
			if k > 0.8:
				glint(tip, 5.0 * a, Color(1, 1, 1, a))
		&"slivers":
			if step == 0:
				_streaks(k, a, 2, 3.0, color)
			else:
				crescent(reach, 4.0, tail, head, color, a, 0.6)
				crescent(reach * 0.78, 3.0, tail, head - side * 0.25, color.darkened(0.2), a * 0.8, 0.6)
			if last:
				crescent(reach, 4.0, base + side * arc, lerpf(base + side * arc, base - side * arc, k), color, a, 0.6)
		&"fang":
			# Straight down, once, where they weren't looking.
			var at := dir * reach * 0.75
			var top := at + Vector2(-dir.x * 4.0, -20.0)
			stroke(top.lerp(at, gone), top.lerp(at + Vector2(dir.x * 3.0, 9.0), k), 7.0 * a, Color(color, a))
			glint(top.lerp(at, k), 6.0 * a, Color(0.85, 1.0, 0.9, a))
		&"smoke":
			crescent(reach, reach * 0.5, tail, head, Color(0.32, 0.2, 0.6), a * 0.9)
			crescent(reach * 0.96, 2.0, tail, head, Color(0.75, 0.6, 1.0), a)
		&"hook":
			crescent(reach * 0.85, 5.0, tail, head, color, a, 0.9)
			var bead := Vector2.from_angle(head) * reach * 0.85
			glint(bead, 3.0 + 2.0 * a, Color(1.0, 0.92, 0.5, a))
			for i in 3 if last else 1:
				coin(dir * (6.0 + 14.0 * k) + Vector2(i * 5.0 - 5.0, -sin(progress() * PI) * (14.0 + 4.0 * i)), _t * 25.0 + i)
		&"arc_kick":
			# A foot's path, tall and narrow: up through the chin.
			var tilt := base - side * 1.5
			crescent(reach, reach * 0.28, lerpf(tilt, tilt + side * 2.6, gone), lerpf(tilt, tilt + side * 2.6, k), color, a, 1.1)
			crescent(reach * 0.7, 3.0, lerpf(tilt, tilt + side * 2.6, gone), lerpf(tilt, tilt + side * 2.6, k * 0.9), Color(0.85, 1.0, 0.98), a * 0.6, 1.1)
		&"gust":
			# Air, shoved: three bows of it running ahead of the hands.
			for i in 3:
				var far := reach * (0.45 + 0.3 * i) * (0.4 + 0.6 * k) + 8.0 * gone
				var half := 0.75 - 0.12 * i
				_bow(far, base, half, Color(color.lightened(0.3), a * (1.0 - 0.25 * i)), 2 if i == 0 else 1)
		&"fists":
			# On every side at once, out to where it hurts; the last one is the shove that clears the space.
			var out := 7 if last else 5
			for i in out:
				var d := Vector2.from_angle(base + TAU * i / out)
				var p := d * reach * clampf(k * 1.3 - (i % 3) * 0.12, 0.2, 1.0) * Vector2(1, 0.8)
				PixelBrush.line(self, p - d * (16.0 if last else 10.0), p - d * 3.0, Color(color, 0.6 * a), 3 if last else 2)
				PixelBrush.blob(self, p, 3.5 if last else 2.5, Color(0.95, 0.78, 0.6, a))
			crescent(reach, 9.0 if last else 5.0, base + TAU * 0.55 * k, base + TAU * 0.55 * k + (TAU if last else 2.4), color, a * (0.8 if last else 0.6), 0.8)
		&"piston":
			var p := dir * reach * k
			for i: int in [-1, 0, 1]:
				var o := dir.orthogonal() * i * 4.0
				PixelBrush.line(self, o + dir * (4.0 + reach * 0.6 * gone), o + p * 0.9, Color(0.6, 0.64, 0.72, a * (0.9 if i == 0 else 0.5)), 3 if i == 0 else 1)
			_plate(p, a)
		&"slosh":
			# Not quite where it was aimed.
			var lastp := dir * 5.0
			for i in 9:
				var u := (i + 1) / 9.0
				var p := dir * (5.0 + (reach - 5.0) * u * k) + dir.orthogonal() * sin(u * 7.0 + step * 2.0 + _t * 14.0) * 5.0 * u
				PixelBrush.line(self, lastp, p, Color(color.darkened(0.25), a * u), 4)
				PixelBrush.line(self, lastp, p, Color(1.0, 0.85, 0.5, a * u), 2)
				lastp = p
		&"needles":
			for i in 5:
				var fan := (i - 2) * 0.13
				var d := dir.rotated(fan)
				var tip := d * reach * clampf(k * 1.4 - absf(i - 2) * 0.12, 0.0, 1.05)
				PixelBrush.line(self, d * (6.0 + reach * 0.75 * gone), tip, Color(color, a * 0.8))
				px(tip, Color(1, 1, 1, a), 2)
		&"waves":
			for i in 3 + (2 if last else 0):
				var far := reach * (0.35 + 0.22 * i) * (0.5 + 0.5 * k) + 5.0 * gone
				_shiver(far, base, 0.8, Color(color.lightened(0.15 * i), a * (1.0 - 0.15 * i)))
			note(dir * reach * k + Vector2(-2, -4.0 - 10.0 * gone), Color(1, 1, 1, a), step % 2 == 1)
		&"pound", &"crush":
			var at := dir * reach * 0.7 + Vector2(0, 8)
			if k < 0.95:
				stroke(at + Vector2(-dir.x * 10.0, -30.0), at + Vector2(0, -28.0 * (1.0 - k)), 9.0, Color(color, a))
			var r := (8.0 + reach * 0.6) * ease_out(_t / life)
			PixelBrush.ring(self, at, r, Color(color, a), 2)
			PixelBrush.ring(self, at, r * 0.6, Color(color.lightened(0.5), a * 0.8))
			if kind == &"crush":
				for i in 5:
					var d := Vector2.from_angle(TAU * i / 5.0 + 0.4) * Vector2(1, 0.5)
					jagged(at, at + d * r * 0.9, 2.0, 3, Color(0.1, 0.08, 0.08, a))
			else:
				for i in 6:
					# Everything loose on the drum jumps.
					var p := at + Vector2.from_angle(TAU * i / 6.0) * Vector2(r * 0.7, r * 0.35) + Vector2(0, -12.0 * sin(progress() * PI))
					px(p, Color(1.0, 0.8, 0.45, a), 2)
		&"pillar":
			var at := dir * reach * 0.6 + Vector2(0, 8)
			var w := reach * 0.5 * (1.0 - 0.7 * gone)
			for x in range(-int(w), int(w) + 1, 2):
				var tall := (46.0 - absf(x) * 1.4 + 6.0 * sin(x * 1.7)) * minf(1.0, k * 1.4)
				draw_rect(Rect2((at + Vector2(x, -tall)).floor(), Vector2(2, tall)), Color(color.lightened(0.6 * (1.0 - absf(x) / w)), 0.55 * a))
			for i in 3:
				PixelBrush.ring(self, at, reach * (0.4 + 0.35 * i) * ease_out(_t / life), Color(color.lightened(0.2 * i), a), 2)


## Where a somersault comes down: the floor cracks, and the shove runs out to where it hurts.
func _draw_landing() -> void:
	var k := ease_out(_t / active)
	var a := 1.0 - progress() * progress()
	var at := Vector2(0, 8)
	var floor_squash := Vector2(1, 0.6)
	for i in 7:
		var d := Vector2.from_angle(TAU * i / 7.0 + 0.3) * floor_squash
		var far := reach * (0.62 if i % 2 == 0 else 0.42) * minf(1.0, k * 1.5)
		jagged(at, at + d * far, 2.5, 4, Color(0.07, 0.06, 0.08, a * 0.8), 1)
		jagged(at, at + d * far * 0.45, 1.5, 2, Color(0.07, 0.06, 0.08, a), 2)
		jagged(at, at + d * far * 0.6, 2.5, 4, Color(color.lightened(0.3), a * (1.0 - k)), 1)
	# The ring is where it reaches: level with the hitbox, not the feet.
	crescent(reach * (0.35 + 0.65 * k), 11.0 * (1.0 - 0.6 * progress()), base_turn(), base_turn() + TAU, color, a, 0.8)
	if _t < active:
		# The heel's own path, straight down.
		var side_x := 6.0 if dir.x >= 0.0 else -6.0
		stroke(Vector2(side_x, -44.0 + 30.0 * k), Vector2(side_x * 1.6, 8.0), 9.0 * (1.0 - k * 0.7), Color(color, 0.8 * (1.0 - k * 0.6)))


func base_turn() -> float:
	return dir.angle() + _t * 6.0


func _streaks(k: float, a: float, count: int, gap: float, c: Color) -> void:
	for i in count:
		var o := dir.orthogonal() * (i - (count - 1) * 0.5) * gap
		var tip := o * 0.6 + dir * reach * clampf(k - absf(i - (count - 1) * 0.5) * 0.12, 0.1, 1.0)
		PixelBrush.line(self, o + dir * reach * 0.45, tip, Color(c, a * 0.8), 2 if i == count / 2 else 1)
		px(tip, Color(1, 1, 1, a), 2)


## An arc of pixels ahead, open toward the attacker.
func _bow(r: float, base: float, half: float, c: Color, w: int = 1) -> void:
	var n := maxi(4, int(r * half * 1.4))
	for i in n + 1:
		var p := Vector2.from_angle(base - half + 2.0 * half * i / n) * r
		px(p, Color(c, c.a * (0.4 + 0.6 * sin(PI * i / n))), w)


## The same arc, shaking like a string.
func _shiver(r: float, base: float, half: float, c: Color) -> void:
	var n := maxi(6, int(r * half * 1.4))
	for i in n + 1:
		var u := float(i) / n
		var p := Vector2.from_angle(base - half + 2.0 * half * u) * (r + sin(u * 22.0 + _t * 60.0) * 2.0)
		px(p, Color(c, c.a * (0.4 + 0.6 * sin(PI * u))), 2)


## A steel block at the end of the piston.
func _plate(p: Vector2, a: float) -> void:
	# The fist itself, in iron, with the light along the knuckles.
	PixelBrush.disc(self, p, 6.0, 6.0, Color(0.16, 0.17, 0.22, a))
	PixelBrush.disc(self, p, 5.0, 5.0, Color(0.6, 0.64, 0.72, a))
	for i in range(-1, 2):
		px(p + dir * 3.0 + dir.orthogonal() * i * 3.0, Color(1, 1, 1, a), 2)
