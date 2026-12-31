class_name SpikeTrap
extends Node2D
## A set's floor trap (TrapStyles, from BiomeDefinition.trap_style): the office's Liability Waiver
## Plate, the Sewers' steam grate, the Grounds' mantrap and so on. Stepping on it starts a readable
## telegraph (heavier traps warn longer), then it hits everyone standing on it (players and enemies
## alike) with the style's damage and status, then it re-arms. Lives on the floor-decal layer, under actors.

enum Phase { ARMED, TELEGRAPH, ACTIVE, COOLDOWN }

const TRIGGER_RADIUS := 9.0
const HIT_RADIUS := 11.0
const ACTIVE_TIME := 0.15
const COOLDOWN_TIME := 2.0
const DAMAGE := 14.0
const KNOCKBACK := 60.0

var phase: Phase = Phase.ARMED
var style: StringName = TrapStyles.DEFAULT
var _def: Dictionary = TrapStyles.get_style(TrapStyles.DEFAULT)
var _t := 0.0
var _hitboxes: Array[Hitbox] = []


func setup(p_position: Vector2, p_style: StringName = TrapStyles.DEFAULT) -> SpikeTrap:
	position = p_position
	style = p_style if TrapStyles.STYLES.has(p_style) else TrapStyles.DEFAULT
	_def = TrapStyles.get_style(style)
	return self


func display_name() -> String:
	return str(_def.name)


func _hit_radius() -> float:
	return HIT_RADIUS * float(_def.radius)


func _telegraph_time() -> float:
	return float(_def.telegraph)


func _ready() -> void:
	add_to_group("hazards")
	# One hitbox per faction so the spikes hurt everybody.
	for faction in [Faction.PLAYER, Faction.ENEMY]:
		var hb := Hitbox.new()
		hb.occluder_mask = 0
		add_child(hb)
		hb.setup(faction, _hit_radius())
		_hitboxes.append(hb)


func is_telegraphing() -> bool:
	return phase == Phase.TELEGRAPH


func telegraph_progress() -> float:
	return clampf(_t / _telegraph_time(), 0.0, 1.0) if phase == Phase.TELEGRAPH else 0.0


func danger_zone() -> Dictionary:
	return {"position": global_position, "radius": _hit_radius()}


func _physics_process(delta: float) -> void:
	_t += delta
	match phase:
		Phase.ARMED:
			if _someone_on_plate():
				_set_phase(Phase.TELEGRAPH)
				EventBus.trap_triggered.emit(self)
		Phase.TELEGRAPH:
			if _t >= _telegraph_time():
				_set_phase(Phase.ACTIVE)
				var spec := DamageSpec.new(DAMAGE * float(_def.damage), KNOCKBACK * float(_def.knockback))
				spec.damage_type = StringName(_def.type)
				spec.status = (_def.status as Dictionary).duplicate()
				spec.source = self
				spec.hitstop = 0.03
				spec.shake = 1.0 + 0.5 * maxf(0.0, float(_def.damage) - 1.0)
				for hb in _hitboxes:
					hb.activate(spec)
		Phase.ACTIVE:
			if _t >= ACTIVE_TIME:
				for hb in _hitboxes:
					hb.deactivate()
				_set_phase(Phase.COOLDOWN)
		Phase.COOLDOWN:
			if _t >= COOLDOWN_TIME:
				_set_phase(Phase.ARMED)
				queue_redraw()
	# An armed plate doesn't move: only redraw while it's doing something (cheap with many traps).
	if phase != Phase.ARMED:
		queue_redraw()


func _set_phase(p: Phase) -> void:
	phase = p
	_t = 0.0


func _someone_on_plate() -> bool:
	for p in PlayerRegistry.get_alive_players():
		if _on_plate(p.global_position):
			return true
	for node in get_tree().get_nodes_in_group("enemies"):
		if _on_plate((node as Node2D).global_position):
			return true
	return false


## The plate is a flattened diamond, so test in iso-squashed space.
func _on_plate(point: Vector2) -> bool:
	var d := point - global_position
	return Vector2(d.x, d.y * 2.0).length() <= TRIGGER_RADIUS * 1.5 * minf(float(_def.radius), 1.15)


