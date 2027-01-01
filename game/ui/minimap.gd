class_name Minimap
extends CanvasLayer
## Isometric minimap of explored cells (from the fog's VisionGrid), with players, enemies and the
## stairs once seen, and the safe rooms (Green Room, Guild Hall: tinted floor and a marker) once any of
## their floor has been seen. Enemies only appear once you've actually seen them: hunting ones (already seen)
## stay as red dots in the fog, idle ones only while visible. The dead stay marked where they fell: a small red
## cross per body on ground you've explored, a big X in a ring of your colour for your own corpse. The map toggle (Tab / M by default)
## switches between the corner radar and a big centred view.
##
## A campaign hub's gates (CampaignGate) are always marked, seen or not: teal is open, gold is new, grey is shut. On the
## corner radar the ones outside its window sit on its edge, on the side they lie.
##
## A campaign level's places (CampaignMap.places) each have a tint, an edge and, once you've found them, their name; the
## one your quest needs next is named in gold whether you've been there or not. The corner radar says which you're in.
##
## Rendered as real pixel diamonds at 1/4 world scale (each cell 8x4) and drawn at half size, so
## the radar follows the party smoothly instead of jumping cell by cell. Only cells whose fog state
## changed are repainted.

const REFRESH := 0.1
const MARGIN := 4.0
## Image pixels per world pixel (cells are 32x16 in the world, 8x4 here).
const WORLD_SCALE := 0.25
## Screen (canvas) pixels per image pixel for the corner radar.
const SMALL_SCALE := 0.5
## Map pixels shown by the corner radar (on screen: RADAR_SIZE * SMALL_SCALE).
const RADAR_SIZE := Vector2(256, 128)
## Pixel rows of one 8x4 cell diamond around its centre: [row offset, first column offset, width].
const DIAMOND_ROWS := [[-2, -1, 2], [-1, -3, 6], [0, -3, 6], [1, -1, 2]]
const COLORS := {
	"floor": Color(0.42, 0.47, 0.52),
	"wall": Color(0.75, 0.62, 0.5),
	"pit": Color(0.12, 0.3, 0.2),
	"door": Color(0.35, 0.9, 0.5),
	"green_room": Color(0.3, 0.72, 0.52),
	"guild": Color(0.82, 0.55, 0.28),
}
## Safe rooms on the map: [plan room field, terrain colour key, marker colour, big-map label].
const SAFE_ROOMS := [
	["green_room", "green_room", Color(0.45, 1.0, 0.65), "GREEN ROOM"],
	["guild_room", "guild", Color(1.0, 0.68, 0.32), "GUILD HALL"],
]
const UNDRAWN := 255
const EDGE_INSET := 5.0
## The bodies of the dead.
const BODY := Color(0.62, 0.16, 0.16)
const QUEST_MAIN := Color(1.0, 0.82, 0.3)
const QUEST_SIDE := Color(0.75, 0.85, 1.0)
## The tints of a level's places, in their order; the floor takes PLACE_TINT of it.
const PLACE_COLORS: Array[Color] = [Color(0.62, 0.72, 0.42), Color(0.42, 0.62, 0.78), Color(0.76, 0.52, 0.4), Color(0.6, 0.5, 0.74),
	Color(0.36, 0.66, 0.58), Color(0.78, 0.68, 0.4), Color(0.7, 0.46, 0.58), Color(0.5, 0.58, 0.7), Color(0.6, 0.6, 0.5), Color(0.46, 0.7, 0.42)]
const PLACE_TINT := 0.6
## A place is known once somebody has walked in, or this many of its cells have been seen.
const PLACE_SEEN := 250

