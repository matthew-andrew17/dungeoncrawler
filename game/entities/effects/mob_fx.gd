class_name MobFx
extends LookFx
## What a mob's blow looks like as it lands: its own teeth, tools or material (EnemyDefinition.strike), so a wasp,
## a hound and an intern don't leave the same mark. Presentation only; what gets hurt is the hitbox's business.

## strike -> how the bestiary would put it, and the colour it leaves (none: the mob's own).
const STRIKES := {
	&"bite": Color(0.96, 0.93, 0.84),
	&"claw": Color(0.86, 0.2, 0.16),
	&"sting": Color(1.0, 0.9, 0.35),
	&"stab": Color(0.8, 0.86, 0.95),
	&"slash": Color(0.75, 0.82, 0.95),
	&"blunt": Color(0.92, 0.84, 0.66),
	&"stone": Color(0.62, 0.6, 0.56),
	&"wood": Color(0.72, 0.52, 0.3),
	&"leaves": Color(0.36, 0.6, 0.26),
	&"paper": Color(0.95, 0.91, 0.8),
	&"ooze": Color(0.45, 0.62, 0.42),
	&"ember": Color(1.0, 0.5, 0.14),
	&"spirit": Color(0.55, 0.95, 0.85),
}

enum Shape { JAB, SWEEP, SLAM }

var shape: Shape = Shape.JAB
var dir := Vector2.RIGHT
## How far out the blow is felt (px); a slam's radius.
var reach := 24.0
var arc := 1.1
var side := 1.0


static func _make(parent: Node, p_kind: StringName, p_shape: Shape, at: Vector2, p_dir: Vector2, p_reach: float, own: Color) -> MobFx:
	var fx := MobFx.new()
	fx.kind = p_kind
	fx.shape = p_shape
	fx.color = own.lightened(0.15) if p_kind == &"ooze" else STRIKES.get(p_kind, Color.WHITE)
	fx.dir = p_dir
	fx.reach = p_reach
	fx.redraw_every = 1.0 / 30.0
	fx.life = 0.24 if p_shape == Shape.JAB else 0.32
	fx.position = at
	parent.add_child(fx)
	return fx


## A thrust or a bite in front of the mob; travels with it.
static func jab(mob: Node2D, kind: StringName, dir: Vector2, reach: float, own: Color) -> void:
	_make(mob, kind, Shape.JAB, Vector2(0, -7), dir, reach, own)


## A swing across `arc` radians either side of `dir`.
static func sweep(mob: Node2D, kind: StringName, dir: Vector2, reach: float, arc: float, own: Color, side: float = 1.0) -> void:
	var fx := _make(mob, kind, Shape.SWEEP, Vector2(0, -5), dir, reach, own)
	fx.arc = arc
	fx.side = side


## Something heavy meeting the floor. Stays where it fell.
static func slam(world: Node, kind: StringName, at: Vector2, radius: float, own: Color) -> void:
	_make(world, kind, Shape.SLAM, at, Vector2.UP, radius, own)


