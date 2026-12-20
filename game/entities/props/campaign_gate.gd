class_name CampaignGate
extends Node2D
## A gate in the campaign's hub (the Gatehouse Camp, CampaignMap.gates): each leads to one map. Open
## gates glow; Interact goes through (EventBus.campaign_gate_used, RunDirector travels). Locked gates are
## barred and boarded, and their sign says which map's exit opens them (CampaignState.clear_map).

const USE_RADIUS := 26.0
const LABEL_RADIUS := 120.0
const HEIGHT := 34.0
const HALF := Vector2(13, -4)
const STONE := Color("6b6458")
const STONE_DARK := Color("443f37")
const IRON := Color("2a2a2e")
const PLANK := Color("7a5a36")
const GLOW := Color(0.55, 0.95, 0.85)

var target: CampaignMap
var open := false
## Opened since the last trip home: the sign says NEW until someone goes through.
var fresh := false
## The display name of the map whose exit opens it ("" = none).
var opener := ""
var _prompt: WorldPrompt
var _t := 0.0


func setup(p_position: Vector2, p_target: CampaignMap, p_open: bool, p_fresh: bool, p_opener: String) -> CampaignGate:
	position = p_position
	target = p_target
	open = p_open
	fresh = p_fresh and p_open
	opener = p_opener
	name = "Gate_%s" % p_target.id
	return self


func _ready() -> void:
	add_to_group("campaign_gates")
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -HEIGHT - 14)
	_prompt.color = GLOW if open else Color(0.85, 0.75, 0.6)
	add_child(_prompt)


func band_text() -> String:
	return "Lv %d" % target.level_min if target.level_min == target.level_max else "Lv %d-%d" % [target.level_min, target.level_max]


func _physics_process(delta: float) -> void:
	_t += delta
	var close: PlayerCharacter = null
	var near := false
	for p in PlayerRegistry.get_alive_players():
		var d := p.global_position.distance_to(global_position)
		near = near or d <= LABEL_RADIUS
		if d <= USE_RADIUS:
			close = p as PlayerCharacter
	var title := "%s%s (%s)" % ["NEW: " if fresh else "", target.display_name, band_text()]
	if not near:
		_prompt.text = ""
	elif not open:
		_prompt.text = "LOCKED: %s%s" % [target.display_name, (" (clear %s)" % opener) if opener != "" else ""]
	elif close:
		_prompt.text = "[%s] ENTER %s" % [Keybinds.short_label(&"interact"), title]
		if close.input.interact_pressed and get_tree().get_first_node_in_group("modal_prompt") == null:
			use(close)
	else:
		_prompt.text = title
	if open:
		queue_redraw()


## Through the gate (refused while locked).
func use(by: Node) -> void:
	if not open:
		return
	EventBus.campaign_gate_used.emit(by, target.id)


func _draw() -> void:
	var up := Vector2(0, -HEIGHT)
	var a := -HALF
	var b := HALF
	# The doorway: a cold glow when open, dark when barred.
	var door := PackedVector2Array([a, b, b + up, a + up])
	if open:
		var pulse := 0.55 + 0.2 * sin(_t * 2.4)
		draw_colored_polygon(door, Color(GLOW, 0.35 * pulse))
		draw_colored_polygon(PackedVector2Array([a.lerp(b, 0.2), a.lerp(b, 0.8), a.lerp(b, 0.8) + up * 0.85, a.lerp(b, 0.2) + up * 0.85]), Color(GLOW, 0.25 * pulse))
	else:
		draw_colored_polygon(door, Color(0.05, 0.05, 0.07, 0.85))
	# Stone posts with a lit and a shadowed face.
	var side := (b - a).normalized() * 2.5
	for end: Vector2 in [a, b]:
		draw_colored_polygon(PackedVector2Array([end - side, end + side, end + side + up, end - side + up]), STONE)
		draw_colored_polygon(PackedVector2Array([end, end + side, end + side + up, end + up]), STONE_DARK)
	# The lintel and the hub's lantern on top.
	var top := PackedVector2Array([a + up - side, b + up + side, b + up + side + Vector2(0, -5), a + up - side + Vector2(0, -5)])
	draw_colored_polygon(top, STONE)
	draw_line(a + up - side, b + up + side, IRON, 1.0)
	var lamp := (a + b) * 0.5 + up + Vector2(0, -8)
	draw_rect(Rect2(lamp + Vector2(-2, -2), Vector2(4, 4)), IRON)
	draw_rect(Rect2(lamp + Vector2(-1, -1), Vector2(2, 2)), GLOW if open else Color(0.35, 0.3, 0.25))
	if open:
		return
	# Locked: iron bars, then two planks nailed across.
	for i in range(1, 6):
		var p := a.lerp(b, i / 6.0)
		draw_line(p, p + up, IRON, 1.0)
	draw_line(a + up * 0.3, b + up * 0.7, PLANK, 3.0)
	draw_line(a + up * 0.7, b + up * 0.3, PLANK, 3.0)