func _draw() -> void:
	var r := _hit_radius()
	var flash := phase == Phase.TELEGRAPH and int(_t * 16.0) % 2 == 0
	var fired := phase == Phase.ACTIVE or (phase == Phase.COOLDOWN and _t < 0.3)
	var spent := phase == Phase.COOLDOWN
	match style:
		&"steam_vent": _draw_steam_vent(r, flash, fired, spent)
		&"strap_snare": _draw_strap_snare(r, flash, fired, spent)
		&"turntable": _draw_turntable(r, flash, fired, spent)
		&"bone_spikes": _draw_spike_plate(r, flash, fired, spent, Color("6e6457"), Color("e8dcc0"), Color(0.55, 0.15, 0.12, 0.8))
		&"floorboard": _draw_floorboard(r, flash, fired, spent)
		&"mantrap": _draw_mantrap(r, flash, fired, spent)
		&"chip_pan": _draw_chip_pan(r, flash, fired, spent)
		&"guillotine": _draw_guillotine(r, flash, fired, spent)
		&"falling_hod": _draw_falling_hod(r, flash, fired, spent)
		&"coal_hole": _draw_coal_hole(r, flash, fired, spent)
		&"garden_rake": _draw_garden_rake(r, flash, fired, spent)
		&"deadfall": _draw_deadfall(r, flash, fired, spent)
		_: _draw_spike_plate(r, flash, fired, spent, Color("5a5f66"), Color("d8dde3"), Color(0.95, 0.8, 0.2, 0.8))
	if phase == Phase.TELEGRAPH:
		FastDraw.ring(self, Vector2.ZERO, r * (1.0 - telegraph_progress()) + 2.0, Color(1, 0.3, 0.2, 0.9), 1.0)


## A flattened (iso) ellipse around the plate's centre.
static func _oval(rx: float, ry: float, n: int = 14, at: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _diamond(w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0, -h), Vector2(w, 0), Vector2(0, h), Vector2(-w, 0)])


func _tint(base: Color, flash: bool, spent: bool) -> Color:
	if flash:
		return Color(0.9, 0.2, 0.15)
	return base.darkened(0.3) if spent else base


func _outline(pts: PackedVector2Array, col: Color) -> void:
	draw_polyline(pts + PackedVector2Array([pts[0]]), col, 1.0)


## The office's Liability Waiver Plate (hazard stripes) and the Ossuary's bone spikes share a plate.
func _draw_spike_plate(r: float, flash: bool, fired: bool, spent: bool, base: Color, spike: Color, stripe: Color) -> void:
	var plate := _diamond(r * 1.1, r * 0.55)
	draw_colored_polygon(plate, _tint(base, flash, spent))
	_outline(plate, base.darkened(0.5))
	for i in range(-2, 3):
		draw_line(Vector2(i * 4 - 2, -1), Vector2(i * 4 + 2, 1), stripe, 1.0)
	if fired:
		for p: Vector2 in [Vector2(-6, 0), Vector2(0, -3), Vector2(6, 0), Vector2(0, 3), Vector2(0, 0)]:
			draw_colored_polygon(PackedVector2Array([p + Vector2(-1.5, 0), p + Vector2(0, -9), p + Vector2(1.5, 0)]), spike)


## The Sewers: an iron grate that vents scalding steam.
func _draw_steam_vent(r: float, flash: bool, fired: bool, spent: bool) -> void:
	var grate := _diamond(r * 0.95, r * 0.48)
	draw_colored_polygon(grate, _tint(Color("3b3f3a"), flash, spent))
	for i in range(-3, 4):
		draw_line(Vector2(i * 3 - 2, -r * 0.2 + absf(i) * 0.6), Vector2(i * 3 + 2, r * 0.2 - absf(i) * 0.6), Color("1c1f1c"), 1.0)
	_outline(grate, Color("6d6a5c"))
	if phase == Phase.TELEGRAPH:
		for i in 3:
			var y := -fmod(_t * 18.0 + i * 4.0, 12.0)
			draw_circle(Vector2((i - 1) * 4.0, y), 1.5, Color(0.9, 0.92, 0.9, 0.5))
	if fired:
		for i in 5:
			var a := TAU * i / 5.0 + _t * 3.0
			FastDraw.disc(self, Vector2(cos(a) * r * 0.5, sin(a) * r * 0.25 - 6.0 - i * 2.0), 4.0 + i, Color(0.95, 0.95, 0.92, 0.55))


