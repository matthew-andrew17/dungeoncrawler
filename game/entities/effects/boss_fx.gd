class_name BossFx
extends LookFx
## What a boss's blow looks like as it lands (BossMoves beats, `look`): its own desk, forks, drawers or stamp, drawn
## over exactly the ground that hurt. Marks lie on the floor; anything that swings or shoots out stands up in the
## World. Presentation only: what gets hurt is MeleePattern's business.

## look -> {life, floor: drawn on the floor layer, shake}.
const LOOKS := {
	&"desk": {"life": 0.4, "floor": true, "shake": 4.0}, &"memos": {"life": 0.6, "floor": true, "shake": 1.5}, &"plunger": {"life": 0.4, "shake": 1.0},
	&"chart": {"life": 0.4, "floor": true, "shake": 2.0}, &"stamp_foot": {"life": 0.45, "floor": true, "shake": 4.0}, &"arm": {"life": 0.22, "shake": 1.5},
	&"forks": {"life": 0.34, "shake": 3.0}, &"gale": {"life": 0.42, "shake": 1.5}, &"clock": {"life": 0.4, "floor": true, "shake": 2.5},
	&"chime": {"life": 0.5, "floor": true, "shake": 2.5}, &"tail": {"life": 0.32, "shake": 2.0}, &"bite": {"life": 0.3, "shake": 3.0},
	&"breath": {"life": 0.5, "shake": 1.0}, &"thicket": {"life": 0.6, "shake": 4.5}, &"splat": {"life": 0.6, "shake": 3.0},
	&"drawer": {"life": 0.42, "shake": 2.5}, &"approved": {"life": 1.6, "floor": true, "shake": 3.5}, &"denied": {"life": 1.3, "floor": true, "shake": 3.0},
	&"staff": {"life": 0.28, "shake": 1.5}, &"staff_back": {"life": 0.28, "shake": 1.5}, &"thrust": {"life": 0.28, "shake": 3.0},
	&"flail": {"life": 0.3, "shake": 1.5}, &"steam": {"life": 0.55, "shake": 1.5}, &"jet": {"life": 0.5, "shake": 2.5}, &"key": {"life": 0.32, "shake": 2.0},
	&"blades": {"life": 0.34, "shake": 2.5}, &"paving": {"life": 0.5, "floor": true, "shake": 3.0}, &"gavel": {"life": 0.42, "shake": 4.0},
	&"handshake": {"life": 0.36, "shake": 2.5}, &"objection": {"life": 0.5, "floor": true, "shake": 3.0},
}
const WOOD := Color(0.6, 0.4, 0.22)
const STEEL := Color(0.7, 0.74, 0.8)
const BRASS := Color(0.9, 0.72, 0.3)
const PAPER := Color(0.96, 0.93, 0.82)
const INK := Color(0.12, 0.1, 0.14)

var beat: Dictionary = {}
var world_: Node
var aim := Vector2.RIGHT


## Shows one beat landing: `at` is where its shapes are measured from.
static func land(world: Node, look: StringName, beat: Dictionary, at: Vector2, aim: Vector2, own: Color) -> void:
	var info: Dictionary = LOOKS.get(look, {})
	if info.is_empty() or world == null:
		return
	var fx := BossFx.new()
	fx.kind = look
	fx.beat = beat
	fx.world_ = world
	fx.aim = aim
	fx.color = own
	fx.life = float(info.life)
	fx.redraw_every = 1.0 / 30.0
	fx.position = at
	if info.get("floor", false):
		SkillZone.ground_layer(world).add_child(fx)
	else:
		fx.z_index = 1
		world.add_child(fx)
	GameFeel.shake(float(info.shake))


func _dirs() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for a: float in beat.angles:
		out.append(aim.rotated(a))
	return out


func _world() -> Node:
	return world_


