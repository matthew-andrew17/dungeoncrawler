class_name PlaceTitle
extends CanvasLayer
## Says where you are on a campaign map: the act, part and name of the map on arrival, then each named place
## (CampaignMap.places) the first time a contestant walks into it, with what they crossed to get there over it and what
## the place is under it. Playtest 2026-12-27: "all campaign locations need more introduction"; 2026-12-30: "show why you
## are transiting from one region to another". Quiet type at the top of the screen; it never stops play and waits for any
## dialogue to end.

const HOLD := 2.6
## A title with a line under it stays longer.
const HOLD_LINE := 4.2
const FADE := 0.5
const CHECK_EVERY := 0.25
const INK := Color(1.0, 0.95, 0.82)
const SUB := Color(1.0, 0.83, 0.42)

var map: ArenaMap
var cmap: CampaignMap
## The places walked into so far (indices in CampaignMap.places).
var found: Array[int] = []
## Player -> the place they're in.
var _in := {}
var _queue: Array[Array] = []
var _box: VBoxContainer
var _title: Label
var _sub: Label
var _line: Label
var _left := 0.0
var _hold := HOLD
var _tick := 0.0


func setup(p_cmap: CampaignMap, p_map: ArenaMap) -> PlaceTitle:
	cmap = p_cmap
	map = p_map
	name = "PlaceTitle"
	_queue.append([cmap.display_name, CampaignState.part_label(cmap.id), ""])
	return self


func _ready() -> void:
	layer = 12
	add_to_group("place_title")
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", -2)
	_box.modulate.a = 0.0
	add_child(_box)
	_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_box.offset_top = 84
	_sub = _label(11, SUB)
	_title = _label(26, INK)
	_line = _label(10, INK, &"bold")


func _label(size: int, color: Color, face: StringName = &"head") -> Label:
	var l := Broadcast.label("", size, color, face, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.05, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	_box.add_child(l)
	return l


## Not across the pause menu, a shop or a card picker either: they stop this node, so it would hang there.
func _notification(what: int) -> void:
	if _box == null:
		return
	if what == NOTIFICATION_PAUSED:
		_box.visible = false
	elif what == NOTIFICATION_UNPAUSED:
		_box.visible = true


func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = CHECK_EVERY
		_look()
	# Not across the big map, which says it all anyway.
	var chart := get_tree().get_first_node_in_group("minimap") as Minimap
	_box.visible = chart == null or not chart.big
	if _left > 0.0:
		_left -= delta
		var shown := _hold - _left
		_box.modulate.a = minf(1.0, minf(shown / FADE, _left / FADE))
	elif not _queue.is_empty() and get_tree().get_first_node_in_group("modal_prompt") == null:
		var next: Array = _queue.pop_front()
		_title.text = str(next[0])
		_sub.text = str(next[1])
		_sub.visible = _sub.text != ""
		_line.text = str(next[2])
		_line.visible = _line.text != ""
		_hold = HOLD_LINE if _line.visible else HOLD
		_left = _hold


func _look() -> void:
	for p in PlayerRegistry.get_alive_players():
		var place := cmap.place_at(map.world_to_cell(p.global_position))
		var from := int(_in.get(p, -1))
		if place < 0 or place == from:
			continue
		_in[p] = place
		if found.has(place):
			continue
		found.append(place)
		# Running through three places at once shows the last, not a backlog.
		if _queue.size() > 1:
			_queue.pop_back()
		_queue.append([str(cmap.places[place].name), cmap.crossing(from, place), str(cmap.places[place].get("line", ""))])
