class_name StoryDialogue
extends CanvasLayer
## The storyline's dialogue box (Broadcast Moments): each floor's plot beat, the story item reaction and
## the finale stop the action and play as a short exchange. The speaker pops up (CastPortrait) with their
## name and a speech bubble; the host (the show-runner) stands on the left, everyone else on the right.
## Text types out; Enter / Space / A / a click finishes the line, then moves on; Esc / B skips the rest.
## Pauses the game. Lines come from StoryBook (floor_dialogue, found_dialogue, finale_lines) through
## EventBus.story_dialogue; main.gd opens one only when `enabled` (a person is playing, or --dialogue), so
## bots and smoke runs get the ON AIR banner instead and never stall.

## Set by main.gd for each floor: true when the story plays as pop-up dialogue.
static var enabled := false

const MIN_AGE := 0.4
## A line can't be skipped this soon after it appears (a held button won't flush the whole exchange).
const LINE_GAP := 0.2
const CHARS_PER_SECOND := 55.0
const PORTRAIT := Vector2(84, 98)
const BUBBLE_WIDTH := 440.0
const PAPER := Color(0.97, 0.96, 0.92)
const INK := Color(0.08, 0.08, 0.13)

var story: StoryBook
var accent := Broadcast.ORANGE
var heading := ""
var goal := ""
## [{speaker, text}] still to play, the current one first.
var lines: Array[Dictionary] = []
var index := 0
var _age := 0.0
var _line_age := 0.0
var _shown := 0.0
var _closing := false
var _row: HBoxContainer
var _text: Label
var _hint: Label
var _root: Control
## The story item held up while the lines about it play (a line's "item"), and which one it is.
var _doc: PanelContainer
## The heading and the goal; they make way while something is being shown.
var _top: Control
var _doc_key := ""


func setup(p_story: StoryBook, p_lines: Array, p_heading: String = "", p_goal: String = "", p_accent: Color = Broadcast.ORANGE) -> StoryDialogue:
	story = p_story
	heading = p_heading
	goal = p_goal
	accent = p_accent
	add_lines(p_lines)
	return self


## Queues more lines behind the current exchange (a second beat while this one is up).
func add_lines(more: Array) -> void:
	for l: Variant in more:
		if l is Dictionary and str((l as Dictionary).get("text", "")) != "":
			lines.append(l)
	if _hint:
		_update_hint()


func _ready() -> void:
	layer = 41
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_prompt")
	add_to_group("story_dialogue")
	get_tree().paused = true
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.05, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			advance())
	add_child(dim)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_root = root

	if heading != "" or goal != "":
		var top := VBoxContainer.new()
		top.add_theme_constant_override("separation", 2)
		top.position = Vector2(12, 74)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(top)
		_top = top
		var head_row := HBoxContainer.new()
		head_row.add_theme_constant_override("separation", 4)
		top.add_child(head_row)
		# The campaign isn't on air: no LIVE bug over its scenes.
		if CampaignState.current == null:
			head_row.add_child(Broadcast.live_bug())
		if heading != "":
			head_row.add_child(Broadcast.slab(heading.to_upper(), 14, accent, Color.WHITE, 0.0, Vector4(6, 1, 8, 0)))
		if goal != "":
			var goal_box := PanelContainer.new()
			goal_box.add_theme_stylebox_override("panel", Broadcast.box(Color(Broadcast.NAVY, 0.9), Vector4(6, 3, 6, 4)))
			goal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top.add_child(goal_box)
			var goal_row := HBoxContainer.new()
			goal_row.add_theme_constant_override("separation", 6)
			goal_box.add_child(goal_row)
			goal_row.add_child(Broadcast.label("GOAL", 12, accent, &"head"))
			goal_row.add_child(Broadcast.wrapped(goal, 8, Color.WHITE, 360))

	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 0)
	_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_row.offset_left = 12
	_row.offset_right = -12
	# The hint line under the bubble grows with the text size.
	var hint_height := maxf(18.0, 6.0 + UiUtil.font_size(8) * 1.4)
	_row.offset_top = -PORTRAIT.y - 8 - hint_height
	_row.offset_bottom = -4 - hint_height
	_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_row)

	_hint = Broadcast.label("", 8, Broadcast.ORANGE, &"bold", HORIZONTAL_ALIGNMENT_RIGHT)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -hint_height
	_hint.offset_bottom = -4
	_hint.offset_right = -14
	root.add_child(_hint)
	_show_line()


## The line now on screen ({speaker, text}).
func current() -> Dictionary:
	return lines[index] if index < lines.size() else {}


## Who is speaking now (their cast entry).
func current_speaker() -> Dictionary:
	return story.speaker(str(current().get("speaker", ""))) if story else {}