func _begin() -> void:
	var r := float(beat.r)
	var flake := {"size": 4.0, "end": 3.0, "gravity": 90.0, "vz": 70.0, "time": 0.7, "shape": FxParticles.Shape.FLAKE}
	var chip := {"size": 3.0, "end": 2.0, "vz": 90.0, "time": 0.5}
	var puff := {"size": 5.0, "end": 9.0, "gravity": -12.0, "vz": 12.0, "time": 0.55, "shape": FxParticles.Shape.PUFF}
	var dust: Array[Color] = [Color(0.75, 0.68, 0.58, 0.8), Color(0.55, 0.5, 0.44, 0.5), Color(0.4, 0.37, 0.34, 0.0)]
	for dir in _dirs():
		var at := dir * float(beat.get("out", 0.0))
		match kind:
			&"desk":
				spray(at, dir, 12, PI, r * 3.4, ramp(WOOD), chip)
				spray(at, dir, 10, PI, r * 3.0, ramp(PAPER.darkened(0.1)), flake)
				spray(at, dir, 10, PI, r * 3.0, dust, puff)
			&"memos":
				for i in 14:
					spray(Vector2.from_angle(TAU * i / 14.0) * (float(beat.r0) + r) * 0.5, Vector2.UP, 1, PI, 24.0, ramp(PAPER.darkened(0.08)), flake)
			&"chart":
				for i in 12:
					spray(Vector2.from_angle(TAU * i / 12.0) * r * 0.85, Vector2.UP, 1, PI, 40.0, ramp(color), chip)
			&"stamp_foot":
				spray(at, dir, 12, PI, r * 3.2, ramp(Color(0.6, 0.57, 0.52)), chip)
				spray(at, dir, 14, PI, r * 3.4, dust, puff)
			&"forks":
				for off: float in beat.get("offs", MeleePattern.NO_OFFS):
					spray(dir.orthogonal() * off + dir * r, dir, 5, 1.0, 130.0, ramp(Color(1.0, 0.85, 0.4)), {"size": 2.0, "vz": 60.0, "time": 0.3})
			&"gale":
				spray(dir * 20.0, dir, 14, float(beat.half), r * 3.6, ramp(Color(0.95, 0.75, 0.82)), flake)
			&"clock", &"chime":
				for i in 5:
					spray(dir.rotated(rng.randf_range(-1.4, 1.4)) * r * 0.8, dir, 1, 0.6, 60.0, ramp(BRASS), chip)
			&"tail":
				spray(dir * r * 0.7, dir, 14, 1.2, 120.0, _leaves(), flake)
			&"bite":
				spray(at, dir, 10, 1.4, 120.0, _leaves(), flake)
			&"breath":
				spray(Vector2(0, -10), dir, 22, float(beat.half), r * 3.0, _leaves(), {"size": 3.0, "end": 2.0, "gravity": 50.0, "vz": 14.0, "time": 0.6, "shape": FxParticles.Shape.FLAKE})
			&"thicket":
				spray(at, dir, 22, PI, r * 3.6, _leaves(), flake)
				spray(at, dir, 12, PI, r * 3.2, dust, puff)
			&"splat":
				spray(at, dir, 18, PI, r * 3.2, ramp(color.lightened(0.15)), {"size": 4.0, "end": 2.0, "vz": 100.0, "time": 0.55})
			&"drawer":
				spray(dir * r, dir, 7, 0.9, 110.0, ramp(PAPER.darkened(0.08)), flake)
			&"approved":
				spray(at, dir, 10, PI, r * 3.4, dust, puff)
				spray(at, dir, 6, PI, r * 3.0, ramp(Color(0.85, 0.2, 0.2)), chip)
			&"denied":
				spray(dir * r * 0.6, dir, 3, 0.8, 70.0, ramp(Color(0.85, 0.15, 0.15)), chip)
			&"flail":
				spray(at, dir, 9, 1.6, 150.0, ramp(Color(0.95, 0.8, 0.38)), flake)
			&"steam":
				var white: Array[Color] = [Color(1, 1, 1, 0.85), Color(0.86, 0.9, 0.94, 0.6), Color(0.7, 0.75, 0.8, 0.0)]
				spray(dir * 12.0 + Vector2(0, -6), dir, 26, float(beat.half), r * 2.6, white, {"size": 6.0, "end": 13.0, "gravity": -30.0, "vz": 10.0, "time": 0.6, "shape": FxParticles.Shape.PUFF})
			&"jet":
				spray(at, Vector2.UP, 12, PI, 60.0, ramp(Color(0.55, 0.85, 0.95)), {"size": 3.0, "end": 2.0, "vz": 150.0, "time": 0.6})
			&"key":
				spray(dir * r * 0.8, dir, 6, 0.8, 90.0, ramp(Color(0.6, 0.85, 0.95)), chip)
			&"blades":
				spray(dir * r, dir, 6, 0.8, 120.0, ramp(Color(1.0, 0.92, 0.6)), {"size": 2.0, "vz": 60.0, "time": 0.3})
			&"paving":
				for i in 16:
					spray(Vector2.from_angle(TAU * i / 16.0) * (float(beat.r0) + r) * 0.5, Vector2.UP, 1, PI, 40.0, ramp(Color(0.56, 0.57, 0.64)), {"size": 5.0, "end": 4.0, "vz": 120.0, "time": 0.55})
			&"gavel":
				spray(at, dir, 12, PI, r * 3.4, dust, puff)
				spray(at, dir, 6, PI, r * 3.0, ramp(BRASS), chip)
			&"handshake":
				spray(dir * r * 0.5, dir, 12, float(beat.half), r * 3.0, ramp(Color(0.98, 0.8, 0.32)), chip)
			&"thrust", &"plunger":
				spray(dir * r, dir, 6, 1.2, 90.0, ramp(Color(0.85, 0.8, 0.7)), chip)