var map: ArenaMap
var fog: FogOfWar
var plan: FloorPlan
## The campaign map being played, for its places (null elsewhere).
var cmap: CampaignMap
var big := false
var _image: Image
var _texture: ImageTexture
var _terrain := PackedColorArray()
var _centers: Array[Vector2i] = []
## Fog state each cell was last painted with (UNDRAWN forces a repaint).
var _drawn := PackedByteArray()
var _view: Control
var _timer := 0.0
var _w := 0
var _h := 0
var _origin_px := Vector2.ZERO
var _origin_world := Vector2.ZERO
## Fixed landmarks always shown (The Lot's buildings): {"pos": world position, "color", "label"} and, for
## the Lot's vendors, "icon" (LotIconMeta), "detail" (what it's for) and "label_left"; labelled on the big view.
var markers: Array = []
## Cells kept off the map until revealed (The Lot's locked STAFF ONLY wing).
var hidden_rect := Rect2i()
## Cells to look at on the next refresh (FogOfWar.cells_changed, refresh_cell); `_all_stale` looks at every one.
var _stale := {}
var _all_stale := true
var _last_mode := -1
## Safe rooms found so far: plan room index -> true (checked against the fog each refresh until seen).
var _rooms_seen := {}
## Cells seen so far in each place, and the places that puts on the map.
var _place_counts := {}
var _counted := PackedByteArray()
var _places_known := {}


func setup(p_map: ArenaMap, p_fog: FogOfWar, p_plan: FloorPlan, p_cmap: CampaignMap = null) -> void:
	cmap = p_cmap if p_cmap and not p_cmap.places.is_empty() else null
	map = p_map
	fog = p_fog
	plan = p_plan


func _ready() -> void:
	layer = 9
	add_to_group("minimap")
	var lay := map.layout
	_w = (lay.width + lay.height) * 4
	_h = (lay.width + lay.height) * 2
	_image = Image.create_empty(_w, _h, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)
	_view = Control.new()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_view.draw.connect(_draw_view)
	add_child(_view)
	_origin_px = Vector2(_cell_center(Vector2i.ZERO))
	_origin_world = map.cell_to_world(Vector2i.ZERO)
	_precompute()
	fog.cells_changed.connect(func(cells: PackedInt32Array) -> void:
		for i in cells:
			_stale[i] = true)
	_refresh_image()


func _unhandled_input(event: InputEvent) -> void:
	if Keybinds.matches(&"map", event):
		big = not big


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH
		_refresh_image()
		_update_rooms_seen()
	_view.queue_redraw()


## Re-reads one cell's terrain (a secret wall was smashed, a door was added).
func refresh_cell(cell: Vector2i) -> void:
	if not map.layout.in_bounds(cell):
		return
	var i := cell.y * map.layout.width + cell.x
	_terrain[i] = _terrain_color(cell)
	_drawn[i] = UNDRAWN
	_stale[i] = true


## Image-space centre of a cell's diamond (the corner shared by its four middle pixels).
func _cell_center(cell: Vector2i) -> Vector2i:
	return Vector2i((cell.x - cell.y + map.layout.height) * 4, (cell.x + cell.y + 1) * 2)


## Continuous image-space position of a world point.
func world_to_map(world_pos: Vector2) -> Vector2:
	return _origin_px + (world_pos - _origin_world) * WORLD_SCALE


func _refresh_image() -> void:
	var grid := fog.grid
	var all := grid.mode == VisionGrid.Mode.OFF
	var changed := false
	if grid.mode != _last_mode:
		_last_mode = grid.mode
		_all_stale = true
	if not _all_stale and _stale.is_empty():
		return
	# Big outdoor maps have 30,000 cells: only the ones whose state changed are worth a look.
	var cells: Variant = _terrain.size() if _all_stale else _stale.keys()
	_all_stale = false
	_stale = {}
	for i: int in cells:
		var c := _terrain[i]
		if c.a == 0.0:
			continue
		var state := VisionGrid.VISIBLE if all else grid.states[i]
		if _drawn[i] == state:
			continue
		_drawn[i] = state
		changed = true
		if cmap and state != VisionGrid.UNSEEN and _counted[i] == 0:
			_counted[i] = 1
			_count_place(i)
		var paint := Color(0, 0, 0, 0)
		if state == VisionGrid.VISIBLE:
			paint = Color(c, 0.9)
		elif state == VisionGrid.EXPLORED:
			paint = Color(c.darkened(0.45), 0.9)
		var center := _centers[i]
		for row: Array in DIAMOND_ROWS:
			_image.fill_rect(Rect2i(center.x + int(row[1]), center.y + int(row[0]), int(row[2]), 1), paint)
	if changed:
		_texture.update(_image)


