class_name Terrace
extends Node2D
## A block of terraced houses on a city map (CampaignMap.terraces): painted fronts (art/terrace_art.py) along the two
## walls you can see, a pitched slate roof with gables, a chimney on every party wall and a lit dormer here and there.
## It stands on solid wall cells and is only their picture: collision, paths, fog and the minimap still read the grid.
## Drawn in StandingStrips like Roof, so nobody beside it is covered by its far half.

const FRONTS := preload("res://assets/tiles/terraces.png")
const SLATE := preload("res://assets/tiles/roof_city.png")
const FRONT := Vector2i(48, 40)
## Fronts in the sheet, before the plain pier.
const KINDS := 9
const PIER := 9
const HOUSE_CELLS := 3
const CELL_PX := 16.0
const ONE_STOREY := 24.0
const TWO_STOREYS := 40.0
## How far a roof may stand above the far edge of its own block (pixels): what a plain wall hides, and a little.
const HIDES := 30.0
## Houses with somebody still in, in a hundred.
const SOMEBODY_IN := 45
const RIGHT_SHADE := 0.74
const BRICK := Color(0.52, 0.29, 0.23)

var map: ArenaMap
## The block's cells, walls and all.
var block: Rect2i
var eave := TWO_STOREYS
var ridge := 60.0
## Lit fronts: [{cell: Vector2 (grid, on the pavement in front), warm: float}], for NightLight.
var lights: Array[Dictionary] = []
var _along_x := true
var _lo := Vector2.ZERO
var _hi := Vector2.ZERO
var _origin := Vector2.ZERO
var _ex := Vector2.ZERO
var _ey := Vector2.ZERO
## [from (grid), to (grid), kind, lit, shade]
var _fronts: Array = []


static func heights(size: Vector2i) -> Vector2:
	var deep := float(mini(size.x, size.y))
	var top := deep * ArenaTiles.TILE_SIZE.y * 0.5 + HIDES
	var walls := TWO_STOREYS if top >= TWO_STOREYS + 14.0 else ONE_STOREY
	return Vector2(walls, minf(top, walls + deep * 6.0))


func setup(rect: Rect2i, p_map: ArenaMap) -> Terrace:
	map = p_map
	block = rect
	name = "Terrace"
	add_to_group("terraces")
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var tall := heights(rect.size)
	eave = tall.x
	ridge = tall.y
	_along_x = rect.size.x >= rect.size.y
	_lo = Vector2(rect.position) - Vector2(0.5, 0.5)
	_hi = Vector2(rect.end) - Vector2(0.5, 0.5)
	_origin = map.cell_to_world(Vector2i.ZERO)
	_ex = map.cell_to_world(Vector2i(1, 0)) - _origin
	_ey = map.cell_to_world(Vector2i(0, 1)) - _origin
	_let_houses(Vector2(_lo.x, _hi.y), Vector2(1, 0), rect.size.x, 1.0)
	_let_houses(Vector2(_hi.x, _hi.y), Vector2(0, -1), rect.size.y, RIGHT_SHADE)
	position = _at(_hi, 0.0)
	y_sort_enabled = true
	var west := _at(Vector2(_lo.x, _hi.y), 0.0)
	var east := _at(Vector2(_hi.x, _lo.y), 0.0)
	var ground := func(x: float) -> float:
		return lerpf(west.y, 0.0, clampf((x - west.x) / -west.x, 0.0, 1.0)) if x <= 0.0 else lerpf(0.0, east.y, clampf(x / east.x, 0.0, 1.0))
	add_child(StandingStrips.new().setup(west.x - 2.0, east.x + 2.0, ground, _paint))
	return self


## Who lives along one front: whole houses, and plain brick for what is left over at the ends.
func _let_houses(from: Vector2, along: Vector2, cells: int, shade: float) -> void:
	var houses := cells / HOUSE_CELLS
	var spare := (cells - houses * HOUSE_CELLS) * 0.5
	var at := from
	if spare > 0.0:
		_fronts.append([at, at + along * spare, PIER, false, shade])
		at += along * spare
	var last := -1
	for i in houses:
		var roll := absi(hash([block.position, along, i]))
		var kind := roll % KINDS
		if kind == last:
			kind = (kind + 1 + roll / 64 % (KINDS - 2)) % KINDS
		last = kind
		var lit := roll / 1024 % 100 < SOMEBODY_IN and kind != 5
		_fronts.append([at, at + along * HOUSE_CELLS, kind, lit, shade])
		if lit:
			var out := Vector2(0, 1) if along.x > 0.0 else Vector2(1, 0)
			lights.append({"cell": at + along * HOUSE_CELLS * 0.5 + out * 0.4, "warm": 0.85 if kind in [2, 4, 6] else 0.6})
		at += along * HOUSE_CELLS
	if spare > 0.0:
		_fronts.append([at, at + along * spare, PIER, false, shade])