func _leaves() -> Array[Color]:
	return [Color(0.62, 0.82, 0.34), Color(0.3, 0.54, 0.22), Color(0.16, 0.28, 0.12, 0.0)]


func _draw() -> void:
	var k := progress()
	var a := 1.0 - k * k
	var r := float(beat.r)
	for dir in _dirs():
		var at := dir * float(beat.get("out", 0.0))
		var ang := dir.angle()
		match kind:
			&"desk", &"stamp_foot":
				_shock(at, r, k, Color(1.0, 0.93, 0.8, a))
				_cracks(at, r * 0.8, a)
				if kind == &"desk":
					_broken_desk(at + Vector2(0, 8), k, a)
			&"memos":
				# Sheets coming down all round, flat on the floor by the time they've hurt.
				for i in 26:
					var d := Vector2.from_angle(TAU * i / 26.0 + (i % 3) * 0.05)
					var p := d * lerpf(float(beat.r0) + 4.0, r - 4.0, (i * 7 % 5) / 4.0) + Vector2(0, -26.0 * maxf(0.0, 1.0 - k * 4.0))
					var w := Vector2(8, 5) if i % 2 == 0 else Vector2(6, 6)
					draw_rect(Rect2((p - w * 0.5 - Vector2.ONE).floor(), w + Vector2(2, 2)), Color(INK, a * 0.7))
					draw_rect(Rect2((p - w * 0.5).floor(), w), Color(PAPER, a))
					draw_rect(Rect2((p - w * 0.5 + Vector2(1, 2)).floor(), Vector2(w.x - 3.0, 1)), Color(0.45, 0.5, 0.65, a))
			&"chart":
				# A band of the chart, struck off: solid for a blink, then gone from the outside in.
				var r0 := float(beat.get("r0", 0.0))
				for i in 8:
					var from := TAU * i / 8.0 + 0.04
					crescent(r, (r - r0) * (1.0 - k), from, from + TAU / 8.0 - 0.08, color if i % 2 == 0 else Color(0.95, 0.93, 0.86), a * 0.75, 1.0)
			&"plunger":
				var tip := dir * r * (sin(minf(1.0, k * 1.15) * PI)) + Vector2(0, -8)
				PixelBrush.line(self, Vector2(0, -12), tip, INK, 4)
				PixelBrush.line(self, Vector2(0, -12), tip, Color(0.72, 0.52, 0.3), 2)
				PixelBrush.disc(self, tip, 7.0, 6.0, INK)
				PixelBrush.disc(self, tip, 6.0, 5.0, Color(0.82, 0.18, 0.24))
				PixelBrush.dot(self, tip + Vector2(-2, -2), Color(1.0, 0.55, 0.55), 2)
			&"arm":
				# The bar, the weight on the end, and where they were a moment ago.
				var turn := ang - float(beat.half) + float(beat.half) * 2.0 * minf(1.0, k * 1.4)
				crescent(r, 16.0, ang - float(beat.half), turn, STEEL, a * 0.8, 1.0)
				var tip := Vector2.from_angle(turn) * (r - 8.0) + Vector2(0, -6)
				PixelBrush.line(self, Vector2(0, -10), tip, INK, 5)
				PixelBrush.line(self, Vector2(0, -10), tip, STEEL.darkened(0.3), 3)
				PixelBrush.disc(self, tip, 9.0, 9.0, INK)
				PixelBrush.disc(self, tip, 8.0, 8.0, STEEL.darkened(0.45))
				PixelBrush.disc(self, tip + Vector2(-2, -2), 4.0, 4.0, STEEL.darkened(0.15))
			&"forks":
				var reach := r * ease_out(k * 2.6)
				for off: float in beat.get("offs", MeleePattern.NO_OFFS):
					var side := dir.orthogonal() * off
					PixelBrush.line(self, side + dir * 8.0, side + dir * reach, Color(INK, a), 9)
					PixelBrush.line(self, side + dir * 8.0, side + dir * reach, Color(STEEL.darkened(0.2), a), 6)
					PixelBrush.line(self, side + dir * 8.0 + Vector2(0, -2), side + dir * reach + Vector2(0, -2), Color(1, 1, 1, a * 0.9), 1)
			&"gale":
				for i in 4:
					var far := r * clampf(0.25 + i * 0.2 + ease_out(k) * 0.35, 0.0, 1.0)
					var half := float(beat.half) * (0.95 - i * 0.12)
					crescent(far, 5.0 * a, ang - half, ang + half, Color(0.98, 0.8, 0.88) if i % 2 == 0 else Color(0.82, 0.24, 0.42), a * 0.9, 1.0)
			&"clock":
				# The hand goes round its half of the face.
				var from := ang - float(beat.half)
				var turn := from + float(beat.half) * 2.0 * ease_out(k * 1.4)
				crescent(r, r * 0.35, from, turn, BRASS, a * 0.6, 1.0)
				var tip := Vector2.from_angle(turn) * r
				PixelBrush.line(self, Vector2.ZERO, tip, Color(INK, a), 6)
				PixelBrush.line(self, Vector2.ZERO, tip, Color(BRASS, a), 3)
				for i in 7:
					PixelBrush.dot(self, Vector2.from_angle(from + float(beat.half) * i / 3.0) * (r - 3.0), Color(1.0, 0.93, 0.7, a), 3)
			&"chime":
				var r0 := float(beat.get("r0", 0.0))
				for i in 3:
					var ring_r := lerpf(r0, r, clampf(ease_out(k * 1.3) - i * 0.22, 0.0, 1.0))
					if ring_r > 2.0:
						FastDraw.ring(self, Vector2.ZERO, ring_r, Color(BRASS.lightened(0.3 - i * 0.1), a * (1.0 - i * 0.25)), 3.0 - i)
			&"tail":
				var turn := ang - float(beat.half) + float(beat.half) * 2.0 * ease_out(k * 1.5)
				crescent(r, 20.0 * a, ang - float(beat.half), turn, Color(0.24, 0.46, 0.2), a, 1.0)
				for i in 5:
					var p := Vector2.from_angle(turn - i * 0.16) * (r - 6.0 - i * 4.0)
					PixelBrush.line(self, p, p + Vector2.from_angle(turn + 0.9) * 8.0, Color(0.9, 0.88, 0.7, a), 2)
			&"bite":
				var across := dir.orthogonal()
				for s: float in [-1.0, 1.0]:
					for i in 5:
						var root := at + across * s * (r * 0.8 * (1.0 - ease_out(k * 2.5)) + 3.0) + dir * (i - 2) * 9.0
						PixelBrush.line(self, root + across * s * 9.0, root, Color(0.16, 0.3, 0.14, a), 5)
						PixelBrush.line(self, root + across * s * 5.0, root - across * s * 3.0, Color(0.95, 0.93, 0.8, a), 2)
			&"thicket", &"jet":
				_shock(at, r, k, Color(0.62, 0.82, 0.34, a) if kind == &"thicket" else Color(0.7, 0.93, 1.0, a))
				if kind == &"jet":
					var h := 40.0 * sin(minf(1.0, k * 1.3) * PI)
					PixelBrush.line(self, at, at + Vector2(0, -h), Color(0.5, 0.8, 0.92, a), 9)
					PixelBrush.line(self, at, at + Vector2(0, -h), Color(0.92, 0.99, 1.0, a), 4)
					PixelBrush.disc(self, at + Vector2(0, -h), 8.0, 4.0, Color(0.92, 0.99, 1.0, a * 0.9))
				else:
					for i in 14:
						var d := Vector2.from_angle(TAU * i / 14.0 + 0.2)
						var root := at + d * r * (0.35 + 0.5 * float(i % 3) / 2.0)
						PixelBrush.line(self, root, root + Vector2(d.x * 4.0, -16.0 * sin(minf(1.0, k * 1.6) * PI)), Color(0.24, 0.4, 0.18, a), 3)
			&"splat":
				PixelBrush.disc(self, at, r * ease_out(k * 3.0) * 0.8, r * ease_out(k * 3.0) * 0.6, Color(color.darkened(0.15), a * 0.8))
				for i in 9:
					var d := Vector2.from_angle(TAU * i / 9.0 + 0.3)
					PixelBrush.disc(self, at + d * r * (0.5 + 0.5 * ease_out(k)), 5.0 * a, 4.0 * a, Color(color.lightened(0.1), a))
			&"drawer":
				# Out it slides, full of files, and back in.
				var out := r * sin(minf(1.0, k * 1.1) * PI)
				var side := dir.orthogonal() * float(beat.half)
				var up := Vector2(0, -9)
				var tip := dir * out
				var top := PackedVector2Array([side + up, tip + side + up, tip - side + up, -side + up])
				if out > 4.0:
					draw_colored_polygon(PackedVector2Array([side, tip + side, tip - side, -side]), Color(0, 0, 0, 0.35))
					draw_colored_polygon(top, Color(0.52, 0.47, 0.34))
					for i in int(out / 9.0):
						var p := dir * (i * 9.0 + 5.0) + up
						PixelBrush.line(self, p + side * 0.8, p - side * 0.8, PAPER if i % 2 == 0 else Color(0.85, 0.78, 0.55), 3)
					if absf(side.x) > 1.0:  # Pulled straight across, the front is edge on.
						draw_colored_polygon(PackedVector2Array([tip + side, tip - side, tip - side + up * 1.3, tip + side + up * 1.3]), Color(0.68, 0.61, 0.42))
					PixelBrush.line(self, tip + side + up * 1.3, tip - side + up * 1.3, Color(0.9, 0.84, 0.62), 1)
					PixelBrush.disc(self, tip + up * 0.6, 3.0, 2.0, BRASS)
			&"approved":
				_stamp(at, r, a)
			&"denied":
				# A thick red stroke across the floor, going on as it's drawn.
				var reach := r * clampf(k * 6.0, 0.0, 1.0)
				for w: Array in [[14, 0.55], [9, 0.9]]:
					PixelBrush.line(self, Vector2.ZERO, dir * reach, Color(0.78, 0.08, 0.1, a * float(w[1])), int(w[0]))
			&"staff", &"staff_back":
				var way := 1.0 if kind == &"staff" else -1.0
				var turn := ang - way * float(beat.half) + way * float(beat.half) * 2.0 * ease_out(k * 1.5)
				crescent(r, 12.0 * a, ang - way * float(beat.half), turn, Color(0.85, 0.87, 0.95), a, 1.0)
				var tip := Vector2.from_angle(turn) * r + Vector2(0, -8)
				PixelBrush.line(self, Vector2(0, -12), tip, Color(0.36, 0.24, 0.14, a), 3)
				PixelBrush.disc(self, tip, 4.0, 4.0, Color(BRASS, a))
			&"thrust":
				var reach := r * ease_out(k * 2.4)
				stroke(dir * reach * 0.3 + Vector2(0, -8), dir * reach + Vector2(0, -8), 10.0 * a, Color(0.85, 0.87, 0.95, a))
				PixelBrush.line(self, Vector2(0, -10), dir * reach + Vector2(0, -8), Color(0.36, 0.24, 0.14, a), 3)
				PixelBrush.disc(self, dir * reach + Vector2(0, -8), 4.0, 4.0, Color(BRASS, a))
			&"flail":
				for i in 5:
					var d := dir.rotated(-1.1 + i * 0.55)
					var root := at - dir * r * 0.6
					PixelBrush.line(self, root, root + d * r * 1.3 * ease_out(k * 2.0), Color(0.36, 0.38, 0.44, a), 3)
					PixelBrush.dot(self, root + d * r * 1.3 * ease_out(k * 2.0), Color(0.95, 0.96, 1.0, a), 3)
			&"blades":
				# One blade, down hard along its whole length.
				var reach := r * ease_out(k * 3.0)
				var half := float(beat.half)
				PixelBrush.line(self, dir * 10.0, dir * reach, Color(INK, a), int(half * 1.4))
				PixelBrush.line(self, dir * 10.0, dir * reach, Color(STEEL, a), int(half))
				PixelBrush.line(self, dir * 10.0 + Vector2(0, -2), dir * reach + Vector2(0, -2), Color(1, 1, 1, a), 2)
			&"paving":
				# The slabs, thrown up and dropped again in a ring.
				for i in 20:
					var d := Vector2.from_angle(TAU * i / 20.0 + 0.1)
					var p := d * lerpf(float(beat.r0) + 6.0, r - 6.0, (i * 7 % 4) / 3.0) + Vector2(0, -14.0 * sin(minf(1.0, k * 1.6) * PI))
					draw_colored_polygon(PackedVector2Array([p + Vector2(-8, 1), p + Vector2(0, -4), p + Vector2(8, 1), p + Vector2(0, 6)]), Color(INK, a))
					draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 0), p + Vector2(0, -4), p + Vector2(7, 0), p + Vector2(0, 4)]), Color(0.52, 0.53, 0.6, a))
			&"gavel":
				_shock(at, r, k, Color(1.0, 0.86, 0.5, a))
				_cracks(at, r * 0.7, a)
				# The head of it, on its end, for as long as it takes to see.
				var h := 14.0 + r * 0.4
				var w := r * 0.42
				var top := at + Vector2(0, -h - 26.0 * maxf(0.0, k - 0.35))
				draw_rect(Rect2((top - Vector2(w + 1.0, 1.0)).floor(), Vector2(w * 2.0 + 2.0, h + 2.0)), Color(INK, a))
				draw_rect(Rect2((top - Vector2(w, 0)).floor(), Vector2(w * 2.0, h)), Color(0.5, 0.27, 0.18, a))
				for y: float in [0.0, h - 4.0]:
					draw_rect(Rect2((top + Vector2(-w, y)).floor(), Vector2(w * 2.0, 3)), Color(BRASS, a))
			&"handshake":
				for i in 4:
					var far := r * clampf(0.2 + i * 0.2 + ease_out(k) * 0.35, 0.0, 1.0)
					crescent(far, 6.0 * a, ang - float(beat.half), ang + float(beat.half), Color(1.0, 0.86, 0.42) if i % 2 == 0 else Color(0.62, 0.14, 0.22), a * 0.9, 1.0)
			&"objection":
				# Chairs pushed back all round the table: a ring that clears outward.
				var r0 := float(beat.r0)
				for i in 3:
					FastDraw.ring(self, Vector2.ZERO, lerpf(r0, r, clampf(ease_out(k * 1.4) - i * 0.2, 0.0, 1.0)), Color(0.86, 0.24, 0.32, a * (1.0 - i * 0.25)), 4.0 - i)
				for i in 18:
					var d := Vector2.from_angle(TAU * i / 18.0)
					PixelBrush.line(self, d * (r0 + 4.0), d * lerpf(r0 + 8.0, r, ease_out(k * 1.6)), Color(BRASS, a * 0.7), 2)
			&"key":
				var turn := ang - float(beat.half) + float(beat.half) * 2.0 * ease_out(k * 1.4)
				crescent(r, 18.0, ang - float(beat.half), turn, Color(0.45, 0.72, 0.82), a * 0.8, 1.0)
				var tip := Vector2.from_angle(turn) * (r - 6.0) + Vector2(0, -6)
				PixelBrush.line(self, Vector2(0, -10), tip, Color(INK, a), 5)
				PixelBrush.line(self, Vector2(0, -10), tip, Color(STEEL, a), 3)
				PixelBrush.ring(self, tip, 8.0, Color(0.85, 0.2, 0.18, a))
				PixelBrush.ring(self, tip, 7.0, Color(0.85, 0.2, 0.18, a))