## Terrain colour and diamond position are computed once per cell.
func _precompute() -> void:
	var lay := map.layout
	_terrain.resize(lay.width * lay.height)
	_centers.resize(lay.width * lay.height)
	_drawn.resize(lay.width * lay.height)
	_drawn.fill(UNDRAWN)
	_counted.resize(lay.width * lay.height)
	for y in lay.height:
		for x in lay.width:
			var cell := Vector2i(x, y)
			var i := y * lay.width + x
			_centers[i] = _cell_center(cell)
			_terrain[i] = _terrain_color(cell)


## Shows the cells hidden_rect held back (the door opened).
func reveal_hidden() -> void:
	var r := hidden_rect
	hidden_rect = Rect2i()
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			refresh_cell(Vector2i(x, y))


func _terrain_color(cell: Vector2i) -> Color:
	if hidden_rect.has_point(cell):
		return Color(0, 0, 0, 0)
	var lay := map.layout
	if lay.is_wall(cell):
		return COLORS.wall.lerp(_place_color(cell, COLORS.wall), 0.35)
	if lay.is_pit(cell):
		return COLORS.pit
	if lay.is_door(cell):
		return COLORS.door
	if lay.is_walkable(cell):
		var room := _safe_room_at(cell)
		if not room.is_empty():
			return COLORS[room[1]]
		var tinted: Color = COLORS.floor.lerp(_place_color(cell, COLORS.floor), PLACE_TINT)
		return tinted.darkened(0.45) if _is_place_edge(cell) else tinted
	return Color(0, 0, 0, 0)


func _place_color(cell: Vector2i, otherwise: Color) -> Color:
	var place := cmap.place_at(cell) if cmap else -1
	return PLACE_COLORS[place % PLACE_COLORS.size()] if place >= 0 else otherwise


## The line between two places.
func _is_place_edge(cell: Vector2i) -> bool:
	if cmap == null:
		return false
	var place := cmap.place_at(cell)
	return place != cmap.place_at(cell + Vector2i.RIGHT) or place != cmap.place_at(cell + Vector2i.DOWN)


func _count_place(i: int) -> void:
	@warning_ignore("integer_division")
	var cell := Vector2i(i % map.layout.width, i / map.layout.width)
	var place := cmap.place_at(cell)
	if place >= 0:
		_place_counts[place] = int(_place_counts.get(place, 0)) + 1
		if int(_place_counts[place]) >= PLACE_SEEN:
			_places_known[place] = true


## The place the party is in; -1 = none.
func place_here() -> int:
	if cmap == null:
		return -1
	for p in PlayerRegistry.get_alive_players():
		var place := cmap.place_at(map.world_to_cell(p.global_position))
		if place >= 0:
			_places_known[place] = true
			return place
	return -1


func place_known(place: int) -> bool:
	return _places_known.has(place)


## Where the quest goes next: the place of every main step that can be done now, or of the way out once they all are.
func places_wanted() -> Array[int]:
	var out: Array[int] = []
	var quest := QuestTracker.of(get_tree())
	if cmap == null or quest == null or plan == null:
		return out
	for s in quest.log.steps:
		var id := str(s.get("id", ""))
		if QuestLog.is_main(s) and quest.log.is_available(id) and plan.quest_cells.has(id):
			var place := cmap.place_at(plan.quest_cells[id])
			if place >= 0 and not out.has(place):
				out.append(place)
	if quest.log.main_done():
		out.append(cmap.place_at(plan.stairs_cell))
	return out