## How high the picture stands over a cell of the block (NightLight: which ground a pixel belongs to).
func height_over(cell: Vector2i) -> float:
	var g := Vector2(cell)
	var t := (g.y - _lo.y) / (_hi.y - _lo.y) if _along_x else (g.x - _lo.x) / (_hi.x - _lo.x)
	return lerpf(eave, ridge, 1.0 - absf(t - 0.5) * 2.0)


func _at(g: Vector2, z: float) -> Vector2:
	return _origin + _ex * g.x + _ey * g.y - Vector2(0, z) - position


func _paint(on: StandingStrips.Strip) -> void:
	var a0 := Vector2(_lo.x, _lo.y)
	var b0 := Vector2(_hi.x, _lo.y)
	var c0 := _hi
	var d0 := Vector2(_lo.x, _hi.y)
	for f: Array in _fronts:
		_front(on, f)
	var r0: Vector2
	var r1: Vector2
	if _along_x:
		var mid := (_lo.y + _hi.y) * 0.5
		r0 = Vector2(_lo.x, mid)
		r1 = Vector2(_hi.x, mid)
		_slope(on, a0, b0, r1, r0, 0.6)
		_slope(on, d0, c0, r1, r0, 0.95)
		_gable(on, b0, c0, r1, RIGHT_SHADE)
	else:
		var mid := (_lo.x + _hi.x) * 0.5
		r0 = Vector2(mid, _lo.y)
		r1 = Vector2(mid, _hi.y)
		_slope(on, a0, d0, r1, r0, 0.8)
		_slope(on, b0, c0, r1, r0, 0.66)
		_gable(on, d0, c0, r1, 1.0)
	StandingStrips.draw_stroke(on, _at(r0, ridge), _at(r1, ridge), Color(0.12, 0.13, 0.18), 3.0)
	StandingStrips.draw_stroke(on, _at(r0, ridge + 1.0), _at(r1, ridge + 1.0), Color(0.5, 0.53, 0.62), 1.0)
	_on_the_roof(on, r0, r1)


func _front(on: StandingStrips.Strip, f: Array) -> void:
	var a := _at(f[0], 0.0)
	var b := _at(f[1], 0.0)
	var x := float(int(f[2]) * FRONT.x)
	var wide := absf(b.x - a.x)
	var foot := float(FRONT.y if f[3] else FRONT.y * 2)
	var size := Vector2(FRONTS.get_size())
	var u0 := x / size.x
	var u1 := (x + wide) / size.x
	var v1 := foot / size.y
	var v0 := (foot - eave) / size.y
	var up := Vector2(0, eave)
	var s: float = f[4]
	StandingStrips.draw_shape(on, PackedVector2Array([a - up, b - up, b, a]), Color(s, s, s),
		PackedVector2Array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]), FRONTS)


## One slope of slates, from its eave (a to b) to the ridge (over b, over a).
func _slope(on: StandingStrips.Strip, a: Vector2, b: Vector2, rb: Vector2, ra: Vector2, light: float) -> void:
	var out := (a - ra).normalized() * 0.18
	var long := a.distance_to(b)
	var up := a.distance_to(ra) + 0.18
	StandingStrips.draw_shape(on, PackedVector2Array([_at(a + out, eave - 1.0), _at(b + out, eave - 1.0), _at(rb, ridge), _at(ra, ridge)]),
		Color(light, light, light), PackedVector2Array([Vector2(0, 0), Vector2(long, 0), Vector2(long, -up), Vector2(0, -up)]), SLATE)
	StandingStrips.draw_stroke(on, _at(a + out, eave - 1.0), _at(b + out, eave - 1.0), Color(0.1, 0.1, 0.14), 1.0)


func _gable(on: StandingStrips.Strip, a: Vector2, b: Vector2, top: Vector2, light: float) -> void:
	StandingStrips.draw_shape(on, PackedVector2Array([_at(a, eave), _at(b, eave), _at(top, ridge)]), Color(BRICK * light, 1.0))
	for z in range(int(eave) + 3, int(ridge), 4):
		var t := (z - eave) / (ridge - eave) * 0.5
		StandingStrips.draw_stroke(on, _at(a.lerp(b, t), z), _at(b.lerp(a, t), z), Color(BRICK * light * 0.72, 1.0), 1.0)
	for foot: Vector2 in [a, b]:
		StandingStrips.draw_stroke(on, _at(foot, eave), _at(top, ridge), Color(0.42, 0.41, 0.44) * Color(light, light, light), 2.0)