## The document or quest item (QuestItemCard; it has no text to read) an exchange is about, above the speech row (Steam Deck playtest: the item
## card used to sit in the HUD behind the dialogue's dimmer).
func _show_item(item: Variant) -> void:
	var key := ""
	if item is Dictionary and str((item as Dictionary).get("title", "")) != "":
		key = "%s|%s" % [item.get("chapter", ""), item.title]
	if key == _doc_key:
		return
	_doc_key = key
	if is_instance_valid(_doc):
		_doc.queue_free()
	_doc = null
	if key == "" or _root == null:
		return
	if not item.has("text"):
		var card := QuestItemCard.new().setup(item)
		card.stays = true
		card.position = Vector2(320.0 - QuestItemCard.WIDTH * 0.5, 34.0)
		card.add_to_group("story_dialogue_items")
		_doc = card
		_root.add_child(card)
		return
	var doc := StoryDocument.new().setup(item, str(item.get("chapter", "")), "FOUND")
	doc.stays = true
	_doc = doc
	_doc.remove_from_group("story_documents")
	_doc.add_to_group("story_dialogue_items")
	_doc.position = Vector2(320.0 - StoryDocument.WIDTH * 0.5, 34.0)
	_root.add_child(_doc)


## What is being shown keeps to the space above the speech: a long letter in large text covered the speaker's name.
func _fit_item() -> void:
	var shown := is_instance_valid(_doc) and not _doc.is_queued_for_deletion()
	if _top:
		_top.visible = not shown
	if not shown or _doc.size.y <= 0.0:
		return
	var room := _row.position.y - 4.0
	var top := clampf(room - _doc.size.y, 4.0, 34.0)
	var fit := clampf((room - top) / _doc.size.y, 0.5, 1.0)
	_doc.pivot_offset = Vector2(_doc.size.x * 0.5, 0.0)  # it slides in along x by itself
	_doc.scale = Vector2(fit, fit)
	_doc.position.y = top


## The item card on screen now ({} = none).
func item_title() -> String:
	return _doc_key.get_slice("|", 1) if _doc_key != "" else ""


func is_typing() -> bool:
	return _text != null and _text.visible_characters >= 0 and _text.visible_characters < _text.get_total_character_count()


