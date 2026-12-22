class_name AuraFx
extends LookFx
## What a contestant's buff looks like as it takes (a skill's `params.aura`, AttackLook.AURAS). Sits on them for
## most of a second; origin at their feet.

const BODY := Vector2(0, -12)


static func make(actor: Node2D, p_kind: StringName, p_color: Color) -> void:
	var fx := AuraFx.new()
	fx.kind = p_kind
	fx.color = p_color
	fx.life = 0.75
	actor.add_child(fx)


func _begin() -> void:
	z_index = 1
	match kind:
		&"roar":
			spray(Vector2.ZERO, Vector2.RIGHT, 18, 3.1, 110.0, FxParticles.DUST, {"size": 4.0, "end": 8.0, "gravity": 0.0, "vz": 6.0, "time": 0.55, "shape": FxParticles.Shape.PUFF})
		&"water":
			spray(BODY, Vector2.UP, 14, 2.6, 60.0, [Color(0.85, 0.97, 1.0), Color(0.4, 0.75, 1.0), Color(0.2, 0.5, 0.9, 0.0)], {"vz": 90.0, "time": 0.7})
		&"blood":
			spray(Vector2.ZERO, Vector2.UP, 14, 3.1, 26.0, ramp(Color(0.9, 0.12, 0.1)), {"glow": true, "gravity": -90.0, "vz": 30.0, "time": 0.8})
		&"stone":
			spray(Vector2.ZERO, Vector2.UP, 12, 3.1, 40.0, FxParticles.DUST, {"size": 4.0, "end": 7.0, "gravity": 0.0, "vz": 10.0, "shape": FxParticles.Shape.PUFF})
		&"petals":
			spray(BODY, Vector2.UP, 12, 3.1, 34.0, ramp(Color(1.0, 0.72, 0.82)), {"size": 3.0, "end": 2.0, "gravity": 24.0, "vz": 20.0, "time": 0.9, "shape": FxParticles.Shape.FLAKE})
		&"smoke":
			spray(Vector2(0, -4), Vector2.UP, 16, 3.1, 60.0, [Color(color.lightened(0.2), 0.85), Color(color.darkened(0.2), 0.6), Color(color.darkened(0.5), 0.0)],
				{"size": 6.0, "end": 12.0, "gravity": -16.0, "vz": 14.0, "time": 0.8, "shape": FxParticles.Shape.PUFF})
		&"venom":
			spray(BODY, Vector2.DOWN, 10, 1.2, 24.0, ramp(Color(0.5, 0.85, 0.2)), {"size": 3.0, "vz": 6.0, "time": 0.6})


