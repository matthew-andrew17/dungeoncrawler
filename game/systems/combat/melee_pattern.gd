class_name MeleePattern
extends RefCounted
## The shapes and timing of the planted, multi-stage melee styles (EnemyDefinition.MELEE_STYLES): an attack is a
## list of beats, each one or more shapes that hurt at one moment. The same rule draws the warning, deals the
## hit and tells the bots where not to stand (Grunt), so the floor never lies. Pure logic, unit tested.
##
## A beat: `at` (seconds after the wind-up ends), `kind` (disc, ring, wedge or lane), `angles` (where it points,
## relative to the aim; one shape each), `share` (of a normal hit), and by kind: `out` + `r` (disc: that far out),
## `r0` + `r` (ring), `r` + `half` (wedge: reach and half angle), `r` + `half` (lane: length and half width).
## Optional: `re_aim` (locks on when the beat before it lands, from wherever the enemy stands by then), `step`
## (walks that fast towards you until this beat), `pull` (drags whoever it hits up to the enemy), `shards`
## (throws that many splinters out in a ring). Bosses (BossMoves) also use `arc` (`r0` + `r` + `half`: a wedge that
## leaves the middle alone) and `offs` on a lane (parallel lanes, that far to the side).

const BEATS := {
	# The Heir swings where you are, then where everybody runs to: behind him.
	&"backswing": [
		{"at": 0.0, "kind": &"wedge", "angles": [0.0], "r": 50.0, "half": 1.15, "share": 1.0},
		{"at": 0.45, "kind": &"wedge", "angles": [PI], "r": 50.0, "half": 1.15, "share": 0.8},
	],
	# Shears: long and narrow. Beside the blades is safe, even close.
	&"snip": [{"at": 0.0, "kind": &"wedge", "angles": [0.0], "r": 74.0, "half": 0.34, "share": 1.0}],
	# Three chops, walking you down; the last is the big one.
	&"chops": [
		{"at": 0.0, "kind": &"disc", "angles": [0.0], "out": 24.0, "r": 20.0, "share": 0.6},
		{"at": 0.5, "kind": &"disc", "angles": [0.0], "out": 24.0, "r": 20.0, "share": 0.6, "re_aim": true, "step": 70.0},
		{"at": 1.15, "kind": &"disc", "angles": [0.0], "out": 28.0, "r": 28.0, "share": 1.0, "re_aim": true, "step": 70.0},
	],
	# Tape down all four aisles, then down the diagonals. Stand between, then swap.
	&"lash": [
		{"at": 0.0, "kind": &"lane", "angles": [0.0, PI * 0.5, PI, PI * 1.5], "r": 76.0, "half": 7.0, "share": 0.9},
		{"at": 0.55, "kind": &"lane", "angles": [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75], "r": 76.0, "half": 7.0, "share": 0.9},
	],
	# The point, and then the second point, further out. Step in after the first.
	&"quake": [
		{"at": 0.0, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 30.0, "share": 1.0},
		{"at": 0.55, "kind": &"ring", "angles": [0.0], "r0": 32.0, "r": 60.0, "share": 0.7},
	],
	# A slam that sheds splinters of itself.
	&"shatter": [{"at": 0.0, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 30.0, "share": 1.0, "shards": 6}],
	# A crack that runs along the floor, away from the blow.
	&"fissure": [
		{"at": 0.0, "kind": &"disc", "angles": [0.0], "out": 20.0, "r": 15.0, "share": 1.0},
		{"at": 0.12, "kind": &"disc", "angles": [0.0], "out": 44.0, "r": 13.0, "share": 0.8},
		{"at": 0.24, "kind": &"disc", "angles": [0.0], "out": 67.0, "r": 13.0, "share": 0.8},
		{"at": 0.36, "kind": &"disc", "angles": [0.0], "out": 90.0, "r": 13.0, "share": 0.8},
	],
	# Three swings of the scythe, a step between each, from alternate sides. Behind it is always safe.
	&"reap": [
		{"at": 0.0, "kind": &"wedge", "angles": [0.45], "r": 50.0, "half": 0.95, "share": 0.7},
		{"at": 0.5, "kind": &"wedge", "angles": [-0.45], "r": 50.0, "half": 0.95, "share": 0.7, "re_aim": true, "step": 105.0, "out": 26.0},
		{"at": 1.05, "kind": &"wedge", "angles": [0.0], "r": 56.0, "half": 1.25, "share": 1.0, "re_aim": true, "step": 105.0, "out": 26.0},
	],
	# Two boundary lines, and then everything between them is condemned.
	&"stakes": [
		{"at": 0.0, "kind": &"lane", "angles": [-0.42, 0.42], "r": 98.0, "half": 6.0, "share": 0.7},
		{"at": 0.55, "kind": &"wedge", "angles": [0.0], "r": 94.0, "half": 0.42, "share": 1.0},
	],
	# Roots in three directions at once, coming up further and further out.
	&"roots": [
		{"at": 0.0, "kind": &"disc", "angles": [-0.6, 0.0, 0.6], "out": 22.0, "r": 13.0, "share": 1.0},
		{"at": 0.16, "kind": &"disc", "angles": [-0.6, 0.0, 0.6], "out": 44.0, "r": 12.0, "share": 0.8},
		{"at": 0.32, "kind": &"disc", "angles": [-0.6, 0.0, 0.6], "out": 66.0, "r": 12.0, "share": 0.8},
	],
	# The Relocation Officer: a wide shove with the sign, and another a step later. Round the side is free.
	&"herd": [
		{"at": 0.0, "kind": &"wedge", "angles": [0.0], "r": 40.0, "half": 0.7, "share": 0.6},
		{"at": 0.5, "kind": &"wedge", "angles": [0.0], "r": 44.0, "half": 0.7, "share": 0.9, "re_aim": true, "step": 120.0, "out": 24.0},
	],
	# The Sergeant's truncheon: left, right, and then down the middle, wider, where everyone has ended up.
	&"raps": [
		{"at": 0.0, "kind": &"disc", "angles": [0.75], "out": 28.0, "r": 20.0, "share": 0.6},
		{"at": 0.42, "kind": &"disc", "angles": [-0.75], "out": 28.0, "r": 20.0, "share": 0.6},
		{"at": 0.95, "kind": &"disc", "angles": [0.0], "out": 36.0, "r": 31.0, "share": 1.0, "re_aim": true},
	],
	# The hook drags you in; the swing that follows is why.
	&"reel": [
		{"at": 0.0, "kind": &"lane", "angles": [0.0], "r": 104.0, "half": 6.0, "share": 0.4, "pull": true},
		{"at": 0.7, "kind": &"disc", "angles": [0.0], "out": 14.0, "r": 27.0, "share": 0.9, "re_aim": true},
	],
}
## Range at which each style starts its wind-up.
const REACH := {&"backswing": 38.0, &"snip": 60.0, &"chops": 40.0, &"lash": 52.0, &"quake": 34.0, &"shatter": 26.0,
	&"fissure": 72.0, &"reel": 90.0, &"reap": 42.0, &"stakes": 70.0, &"roots": 54.0, &"herd": 34.0, &"raps": 40.0}