## The Loading Docks: a ratchet strap laid in a loop; it snaps shut round your ankles.
func _draw_strap_snare(r: float, flash: bool, fired: bool, spent: bool) -> void:
	var k := 0.45 if fired else 1.0
	var col := _tint(Color("e0b42a"), flash, spent)
	var loop := _oval(r * 0.9 * k, r * 0.45 * k)
	draw_polyline(loop + PackedVector2Array([loop[0]]), Color("3a2c08"), 3.0)
	draw_polyline(loop + PackedVector2Array([loop[0]]), col, 1.5)
	draw_line(Vector2(r * 0.9 * k, 0), Vector2(r * 1.3, 2), col, 1.5)
	draw_rect(Rect2(Vector2(r * 1.3 - 2, 0), Vector2(4, 3)), Color("6b6f78"))
	if fired:
		draw_line(Vector2(-3, -2), Vector2(-3, -8), col, 1.0)
		draw_line(Vector2(3, -2), Vector2(3, -8), col, 1.0)


## The Showroom: a display turntable that flings whoever is on it off the stage.
func _draw_turntable(r: float, flash: bool, fired: bool, spent: bool) -> void:
	var disc := _oval(r * 1.05, r * 0.52, 16)
	draw_colored_polygon(disc, _tint(Color("4a4e5c"), flash, spent))
	_outline(disc, Color("c9ccd6"))
	var spin := _t * (14.0 if fired else 5.0 if phase == Phase.TELEGRAPH else 0.0)
	for i in 4:
		var a := spin + PI * 0.5 * i
		draw_line(Vector2.ZERO, Vector2(cos(a) * r * 0.9, sin(a) * r * 0.45), Color("8a8ea0"), 1.0)
	draw_circle(Vector2.ZERO, 1.5, Color("c9a646"))
	if fired:
		for i in 6:
			var a := spin * 0.5 + TAU * i / 6.0
			var p := Vector2(cos(a) * r * 1.2, sin(a) * r * 0.6)
			draw_line(p, p + Vector2(cos(a + 1.2), sin(a + 1.2) * 0.5) * 5.0, Color(1, 1, 1, 0.7), 1.0)


## Hollowmere Manor: a loose board that snaps up into your shins.
func _draw_floorboard(r: float, flash: bool, fired: bool, spent: bool) -> void:
	var col := _tint(Color("7a5232"), flash, spent)
	var a := Vector2(-r * 1.0, -r * 0.1)
	var b := Vector2(r * 1.0, r * 0.1)
	var w := Vector2(0, r * 0.28)
	var lift := Vector2(0, -8.0) if fired else Vector2.ZERO
	var board := PackedVector2Array([a - w, b - w + lift, b + w + lift, a + w])
	draw_colored_polygon(PackedVector2Array([a - w, b - w, b + w, a + w]), Color("1a1009"))
	draw_colored_polygon(board, col)
	_outline(board, Color("3a2414"))
	draw_circle(a + Vector2(2, 0), 0.8, Color("c9a646"))
	draw_circle(b + lift - Vector2(2, 0), 0.8, Color("c9a646"))


## The Grounds: a gamekeeper's mantrap, set in the grass. Open jaws; shut on whoever steps in.
func _draw_mantrap(r: float, flash: bool, fired: bool, spent: bool) -> void:
	var steel := _tint(Color("8b9096"), flash, spent)
	draw_colored_polygon(_oval(r * 0.35, r * 0.18), Color("40362c"))
	var gap := 1.0 if fired else r * 0.8
	for side in [-1.0, 1.0]:
		var jaw := PackedVector2Array()
		for i in 7:
			var t := float(i) / 6.0
			jaw.append(Vector2(lerpf(-r, r, t), side * (gap * 0.5 + sin(t * PI) * (2.0 if fired else r * 0.3)) * 0.5))
		draw_polyline(jaw, Color("2a2b30"), 2.5)
		draw_polyline(jaw, steel, 1.0)
		for i in range(1, 6):
			var p := jaw[i]
			draw_line(p, p + Vector2(0, -side * 2.0), steel, 1.0)
	draw_line(Vector2(-r - 2, 0), Vector2(r + 2, 0), Color("2a2b30"), 1.0)