func _show_line() -> void:
	UiUtil.clear(_row)
	var line := current()
	_show_item(line.get("item", {}))
	var who := current_speaker()
	if who.is_empty():
		who = {"name": str(line.get("speaker", "")), "look": "system_ai"}
	# A line can show the speaker differently (Edmund, unmasked, has the Intern's face).
	if str(line.get("look", "")) != "":
		who = who.duplicate()
		who.erase("sprite")
		who["look"] = str(line.look)
	# A retiree speaks in their own look: line.retiree is their Profile record (the barman, the regulars).
	if line.get("retiree") is Dictionary and not (line.retiree as Dictionary).is_empty():
		who = {"name": str(line.get("speaker", "")), "retiree": line.retiree}
	var named := str(who.get("name", ""))
	var on_left := story == null or named == story.host
	var portrait_box := PanelContainer.new()
	var frame := Broadcast.box(Color(0.02, 0.03, 0.08), Vector4(2, 2, 2, 2))
	frame.border_color = accent
	frame.set_border_width_all(2)
	portrait_box.add_theme_stylebox_override("panel", frame)
	portrait_box.size_flags_vertical = Control.SIZE_SHRINK_END
	portrait_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_box.add_child(CastPortrait.create(who, PORTRAIT, accent))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	col.size_flags_vertical = Control.SIZE_SHRINK_END
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 5)
	name_row.alignment = BoxContainer.ALIGNMENT_BEGIN if on_left else BoxContainer.ALIGNMENT_END
	col.add_child(name_row)
	var role := Broadcast.label(str(who.get("role", "")).to_upper(), 7, Color(1, 1, 1, 0.75), &"bold")
	var name_slab := Broadcast.slab(named.to_upper(), 16, accent, Color.WHITE, 0.0, Vector4(6, 1, 8, 0))
	if on_left:
		name_row.add_child(name_slab)
		name_row.add_child(role)
	else:
		name_row.add_child(role)
		name_row.add_child(name_slab)
	var bubble := PanelContainer.new()
	var paper := Broadcast.box(PAPER, Vector4(10, 6, 10, 8))
	paper.set_corner_radius_all(9)
	paper.border_color = INK
	paper.set_border_width_all(2)
	paper.shadow_color = Color(0, 0, 0, 0.45)
	paper.shadow_size = 3
	paper.shadow_offset = Vector2(2, 3)
	bubble.add_theme_stylebox_override("panel", paper)
	bubble.custom_minimum_size = Vector2(BUBBLE_WIDTH, 58)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bubble)
	_text = Broadcast.wrapped(str(line.get("text", "")), 11, INK, BUBBLE_WIDTH - 20, &"bold")
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_text.visible_characters = 0
	bubble.add_child(_text)
	var tail := _Tail.new()
	tail.left = on_left
	tail.custom_minimum_size = Vector2(16, 58)
	tail.size_flags_vertical = Control.SIZE_SHRINK_END
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on_left:
		for n: Control in [portrait_box, tail, col, spacer]:
			_row.add_child(n)
	else:
		for n: Control in [spacer, col, tail, portrait_box]:
			_row.add_child(n)
	# The speaker pops up.
	portrait_box.pivot_offset = PORTRAIT * Vector2(0.5, 1.0)
	portrait_box.scale = Vector2(0.85, 0.85)
	portrait_box.modulate.a = 0.0
	var tween := portrait_box.create_tween()
	tween.tween_property(portrait_box, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(portrait_box, "modulate:a", 1.0, 0.1)
	_shown = 0.0
	_line_age = 0.0
	_update_hint()


func _update_hint() -> void:
	var options := choice()
	if not options.is_empty():
		_hint.text = "%d/%d   %s %s   [X] / [2] %s" % [index + 1, lines.size(), _accept_label(),
			str(options[0].get("label", "")).to_upper(), str(options[1].get("label", "")).to_upper()]
		return
	var more := index < lines.size() - 1
	_hint.text = "%d/%d   %s %s   [B] / [Esc] SKIP" % [index + 1, lines.size(), _accept_label(), "NEXT" if more else "CONTINUE"]


## The current line's two options ([{key, label}]; the first is the default: Accept, Esc and B pick it),
## or [] for an ordinary line.
func choice() -> Array:
	var raw: Variant = current().get("choice", [])
	return raw if raw is Array and (raw as Array).size() == 2 else []


## Picks an option on a choice line (EventBus.story_choice) and moves on.
func choose(option: int) -> void:
	var options := choice()
	if options.is_empty() or _closing:
		return
	if is_typing():
		_text.visible_characters = -1
	EventBus.story_choice.emit(str(options[clampi(option, 0, 1)].get("key", "")))
	lines[index].erase("choice")
	index += 1
	if index >= lines.size():
		close()
	else:
		_show_line()


static func _accept_label() -> String:
	return "[A] / [Enter]"


func _process(delta: float) -> void:
	_age += delta
	_line_age += delta
	_fit_item()
	if _text and is_typing():
		_shown += delta * CHARS_PER_SECOND
		_text.visible_characters = mini(int(_shown), _text.get_total_character_count())


func _unhandled_input(event: InputEvent) -> void:
	if _age < MIN_AGE:
		return
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	if not choice().is_empty() and _line_age >= LINE_GAP:
		var second := (key and key.pressed and not key.echo and key.keycode in [KEY_2, KEY_KP_2, KEY_X]) \
			or (pad and pad.pressed and pad.button_index in [JOY_BUTTON_X, JOY_BUTTON_Y])
		var first := (key and key.pressed and not key.echo and key.keycode in [KEY_1, KEY_KP_1, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]) \
			or (pad and pad.pressed and pad.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_START])
		if second or first:
			get_viewport().set_input_as_handled()
			choose(1 if second else 0)
		return
	if key and key.pressed and not key.echo:
		if key.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close()
		elif key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			get_viewport().set_input_as_handled()
			advance()
	elif pad and pad.pressed:
		if pad.button_index == JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			close()
		elif pad.button_index in [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_START]:
			get_viewport().set_input_as_handled()
			advance()


## Finishes typing the line, or moves to the next one; after the last, closes.
func advance() -> void:
	if _closing or _age < MIN_AGE or _line_age < LINE_GAP:
		return
	if is_typing():
		_text.visible_characters = -1
		return
	index += 1
	if index >= lines.size():
		close()
	else:
		_show_line()


## Back to the action: unpauses (unless another modal is up) and goes away (once).
func close() -> void:
	if _closing:
		return
	_closing = true
	remove_from_group("modal_prompt")
	remove_from_group("story_dialogue")
	if get_tree().get_nodes_in_group("modal_prompt").is_empty():
		get_tree().paused = false
	queue_free()


## The speech bubble's tail, pointing at the speaker.
class _Tail extends Control:
	var left := true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y := size.y * 0.55
		var tip := Vector2(0.0 if left else size.x, y + 4)
		var base_x := size.x + 2.0 if left else -2.0
		var pts := PackedVector2Array([tip, Vector2(base_x, y - 8), Vector2(base_x, y + 6)])
		draw_colored_polygon(pts, StoryDialogue.PAPER)
		draw_line(tip, Vector2(base_x - (2.0 if left else -2.0), y - 8), StoryDialogue.INK, 2.0)
		draw_line(tip, Vector2(base_x - (2.0 if left else -2.0), y + 6), StoryDialogue.INK, 2.0)
