class_name CastingStage
extends CardPicker
## The Casting Call and the promotion offer: an audition instead of a hand of cards. The highlighted class stands
## on the stage in its own kit and shows its attack (AuditionStage), its sheet beside it says what it does, and
## the lineup of logos below is what you move through. Choosing is for good, so it takes two steps: a number key
## or a click looks at a class; the same again, Enter / E / A or the SIGN button takes it.
## Cards come from Casting (Casting.cards, Promotion.cards).

const STAGE := Rect2(20, 52, 206, 208)
const SHEET := Rect2(232, 52, 388, 208)
const LINEUP := Rect2(20, 266, 600, 66)
const TILE_MAX := 116.0
const GOOD := Color(0.5, 0.95, 0.6)
const TRAIT_MAX := 7.0
## Room for the kit column, and how many characters a line of it holds, both at size 7.
const KIT_HEIGHT := 122
const KIT_LINE_CHARS := 64.0

## Classes the career hasn't opened yet: shown in the lineup as silhouettes, never pickable.
var locked: Array = []
## The weapon look in the performer's hand; "" shows each class's starting weapon.
var weapon := ""
var _stage: AuditionStage
var _sheet: PanelContainer
var _lineup: HBoxContainer


func _build_frame() -> void:
	var shade := ColorRect.new()
	# Alone the game is paused: nothing behind is worth reading. In co-op the others are still playing.
	shade.color = Color(0.02, 0.025, 0.06, 1.0 if PlayerRegistry.count() <= 1 else 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_preset(Control.PRESET_CENTER)
	root.offset_left = -320.0
	root.offset_right = 320.0
	root.offset_top = -180.0
	root.offset_bottom = 180.0

	var who := "PICK ONE"
	if PlayerRegistry.count() > 1 and is_instance_valid(player):
		who = "CONTESTANT %d" % (player.player_index + 1)
	var head := Broadcast.chyron(title.to_upper(), who, Broadcast.ORANGE, 22)
	head.position = Vector2(20, 12)
	root.add_child(head)
	var left := 20.0 + head.get_combined_minimum_size().x + 12.0
	_sub_label = Broadcast.wrapped(subtitle, 7, Color(0.86, 0.9, 1.0), 620.0 - left)
	_sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sub_label.position = Vector2(left, 12)
	_sub_label.size = Vector2(620.0 - left, 32)
	root.add_child(_sub_label)

	_stage = AuditionStage.new().setup(player.build, player.color)
	_stage.position = STAGE.position
	_stage.size = STAGE.size
	root.add_child(_stage)
	_sheet = PanelContainer.new()
	_sheet.position = SHEET.position
	_sheet.custom_minimum_size = SHEET.size
	root.add_child(_sheet)
	_lineup = HBoxContainer.new()
	_lineup.alignment = BoxContainer.ALIGNMENT_CENTER
	_lineup.add_theme_constant_override("separation", CARD_GAP)
	_lineup.position = LINEUP.position
	_lineup.size = LINEUP.size
	root.add_child(_lineup)
	_hint_label = Broadcast.label("", 7, Broadcast.PALE, &"body", HORIZONTAL_ALIGNMENT_CENTER)
	_hint_label.position = Vector2(20, 337)
	_hint_label.size = Vector2(600, 12)
	root.add_child(_hint_label)


func _build_cards() -> void:
	UiUtil.clear(_lineup)
	_panels.clear()
	_grid.clear()
	_index = clampi(_index, 0, maxi(0, cards.size() - 1))
	var width := minf(TILE_MAX, card_width(TILE_MAX, cards.size() + locked.size()))
	for i in cards.size():
		var tile := _tile(cards[i].logo, str(cards[i].title), str(i + 1), width)
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		tile.gui_input.connect(_on_card_input.bind(i))
		_lineup.add_child(tile)
		_panels.append(tile)
		_grid.append(Vector2i(0, i))
	for c: ClassDefinition in locked:
		var tile := _tile(c.id, "Locked", "", width)
		tile.add_theme_stylebox_override("panel", _tile_style(Color(0.4, 0.42, 0.5), false))
		tile.modulate = Color(0.32, 0.34, 0.42)
		_lineup.add_child(tile)
	if uses_pad():
		_hint_label.text = "D-pad: look   [A] Sign"
	else:
		_hint_label.text = "1-%d / A-D: look   [E / Enter] Sign" % mini(9, maxi(1, cards.size()))
	if not locked.is_empty():
		_hint_label.text += "   Locked classes: Accounts Payable, on The Lot"
	_refresh_highlight()


func _tile(logo: StringName, text: String, number: String, width: float) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(width, LINEUP.size.y)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(box)
	box.add_child(ClassLogo.create(logo, ClassArtMeta.SIZE))
	var caption := Broadcast.label(text.to_upper(), 10, Color.WHITE, &"head", HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(caption)
	if number != "":
		var num := Broadcast.label(number, 10, Broadcast.PALE, &"head")
		num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		tile.add_child(num)
	return tile


func _tile_style(accent: Color, selected: bool) -> StyleBoxFlat:
	var s := Broadcast.card_style(accent, selected)
	s.set_content_margin_all(2)
	s.content_margin_left = 5
	s.content_margin_right = 5
	if selected:
		s.bg_color = accent.lerp(Broadcast.NAVY, 0.7)
	return s


func _refresh_highlight() -> void:
	if cards.is_empty():
		return
	for i in _panels.size():
		_panels[i].add_theme_stylebox_override("panel", _tile_style(cards[i].color, i == _index))
	var card: Dictionary = cards[_index]
	_stage.show_class(GameContent.get_class_def(card.class_id), card.logo, weapon)
	_fill_sheet(card)


## A number key or a click: the first looks, the second (on the class you're looking at) signs.
func _pick(index: int) -> void:
	if index == _index:
		_choose(index)
		return
	_index = index
	AudioDirector.sfx(&"ui_move")
	_refresh_highlight()


# --- The sheet ---

func _fill_sheet(card: Dictionary) -> void:
	UiUtil.clear(_sheet)
	var accent: Color = card.color
	var ink := accent.lightened(0.35 if accent.get_luminance() > 0.35 else 0.6)
	var style := Broadcast.box(Color(0.04, 0.06, 0.15, 0.97), Vector4(10, 6, 10, 6))
	style.border_color = accent
	style.border_width_top = 2
	_sheet.add_theme_stylebox_override("panel", style)
	var width := SHEET.size.x - 20.0
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 3)
	_sheet.add_child(page)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	page.add_child(head)
	head.add_child(Broadcast.label(str(card.title).to_upper(), _headline(24), Color.WHITE, &"head"))
	if str(card.tag) != "":
		var tag := Broadcast.slab(str(card.tag).to_upper(), 10, accent, Broadcast.INK if accent.get_luminance() > 0.3 else Color.WHITE,
			-0.2, Vector4(8, 2, 8, 0))
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(tag)
	var pitch := Broadcast.wrapped(str(card.pitch), 7, Color(0.86, 0.9, 1.0), width)
	pitch.max_lines_visible = 2
	pitch.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	page.add_child(pitch)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)
	var side_width := 116.0
	var kit := VBoxContainer.new()
	kit.add_theme_constant_override("separation", 0 if _big_text() else 3)
	kit.custom_minimum_size.x = width - side_width - 12.0
	columns.add_child(kit)
	var rows: Array = card.kit
	var text_size := _kit_text_size(rows)
	for row: Dictionary in rows:
		kit.add_child(_kit_row(row, ink, width - side_width - 12.0, text_size))
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = side_width
	side.add_theme_constant_override("separation", 1)
	columns.add_child(side)
	if not (card.traits as Array).is_empty():
		side.add_child(Broadcast.label("BY LEVEL %d" % Casting.TRAIT_LEVEL, 9, ink, &"head"))
		for t: Dictionary in card.traits:
			side.add_child(_trait_row(t, accent, side_width))
	for line: String in card.good:
		side.add_child(Broadcast.wrapped(line, 8, GOOD, side_width, &"bold"))
	for line: String in card.bad:
		side.add_child(Broadcast.wrapped(line, 8, WARNING, side_width, &"bold"))
	if str(card.fine) != "" and not _big_text():
		side.add_child(Broadcast.wrapped(str(card.fine), 7, Broadcast.PALE, side_width))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	page.add_child(foot)
	if not (card.paths as Array).is_empty():
		var lead := Broadcast.label("PROMOTES TO", 9, ink, &"head")
		lead.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		foot.add_child(lead)
		for id: StringName in card.paths:
			foot.add_child(ClassLogo.create(id, 24))
			var sub := Broadcast.label(GameContent.get_class_def(id).display_name, 6, Broadcast.PALE)
			sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sub.visible = not _big_text()
			foot.add_child(sub)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(gap)
	foot.add_child(_sign_button())