## The names, on the big map: places in capitals across their ground, landmarks small beside a dot.
func _draw_places(to_view: Callable) -> void:
	# Nothing is written over anything else: the quest's own labels first, then the places, then landmarks if they fit.
	var taken: Array[Rect2] = []
	var quest := QuestTracker.of(get_tree())
	if quest:
		for id in _quest_seen(quest):
			var label := str(quest.log.step(id).get("label", id))
			var length := ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			taken.append(Rect2(to_view.call(_quest_places(quest, id)[0]) + Vector2(-6, -6), Vector2(length + 16.0, 12)))
	var head := Broadcast.font(&"head")
	var fs := mini(UiUtil.font_size(13), 17)
	var wanted := places_wanted()
	for i in cmap.places.size():
		if not place_known(i) and not wanted.has(i):
			continue
		var text := str(cmap.places[i].name).to_upper()
		var w := head.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var m: Vector2 = to_view.call(map.cell_to_world(cmap.place_middle(i)))
		var at := _room_for(Rect2(m - Vector2(w, fs) * 0.5, Vector2(w, fs)), taken)
		taken.append(at)
		_name(head, at.position + Vector2(0, fs * 0.9), text, fs,
			QUEST_MAIN if wanted.has(i) else PLACE_COLORS[i % PLACE_COLORS.size()].lerp(Color.WHITE, 0.55))
	var small := Broadcast.font(&"bold")
	for spot in cmap.spots:
		var c := (spot.rect as Rect2i).get_center()
		if not fog.grid.is_explored(c):
			continue
		var w := small.get_string_size(str(spot.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
		var box := _room_for(Rect2(to_view.call(map.cell_to_world(c)) - Vector2(w * 0.5, 4), Vector2(w, 8)), taken)
		if not taken.any(func(r: Rect2) -> bool: return r.intersects(box)):
			taken.append(box)
			_name(small, box.position + Vector2(0, 7), str(spot.name), 7, Color(0.88, 0.88, 0.82, 0.85))


## Moves a label up or down a little until it's clear of the ones already placed.
static func _room_for(box: Rect2, taken: Array[Rect2]) -> Rect2:
	for dy: float in [0.0, 10.0, -10.0, 18.0, -18.0]:
		var moved := Rect2(box.position + Vector2(0, dy), box.size)
		if not taken.any(func(r: Rect2) -> bool: return r.intersects(moved)):
			return moved
	return box


func _name(font: Font, at: Vector2, text: String, fs: int, color: Color) -> void:
	at = at.round()
	_view.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0.03, 0.02, 0.06, color.a))
	_view.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


## The SAFE_ROOMS row whose room holds this cell, or [].
func _safe_room_at(cell: Vector2i) -> Array:
	if plan == null:
		return []
	for row: Array in SAFE_ROOMS:
		var index := int(plan.get(row[0]))
		if index >= 0 and index < plan.rooms.size() and (plan.rooms[index].rect as Rect2i).has_point(cell):
			return row
	return []


## Marks safe rooms seen once any of their floor is explored.
func _update_rooms_seen() -> void:
	if plan == null:
		return
	for row: Array in SAFE_ROOMS:
		var index := int(plan.get(row[0]))
		if index < 0 or index >= plan.rooms.size() or _rooms_seen.has(index):
			continue
		var rect: Rect2i = plan.rooms[index].rect
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var cell := Vector2i(x, y)
				if map.layout.is_walkable(cell) and fog.grid.is_explored(cell):
					_rooms_seen[index] = true
					break
			if _rooms_seen.has(index):
				break


