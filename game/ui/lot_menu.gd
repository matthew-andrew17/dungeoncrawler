class_name LotMenu
extends CanvasLayer
## One window for every vendor in The Lot and the Guild Hall coach (M5; redesigned after the 2026-12-23
## playtest: "vendors are unclear and interface is poorly designed"). Top: the vendor's emblem, name, what
## they're for and your purse. Then tabs (what they sell, their staff), the list on the left with prices in
## a column, a card on the right for the row you're on (what it is, what you get, what it needs, what the
## button does), and whoever runs the place at the bottom, who also answers when you buy something.
## The rows come from providers so the window rebuilds after every purchase, keeping its place. Pauses the game.
##
## Rows (dictionaries):
##   text      the row's full text (press_row finds it by prefix)
##   name      what the list shows (default: text); value: shown between arrows on a row with a `step`
##   icon      a LotIcon spec; price + currency ("R" / "$"); tag + tag_color instead of a price
##   color     the row's accent; primary: true for the row the window is about (Start the season)
##   title, kicker, gives, detail, needs [[text, met]], art (a bigger picture)   the card on the right
##   blocker   why it can't be pressed ("" = it can); action: Callable -> String (the vendor's answer)
##   verb      what pressing does ("Buy"); step: Callable(dir: int) -> String (left / right cycle it)
## or a section heading {header: text, color?} (not selectable).
## Mouse, keyboard (W/S, A/D, Q/E tabs, Enter, Esc) and gamepad (D-pad, LB/RB tabs, A, B / START leave).

signal changed

const WIDTH := 604.0
const LIST_WIDTH := 344.0
const CARD_WIDTH := WIDTH - LIST_WIDTH - 6.0
const BODY_HEIGHT := 196.0
const ROW_WIDTH := LIST_WIDTH - 12.0
const FOOT_HEIGHT := 38.0

var title := ""
var blurb := ""
var accent := Color(0.5, 1.0, 0.65)
var rows_fn: Callable
## Returns the purse: [[value, caption], ...], or a plain String.
var header_fn: Callable
## Optional, read on every rebuild: {purpose, icon, badge, badge_color, blurb, speaker (a CastPortrait entry)}.
var info_fn: Callable
## Optional pages: [{id, label (String or Callable -> String), rows: Callable}].
var tabs: Array = []
var tab := ""
var _rows: VBoxContainer
var _list: ScrollContainer
var _card: VBoxContainer
var _header: HBoxContainer
var _tab_bar: HBoxContainer
var _foot: HBoxContainer
var _hint: Label
var _status := ""
var _stick_held := false
## Tab id -> the row last focused there.
var _places := {}
## The Lot's booths spend Residuals, so every purchase saves the profile; in-run menus (Guild Hall) don't.
var saves_profile := true

## Co-op (M7): the contestant who opened it (null: anyone); other players' pads and keys can't steer it.
var owner_input: PlayerInput = null


func setup(p_title: String, p_blurb: String, p_accent: Color, p_rows: Callable, p_header: Callable) -> LotMenu:
	title = p_title
	blurb = p_blurb
	accent = p_accent
	rows_fn = p_rows
	header_fn = p_header
	return self


func with_info(p_info: Callable) -> LotMenu:
	info_fn = p_info
	return self


func with_tabs(p_tabs: Array, active: String = "") -> LotMenu:
	tabs = p_tabs
	tab = active if active != "" else str(p_tabs[0].id)
	return self


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_prompt")
	add_to_group("fullscreen_menu")
	get_tree().paused = true
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.02, 0.03, 0.82)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var panel := PanelContainer.new()
	panel.theme = Term.theme()
	panel.add_theme_stylebox_override("panel", Term.panel(7, 0.97))
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.custom_minimum_size.x = WIDTH
	panel.add_child(box)
	_header = HBoxContainer.new()
	_header.add_theme_constant_override("separation", 8)
	_header.custom_minimum_size = Vector2(WIDTH, 32)
	box.add_child(_header)
	var rule := ColorRect.new()
	rule.color = Color(accent, 0.8)
	rule.custom_minimum_size = Vector2(WIDTH, 1)
	box.add_child(rule)
	_tab_bar = HBoxContainer.new()
	_tab_bar.add_theme_constant_override("separation", 2)
	_tab_bar.visible = not tabs.is_empty()
	box.add_child(_tab_bar)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	box.add_child(body)
	_list = ShopChrome.list_box(LIST_WIDTH, BODY_HEIGHT + (0.0 if not tabs.is_empty() else 20.0))
	body.add_child(_list)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	_list.add_child(_rows)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Term.inset(6.0))
	card.custom_minimum_size.x = CARD_WIDTH
	body.add_child(card)
	_card = VBoxContainer.new()
	_card.add_theme_constant_override("separation", 4)
	card.add_child(_card)
	_foot = HBoxContainer.new()
	_foot.add_theme_constant_override("separation", 6)
	_foot.custom_minimum_size = Vector2(WIDTH, FOOT_HEIGHT)
	box.add_child(_foot)
	_hint = _label("", 7, Term.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_hint)
	panel.add_child(Term.scanlines())
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	rebuild(0)