## A large text setting: the sheet keeps the facts and leaves out the chatter.
static func _big_text() -> bool:
	return Settings.text_scale() >= 1.3


## A size for the sheet's headline and button, which are big enough already: the text setting doesn't grow them.
static func _headline(points: int) -> int:
	return roundi(points / maxf(1.0, Settings.text_scale()))


## The biggest size the kit's sentences fit the sheet at; 0 leaves them out (a long kit, or a big text setting).
static func _kit_text_size(rows: Array) -> int:
	if rows.size() > 4 or _big_text():
		return 0
	var lines := 0
	for row: Dictionary in rows:
		var skill := GameContent.skill(row.skill)
		if skill:
			lines += mini(2, ceili(Casting.first_sentence(skill.description).length() / KIT_LINE_CHARS))
	return 7 if rows.size() * 14 + lines * 13 <= KIT_HEIGHT else 6


## One line of the kit: what it's for, its icon and name, and its opening sentence (text_size 0: no room).
func _kit_row(row: Dictionary, ink: Color, width: float, text_size: int) -> Control:
	var skill := GameContent.skill(row.skill)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 5)
	if skill == null:
		return line
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(16, 14)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void: CardArt.draw(icon, str(row.icon), 8, 8, 12, ink))
	line.add_child(icon)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", -1)
	line.add_child(text)
	var names := HBoxContainer.new()
	names.add_theme_constant_override("separation", 6)
	text.add_child(names)
	names.add_child(Broadcast.label(skill.display_name, 7, Color.WHITE, &"bold"))
	names.add_child(Broadcast.label(str(row.label), 8, ink, &"head"))
	if text_size > 0:
		var about := Broadcast.wrapped(Casting.first_sentence(skill.description), text_size, Broadcast.PALE, width - 21.0)
		# The player's text size setting: bigger text, fewer lines of it.
		about.max_lines_visible = 2 if Settings.text_scale() < 1.15 else 1
		about.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		text.add_child(about)
	return line


