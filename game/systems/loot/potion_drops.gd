class_name PotionDrops
extends RefCounted
## When an enemy drops a health potion. A countdown, not a chance per kill, so a string of bad luck can't leave
## anyone without one: every so many kills somebody was carrying a bottle. Generous on the first two depths (before
## the first shop there is no other way to heal), then thin enough that the Concierge still has customers.
## Pure: the dropper brings its own RNG stream, so potions never shift the rest of the loot.

## Kills between two potions, per band of depth (the last row holds from there on).
const PACE := [
	{"depth": 1, "kills": Vector2i(9, 13)},
	{"depth": 3, "kills": Vector2i(16, 22)},
	{"depth": 5, "kills": Vector2i(24, 32)},
]
## A floor's first potion comes after this share of the usual wait.
const FIRST_SHARE := 0.5
## Up to this depth every loot chest holds one; deeper, half of them do.
const CHEST_SURE_DEPTH := 2
const CHEST_CHANCE := 0.5

var _left := -1


## The kills between two potions at this depth.
static func pace(depth: int) -> Vector2i:
	var out: Vector2i = PACE[0].kills
	for row: Dictionary in PACE:
		if depth >= int(row.depth):
			out = row.kills
	return out


## Counts one kill; true if it drops a potion.
func on_kill(depth: int, rng: RandomNumberGenerator) -> bool:
	var range_ := pace(depth)
	if _left < 0:
		_left = maxi(1, roundi(rng.randi_range(range_.x, range_.y) * FIRST_SHARE))
	_left -= 1
	if _left > 0:
		return false
	_left = rng.randi_range(range_.x, range_.y)
	return true


static func in_chest(depth: int, rng: RandomNumberGenerator) -> bool:
	return rng.randf() < CHEST_CHANCE or depth <= CHEST_SURE_DEPTH
