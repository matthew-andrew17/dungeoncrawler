class_name LoadoutPanel
extends VBoxContainer
## What the Gear (InventoryPanel) and Skills (SkillsPanel) tabs share, so both work the same way:
## tiles you move over with the d-pad, arrows or mouse, a detail card beside them that always describes
## the tile under the cursor, and action buttons that name the key for the device in use. A / Enter does
## the main thing, X the second one, B lets go. With a mouse: click picks, double-click or right-click
## does the obvious thing, and tiles can be dragged.

const DETAIL_LINE_SPACING := 0

## A line for the owner's status bar ("Sold for $12...").
signal status(text: String)
## Fired after anything changes; the owner refreshes its own labels.
signal changed

var player: PlayerCharacter
## Whose controls steer the menu (co-op; null = anyone's). Children hear _input before the menu does, so
## the panel has to check for itself.
var owner_input: PlayerInput = null
## Prompts name pad buttons (the setting, else whatever was touched last).
var _pad := false
## The press being handled came from the mouse, not from A / Enter.
var _by_mouse := false


func _enter_tree() -> void:
	_pad = Keybinds.pad_prompts_for(player.input if is_instance_valid(player) else null)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not is_instance_valid(player) \
			or not MenuOwner.accepts_input(get_tree(), owner_input, event):
		return
	_note_device(event)
	if _on_input(event):
		get_viewport().set_input_as_handled()


## A panel's own keys. True when the event was used up.
func _on_input(_event: InputEvent) -> bool:
	return false


## The device in use changed: redraw what names a button.
func _on_device_changed() -> void:
	pass


## Focus for keyboard / gamepad users arriving at the panel.
func focus_first() -> void:
	pass


func _note_device(event: InputEvent) -> void:
	var pad := _pad
	if event is InputEventMouseButton:
		_by_mouse = true
		pad = false
	elif event is InputEventKey:
		_by_mouse = false
		pad = false
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		_by_mouse = false
		pad = true
	if String(Settings.get_value("prompts")) == "auto" and pad != _pad:
		_pad = pad
		_on_device_changed()


func _has_focus_inside() -> bool:
	var focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return focus != null and is_ancestor_of(focus)


## A press of the second action: X on a pad or keyboard.
static func _is_second(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	var pad := event as InputEventJoypadButton
	if pad:
		return pad.button_index == JOY_BUTTON_X
	var key := event as InputEventKey
	return key != null and key.keycode == KEY_X


static func _is_back(event: InputEvent) -> bool:
	var pad := event as InputEventJoypadButton
	return pad != null and pad.pressed and pad.button_index == JOY_BUTTON_B


func _main_key() -> String:
	return "A" if _pad else "Enter"


## The card the details sit in, and the column to fill. The text scrolls (right stick) above a fixed row
## for the buttons, so nothing moves as the cursor does. Returns {card, body, scroll, actions}.
func _detail_card(card_size: Vector2, with_actions: bool) -> Dictionary:
	var card := PanelContainer.new()
	card.custom_minimum_size = card_size
	card.add_theme_stylebox_override("panel", Term.inset(5))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.add_to_group(UiUtil.STICK_SCROLL_GROUP)
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 1)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var actions: HBoxContainer = null
	if with_actions:
		actions = HBoxContainer.new()
		actions.add_theme_constant_override("separation", 4)
		actions.custom_minimum_size.y = 15.0
		column.add_child(actions)
	return {"card": card, "body": body, "scroll": scroll, "actions": actions}


## A card's heading: the picture on its plate, the name and the lines under it.
func _heading(picture: Callable, accent: Color, title: String, lines: Array[String], width: float) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	var plate := LoadoutTile.new()
	plate.focus_mode = Control.FOCUS_NONE
	plate.disabled = true
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.custom_minimum_size = Vector2(36, 36)
	plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	plate.accent = accent
	plate.picture = picture
	row.add_child(plate)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	row.add_child(box)
	box.add_child(detail_label(title, 8, accent, width - 42.0))
	for line in lines:
		box.add_child(detail_label(line, 6, Term.MID, width - 42.0))
	return row


## "Mana ........ 12" across the card.
func _fact(label: String, value: String, width: float, color: Color = Color.WHITE) -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size.x = width
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var name_label := _text(label, 7, Term.DIM)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(_text(value, 7, color))
	return row


static func _rule(width: float) -> Control:
	var rule := ColorRect.new()
	rule.color = Color(Term.CYAN, 0.2)
	rule.custom_minimum_size = Vector2(width, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


## A button in the card for the mouse; its label names the key that does the same. It never takes focus,
## so the d-pad only ever moves between tiles.
func _card_button(label: String, key: String, action: Callable, warn: bool = false) -> Button:
	var b := Button.new()
	b.text = "%s [%s]" % [label, key]
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", Term.size(7))
	var color := Term.RED if warn else Term.CYAN
	for state: String in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(color, 0.12) if state == "normal" else color
		style.border_color = Color(color, 0.6)
		style.set_border_width_all(1)
		style.set_content_margin_all(1)
		b.add_theme_stylebox_override(state, style)
	b.add_theme_color_override("font_color", color)
	for state: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, Term.BG)
	b.pressed.connect(action)
	return b


## Wrapped, tightly spaced detail text of a fixed width (the shop, Lot and Field Guide use it too).
static func detail_label(text: String, font_size: int, color: Color, width: float) -> Label:
	var label := _text(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = width
	label.add_theme_constant_override("line_spacing", DETAIL_LINE_SPACING)
	return label


static func _text(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", Term.size(font_size))
	label.add_theme_color_override("font_color", Term.tint(color))
	return label


## What follows the mouse while a tile is dragged.
func _drag_picture(picture: Callable, accent: Color) -> Control:
	var holder := Control.new()
	var tile := LoadoutTile.new()
	tile.accent = accent
	tile.picture = picture
	tile.size = Vector2(36, 36)
	tile.position = -tile.size * 0.5
	tile.modulate.a = 0.85
	holder.add_child(tile)
	return holder
