class_name RoomPrefab
extends Resource
## A handcrafted room stamped into generated floors. Authored as ASCII rows.
##
## Terrain: '.' floor, '#' wall, 'O' pillar, '~' pit (sludge).
## Markers (all stand on floor): 'P' player start, 'S' stairs, 'e' enemy pack anchor,
## 'b' breakable crate, 'c' loot chest, 't' trap, '1'-'9' set dressing (`dressing` says which piece).
## Rule (checked by tests): the outer ring is floor, so corridors can enter from any side.

const TERRAIN := ".#O~"
const MARKERS := "PSebct"
const DRESSING_MARKS := "123456789"

@export var id: StringName = &""
@export var display_name: String = ""
## Roles this room can fill: "start", "stairs", "vault", "combat".
@export var tags: PackedStringArray = []
@export var rows: PackedStringArray = []
## What the digits in `rows` stand for: "1" -> a SpriteMeta.PROPS sprite (art/dressing_art.py). Solid,
## smashable, no loot to speak of: it's what makes a Dining Hall a dining hall.
@export var dressing: Dictionary = {}
@export var weight: float = 1.0
@export var min_depth: int = 1


func size() -> Vector2i:
	return Vector2i(rows[0].length() if not rows.is_empty() else 0, rows.size())


func has_tag(tag: String) -> bool:
	return tags.has(tag)


## Rows after an optional transpose and mirroring (rooms read fine in any orientation in iso).
func transformed_rows(transpose: bool, flip_x: bool, flip_y: bool) -> PackedStringArray:
	var src := rows
	if transpose:
		src = PackedStringArray()
		for x in size().x:
			var line := ""
			for y in rows.size():
				line += rows[y][x]
			src.append(line)
	var out := PackedStringArray()
	for y in src.size():
		var line: String = src[src.size() - 1 - y] if flip_y else src[y]
		out.append(line.reverse() if flip_x else line)
	return out


# --- Which way a piece looks ---
# A dressing entry can say so: "m_armchair:s". The four ways are grid directions, s and e towards the camera
# (down-left and down-right on screen), n and w away from it. Turning the room turns its chairs with it.

const TURN_TRANSPOSE := {"s": "e", "e": "s", "n": "w", "w": "n"}
const TURN_X := {"s": "s", "e": "w", "n": "n", "w": "e"}
const TURN_Y := {"s": "n", "e": "e", "n": "s", "w": "w"}


## A dressing entry after the room was turned the way transformed_rows turns it.
static func turned(entry: String, transpose: bool, flip_x: bool, flip_y: bool) -> String:
	if not entry.contains(":"):
		return entry
	var way := entry.get_slice(":", 1)
	if transpose:
		way = TURN_TRANSPOSE[way]
	if flip_x:
		way = TURN_X[way]
	if flip_y:
		way = TURN_Y[way]
	return "%s:%s" % [entry.get_slice(":", 0), way]


static func turned_dressing(entries: Dictionary, transpose: bool, flip_x: bool, flip_y: bool) -> Dictionary:
	var out := {}
	for mark: String in entries:
		out[mark] = turned(str(entries[mark]), transpose, flip_x, flip_y)
	return out


## The sprite for an entry and whether it's mirrored: {skin, flip, faced}. Sprites are painted facing s; n and w
## need the piece seen from behind (`<sprite>_back`), without one it looks at the camera as before.
static func look_of(entry: String) -> Dictionary:
	var skin := entry.get_slice(":", 0)
	var way := entry.get_slice(":", 1) if entry.contains(":") else ""
	if (way == "n" or way == "w") and SpriteMeta.PROPS.has(StringName(skin + "_back")):
		skin += "_back"
	return {"skin": StringName(skin), "flip": way == "e" or way == "w", "faced": way != ""}


static func entry_error(entry: String) -> String:
	if not SpriteMeta.PROPS.has(StringName(entry.get_slice(":", 0))):
		return "'%s' is not a SpriteMeta.PROPS sprite" % entry
	if entry.contains(":") and not TURN_X.has(entry.get_slice(":", 1)):
		return "'%s' looks no way at all (n, e, s or w)" % entry
	return ""


## Returns a list of authoring problems; empty means valid.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if rows.is_empty():
		errors.append("%s: no rows" % id)
		return errors
	var s := size()
	for y in rows.size():
		if rows[y].length() != s.x:
			errors.append("%s: row %d has length %d, expected %d" % [id, y, rows[y].length(), s.x])
			return errors
		for x in s.x:
			var ch := rows[y][x]
			if DRESSING_MARKS.contains(ch):
				if not dressing.has(ch):
					errors.append("%s: '%s' at %d,%d has no entry in dressing" % [id, ch, x, y])
			elif not (TERRAIN.contains(ch) or MARKERS.contains(ch)):
				errors.append("%s: illegal char '%s' at %d,%d" % [id, ch, x, y])
			var ring := x == 0 or y == 0 or x == s.x - 1 or y == s.y - 1
			if ring and ch != "." and not MARKERS.contains(ch):
				errors.append("%s: outer ring must be floor at %d,%d" % [id, x, y])
	if count("P") != (1 if has_tag("start") else 0):
		errors.append("%s: exactly one 'P' in start rooms, none elsewhere" % id)
	if count("S") != (1 if has_tag("stairs") else 0):
		errors.append("%s: exactly one 'S' in stairs rooms, none elsewhere" % id)
	if has_tag("vault") != (count("c") > 0):
		errors.append("%s: chests 'c' belong in vaults, and vaults need one" % id)
	for mark: String in dressing:
		if count(mark) == 0:
			errors.append("%s: dressing '%s' isn't in the rows" % [id, mark])
		var wrong := entry_error(str(dressing[mark]))
		if wrong != "":
			errors.append("%s: dressing %s" % [id, wrong])
	if tags.size() != 1:
		errors.append("%s: give each prefab exactly one role tag" % id)
	if errors.is_empty():
		var layout_rows := PackedStringArray()
		for row in rows:
			layout_rows.append(_as_layout_row(row))
		var layout := ArenaLayout.new(layout_rows)
		var first := layout.walkable_cells()[0] if not layout.walkable_cells().is_empty() else Vector2i(-1, -1)
		var reach := layout.reachable_from(first)
		if reach.size() != layout.walkable_cells().size():
			errors.append("%s: floor is not fully connected" % id)
	return errors


func count(ch: String) -> int:
	var n := 0
	for row in rows:
		n += row.count(ch)
	return n


## Markers become floor for walkability checks; dressing is solid.
static func _as_layout_row(row: String) -> String:
	var out := ""
	for ch in row:
		out += "#" if DRESSING_MARKS.contains(ch) else "." if MARKERS.contains(ch) else ch
	return out