## Air thrown out of the way: a bright edge racing to exactly where the blow stops.
func _shock(at: Vector2, r: float, k: float, c: Color) -> void:
	var edge := r * ease_out(k * 1.8)
	if edge > 2.0:
		FastDraw.ring(self, at, edge, c, maxf(1.0, 3.0 * (1.0 - k)))


## The desk, in the two halves it is now in, sliding apart.
func _broken_desk(at: Vector2, k: float, a: float) -> void:
	var slide := 6.0 + 12.0 * ease_out(k)
	for side: float in [-1.0, 1.0]:
		var o := (at + Vector2(side * slide, 2.0 * k)).floor()
		var inner := o - Vector2(side * 2.0, 4.0)
		var top := PackedVector2Array([inner + Vector2(0, -6), o + Vector2(side * 22.0, -13), o + Vector2(side * 25.0, -5), inner + Vector2(side * 4.0, 3)])
		var front := PackedVector2Array([inner + Vector2(side * 4.0, 3), o + Vector2(side * 25.0, -5), o + Vector2(side * 25.0, 3), inner + Vector2(side * 5.0, 10)])
		draw_colored_polygon(front, Color(WOOD.darkened(0.45), a))
		draw_colored_polygon(top, Color(WOOD, a))
		draw_line(top[0], top[1], Color(WOOD.lightened(0.3), a), 1.0)
		draw_polyline(PackedVector2Array([top[3], top[0], top[1], top[2], front[2], front[3], top[3]]), Color(INK, a), 1.0)


func _cracks(at: Vector2, r: float, a: float) -> void:
	for i in 7:
		var d := Vector2.from_angle(TAU * i / 7.0 + 0.35)
		var last := at + d * 5.0
		for n in 3:
			var p := at + d.rotated(0.18 if n % 2 == 0 else -0.18) * r * (n + 1) / 3.0
			PixelBrush.line(self, last, p, Color(INK, a * 0.85), 3 - n)
			last = p


## APPROVED, in red, on the floor, slightly crooked.
func _stamp(at: Vector2, r: float, a: float) -> void:
	draw_set_transform(at, -0.16, Vector2(1.0, 0.8))
	var red := Color(0.86, 0.14, 0.14, a * 0.9)
	var box := Rect2(-r * 0.92, -r * 0.42, r * 1.84, r * 0.84)
	draw_rect(box, Color(red, a * 0.16))
	draw_rect(box, red, false, 3.0)
	draw_rect(box.grow(-4.0), red, false, 1.0)
	var font := Term.font()
	draw_string(font, Vector2(-r * 0.86, 5), "APPROVED", HORIZONTAL_ALIGNMENT_CENTER, r * 1.72, 16, red)
	draw_set_transform(Vector2.ZERO)