## A safe room's marker: a little framed badge (a cross for the Green Room, a pennant for the Guild Hall)
## over the room's centre, with its name on the big map.
func _draw_room_marker(row: Array, at: Vector2, dot: float) -> void:
	var col: Color = row[2]
	var r := dot * 1.8
	_view.draw_rect(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), Color(0.03, 0.02, 0.06, 0.85))
	_view.draw_rect(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), col, false, 1.0)
	var w := maxf(1.0, r * 0.35)
	if row[0] == "green_room":
		_view.draw_rect(Rect2(at - Vector2(w * 0.5, r * 0.65), Vector2(w, r * 1.3)), col)
		_view.draw_rect(Rect2(at - Vector2(r * 0.65, w * 0.5), Vector2(r * 1.3, w)), col)
	else:
		_view.draw_line(at + Vector2(-r * 0.4, r * 0.65), at + Vector2(-r * 0.4, -r * 0.65), col, maxf(1.0, w * 0.6))
		_view.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.4, -r * 0.65), at + Vector2(r * 0.6, -r * 0.3),
			at + Vector2(-r * 0.4, r * 0.05)]), col)
	if big:
		_view.draw_string(ThemeDB.fallback_font, at + Vector2(r + 2.0, 3.0), str(row[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)


## Steps to mark: revealed, not done, and somewhere you have been.
func _quest_seen(quest: QuestTracker) -> Array[String]:
	var out: Array[String] = []
	for id: String in quest.positions:
		if not quest.log.is_done(id) and quest.is_revealed(id) and not _quest_places(quest, id).is_empty():
			out.append(id)
	return out


## Where a step is marked: a puzzle's parts still to work, all alike, or the one place; only what you've laid eyes on.
func _quest_places(quest: QuestTracker, id: String) -> Array[Vector2]:
	return quest.places(id).filter(func(at: Vector2) -> bool: return fog.grid.is_explored(map.world_to_cell(at)))


## Quest objects (QuestTracker) you have already laid eyes on and not yet dealt with: a gold "!" badge
## where each one stands (the next main step pulses), labelled with the step on the big map. Nothing
## shows before its spot is explored, so the map never gives the search away (playtest 2026-12-16).
func _draw_quest_marks(to_view: Callable, screen: Rect2, dot: float) -> void:
	var quest := QuestTracker.of(get_tree())
	if quest == null:
		return
	var next := str(quest.log.next_main().get("id", ""))
	for id in _quest_seen(quest):
		var named := false
		for place in _quest_places(quest, id):
			var m: Vector2 = to_view.call(place)
			if not screen.has_point(m):
				continue
			var s := quest.log.step(id)
			var col := QUEST_MAIN if QuestLog.is_main(s) else QUEST_SIDE
			var r := dot * 1.5
			if id == next:
				r *= 1.0 + 0.2 * sin(Time.get_ticks_msec() / 160.0)
			var diamond := PackedVector2Array([m + Vector2(0, -r - 1), m + Vector2(r + 1, 0), m + Vector2(0, r + 1), m + Vector2(-r - 1, 0)])
			_view.draw_colored_polygon(diamond, Color(0.03, 0.02, 0.06, 0.9))
			_view.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -r), m + Vector2(r, 0), m + Vector2(0, r), m + Vector2(-r, 0)]), col)
			var w := maxf(1.0, r * 0.3)
			_view.draw_rect(Rect2(m + Vector2(-w * 0.5, -r * 0.6), Vector2(w, r * 0.7)), Color(0.05, 0.03, 0.02))
			_view.draw_rect(Rect2(m + Vector2(-w * 0.5, r * 0.25), Vector2(w, w)), Color(0.05, 0.03, 0.02))
			if big and not named:
				named = true
				var font := ThemeDB.fallback_font
				var at := m + Vector2(r + 3.0, 3.0)
				var label := str(s.get("label", id))
				_view.draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 2, Color.BLACK)
				_view.draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)


## Where enemies died, one small cross each: where you've already been, and what's left to raise or burst.
func _draw_bodies(to_view: Callable, screen: Rect2, dot: float) -> void:
	var lines := PackedVector2Array()
	var r := maxf(1.5, dot * 0.6)
	for node: Node2D in get_tree().get_nodes_in_group("corpses"):
		var at: Vector2 = to_view.call(node.global_position)
		if screen.has_point(at) and fog.grid.is_explored(map.world_to_cell(node.global_position)):
			lines.append_array([at - Vector2(r, r), at + Vector2(r, r), at + Vector2(-r, r), at + Vector2(r, -r)])
	if not lines.is_empty():
		_view.draw_multiline(lines, BODY, 1.0)