## A chimney over every party wall, and a dormer on the near slope for some of the houses between.
func _on_the_roof(on: StandingStrips.Strip, r0: Vector2, r1: Vector2) -> void:
	var along := (r1 - r0).normalized()
	var down := Vector2(0, 1) if _along_x else Vector2(1, 0)
	var long := r0.distance_to(r1)
	var rise := ridge - eave
	var half := (_hi.y - _lo.y if _along_x else _hi.x - _lo.x) * 0.5
	var at := 0.45
	var n := 0
	while at < long:
		var roll := absi(hash([block.position, "roof", n]))
		_stack(on, r0 + along * at, ridge - 3.0, 9.0 + roll % 4, 2 + roll / 8 % 2, along)
		if rise >= 16.0 and at + 2.6 < long and roll % 5 < 2:
			_dormer(on, r0 + along * (at + 1.5) + down * half * 0.55, eave + rise * 0.45, along, down, roll % 3 == 0)
		at += HOUSE_CELLS
		n += 1
		if long - at < 1.6 and at < long:
			at = long - 0.45


func _stack(on: StandingStrips.Strip, g: Vector2, z: float, tall: float, pots: int, along: Vector2) -> void:
	var across := Vector2(along.y, along.x)
	_box(on, g, z, along * 0.24, across * 0.42, tall, BRICK, Color(0.62, 0.59, 0.56))
	for i in pots:
		var spot := g + across * (float(i) - (pots - 1) * 0.5) * 0.36
		_box(on, spot, z + tall, along * 0.09, across * 0.09, 4.0, Color(0.66, 0.4, 0.28), Color(0.16, 0.12, 0.12))


## A small box standing on the roof: its two near faces and its top.
func _box(on: StandingStrips.Strip, g: Vector2, z: float, hx: Vector2, hy: Vector2, tall: float, side: Color, top: Color) -> void:
	var half := Vector2(absf(hx.x) + absf(hy.x), absf(hx.y) + absf(hy.y))
	var s := g + half
	var w := g + Vector2(-half.x, half.y)
	var e := g + Vector2(half.x, -half.y)
	var n := g - half
	StandingStrips.draw_shape(on, PackedVector2Array([_at(w, z), _at(s, z), _at(s, z + tall), _at(w, z + tall)]), side)
	StandingStrips.draw_shape(on, PackedVector2Array([_at(s, z), _at(e, z), _at(e, z + tall), _at(s, z + tall)]), side.darkened(0.3))
	StandingStrips.draw_shape(on, PackedVector2Array([_at(w, z + tall), _at(s, z + tall), _at(e, z + tall), _at(n, z + tall)]), top)


func _dormer(on: StandingStrips.Strip, g: Vector2, z: float, along: Vector2, down: Vector2, lit: bool) -> void:
	var a := g - along * 0.42 + down * 0.3
	var b := g + along * 0.42 + down * 0.3
	var back := g - down * 0.3
	var cheek := Color(0.72, 0.69, 0.64) * Color(1, 1, 1) if _along_x else Color(0.54, 0.52, 0.5)
	StandingStrips.draw_shape(on, PackedVector2Array([_at(a, z), _at(b, z), _at(b, z + 8.0), _at(a, z + 8.0)]), Color(cheek, 1.0))
	var ia := a.lerp(b, 0.24)
	var ib := a.lerp(b, 0.76)
	StandingStrips.draw_shape(on, PackedVector2Array([_at(ia, z + 1.5), _at(ib, z + 1.5), _at(ib, z + 7.0), _at(ia, z + 7.0)]),
		Color(1.0, 0.82, 0.45) if lit else Color(0.12, 0.15, 0.24))
	var top := (a + b) * 0.5
	StandingStrips.draw_shape(on, PackedVector2Array([_at(a, z + 8.0), _at(top, z + 12.5), _at(back, z + 12.5)]), Color(0.36, 0.39, 0.48))
	StandingStrips.draw_shape(on, PackedVector2Array([_at(b, z + 8.0), _at(top, z + 12.5), _at(back, z + 12.5)]), Color(0.24, 0.26, 0.34))
	StandingStrips.draw_shape(on, PackedVector2Array([_at(a, z + 8.0), _at(b, z + 8.0), _at(top, z + 12.5)]), Color(cheek, 1.0).darkened(0.15))
