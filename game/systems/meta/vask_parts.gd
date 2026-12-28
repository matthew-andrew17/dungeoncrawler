class_name VaskParts
extends RefCounted
## The Vat's missing parts (CAMPAIGN.md, Matt 2026-12-13): an optional side job, one per season you
## haven't had a part from. Once the Tavern's barman has told you about the STAFF ONLY door, each such
## season hides the next part on one of its floors; you hand it to the barman, who passes it to
## Dr. Vask to repair her Continuity Engine. With every part in, the back door opens. Pure: placement is
## hashed from the floor seed (no RNG stream is touched).

## In the order the barman asks for them. The System AI names them.
const ALL := [
	{"id": "gel_regulator", "title": "Bio-Gel Regulator", "icon": "gel_regulator",
		"text": "A brass valve with a label: BIO-GEL, DO NOT OVERTIGHTEN. Someone overtightened it. It is also slightly warm, which valves should not be."},
	{"id": "continuity_coil", "title": "Continuity Coil", "icon": "continuity_coil",
		"text": "A copper coil wrapped in tape that says PROPERTY OF RESEARCH. It hums at the same note as the door behind the Tavern."},
	{"id": "memory_spool", "title": "Memory Spool", "icon": "memory_spool",
		"text": "A reel of magnetic tape labelled BACKUP - EVERYONE. The System AI would like it noted that it did not authorise this backup."},
]


static func count() -> int:
	return ALL.size()


static func title(index: int) -> String:
	return str(ALL[clampi(index, 0, ALL.size() - 1)].title)


## Its picture (QuestIcon).
static func icon(index: int) -> StringName:
	return StringName(str(ALL[clampi(index, 0, ALL.size() - 1)].icon))


## The floor of a season (2..season_floors, never the first) that hides its part.
static func floor_for(run_seed: int, season_floors: int) -> int:
	if season_floors <= 1:
		return 1
	return 2 + absi(hash([run_seed, "vask_part"])) % (season_floors - 1)


## A free, reachable floor cell in one of the plan's combat rooms for the part, or (-1, -1).
static func pick_cell(plan: FloorPlan) -> Vector2i:
	var layout := plan.layout()
	var taken := {plan.start_cell: true, plan.stairs_cell: true, plan.terminal_cell: true, plan.guild_cell: true,
		plan.story_cell: true, plan.npc_cell: true}
	for p: Dictionary in plan.props:
		taken[p.cell] = true
	for f: Dictionary in plan.furniture:
		taken[f.cell] = true
	for pack: Dictionary in plan.packs:
		for e: Dictionary in pack.enemies:
			taken[e.cell] = true
	for c: Variant in plan.quest_cells.values():
		taken[c] = true
	var reach := layout.reachable_from(plan.start_cell)
	var rooms: Array[int] = []
	for i in plan.rooms.size():
		if str(plan.rooms[i].role) == "combat":
			rooms.append(i)
	if rooms.is_empty():
		return Vector2i(-1, -1)
	var first := absi(hash([plan.floor_seed, "vask_room"])) % rooms.size()
	var order: Array[int] = []
	for k in rooms.size():
		order.append(rooms[(first + k) % rooms.size()])
	# Away from the story prop: its room goes last.
	var story_room := plan.room_at(plan.story_cell) if plan.story_cell.x >= 0 else -1
	if order.has(story_room):
		order.erase(story_room)
		order.append(story_room)
	for i in order:
		var rect: Rect2i = plan.rooms[i].rect
		var center: Vector2i = rect.get_center()
		var best := Vector2i(-1, -1)
		var best_d := 1 << 30
		for y in range(rect.position.y + 1, rect.end.y - 1):
			for x in range(rect.position.x + 1, rect.end.x - 1):
				var c := Vector2i(x, y)
				if taken.has(c) or not reach.has(c) or not layout.is_walkable(c) or layout.door_cells.has(c):
					continue
				var d := absi(c.x - center.x) + absi(c.y - center.y)
				if d < best_d:
					best_d = d
					best = c
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)