## The contestants' own bodies lying on this floor, as the map marks them: {at (world position), color, label}.
func player_bodies() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in get_tree().get_nodes_in_group("player_corpses"):
		var corpse := c as PlayerCorpse
		if corpse == null or corpse.is_queued_for_deletion() or not is_instance_valid(corpse.owner_player):
			continue
		out.append({"at": corpse.global_position, "color": corpse.owner_player.color,
			"label": "YOUR BODY" if PlayerRegistry.count() == 1 else "P%d'S BODY" % (corpse.owner_player.player_index + 1)})
	return out


## A contestant's own corpse, with their gear on it: a big pulsing X on a dark badge, named on the big map.
func _draw_player_body(at: Vector2, dot: float, col: Color, label: String) -> void:
	var r := dot * (1.4 + 0.25 * sin(Time.get_ticks_msec() / 160.0))
	_view.draw_circle(at, dot * 2.4, Color(0.03, 0.02, 0.06, 0.9))
	_view.draw_arc(at, dot * 2.4, 0.0, TAU, 20, col, 1.0)
	_view.draw_line(at - Vector2(r, r), at + Vector2(r, r), Color.WHITE, 1.6)
	_view.draw_line(at + Vector2(-r, r), at + Vector2(r, -r), Color.WHITE, 1.6)
	if big:
		var font := ThemeDB.fallback_font
		var spot := at + Vector2(dot * 2.4 + 3.0, 3.0)
		_view.draw_string_outline(font, spot, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 2, Color.BLACK)
		_view.draw_string(font, spot, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)


## Where a mark at `at` goes on a view `screen`: itself, or the nearest spot just inside the edge.
static func pinned(at: Vector2, screen: Rect2) -> Vector2:
	var inner := screen.grow(-EDGE_INSET)
	return at if inner.has_point(at) else at.clamp(inner.position, inner.end)


## A hub's gates, and the doors to side places once they have been seen: a little arch each, named on the big map.
func _draw_gates(to_view: Callable, screen: Rect2) -> void:
	for node in get_tree().get_nodes_in_group("campaign_gates"):
		var gate := node as CampaignGate
		if gate == null or (gate is SideDoor and not fog.grid.is_explored((gate as SideDoor).cell)):
			continue
		var m := pinned(to_view.call(gate.global_position), screen).round()
		var col := gate.sign_color()
		if gate.fresh:
			col = col.lerp(Color.WHITE, 0.4 + 0.4 * sin(Time.get_ticks_msec() / 200.0))
		var k := 1.5 if big else 1.0
		_view.draw_rect(Rect2(m + Vector2(-4, -5) * k, Vector2(8, 9) * k), Color(0.03, 0.02, 0.06, 0.95))
		_view.draw_rect(Rect2(m + Vector2(-3, -4) * k, Vector2(6, 7) * k), col)
		_view.draw_rect(Rect2(m + Vector2(-1, -2) * k, Vector2(2, 5) * k), Color(0.03, 0.02, 0.06))
		var body := gate.body_text()
		if body != "":
			_draw_player_body(m + Vector2(0, -8) * k, 1.5 * k, CampaignGate.BODY_COLOR, "")
		if big:
			var font := ThemeDB.fallback_font
			var rows := [[gate.target.display_name, col], [gate.state_text(), Color(col, 0.75)]]
			if body != "":
				rows.append([body, CampaignGate.BODY_COLOR])
			for i in rows.size():
				var text := str(rows[i][0])
				var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
				# Names run outward, where the ground isn't, unless that takes them off the screen.
				var leftward := m.x < screen.get_center().x
				if (leftward and m.x - 9.0 - w < 4.0) or (not leftward and m.x + 9.0 + w > _view.get_viewport_rect().size.x - 4.0):
					leftward = not leftward
				var at := m + Vector2(-9.0 - w if leftward else 9.0, i * 9.0)
				_view.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 2, Color.BLACK)
				_view.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, rows[i][1])