func _draw() -> void:
	var p := progress()
	var k := ease_out(p)
	var a := 1.0 - p * p
	match kind:
		&"roar":
			# A pressure front going out along the floor, thick where it leads, breaking up as it goes.
			for i in 5:
				crescent(46.0 * k, 9.0 * a, i * 1.26 + 0.2 * k, i * 1.26 + 1.1 + 0.2 * k, color, a, 0.5, Vector2.ZERO, color.lightened(0.35))
			PixelBrush.ring(self, Vector2.ZERO, 30.0 * k, Color(color.darkened(0.3), 0.6 * a), 1)
		&"water":
			crescent(13.0, 5.0, -0.6 + k * 5.0, 2.6 + k * 5.0, Color(0.3, 0.7, 1.0), a, 0.45, BODY)
		&"scope":
			# A sight closing on nobody yet.
			var r := 26.0 * (1.0 - k) + 9.0
			for i in 4:
				var d := Vector2.from_angle(TAU * i / 4.0 + (1.0 - k) * 1.2)
				PixelBrush.line(self, BODY + d * r, BODY + d * (r - 6.0), Color(1.0, 0.95, 0.7, a), 2)
				_arc(BODY, r, d.angle() + 0.35, d.angle() + 1.2, Color(color, a))
			if k > 0.85:
				glint(BODY + Vector2(2, -7), 6.0 * a, Color(1, 1, 0.85, a))
		&"blood":
			for i in 8:
				var x := (i - 3.5) * 4.0
				PixelBrush.flame(self, Vector2(x, 2.0 - absf(x) * 0.15), 5.0, (20.0 - absf(x)) * a * minf(1.0, p * 6.0), _t * 16.0 + i * 1.9, 0.7 * a)
		&"stone":
			# Slabs come up and lock round the body.
			for i in 6:
				var t := TAU * i / 6.0 + 0.3
				var o := Vector2(cos(t) * (22.0 - 10.0 * k), sin(t) * (11.0 - 5.0 * k) - 16.0 * k)
				draw_rect(Rect2((o - Vector2(3, 5)).floor(), Vector2(6, 9)), Color(0.22, 0.19, 0.16, a))
				draw_rect(Rect2((o - Vector2(2, 4)).floor(), Vector2(4, 7)), Color(color, a))
				draw_rect(Rect2((o - Vector2(2, 4)).floor(), Vector2(4, 1)), Color(color.lightened(0.4), a))
		&"ward":
			# Six plates of force, meeting edge to edge.
			for ring in 2:
				var r := (30.0 - 14.0 * k) + ring * 4.0
				var last := BODY + Vector2.from_angle(-PI / 6.0 + k) * r
				for i in range(1, 7):
					var q := BODY + Vector2.from_angle(TAU * i / 6.0 - PI / 6.0 + k) * r
					PixelBrush.line(self, last, q, Color(color if ring == 0 else Color.WHITE, a * (1.0 if ring == 0 else 0.5)), 2 if ring == 0 else 1)
					last = q
		&"petals":
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8.0) * Vector2(1, 0.5)
				stroke(d * 5.0, d * (8.0 + 15.0 * k), 7.0 * a, Color(color, a), Color(0.95, 1.0, 0.95, a))
		&"spotlight":
			# From the gantry: a hard white cone, and the dust in it.
			var wide := 6.0 + 14.0 * minf(1.0, p * 5.0)
			for y in range(0, 90, 2):
				var f := 1.0 - y / 90.0
				var w := lerpf(5.0, wide, f)
				draw_rect(Rect2((Vector2(-w, -y)).floor(), Vector2(w * 2.0, 2)), Color(1.0, 0.95, 0.7, 0.34 * a * (0.35 + 0.65 * f)))
			PixelBrush.disc(self, Vector2.ZERO, wide, wide * 0.5, Color(1.0, 0.96, 0.75, 0.4 * a))
			PixelBrush.ring(self, Vector2.ZERO, wide, Color(1, 1, 0.9, a), 1)
		&"wind":
			for i in 4:
				var y := -4.0 - 6.0 * i
				var turn := k * 7.0 + i * 1.6
				crescent(13.0 + 2.0 * (i % 2), 3.0, turn, turn + 2.2, color, a, 0.35, Vector2(0, y))
		&"pulse":
			# Two hard heartbeats off the floor, and the blood running upward.
			var beat := fmod(p * 2.0, 1.0)
			PixelBrush.ring(self, Vector2.ZERO, 8.0 + 16.0 * ease_out(beat), Color(color, a * (1.0 - beat)), 2)
			for i in 9:
				var rise := fmod(p * 2.6 + i * 0.37, 1.0)
				var x := -12.0 + 3.0 * i
				var y := -2.0 - 30.0 * rise
				PixelBrush.line(self, Vector2(x, y), Vector2(x, y - 7.0 * (1.0 - rise)), Color(color.lightened(0.3 * (i % 2)), a * (1.0 - rise)), 1)
		&"venom":
			PixelBrush.ring(self, Vector2.ZERO, 14.0 * k, Color(0.5, 0.85, 0.2, a), 2)
			for i in 4:
				var fall := fmod(p * 2.0 + i * 0.25, 1.0)
				px(Vector2(-7 + i * 4, -18.0 + 16.0 * fall), Color(0.6, 0.95, 0.25, a), 2)
		&"glow":
			# Two hands, lit.
			for s: float in [-1.0, 1.0]:
				var o := Vector2(s * 7.0, -10.0)
				PixelBrush.disc(self, o, 5.0 * a, 5.0 * a, Color(color, 0.35 * a))
				PixelBrush.disc(self, o, 2.0, 2.0, Color(1, 1, 1, a))
				PixelBrush.ring(self, o, 12.0 * (1.0 - k) + 2.0, Color(color, 0.7 * a), 1)
				glint(o, 8.0 * a, Color(color.lightened(0.4), a))
		&"song":
			# A stave winding up round the singer, with the notes on it.
			for line in 3:
				for i in 26:
					var t := i / 26.0
					var turn := t * TAU * 1.2 + k * 4.0
					var r := 13.0 + 10.0 * k
					px(Vector2(cos(turn) * r, sin(turn) * r * 0.4 - 4.0 - 20.0 * t - line * 3.0), Color(color, a * (0.4 + 0.6 * maxf(0.0, sin(turn)))))
			for i in 4:
				var turn := TAU * i / 4.0 + k * 4.0
				note(Vector2(cos(turn) * (15.0 + 10.0 * k), sin(turn) * 7.0 - 10.0 - 10.0 * k - i * 2.0), Color(1, 1, 1, a), i % 2 == 0)


func _arc(at: Vector2, r: float, a0: float, a1: float, c: Color) -> void:
	var n := maxi(3, int(absf(a1 - a0) * r))
	for i in n + 1:
		px(at + Vector2.from_angle(lerpf(a0, a1, float(i) / n)) * r, c)
