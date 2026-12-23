extends BossSignature
## The VP of Synergy: a slide deck, presented on the floor. Each slide cuts the room into six slices
## and restructures every other one; the next slide is already up when the last one lands, so read
## ahead. Four slides at half health, and the later ones move the slices by half.

const SLICE := TAU / 6.0
const REACH := 260.0
const FIRST := 1.15
const EACH := 0.95
const BITE := 0.14
## How far each slide is turned, in slices.
const TURNS: Array[float] = [0.0, 1.0, 1.5, 2.5]
const INKS: Array[Color] = [Color("e0b440"), Color("4aa3b8"), Color("b8566a")]

var _center := Vector2.ZERO
var _turn := 0.0
var _slides := 2
var _landed := 0


func _begin() -> void:
	_slides = 4 if tier == 2 else 2
	_center = boss.global_position
	_turn = rng.randf() * TAU
	duration = _hit_time(_slides - 1) + 0.35
	sound(&"sig_slide", _center)


func _hit_time(slide: int) -> float:
	return FIRST + EACH * slide


func hits_at(p: Vector2, time: float) -> bool:
	for i in _slides:
		if time >= _hit_time(i) and time < _hit_time(i) + BITE:
			var d := p - _center
			return d.length() < REACH and fposmod(d.angle() - _turn - TURNS[i] * SLICE, SLICE * 2.0) < SLICE
	return false


func _step(_delta: float) -> void:
	if _landed < _slides and t >= _hit_time(_landed):
		_landed += 1
		thump(_center, &"sig_slide_hit")
		if _landed < _slides:
			sound(&"sig_slide", _center)


func _paint(ci: Node2D) -> void:
	for i in _slides:
		var at := _hit_time(i)
		var k := warn(at, FIRST if i == 0 else EACH)
		var after := t - at
		if k <= 0.0 or after > 0.3:
			continue
		for s in 3:
			var a := _turn + TURNS[i] * SLICE + s * SLICE * 2.0
			var wedge := slice(_center, a, a + SLICE, REACH)
			if after >= 0.0:
				fill(ci, wedge, Color(1.0, 0.92, 0.7, 0.75 * (1.0 - after / 0.3)))
				continue
			fill(ci, wedge, Color(INKS[s].lerp(WARN, 0.35), 0.12 + 0.24 * k))
			fill(ci, slice(_center, a, a + SLICE, REACH * k), Color(WARN, 0.16))
			edge(ci, wedge, Color(1.0, 0.45, 0.3, 0.35 + 0.5 * k))