func _draw_view() -> void:
	var view := _view.get_viewport_rect().size
	var vendors := markers.any(func(m: Dictionary) -> bool: return m.has("icon"))
	var zoom := SMALL_SCALE
	if big:
		var fit := minf(view.x * 0.9 / _w, view.y * 0.8 / _h)
		zoom = maxf(SMALL_SCALE, floorf(fit * 4.0) / 4.0) if fit >= SMALL_SCALE else fit
	# Corner view is a radar: a window of the map around the party. The big view shows everything.
	var region := Rect2(Vector2.ZERO, Vector2(_w, _h))
	if not big:
		var focus := world_to_map(_party_center())
		var size_px := Vector2(minf(RADAR_SIZE.x, _w), minf(RADAR_SIZE.y, _h))
		var pos := (focus - size_px * 0.5).clamp(Vector2.ZERO, Vector2(_w, _h) - size_px)
		region = Rect2(pos.round(), size_px)
	var size := region.size * zoom
	var origin := ((view - size) * 0.5).round() if big else view - size - Vector2(MARGIN, MARGIN)
	# The vendor legend needs a strip of its own under the deck.
	var strip := 20.0 if big and vendors else 0.0
	_view.draw_rect(Rect2(origin - Vector2(2, 2), size + Vector2(4, 4 + strip)), Color(0.03, 0.02, 0.06, (0.93 if vendors else 0.75) if big else 0.55))
	_view.draw_texture_rect_region(_texture, Rect2(origin, size), region)
	var screen := Rect2(origin, size)
	var to_view := func(world_pos: Vector2) -> Vector2:
		return origin + (world_to_map(world_pos) - region.position) * zoom
	var dot := 2.0 if not big else maxf(2.0, zoom * 3.0)
	if plan and plan.gates.is_empty() and fog.grid.is_explored(plan.stairs_cell):
		var s: Vector2 = to_view.call(map.cell_to_world(plan.stairs_cell))
		if screen.has_point(s):
			var blink := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 150.0)
			_view.draw_circle(s, 2.0 * dot, Color(0.3, 1.0, 0.6, blink))
	if plan:
		for row: Array in SAFE_ROOMS:
			var index := int(plan.get(row[0]))
			if _rooms_seen.has(index):
				var rect: Rect2i = plan.rooms[index].rect
				var center := map.cell_to_world(rect.position).lerp(map.cell_to_world(rect.end - Vector2i.ONE), 0.5)
				var m: Vector2 = to_view.call(center)
				if screen.has_point(m):
					_draw_room_marker(row, m, dot)
	if cmap:
		var here := place_here()
		if big:
			_draw_places(to_view)
		elif here >= 0:
			var font := Broadcast.font(&"head")
			var fs := mini(UiUtil.font_size(11), 15)
			var text := str(cmap.places[here].name)
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			_name(font, Vector2(screen.end.x - w, origin.y - 5.0), text, fs, PLACE_COLORS[here % PLACE_COLORS.size()].lerp(Color.WHITE, 0.55))
	_draw_quest_marks(to_view, screen, dot)
	_draw_gates(to_view, screen)
	for marker: Dictionary in markers:
		var m: Vector2 = to_view.call(marker.pos)
		if not screen.has_point(m):
			continue
		var col: Color = marker.color
		var r := dot * 1.2
		_view.draw_rect(Rect2(m - Vector2(r, r) - Vector2.ONE, Vector2(r, r) * 2.0 + Vector2(2, 2)), Color(0.03, 0.02, 0.06, 0.9))
		_view.draw_rect(Rect2(m - Vector2(r, r), Vector2(r, r) * 2.0), col)
		if big and marker.has("icon"):
			_draw_vendor(marker, m)
		elif big:
			var font := ThemeDB.fallback_font
			var at := m + Vector2(r + 2.0, 3.0)
			_view.draw_string_outline(font, at, str(marker.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 2, Color.BLACK)
			_view.draw_string(font, at, str(marker.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)
	_draw_bodies(to_view, screen, dot)
	# Hunting enemies you've already seen stay as red dots in the fog; idle ones only show while
	# visible, as small muted squares. Nothing you haven't discovered is ever shown.
	var active: Array[Vector2] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e == null:
			continue
		var p: Vector2 = to_view.call(e.global_position)
		if not screen.has_point(p):
			continue
		var visible_now := fog.is_world_position_visible(e.global_position)
		if e.is_hunting() and (visible_now or e.was_seen()):
			active.append(p)
		elif visible_now:
			_view.draw_rect(Rect2(p - Vector2(dot, dot) * 0.35, Vector2(dot, dot) * 0.7), Color(0.75, 0.6, 0.45, 0.8))
	for p in active:
		_view.draw_circle(p, dot + 0.5, Color(0.1, 0.0, 0.0, 0.9))
		_view.draw_circle(p, dot, Color(1.0, 0.15, 0.1))
	# Corpse runs: your own corpse is always on the map, an X in your colour (on the radar's edge when it's further off).
	for body: Dictionary in player_bodies():
		_draw_player_body(pinned(to_view.call(body.at), screen), dot, body.color, body.label)
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc:
			_view.draw_circle(to_view.call(pc.global_position), 1.2 * dot, pc.color)
	if big and vendors:
		_draw_legend(origin + Vector2(6.0, size.y + strip - 4.0))
	if big:
		var font := ThemeDB.fallback_font
		_view.draw_string(font, origin + Vector2(0, size.y + strip + 12), "MAP (%s to close)" % Keybinds.short_label(&"map"),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
		if cmap and not places_wanted().is_empty():
			_view.draw_string(font, origin + Vector2(0, size.y + strip + 12), "GOLD: where your quest goes next",
				HORIZONTAL_ALIGNMENT_RIGHT, size.x, 9, QUEST_MAIN)


## A Lot vendor on the big map: its emblem and name (what it's for is in the legend).
func _draw_vendor(marker: Dictionary, at: Vector2) -> void:
	var box := Rect2(at - Vector2(9, 9), Vector2(18, 18)).abs()
	_view.draw_rect(box, Color(0.03, 0.02, 0.06, 0.95))
	_view.draw_rect(box, marker.color, false, 1.0)
	LotIcon.paint(_view, box.grow(-1.0), StringName(marker.icon))
	var font := Term.font()
	var fs := Term.size(8)
	var text := str(marker.label)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var spot := Vector2(box.position.x - w - 3.0 if bool(marker.get("label_left", false)) else box.end.x + 3.0, at.y + 4.0)
	_view.draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color.BLACK)
	_view.draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, marker.color)


## Who does what, bottom left of the Lot's big map (the deck never reaches that corner).
func _draw_legend(corner: Vector2) -> void:
	var font := Term.font()
	var fs := Term.size(8)
	var vendors := markers.filter(func(m: Dictionary) -> bool: return m.has("icon"))
	var step := 14.0
	var y := corner.y - vendors.size() * step
	for marker: Dictionary in vendors:
		LotIcon.paint(_view, Rect2(corner.x, y, 12, 12), StringName(marker.icon))
		_view.draw_string(font, Vector2(corner.x + 16.0, y + 10.0), str(marker.label), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, marker.color)
		_view.draw_string(font, Vector2(corner.x + 100.0, y + 10.0), str(marker.get("detail", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Term.TEXT)
		y += step


func _party_center() -> Vector2:
	var players := PlayerRegistry.get_players()
	if players.is_empty():
		return map.cell_to_world(map.layout.spawn_cells[0])
	var sum := Vector2.ZERO
	for p in players:
		sum += p.global_position
	return sum / players.size()
