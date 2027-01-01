class_name CampaignGate
extends Node2D
## A gate in a campaign hub (CampaignMap.gates): each leads to one map, and is built to look like where it goes
## (CampaignMap.gate_style, painted by art/gate_art.py). An open one shows a glimpse of the place, its lamps lit;
## Interact goes through (EventBus.campaign_gate_used, RunDirector travels). A shut one is chained, and its sign says
## which map's exit opens it (CampaignState.clear_map). The name is up all the time, so the yard can be read at a glance.

const SHEET: Texture2D = preload("res://assets/sprites/gates.png")
## One frame of the sheet, and where the middle of the gate's front edge meets the ground in it (art/gate_art.py).
const FRAME := Vector2(96, 144)
const ANCHOR := Vector2(43, 122)
## Half the gate's width along its wall and its thickness, in the painter's pixels (16 to a cell).
const HALF_WIDTH := 40.0
const DEPTH := 10.0
## The way through, and the lamps on the posts: (along the wall from the middle, up).
const OPENING := Rect2(-22, 0, 44, 46)
const LAMPS: Array[Vector2] = [Vector2(-32, 40), Vector2(31, 40)]
const USE_RADIUS := 30.0
const LABEL_RADIUS := 260.0
const NAME_HEIGHT := 106.0
## How far from a wall a gate still counts as standing in it (cells), and how much of the wall has to be there.
const WALL_REACH := 3
const WALL_RUN := 2

const OPEN_COLOR := Color(0.62, 1.0, 0.86)
const NEW_COLOR := Color(1.0, 0.86, 0.4)
const SHUT_COLOR := Color(0.78, 0.74, 0.7)
const BODY_COLOR := Color(1.0, 0.5, 0.45)
const LAMP_GLOW := Color(1.0, 0.78, 0.4)

var target: CampaignMap
var open := false
## Opened since the last trip home: the sign says NEW until someone goes through.
var fresh := false
## Its map's exit has been reached at least once.
var cleared := false
## The display name of the map whose exit opens it ("" = none).
var opener := ""
## It stands in a wall that runs along the grid's y axis (facing down-right) rather than its x axis (down-left).
var mirrored := false
## The walls either side of it (GateWings.KINDS): the hub's own materials, whatever the gate itself is built of.
var wings: StringName = &""
var _name_sign: WorldPrompt
var _state_sign: WorldPrompt
var _body_sign: WorldPrompt
var _glow: Node2D
var _t := 0.0


## Where the gate at `cell` stands: {"at": world position of the middle of its front edge, "mirrored"}. It is set into
## the nearest straight wall behind it (up-right or up-left on screen), flush with its face; with none near it stands
## free on its cell.
static func stand(map: ArenaMap, cell: Vector2i) -> Dictionary:
	for n in range(1, WALL_REACH + 1):
		for side: Array in [[Vector2i(0, -1), Vector2i(1, 0), false], [Vector2i(-1, 0), Vector2i(0, 1), true]]:
			var back: Vector2i = side[0]
			var along: Vector2i = side[1]
			var whole := true
			for i in range(-WALL_RUN, WALL_RUN + 1):
				whole = whole and map.layout.is_wall(cell + back * n + along * i)
			if whole:
				return {"at": (map.cell_to_world(cell + back * (n - 1)) + map.cell_to_world(cell + back * n)) * 0.5, "mirrored": side[2]}
	return {"at": map.cell_to_world(cell), "mirrored": false}


func setup(spot: Dictionary, p_target: CampaignMap, p_open: bool, p_fresh: bool, p_opener: String, p_cleared: bool = false) -> CampaignGate:
	position = spot.at
	mirrored = spot.mirrored
	target = p_target
	open = p_open
	fresh = p_fresh and p_open
	opener = p_opener
	cleared = p_cleared
	name = "Gate_%s" % p_target.id
	y_sort_enabled = true
	return self


func _ready() -> void:
	add_to_group("campaign_gates")
	add_child(StandingStrips.new().setup(-GateWings.STRIPS, GateWings.STRIPS, GateWings.ground.bind(mirrored), _paint))
	_glow = Node2D.new()
	_glow.position = Vector2(0, HALF_WIDTH * 0.5 + 1.0)
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	add_child(_make_body())
	_name_sign = _make_sign(NAME_HEIGHT, 9)
	_state_sign = _make_sign(NAME_HEIGHT - 9.0, 7)
	_body_sign = _make_sign(NAME_HEIGHT + 10.0, 7)
	_body_sign.color = BODY_COLOR


## A point of the gate's own picture, `along` its wall from the middle and `up`, from here.
func _on_gate(along: float, up: float) -> Vector2:
	return Vector2(-along if mirrored else along, along * 0.5 - up)