func _process(delta: float) -> void:
	UiUtil.stick_scroll(self, _list, delta)


func _hint_text(steps: bool) -> String:
	if Keybinds.pad_prompts():
		return "D-pad: move    A: choose    %sB: leave" % ("LB / RB: tabs    " if tabs.size() > 1 else "")
	return "W / S: move    %sEnter: choose    %sEsc: leave" % ["A / D: change < >    " if steps else "",
		"Q / E: tabs    " if tabs.size() > 1 else ""]


func _info() -> Dictionary:
	return info_fn.call() if info_fn.is_valid() else {}


func _provider() -> Callable:
	for t: Dictionary in tabs:
		if str(t.id) == tab:
			return t.rows
	return rows_fn


## Rebuilds the window and focuses row `focus_index` (clamped).
func rebuild(focus_index: int = -1) -> void:
	var info := _info()
	_build_header(info)
	_build_tabs()
	_build_foot(info)
	UiUtil.clear(_rows)
	var list: Array = _provider().call()
	_hint.text = _hint_text(list.any(func(row: Dictionary) -> bool: return row.has("step")))
	for i in list.size():
		var row: Dictionary = list[i]
		if row.has("header"):
			var heading := _label(str(row.header), 8, row.get("color", accent))
			heading.custom_minimum_size = Vector2(ROW_WIDTH, 14)
			heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			_rows.add_child(heading)
			continue
		var b := LotRow.new().setup(row, accent, ROW_WIDTH)
		b.focus_entered.connect(_show_card.bind(b))
		b.pressed.connect(_press.bind(i))
		_rows.add_child(b)
	UiUtil.clear(_card)
	if focus_index >= 0 and _rows.get_child_count() > 0:
		var target := _button_near(clampi(focus_index, 0, _rows.get_child_count() - 1))
		if target:
			_show_card(target as LotRow)
			UiUtil.focus_later(target)


func _build_header(info: Dictionary) -> void:
	UiUtil.clear(_header)
	var icon: Variant = info.get("icon", null)
	if icon != null:
		var frame := PanelContainer.new()
		var plate := Term.inset(2.0)
		plate.bg_color = Color(accent, 0.16)
		plate.border_color = accent
		frame.add_theme_stylebox_override("panel", plate)
		frame.add_child(LotIcon.create(icon, Vector2(32, 32), accent))
		frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_header.add_child(frame)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -2)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_child(names)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	names.add_child(line)
	line.add_child(Broadcast.label(title.to_upper(), 18, accent, &"head"))
	if str(info.get("badge", "")) != "":
		var ink: Color = info.get("badge_color", Term.MID)
		var badge := _slab(str(info.badge).to_upper(), 7, ink)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(badge)
	if str(info.get("purpose", "")) != "":
		names.add_child(_label(str(info.purpose), 8, Term.TEXT))
	var purse: Variant = header_fn.call() if header_fn.is_valid() else ""
	if purse is String:
		_header.add_child(_label(str(purse), 9, Term.AMBER, HORIZONTAL_ALIGNMENT_RIGHT))
		return
	for pair: Array in purse:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", -3)
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_child(_label(str(pair[0]), 11, Term.AMBER, HORIZONTAL_ALIGNMENT_RIGHT))
		cell.add_child(_label(str(pair[1]), 7, Term.MID, HORIZONTAL_ALIGNMENT_RIGHT))
		_header.add_child(cell)


func _build_tabs() -> void:
	UiUtil.clear(_tab_bar)
	for t: Dictionary in tabs:
		var id := str(t.id)
		var text := str((t.label as Callable).call()) if t.label is Callable else str(t.label)
		var b := ShopChrome.make_tab_button(text.to_upper(), id == tab, accent)
		b.pressed.connect(open_tab.bind(id))
		_tab_bar.add_child(b)