func _begin() -> void:
	z_index = 1
	var at := Vector2.ZERO if shape == Shape.SLAM else dir * reach * 0.7
	var wide := 3.1 if shape == Shape.SLAM else 0.8
	var n := 16 if shape == Shape.SLAM else 5
	var fast := reach * 3.0 if shape == Shape.SLAM else 80.0
	match kind:
		&"blunt":
			spray(at, dir, 6 if shape == Shape.JAB else n, wide, fast, ramp(color), {"size": 2.0, "vz": 50.0, "time": 0.35})
		&"paper":
			spray(at, dir, n, wide, fast, ramp(color.darkened(0.1)), {"size": 4.0, "end": 3.0, "gravity": 90.0, "vz": 60.0, "time": 0.7, "shape": FxParticles.Shape.FLAKE})
		&"leaves":
			spray(at, dir, n + 2, wide, fast, [Color(0.55, 0.75, 0.3), Color(0.3, 0.5, 0.2), Color(0.2, 0.32, 0.14, 0.0)],
				{"size": 3.0, "end": 2.0, "gravity": 80.0, "vz": 60.0, "time": 0.7, "shape": FxParticles.Shape.FLAKE})
		&"wood":
			spray(at, dir, n, wide, fast * 1.2, [Color(0.9, 0.72, 0.45), Color(0.6, 0.42, 0.24), Color(0.35, 0.24, 0.14, 0.0)], {"size": 3.0, "end": 2.0, "vz": 70.0, "time": 0.5})
		&"stone":
			spray(at, dir, n, wide, fast * 1.2, [Color(0.8, 0.77, 0.7), Color(0.5, 0.48, 0.44), Color(0.3, 0.29, 0.27, 0.0)], {"size": 3.0, "end": 2.0, "vz": 80.0, "time": 0.5})
		&"ooze":
			spray(at, dir, n, wide, fast, ramp(color), {"size": 3.0, "end": 2.0, "vz": 80.0, "time": 0.5})
		&"ember":
			spray(at, dir, n, wide, fast * 0.8, FxParticles.FIRE, {"glow": true, "size": 4.0, "gravity": -60.0, "vz": 24.0, "time": 0.45})
		&"spirit":
			spray(at, dir, n - 1, wide, fast * 0.6, ramp(color), {"size": 4.0, "end": 7.0, "gravity": -40.0, "vz": 10.0, "time": 0.5, "shape": FxParticles.Shape.PUFF})
	if shape == Shape.SLAM and kind != &"spirit":
		spray(Vector2.ZERO, Vector2.RIGHT, 12, 3.1, reach * 2.6, [Color(color, 0.7), Color(color.darkened(0.4), 0.5), Color(color.darkened(0.6), 0.0)], {"size": 4.0, "end": 7.0, "gravity": 0.0, "vz": 8.0, "time": 0.5, "shape": FxParticles.Shape.PUFF})


func _draw() -> void:
	match shape:
		Shape.JAB: _draw_jab()
		Shape.SWEEP: _draw_sweep()
		Shape.SLAM: _draw_slam()


func _draw_jab() -> void:
	var k := ease_out(progress() * 1.6)
	var a := 1.0 - progress() * progress()
	var at := dir * reach * 0.75
	var across := dir.orthogonal()
	match kind:
		&"bite":
			# Two jaws swinging shut on it, fangs longest at the front.
			for s: float in [-1.0, 1.0]:
				var hinge := at - dir * 9.0
				for i in 4:
					var out := dir.rotated(s * (1.05 * (1.0 - k) + 0.16)) * (5.0 + i * 4.0)
					var bow := across * s * 5.0 * sin((i + 1) / 5.0 * PI)
					var root := hinge + out + bow
					var tip := root - across * s * (3.0 + i) + dir * 1.0
					PixelBrush.dot(self, root + across * s, Color(0.45, 0.08, 0.1, a), 3)
					PixelBrush.line(self, root, root.lerp(tip, 0.6), Color(color, a), 2)
					PixelBrush.line(self, root, tip, Color(1, 1, 1, a), 1)
		&"claw", &"leaves":
			for i in 3:
				var off := dir * (i * 5.0 - 5.0)
				var from := at + off - across * 10.0
				stroke(from.lerp(from + across * 20.0, maxf(0.0, progress() - 0.5)), from + across * 20.0 * k + dir * 3.0, 4.0 * a, Color(color, a), color.lightened(0.55))
		&"sting", &"stab":
			var tip := dir * reach * (0.5 + 0.6 * k)
			stroke(dir * reach * 0.8 * progress(), tip, (3.0 if kind == &"sting" else 5.0) * a, Color(color, a))
			glint(tip, 5.0 * a, Color(color.lightened(0.5), a))
		&"slash":
			crescent(reach, 7.0, dir.angle() - 0.9, dir.angle() - 0.9 + 1.8 * k, color, a)
		&"spirit":
			crescent(reach, 9.0, dir.angle() - 1.0, dir.angle() - 1.0 + 2.0 * k, color, 0.7 * a)
			crescent(reach * 0.7, 4.0, dir.angle() + 1.0, dir.angle() + 1.0 - 2.0 * k, color, 0.5 * a)
		_:
			# A flat, hard knock: air squashed out sideways, and a dent.
			for i in 14:
				var turn := TAU * i / 14.0
				var p := at + dir * cos(turn) * 4.0 * k + across * sin(turn) * 13.0 * k
				px(p, Color(color.lightened(0.35 if i % 2 == 0 else 0.0), a), 2)
			PixelBrush.disc(self, at, 5.0 * (1.0 - k) + 1.0, 5.0 * (1.0 - k) + 1.0, Color(1, 1, 1, a))