func _paint(strip: StandingStrips.Strip) -> void:
	GateWings.paint(strip, wings, mirrored)
	var row := (0 if open else 1) + (2 if mirrored else 0)
	var region := Rect2(Vector2(CampaignMap.GATE_STYLES.find(target.gate_look()), row) * FRAME, FRAME)
	var foot := Vector2(FRAME.x - ANCHOR.x, ANCHOR.y) if mirrored else ANCHOR
	StandingStrips.draw_slice(strip, SHEET, region, -foot)


## Nobody walks through the masonry: you go in by pressing the button.
func _make_body() -> StaticBody2D:
	var shape := ConvexPolygonShape2D.new()
	var back := Vector2(-DEPTH if mirrored else DEPTH, -DEPTH * 0.5)
	shape.points = PackedVector2Array([_on_gate(-HALF_WIDTH, 0), _on_gate(HALF_WIDTH, 0),
		_on_gate(HALF_WIDTH, 0) + back, _on_gate(-HALF_WIDTH, 0) + back])
	var node := CollisionShape2D.new()
	node.shape = shape
	var body := StaticBody2D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.add_child(node)
	return body


func _make_sign(height: float, size: int) -> WorldPrompt:
	var out := WorldPrompt.new()
	out.position = Vector2(0, -height)
	out.seen_at = global_position + Vector2(0, 8.0)
	out.font_size = size
	add_child(out)
	return out


func sign_color() -> Color:
	if not open:
		return SHUT_COLOR
	return NEW_COLOR if fresh else OPEN_COLOR


func band_text() -> String:
	return "Lv %d" % target.level_min if target.level_min == target.level_max else "Lv %d-%d" % [target.level_min, target.level_max]


## The line under the name: whether you can go, and what it takes.
func state_text() -> String:
	if not open:
		return "LOCKED: finish %s first" % opener if opener != "" else "LOCKED"
	if target.is_hub():
		return "NEW ROAD" if fresh else "ROAD OPEN"
	return "%s%s" % ["NEW, " if fresh else "DONE, " if cleared else "", band_text()]


## Whose unrecovered corpse lies through here ("" = nobody's): a death sends you home, and this says where to go back to.
func body_text() -> String:
	var campaign := CampaignState.current
	if campaign == null:
		return ""
	var names := PackedStringArray()
	for p in PlayerRegistry.get_players():
		var rec: Variant = campaign.corpses.get(str((p as PlayerCharacter).player_index))
		if not rec is Dictionary:
			continue
		var on := StringName(str((rec as Dictionary).get("map", "")))
		if on == target.id or CampaignState.main_of(on) == target.id or (target.is_hub() and campaign.home_of(on) == target.id):
			names.append("P%d'S" % ((p as PlayerCharacter).player_index + 1))
	if names.is_empty():
		return ""
	return "%s BODY IS THROUGH HERE" % ("YOUR" if PlayerRegistry.count() == 1 else " AND ".join(names))


func _physics_process(delta: float) -> void:
	_t += delta
	var close: PlayerCharacter = null
	var near := false
	for p in PlayerRegistry.get_alive_players():
		var d := p.global_position.distance_to(global_position)
		near = near or d <= LABEL_RADIUS
		if d <= USE_RADIUS:
			close = p as PlayerCharacter
	_name_sign.text = target.display_name.to_upper() if near else ""
	_name_sign.color = sign_color()
	_state_sign.color = sign_color()
	# Always up, near or not: it's the one gate you're looking for.
	_body_sign.text = body_text()
	_state_sign.text = state_text() if near else ""
	if close and open:
		_state_sign.text = "[%s] ENTER   %s" % [Keybinds.short_label(&"interact"), state_text()]
		_state_sign.color = Color.WHITE
		if close.input.interact_pressed and get_tree().get_first_node_in_group("modal_prompt") == null:
			use(close)
	if open:
		_glow.queue_redraw()


## Through the gate (refused while locked).
func use(by: Node) -> void:
	if not open:
		return
	EventBus.campaign_gate_used.emit(by, target.id)


## Lamplight on the posts, and a slow gleam over the way through (gold and quicker on a road that has just opened).
func _draw_glow() -> void:
	if not open:
		return
	var off := -_glow.position
	var beat := 0.5 + 0.5 * sin(_t * (4.0 if fresh else 1.8))
	var gleam := NEW_COLOR if fresh else Color(1, 1, 1)
	var a := OPENING.position
	var b := OPENING.end
	_glow.draw_colored_polygon(PackedVector2Array([off + _on_gate(a.x, a.y), off + _on_gate(b.x, a.y), off + _on_gate(b.x, b.y - 8),
		off + _on_gate(b.x - 10, b.y), off + _on_gate(a.x + 10, b.y), off + _on_gate(a.x, b.y - 8)]), Color(gleam, (0.16 if fresh else 0.07) * beat))
	for lamp in LAMPS:
		var at := off + _on_gate(lamp.x, lamp.y)
		FastDraw.disc(_glow, at, 11.0, Color(LAMP_GLOW, 0.10 + 0.03 * beat))
		FastDraw.disc(_glow, at, 6.0, Color(LAMP_GLOW, 0.16 + 0.05 * beat))