## Whoever runs the place: their face and either their line or the answer to what you just did.
func _build_foot(info: Dictionary) -> void:
	UiUtil.clear(_foot)
	var speaker: Dictionary = info.get("speaker", {})
	if not speaker.is_empty():
		_foot.add_child(CastPortrait.create(speaker, Vector2(32, FOOT_HEIGHT), accent))
	var said := _label(_status if _status != "" else str(info.get("blurb", blurb)), 8, Term.AMBER if _status != "" else Term.TEXT)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.max_lines_visible = 2
	said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.size_flags_vertical = Control.SIZE_FILL
	said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_foot.add_child(said)


func _say(text: String) -> void:
	_status = text
	_build_foot(_info())


## The card for a row: picture and name, what you get, the description, what it needs, what the button does.
func _show_card(b: LotRow) -> void:
	_places[tab] = b.get_index()
	UiUtil.clear(_card)
	var row := b.row
	var inner := CARD_WIDTH - 14.0
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	_card.add_child(head)
	var picture: Variant = row.get("art", row.get("icon", null))
	if picture != null:
		var is_person: bool = picture is Dictionary and (picture as Dictionary).has("member")
		head.add_child(LotIcon.create(picture, Vector2(40, 48) if is_person else Vector2(32, 32), b.accent))
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(names)
	var heading := _label(str(row.get("title", row.get("value", row.get("name", b.caption)))), 10, b.accent)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.max_lines_visible = 2
	names.add_child(heading)
	if str(row.get("kicker", "")) != "":
		var kicker := _label(str(row.kicker), 7, Term.MID)
		kicker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		names.add_child(kicker)
	var scroll := ShopChrome.list_box(inner, 20.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = false
	scroll.add_to_group(UiUtil.STICK_SCROLL_GROUP)
	_card.add_child(scroll)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 5)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(text)
	if str(row.get("gives", "")) != "":
		text.add_child(_wrapped(str(row.gives), 8, Term.GREEN))
	if str(row.get("detail", "")) != "":
		text.add_child(_wrapped(str(row.detail), 7, Color(0.85, 0.85, 0.9)))
	for need: Array in row.get("needs", []):
		text.add_child(_wrapped("%s %s" % ["[x]" if need[1] else "[ ]", need[0]], 7, Term.GREEN if need[1] else Term.AMBER))
	var act := _action_text(row)
	if act.text != "":
		var bar := _slab(str(act.text), 8, act.color)
		var words := bar.get_child(0) as Label
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size.x = inner - 12.0
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_card.add_child(bar)


## What pressing the row does, or why it won't: {text, color}.
func _action_text(row: Dictionary) -> Dictionary:
	var pad := Keybinds.pad_prompts()
	if row.has("step"):
		return {"text": "%s  Change" % ("D-pad left / right" if pad else "A / D"), "color": accent}
	if not row.has("action"):
		return {"text": "", "color": Term.MID}
	var blocker := str(row.get("blocker", ""))
	if blocker != "":
		return {"text": blocker, "color": Term.GREEN if bool(row.get("done", false)) else Term.RED}
	var cost := "  %s%d" % [row.get("currency", "R"), int(row.price)] if int(row.get("price", 0)) > 0 else ""
	return {"text": "[%s]  %s%s" % ["A" if pad else "Enter", row.get("verb", "Choose"), cost], "color": Term.GREEN}


