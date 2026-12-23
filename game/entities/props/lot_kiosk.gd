class_name LotKiosk
extends Node2D
## A booth in The Lot (M5): a little lit sign with a glyph (also the Guild Hall coach's stand), or,
## with setup_building, one of the Lot's painted buildings (LotProp, which blocks movement). A
## contestant next to it presses Interact to open its LotMenu. Y-sorted with actors.

const USE_RADIUS := 24.0
## Buildings are wider: you talk to them from their front step.
const BUILDING_RADIUS := 34.0

var label := ""
var glyph := "?"
var color := Color(0.5, 1.0, 0.65)
## Opens the menu for a player (set by LotHub).
var open: Callable
## The painted building (LotArtMeta sprite); &"" = the drawn sign.
var art: StringName = &""
## The building is unstaffed or unbuilt: dimmed, lights off.
var dark := false
## What the prompt says while nobody is near (buildings: "" lets the painted sign speak).
var idle_text := ""
## How near (pixels) a player must be to see the idle text (The Lot hides far buildings' names, which
## would otherwise float over the walls of other districts).
var idle_range := INF
## The Lot's buildings say who they are on a LotSign instead of the plain prompt (set by LotHub).
var sign: LotSign
## Nothing to do here just now (a Help Wanted sign with nobody to hire): hidden, and can't be used.
var active := true:
	set(value):
		active = value
		visible = value
## The vendor this one stands beside (a Help Wanted sign): while someone is at that counter, this keeps quiet.
var yields_to: LotKiosk
## Within this many pixels a LotSign also says what the vendor is for.
const PURPOSE_RANGE := 60.0
var _prompt: WorldPrompt
var _prop: LotProp
var _t := 0.0


func setup(p_position: Vector2, p_label: String, p_glyph: String, p_color: Color, p_open: Callable) -> LotKiosk:
	position = p_position
	label = p_label
	glyph = p_glyph
	color = p_color
	open = p_open
	idle_text = label.to_upper()
	return self


## A painted building of The Lot standing on p_position (its feet).
func setup_building(p_position: Vector2, p_art: StringName, p_label: String, p_color: Color, p_open: Callable, p_dark: bool = false) -> LotKiosk:
	setup(p_position, p_label, "", p_color, p_open)
	art = p_art
	dark = p_dark
	idle_text = ""
	return self


func _ready() -> void:
	add_to_group("lot_kiosks")
	if art != &"":
		_prop = LotProp.new().setup(Vector2.ZERO, art, dark)
		add_child(_prop)
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -32) if art == &"" else Vector2(0, -LotProp.top_of(art) - 10.0)
	add_child(_prompt)
	if sign:
		sign.position = Vector2(0, -LotProp.painted_top(art) - 3.0)
		add_child(sign)


## Dims or lights the building (a staffed facility opening or closing).
func set_dark(on: bool) -> void:
	dark = on
	if _prop:
		_prop.set_dark(on)


func is_near(pc: PlayerCharacter) -> bool:
	return pc.global_position.distance_to(global_position) <= (USE_RADIUS if art == &"" else BUILDING_RADIUS)


func _physics_process(delta: float) -> void:
	_t += delta
	if not active:
		return
	var nearest := INF
	var near := false
	var in_range := idle_range == INF
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc:
			nearest = minf(nearest, pc.global_position.distance_to(global_position))
		if pc and not in_range and pc.global_position.distance_to(global_position) <= idle_range:
			in_range = true
		if pc and is_near(pc) and not (yields_to and yields_to.is_near(pc)):
			near = true
			if pc.input.interact_pressed and open.is_valid() and get_tree().get_first_node_in_group("modal_prompt") == null:
				var menu: Variant = open.call(pc)
				if menu is LotMenu:
					(menu as LotMenu).owner_input = pc.input
	if sign:
		# A Help Wanted sign's own paint speaks until you're at it.
		sign.visible = near or yields_to == null
		sign.show_at(LotSign.Reach.USE if near else LotSign.Reach.PURPOSE if nearest <= PURPOSE_RANGE \
			else LotSign.Reach.NAME if in_range else LotSign.Reach.FAR)
		return
	_prompt.text = "[%s] %s" % [Keybinds.short_label(&"interact"), label.to_upper()] if near else (idle_text if in_range else "")
	_prompt.color = color if near else Color(color, 0.6)
	if art == &"":
		queue_redraw()


func _draw() -> void:
	if art != &"":
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 11.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-8, -22, 16, 22), color.darkened(0.6))
	draw_rect(Rect2(-8, -22, 16, 22), color.darkened(0.8), false, 1.0)
	var glow := 0.7 + 0.3 * sin(_t * 2.5 + position.x)
	draw_rect(Rect2(-6, -20, 12, 9), Color(color, glow))
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
	draw_string(font, Vector2(-w * 0.5, -13), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, color.darkened(0.85))
	draw_rect(Rect2(-6, -8, 12, 2), Color("aab4bd"))