func _draw_sweep() -> void:
	var k := ease_out(progress() * 1.8)
	var gone := clampf(progress() * 1.6 - 0.6, 0.0, 1.0)
	var a := 1.0 - gone
	var a0 := dir.angle() - side * arc
	var head := a0 + side * arc * 2.0 * k
	var tail := lerpf(a0, head, gone)
	match kind:
		&"claw":
			for i in 3:
				crescent(reach - i * 7.0, 5.0, tail, head - side * 0.12 * i, color, a, 0.8)
		&"slash":
			crescent(reach, reach * 0.3, tail, head, color, a, 0.8)
			glint(Vector2.from_angle(head) * reach * Vector2(1, 0.8), 5.0 * a, Color(1, 1, 1, a))
		_:
			# Something thick coming round: more weight than edge.
			crescent(reach, reach * 0.5, tail, head, color.darkened(0.15), a * 0.8, 0.8, Vector2.ZERO, color.lightened(0.3))


func _draw_slam() -> void:
	var k := ease_out(progress() * 1.4)
	var a := 1.0 - progress() * progress()
	match kind:
		&"stone", &"blunt", &"wood":
			# The floor gives.
			for i in 7:
				var d := Vector2.from_angle(TAU * i / 7.0 + 0.3) * Vector2(1.0, 0.6)
				jagged(d * 5.0, d * reach * (0.6 + 0.3 * (i % 2)) * k, 2.0, 4, Color(0.07, 0.06, 0.07, 0.85 * a), 2)
			for i in 5:
				crescent(reach * k, 5.0 * a, i * 1.26, i * 1.26 + 0.8, color, 0.8 * a, 0.6, Vector2.ZERO, color)
		&"ooze":
			for i in 10:
				var d := Vector2.from_angle(TAU * i / 10.0) * Vector2(1.0, 0.6)
				var p := d * reach * 0.8 * k
				stroke(p, p + Vector2(d.x * 4.0, -12.0 * sin(progress() * PI)), 4.0 * a, Color(color, a), color.lightened(0.5))
			PixelBrush.ring(self, Vector2.ZERO, reach * 0.8 * k, Color(color, a), 2)
		&"bite":
			for i in 10:
				var d := Vector2.from_angle(TAU * i / 10.0) * Vector2(1.0, 0.6)
				var p := d * reach * 0.8 * (1.0 - 0.5 * k)
				stroke(p, p - Vector2(d.x * 4.0, 10.0 * a), 5.0, Color(color, a))
		&"claw":
			for i in 3:
				crescent(reach - i * 6.0, 5.0, -2.6 + i * 0.2, -2.6 + 2.6 * k, color, a, 0.6)
				crescent(reach - i * 6.0, 5.0, 0.5 + i * 0.2, 0.5 + 2.6 * k, color, a, 0.6)
		_:
			for i in 4:
				crescent(reach * k, 7.0 * a, i * 1.57 + k, i * 1.57 + 1.2 + k, color, 0.8 * a, 0.6, Vector2.ZERO, color.lightened(0.3))
