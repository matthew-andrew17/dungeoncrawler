class_name PartyScaling
extends RefCounted
## M7 local co-op: how a floor grows with the contestants on it (counted when the floor is built; someone
## who drops in mid-floor counts from the next one). Pure, so the unit tests run it.
## - Health: enemies and bosses get +HEALTH_PER per extra contestant.
## - Count: every pack gains COUNT_PER of its size per extra contestant (rounded), copies of its cheapest
##   member standing next to the pack. Lone enemies stay alone until a party of three.

const HEALTH_PER := 0.35
const COUNT_PER := 0.25
## How far from the pack's anchor an extra member may stand (cells).
const SPREAD := 3


static func health_mult(party: int) -> float:
	return 1.0 + HEALTH_PER * float(maxi(1, party) - 1)


## Extra members a pack of pack_size gets with this many contestants.
static func extra_count(pack_size: int, party: int) -> int:
	if party <= 1 or pack_size <= 0:
		return 0
	return int(round(float(pack_size) * COUNT_PER * float(party - 1)))


## The extra members of one pack: [{kind, cell}], the pack's cheapest kind (members are placed
## cheapest first) on free walkable cells nearest its anchor. taken holds cells already in use (other
## members, the start, the stairs) and gains the new ones. Deterministic: no RNG.
static func extras(pack: Dictionary, layout: ArenaLayout, party: int, taken: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var members: Array = pack.get("enemies", [])
	var count := extra_count(members.size(), party)
	if count <= 0:
		return out
	var kind: StringName = members[0].kind
	var anchor: Vector2i = pack.get("anchor", members[0].cell)
	var cells: Array[Vector2i] = []
	for dy in range(-SPREAD, SPREAD + 1):
		for dx in range(-SPREAD, SPREAD + 1):
			var c := anchor + Vector2i(dx, dy)
			if layout.is_walkable(c) and not taken.has(c):
				cells.append(c)
	cells.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		var dp := (p - anchor).length_squared()
		var dq := (q - anchor).length_squared()
		return dp < dq or (dp == dq and (p.y < q.y or (p.y == q.y and p.x < q.x))))
	for i in mini(count, cells.size()):
		taken[cells[i]] = true
		out.append({"kind": kind, "cell": cells[i]})
	return out


## Every cell a floor's packs, start and stairs use (the starting point for extras' taken).
static func taken_cells(plan: FloorPlan) -> Dictionary:
	var taken := {plan.start_cell: true, plan.stairs_cell: true}
	for pack in plan.packs:
		for e: Dictionary in pack.enemies:
			taken[e.cell] = true
	return taken
