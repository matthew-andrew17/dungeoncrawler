class_name PotionDrops
extends RefCounted
## When an enemy drops a potion. A countdown per family, not a chance per kill, so a string of bad luck can't leave
## anyone without one: every so many kills somebody was carrying a bottle. Healing is generous on the first two
## depths (before the first shop there is no other way to heal), then thins out as the bottles get bigger, so the
## Concierge still has customers. Rejuvenation potions come from bosses, and sometimes from pack leaders and chests.
## Pure: the dropper brings its own RNG stream, so potions never shift the rest of the loot.

## Kills between two potions of a family, per band of depth (the last row holds from there on).
const PACE := [
	{"depth": 1, Potions.HEAL: Vector2i(5, 7), Potions.MANA: Vector2i(10, 14)},
	{"depth": 3, Potions.HEAL: Vector2i(11, 15), Potions.MANA: Vector2i(16, 22)},
	{"depth": 5, Potions.HEAL: Vector2i(18, 24), Potions.MANA: Vector2i(22, 30)},
	{"depth": 7, Potions.HEAL: Vector2i(24, 32), Potions.MANA: Vector2i(26, 34)},
]
## A floor's first potion comes after this share of the usual wait.
const FIRST_SHARE := 0.5
## Up to this depth every loot chest holds a healing potion; deeper, half of them do.
const CHEST_SURE_DEPTH := 2
const CHEST_CHANCE := 0.5
const LEADER_REJUV_CHANCE := 0.12
const CHEST_REJUV_CHANCE := 0.08

var _left := {}


## The kills between two potions of a family at this depth.
static func pace(depth: int, family: StringName = Potions.HEAL) -> Vector2i:
	var out: Vector2i = PACE[0][family]
	for row: Dictionary in PACE:
		if depth >= int(row.depth):
			out = row[family]
	return out


## Counts one kill; the potions it drops (usually none).
func on_kill(depth: int, rng: RandomNumberGenerator, leader: bool = false, boss: bool = false) -> Array[StringName]:
	var out: Array[StringName] = []
	for family: StringName in [Potions.HEAL, Potions.MANA]:
		var range_ := pace(depth, family)
		if not _left.has(family):
			_left[family] = maxi(1, roundi(rng.randi_range(range_.x, range_.y) * FIRST_SHARE))
		_left[family] = int(_left[family]) - 1
		if int(_left[family]) <= 0:
			_left[family] = rng.randi_range(range_.x, range_.y)
			out.append(Potions.roll(family, depth, rng))
	if boss:
		out.append(Potions.boss_potion(depth))
	elif leader and rng.randf() < LEADER_REJUV_CHANCE:
		out.append(&"rejuv_1")
	return out


static func in_chest(depth: int, rng: RandomNumberGenerator) -> Array[StringName]:
	var out: Array[StringName] = []
	if rng.randf() < CHEST_CHANCE or depth <= CHEST_SURE_DEPTH:
		out.append(Potions.roll(Potions.HEAL, depth, rng))
	if rng.randf() < CHEST_REJUV_CHANCE:
		out.append(&"rejuv_1")
	return out