## Lowfield: a rake, left teeth up. The handle comes up to meet whoever steps on it.
func _draw_garden_rake(r: float, flash: bool, fired: bool, spent: bool) -> void:
	var wood := _tint(Color("a4763c"), flash, spent)
	var steel := _tint(Color("8b9096"), flash, spent)
	var head := Vector2(-r * 0.4, r * 0.2)
	var tip := head + (Vector2(2, -26) if fired else Vector2(r * 1.7, -r * 0.8))
	draw_line(head, tip, Color("33220f"), 3.0)
	draw_line(head, tip, wood, 1.0)
	var across := Vector2(r * 0.45, r * 0.32)
	draw_line(head - across, head + across, Color("2a2b30"), 3.0)
	draw_line(head - across, head + across, steel, 1.0)
	for i in 5:
		var p := head + across * lerpf(-1.0, 1.0, i / 4.0)
		draw_line(p, p + Vector2(0, -3), steel, 1.0)


## The Kitchens: a chip pan left on a floor burner; it flares up in a sheet of flame.
func _draw_chip_pan(r: float, flash: bool, fired: bool, spent: bool) -> void:
	draw_colored_polygon(_oval(r * 0.95, r * 0.48), Color(0.25, 0.2, 0.08, 0.6))
	var pan := _oval(r * 0.6, r * 0.3)
	draw_colored_polygon(pan, Color("2b2b2f"))
	draw_colored_polygon(_oval(r * 0.48, r * 0.22), _tint(Color("b8902e"), flash, spent))
	draw_line(Vector2(r * 0.6, 0), Vector2(r * 1.2, -2), Color("2b2b2f"), 2.0)
	if phase == Phase.TELEGRAPH:
		for i in 3:
			draw_circle(Vector2((i - 1) * 3.5, sin(_t * 20.0 + i) * 1.0), 1.0, Color(1, 0.95, 0.7, 0.8))
	if fired:
		for i in 7:
			var x := (i - 3) * r * 0.28
			var h := 8.0 + float((i * 5 + int(_t * 30.0)) % 4) * 2.0
			draw_colored_polygon(PackedVector2Array([Vector2(x - 2.5, 0), Vector2(x + 2.5, 0), Vector2(x, -h)]), Color(1.0, 0.5, 0.12, 0.9))
			draw_colored_polygon(PackedVector2Array([Vector2(x - 1, 0), Vector2(x + 1, 0), Vector2(x, -h * 0.6)]), Color(1.0, 0.9, 0.5))


## The Archive: a floor-mounted paper guillotine. The arm comes down hard; it warns you first.
func _draw_guillotine(r: float, flash: bool, fired: bool, spent: bool) -> void:
	var bed := _diamond(r * 1.15, r * 0.5)
	draw_colored_polygon(bed, _tint(Color("8a7a5a"), flash, spent))
	_outline(bed, Color("3a3020"))
	for i in 4:
		draw_line(Vector2(-r * 0.8 + i * r * 0.5, -r * 0.2), Vector2(-r * 0.6 + i * r * 0.5, r * 0.2), Color("5a4c34"), 1.0)
	var pivot := Vector2(-r * 1.1, 0)
	var k := 1.0 if fired else (0.15 + 0.1 * telegraph_progress() if phase == Phase.TELEGRAPH else 0.0)
	var angle := lerpf(-1.1, 0.0, k)
	var tip := pivot + Vector2(cos(angle), sin(angle) * 0.5 - absf(sin(angle)) * 0.8) * r * 2.2
	draw_line(pivot, tip, Color("2a2b30"), 3.0)
	draw_line(pivot, tip, Color("c9ccd6"), 1.0)
	draw_circle(pivot, 2.0, Color("2a2b30"))