## A word on a tinted plate (the state badge, the card's button line).
func _slab(text: String, font_size: int, color: Color) -> PanelContainer:
	var plate := PanelContainer.new()
	var s := Broadcast.box(Color(color, 0.2), Vector4(5, 1, 5, 1))
	s.border_color = Color(color, 0.7)
	s.set_border_width_all(1)
	plate.add_theme_stylebox_override("panel", s)
	plate.add_child(_label(text, font_size, color))
	return plate


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var l := _label(text, font_size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = CARD_WIDTH - 26.0
	return l


## Switches page, back to the row you were last on there.
func open_tab(id: String) -> void:
	if id == tab or not tabs.any(func(t: Dictionary) -> bool: return str(t.id) == id):
		return
	tab = id
	_status = ""
	_list.scroll_vertical = 0
	rebuild(int(_places.get(id, 0)))


func _step_tab(dir: int) -> void:
	if tabs.size() < 2:
		return
	var at := 0
	for i in tabs.size():
		if str(tabs[i].id) == tab:
			at = i
	open_tab(str(tabs[wrapi(at + dir, 0, tabs.size())].id))


## The selectable row at index, or the next one after it (headings are skipped), or the last before it.
func _button_near(index: int) -> Button:
	for i in range(index, _rows.get_child_count()):
		if _rows.get_child(i) is Button:
			return _rows.get_child(i) as Button
	for i in range(index - 1, -1, -1):
		if _rows.get_child(i) is Button:
			return _rows.get_child(i) as Button
	return null


func _press(index: int) -> void:
	if index >= _rows.get_child_count() or not _rows.get_child(index) is LotRow:
		return
	var b := _rows.get_child(index) as LotRow
	if b.row.has("step"):
		step_row(index, b.click_dir)
		return
	var action: Callable = b.row.get("action", Callable())
	if not action.is_valid():
		return
	var blocker := str(b.row.get("blocker", ""))
	if blocker != "":
		_say(blocker)
		return
	var said := str(action.call())
	if not is_inside_tree():
		return
	_status = said
	if saves_profile and Profile.active:
		Profile.active.save()
	changed.emit()
	rebuild.call_deferred(index)


## Presses the first row whose text starts with text_prefix: on this page, else on whichever page has it.
func press_row(text_prefix: String) -> bool:
	var pages: Array = [tab]
	for t: Dictionary in tabs:
		if str(t.id) != tab:
			pages.append(str(t.id))
	var from := tab
	for id: String in pages:
		open_tab(id)
		for i in _rows.get_child_count():
			var b := _rows.get_child(i) as LotRow
			if b and b.caption.begins_with(text_prefix):
				_press(i)
				return true
	open_tab(from)
	return false


func status_text() -> String:
	return _status


## The current page's lines (rows and headings), top to bottom.
func row_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for b in _rows.get_children():
		out.append((b as LotRow).caption if b is LotRow else str(b.get("text")))
	return out


## Left / right on a row with a `step` (Show, Species) cycles it; Q / E and the shoulder buttons turn the
## page. Runs in _input because the GUI's own focus navigation would otherwise eat ui_left / ui_right.
func _input(event: InputEvent) -> void:
	if MenuOwner.swallow_foreign_input(self, owner_input, event):
		return
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var motion := event as InputEventJoypadMotion
	var turn := 0
	if key and key.pressed and not key.echo:
		turn = {KEY_Q: -1, KEY_E: 1}.get(key.keycode, 0)
	elif pad and pad.pressed:
		turn = {JOY_BUTTON_LEFT_SHOULDER: -1, JOY_BUTTON_RIGHT_SHOULDER: 1}.get(pad.button_index, 0)
	if turn != 0:
		get_viewport().set_input_as_handled()
		_step_tab(turn)
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus == null or focus.get_parent() != _rows:
		return
	var dir := 0
	if key and key.pressed:
		dir = {KEY_A: -1, KEY_LEFT: -1, KEY_D: 1, KEY_RIGHT: 1}.get(key.keycode, 0)
	elif pad and pad.pressed:
		dir = {JOY_BUTTON_DPAD_LEFT: -1, JOY_BUTTON_DPAD_RIGHT: 1}.get(pad.button_index, 0)
	elif motion and motion.axis == JOY_AXIS_LEFT_X:
		# The list is vertical, so the stick's x axis is ours: one step per push past the threshold.
		get_viewport().set_input_as_handled()
		var held := absf(motion.axis_value) > 0.6
		if held and not _stick_held:
			dir = 1 if motion.axis_value > 0.0 else -1
		_stick_held = held
	if dir == 0:
		return
	get_viewport().set_input_as_handled()
	step_row(focus.get_index(), dir)


## Cycles row `index` by `dir` (-1 / +1) when it has a `step` callable; false otherwise.
func step_row(index: int, dir: int) -> bool:
	if index < 0 or index >= _rows.get_child_count() or not _rows.get_child(index) is LotRow:
		return false
	var step: Callable = (_rows.get_child(index) as LotRow).row.get("step", Callable())
	if not step.is_valid():
		return false
	_status = str(step.call(dir))
	changed.emit()
	rebuild.call_deferred(index)
	return true


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var action := ""
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_W: action = "up"
			KEY_S: action = "down"
			KEY_ESCAPE, KEY_TAB: action = "close"
	elif pad and pad.pressed:
		match pad.button_index:
			JOY_BUTTON_B, JOY_BUTTON_START: action = "close"
	if action == "":
		return
	get_viewport().set_input_as_handled()
	var focus := get_viewport().gui_get_focus_owner()
	match action:
		"up":
			if focus and focus.find_prev_valid_focus():
				focus.find_prev_valid_focus().grab_focus()
		"down":
			if focus and focus.find_next_valid_focus():
				focus.find_next_valid_focus().grab_focus()
		"close":
			close()


func close() -> void:
	PlayerInput.block_mouse_until_release()
	get_tree().paused = false
	queue_free()


func _label(text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", Term.size(font_size))
	label.add_theme_color_override("font_color", Term.tint(color))
	return label
