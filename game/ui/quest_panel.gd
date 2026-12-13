class_name QuestPanel
extends VBoxContainer
## The floor's quest as a checklist on the HUD (top right, under a second player's panel): the chapter's
## steps (QuestTracker), ticked as they're done, with the step to do next lit. Hidden on floors without a
## quest. "EXIT LOCKED" until the main steps are done.

const WIDTH := 150.0
const GOLD := Color(1.0, 0.86, 0.45)
const OPEN := Color(1.0, 0.96, 0.85)
const DONE := Color(0.55, 0.8, 0.55)
const LOCKED := Color(0.55, 0.55, 0.6)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 0)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_right = -6
	offset_top = PlayerPanel.PANEL_SIZE.y + 12.0
	custom_minimum_size = Vector2(WIDTH, 0)
	EventBus.quest_step.connect(func(_d: int, _id: String, _l: String) -> void: refresh())
	refresh.call_deferred()


func refresh() -> void:
	UiUtil.clear(self)
	var quest := QuestTracker.of(get_tree()) if is_inside_tree() else null
	visible = quest != null and not quest.log.is_empty()
	if not visible:
		return
	var next := str(quest.log.next_main().get("id", ""))
	add_child(_line("QUEST" if not quest.log.main_done() else "QUEST  -  EXIT OPEN", 8, GOLD))
	for row in quest.log.rows():
		var state: StringName = row.state
		var mark := "[x]" if state == &"done" else "[ ]"
		var text := "%s %s%s" % [mark, row.label, "" if row.main else " (optional)"]
		var color := DONE if state == &"done" else (OPEN if state == &"open" else LOCKED)
		var label := _line(text, 7, color)
		if str(row.id) == next:
			label.add_theme_color_override("font_color", GOLD)
		add_child(label)


func _line(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH
	label.add_theme_font_size_override("font_size", UiUtil.font_size(font_size))
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