## The Condemned Wing: an unsecured hod of bricks on the scaffold above. Its shadow grows on the floor
## while it tips; then the bricks land.
func _draw_falling_hod(r: float, flash: bool, fired: bool, spent: bool) -> void:
	var k := telegraph_progress() if phase == Phase.TELEGRAPH else (1.0 if fired else 0.25)
	draw_colored_polygon(_oval(r * (0.4 + 0.7 * k), r * (0.2 + 0.35 * k)), Color(0, 0, 0, 0.25 + 0.3 * k))
	# The chalk cross the site manager drew round it, for liability.
	var chalk := Color(0.95, 0.95, 0.85, 0.5) if not flash else Color(1, 0.3, 0.2)
	draw_line(Vector2(-r, -r * 0.5), Vector2(r, r * 0.5), chalk, 1.0)
	draw_line(Vector2(-r, r * 0.5), Vector2(r, -r * 0.5), chalk, 1.0)
	if phase == Phase.TELEGRAPH:
		var y := lerpf(-60.0, -4.0, k * k)
		for i in 3:
			draw_rect(Rect2(Vector2((i - 1) * 4.0 - 2.0, y - i * 3.0), Vector2(4, 2.5)), Color("9a4a32"))
	if fired or spent:
		for i in 5:
			var p := Vector2((i - 2) * r * 0.35, ((i * 3) % 5 - 2) * 1.5)
			draw_rect(Rect2(p - Vector2(2, 1), Vector2(4, 2.5)), Color("9a4a32").darkened(0.2 if spent else 0.0))


## Ashgate: the iron cover of a coal hole. It rattles as the gas under it builds, then it's in the air.
func _draw_coal_hole(r: float, flash: bool, fired: bool, spent: bool) -> void:
	draw_colored_polygon(_oval(r * 0.95, r * 0.48), Color("5e606c"))
	draw_colored_polygon(_oval(r * 0.8, r * 0.4), Color("0e0e14"))
	var lift := 26.0 if fired else 0.0
	var lean := Vector2(r * 0.7, r * 0.2) if spent else Vector2.ZERO
	if phase == Phase.TELEGRAPH:
		lift = absf(sin(_t * 40.0)) * (1.0 + 3.0 * telegraph_progress())
	var at := lean - Vector2(0, lift)
	if fired:
		for i in 5:
			draw_circle(Vector2((i - 2) * r * 0.3, -6.0 - float((i * 3) % 5) * 4.0), 3.0, Color(0.12, 0.11, 0.13, 0.75))
	draw_colored_polygon(_oval(r * 0.82, r * 0.41, 14, at + Vector2(0, 1.5)), Color("191a20"))
	draw_colored_polygon(_oval(r * 0.82, r * 0.41, 14, at), _tint(Color("4c505e"), flash, spent))
	draw_colored_polygon(_oval(r * 0.56, r * 0.28, 14, at), _tint(Color("34363f"), flash, spent))
	for i in 6:
		var spoke := Vector2.from_angle(TAU * i / 6.0) * r * 0.5
		draw_line(at, at + Vector2(spoke.x, spoke.y * 0.5), _tint(Color("6a6e7e"), flash, spent), 1.0)


## Wychwood: a poacher's deadfall. A trip cord across the path; a propped log above it. Its shadow
## grows while the prop slips, then the log comes down across the cord.
func _draw_deadfall(r: float, flash: bool, fired: bool, spent: bool) -> void:
	var k := telegraph_progress() if phase == Phase.TELEGRAPH else (1.0 if fired else 0.2)
	draw_colored_polygon(_oval(r * (0.5 + 0.6 * k), r * (0.18 + 0.25 * k)), Color(0, 0, 0, 0.2 + 0.3 * k))
	var cord := Color(1, 0.3, 0.2) if flash else Color(0.85, 0.8, 0.6, 0.7)
	draw_line(Vector2(-r, r * 0.2), Vector2(r, -r * 0.2), cord, 1.0)
	for p: Vector2 in [Vector2(-r, r * 0.2), Vector2(r, -r * 0.2)]:
		draw_line(p, p + Vector2(0, -3), Color("4a3420"), 1.5)
	var bark := Color("5a4028").darkened(0.25 if spent else 0.0)
	var y := 0.0 if (fired or spent) else lerpf(-34.0, -6.0, k * k)
	var a := Vector2(-r * 0.9, y + r * 0.1)
	var b := Vector2(r * 0.9, y - r * 0.1)
	draw_line(a, b, Color("2a1c10"), 5.0)
	draw_line(a, b, bark, 3.0)
	draw_circle(b, 2.0, Color("c8a878"))