func _trait_row(t: Dictionary, accent: Color, width: float) -> Control:
	var value := int(t.value)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	var caption := Broadcast.label(str(t.label), 6, Color.WHITE if value > 0 else Color(Broadcast.PALE, 0.5))
	caption.custom_minimum_size.x = 42
	line.add_child(caption)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(width - 66.0, 5)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void:
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(1, 1, 1, 0.08))
		bar.draw_rect(Rect2(0, 0, roundf(bar.size.x * minf(value / TRAIT_MAX, 1.0)), bar.size.y), accent))
	line.add_child(bar)
	line.add_child(Broadcast.label("+%d" % value if value > 0 else "-", 6, Color.WHITE if value > 0 else Color(Broadcast.PALE, 0.5), &"bold"))
	return line


func _sign_button() -> Button:
	var b := Button.new()
	b.text = ("[A]  " if uses_pad() else "[E]  ") + "SIGN"
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", Broadcast.font(&"head"))
	b.add_theme_font_size_override("font_size", UiUtil.font_size(_headline(12)))
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, Broadcast.box(Broadcast.ORANGE if state == "normal" else Broadcast.ORANGE.lightened(0.25),
			Vector4(12, 3, 12, 1)))
		b.add_theme_color_override("font_color" if state == "normal" else "font_%s_color" % state, Broadcast.INK)
	b.pressed.connect(func() -> void: _choose(_index))
	return b
