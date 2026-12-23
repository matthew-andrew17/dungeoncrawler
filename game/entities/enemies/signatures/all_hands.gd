extends BossSignature
## The Regional Manager: the all-hands meeting, his and nobody else's. Two rings of memos land around the
## desk, near then far, and at half health the interns attend (they are not paid for it).

## How much farther out the second ring lands.
const FARTHER := 42.0
const COUNTS: Array[int] = [6, 9]
const GAP := 0.7

var _ring := 0
var _near := 62.0


func _begin() -> void:
	duration = 0.4 + GAP * tier
	# The first ring lands as far out as whoever it's addressed to.
	if is_instance_valid(boss.target):
		_near = clampf(boss.global_position.distance_to(boss.target.global_position), 46.0, 90.0)
	if tier == 2:
		boss.summon()


func _step(_delta: float) -> void:
	if _ring < tier and t >= 0.1 + GAP * _ring:
		sound(&"sig_memos", boss.global_position)
		boss.volley(COUNTS[_ring], _near + FARTHER * _ring)
		_ring += 1