## A contestant's feet have some width: shapes catch anyone this close to their edge.
const FEET := 3.0
const NO_OFFS: Array[float] = [0.0]
## The swing's follow-through after the last beat.
const FOLLOW_THROUGH := 0.22


static func has(style: StringName) -> bool:
	return BEATS.has(style)


static func beats(style: StringName) -> Array:
	return BEATS.get(style, [])


static func duration(style: StringName) -> float:
	var list := beats(style)
	return float(list[-1].at) + FOLLOW_THROUGH if not list.is_empty() else 0.0


## How far from the enemy a style can hurt.
static func extent(style: StringName) -> float:
	var far := 0.0
	for b: Dictionary in beats(style):
		far = maxf(far, float(b.get("out", 0.0)) + float(b.r))
	return far


## Is someone standing at `p` (relative to the enemy) inside this beat, when it was aimed along `aim`?
static func hits(beat: Dictionary, aim: Vector2, p: Vector2) -> bool:
	for a: float in beat.angles:
		var dir := aim.rotated(a)
		match beat.kind:
			&"disc":
				if p.distance_to(dir * float(beat.out)) <= float(beat.r) + FEET:
					return true
			&"ring":
				if p.length() >= float(beat.r0) - FEET and p.length() <= float(beat.r) + FEET:
					return true
			&"wedge":
				if p.length() <= float(beat.r) + FEET and (p.length() <= FEET * 2.0 or absf(dir.angle_to(p)) <= float(beat.half)):
					return true
			&"arc":
				if p.length() >= float(beat.r0) - FEET and p.length() <= float(beat.r) + FEET and absf(dir.angle_to(p)) <= float(beat.half):
					return true
			&"lane":
				for off: float in beat.get("offs", NO_OFFS):
					var side := dir.orthogonal() * off
					if p.distance_to(Geometry2D.get_closest_point_to_segment(p, side, side + dir * float(beat.r))) <= float(beat.half) + FEET:
						return true
	return false


## The circle bots keep out of for this beat, relative to the enemy: {position, radius, dir?} (dir: step sideways).
## `toward` picks the shape that matters when a beat has several.
static func zone(beat: Dictionary, aim: Vector2, toward: Vector2) -> Dictionary:
	var dir := aim
	var best := INF
	for a: float in beat.angles:
		var off := absf(aim.rotated(a).angle_to(toward))
		if off < best:
			best = off
			dir = aim.rotated(a)
	match beat.kind:
		&"disc":
			return {"position": dir * float(beat.out), "radius": float(beat.r) + 4.0}
		&"ring":
			return {"position": Vector2.ZERO, "radius": float(beat.r) + 4.0}
	return {"position": dir * float(beat.r) * 0.5, "radius": float(beat.r) * 0.5 + 6.0, "dir": dir}


## The outline of each of a beat's shapes, relative to the enemy (discs and rings are drawn as such, not here).
static func outlines(beat: Dictionary, aim: Vector2) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for a: float in beat.angles:
		var dir := aim.rotated(a)
		var pts := PackedVector2Array()
		if beat.kind == &"lane":
			var side := dir.orthogonal() * float(beat.half)
			var tip := dir * float(beat.r)
			for off: float in beat.get("offs", NO_OFFS):
				var at := dir.orthogonal() * off
				out.append(PackedVector2Array([at + side, at + tip + side, at + tip - side, at - side]))
		elif beat.kind == &"arc":
			for i in 9:
				pts.append(dir.rotated(lerpf(-1.0, 1.0, i / 8.0) * float(beat.half)) * float(beat.r))
			for i in 9:
				pts.append(dir.rotated(lerpf(1.0, -1.0, i / 8.0) * float(beat.half)) * float(beat.r0))
		elif beat.kind == &"wedge":
			pts.append(Vector2.ZERO)
			for i in 13:
				pts.append(dir.rotated(lerpf(-1.0, 1.0, i / 12.0) * float(beat.half)) * float(beat.r))
		if not pts.is_empty():
			out.append(pts)
	return out
