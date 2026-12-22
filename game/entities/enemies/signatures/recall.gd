extends BossSignature
## The Great File: recall all copies. It throws itself out as rings of loose pages, which hang in the air
## and then come back to be filed, through anyone in the way: every ring has to be let past twice. One ring at
## first; at half health three, each turned to cover the gaps of the last.

const LEAD := 0.75
const EVERY := 0.85
const OUT := 0.95
const HANG := 0.9
const BACK := 0.9
const REACH := 150.0
const PAGES := 11
const HALF := 8.0

var _center := Vector2.ZERO
var _waves := 1
var _turn := 0.0
var _sheets: Array[BossPiece] = []
## How many waves have been heard leaving, and coming back.
var _heard_out := 0
var _heard_back := 0


func _begin() -> void:
	_center = boss.global_position
	_waves = 3 if tier == 2 else 1
	# The first page out is addressed to someone.
	_turn = boss.facing.angle()
	duration = LEAD + EVERY * (_waves - 1) + OUT + HANG + BACK
	for i in _waves * PAGES:
		_sheets.append(piece(&"page_a", _center, 4.0))
		_sheets[i].visible = false


## How far out a wave's pages are; -1 when it isn't in the air.
func _way(wave: int, time: float) -> float:
	var s := time - LEAD - EVERY * wave
	if s < 0.0 or s > OUT + HANG + BACK:
		return -1.0
	if s < OUT:
		return REACH * _reach(wave) * sin(s / OUT * PI * 0.5)
	if s < OUT + HANG:
		return REACH * _reach(wave)
	return REACH * _reach(wave) * (1.0 - pow((s - OUT - HANG) / BACK, 1.6))


func _reach(wave: int) -> float:
	return [1.0, 0.8, 0.62][wave]


func _angle(wave: int, page: int) -> float:
	return _turn + TAU * (page + 0.5 * (wave % 2)) / PAGES


func hits_at(p: Vector2, time: float) -> bool:
	var d := p - _center
	for w in _waves:
		var r := _way(w, time)
		if r < 14.0 or absf(d.length() - r) > HALF:
			continue
		# Only the nearest page of the ring can touch.
		var a := _turn + TAU * 0.5 * (w % 2) / PAGES
		var near := a + roundf((d.angle() - a) / (TAU / PAGES)) * TAU / PAGES
		if d.distance_to(Vector2.from_angle(near) * r) < HALF:
			return true
	return false


func _step(_delta: float) -> void:
	if _heard_out < _waves and t >= LEAD + EVERY * _heard_out:
		_heard_out += 1
		sound(&"sig_pages_out", _center)
	if _heard_back < _waves and t >= LEAD + EVERY * _heard_back + OUT + HANG:
		_heard_back += 1
		sound(&"sig_pages_back", _center)
	for w in _waves:
		var r := _way(w, t)
		for i in PAGES:
			var s := _sheets[w * PAGES + i]
			var at := _center + Vector2.from_angle(_angle(w, i)) * maxf(r, 0.0)
			s.visible = r >= 0.0 and is_floor(at)
			s.position = at
			s.lift = 5.0 + sin(t * 6.0 + i) * 1.5
			s.look = &"page_a" if int(t * 9.0 + i) % 2 else &"page_b"


func _paint(ci: Node2D) -> void:
	for w in _waves:
		var s := t - LEAD - EVERY * w
		if s < -LEAD or s > OUT + HANG + BACK:
			continue
		var k := clampf((s + LEAD) / LEAD, 0.0, 1.0)
		var coming := clampf((s - OUT) / HANG, 0.0, 1.0)
		var r := maxf(_way(w, t), 12.0)
		var far := REACH * _reach(w)
		for i in PAGES:
			var out := Vector2.from_angle(_angle(w, i))
			# Each page's lane: outward while it leaves, back to the File once it's been recalled.
			if s < OUT and is_floor(_center + out * far * 0.8):
				fill(ci, lane(_center + out * r, _center + out * far, 3.0), Color(WARN, 0.22 * k))
			elif s >= OUT:
				fill(ci, lane(_center + out * 14.0, _center + out * r, 2.0 + 2.0 * coming), Color(WARN, 0.12 + 0.25 * coming))
