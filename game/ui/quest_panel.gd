class_name QuestPanel
extends VBoxContainer
## The floor's quest as a checklist on the HUD (top right, under a second player's panel): the chapter's
## steps (QuestTracker), ticked as they're done, with the step to do next lit. Hidden on floors without a
## quest. A quest told in stages shows the one you're on, not everything to come. In a campaign hub, where the
## story goes next. A step that gives you something shows its picture (what to look for), and what you're carrying sits
## under the list. A puzzle's clue stays under its step once you've read it. "EXIT LOCKED" until the main steps are done. Under it, the Bureau's Form 7B (Contracts), with
## live progress.

const WIDTH := 150.0
const ICON := 14.0
const CARRIED := 20.0
const GOLD := Color(1.0, 0.86, 0.45)
const OPEN := Color(1.0, 0.96, 0.85)
const DONE := Color(0.55, 0.8, 0.55)
const LOCKED := Color(0.55, 0.55, 0.6)
const CLUE := Color(0.72, 0.86, 1.0)
const FORM := Color(0.75, 0.9, 1.0)

var _tick := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 0)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_right = -6
	offset_top = PlayerPanel.PANEL_SIZE.y + 12.0
	custom_minimum_size = Vector2(WIDTH, 0)
	EventBus.quest_step.connect(func(_d: int, _id: String, _l: String) -> void: refresh())
	EventBus.campaign_quest_changed.connect(func(_id: String) -> void: refresh())
	refresh.call_deferred()


func _process(delta: float) -> void:
	if Contracts.current.is_empty():
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		refresh()


func refresh() -> void:
	UiUtil.clear(self)
	var quest := QuestTracker.of(get_tree()) if is_inside_tree() else null
	var has_quest := quest != null and not quest.log.is_empty()
	var tickets := CampaignQuests.rows(CampaignState.current) if CampaignState.current else ([] as Array[Dictionary])
	var onward := _onward()
	visible = has_quest or not Contracts.current.is_empty() or not tickets.is_empty() or onward != ""
	if not visible:
		return
	_add_form()
	if onward != "":
		add_child(_line("NEXT", 8, GOLD))
		add_child(_line(onward, 7, OPEN))
	if not tickets.is_empty():
		add_child(_line("TICKETS", 8, GOLD))
		for t in tickets:
			add_child(_line("[ ] %s (%s)" % [t.text, t.progress], 7, OPEN))
	if not has_quest:
		return
	var next := str(quest.log.next_main().get("id", ""))
	var stages := quest.log.stages()
	var stage := quest.log.stage()
	var head := "QUEST" if stage == "" else "%s  (%d OF %d)" % [stage.to_upper(), stages.find(stage) + 1, stages.size()]
	add_child(_line("QUEST  -  EXIT OPEN" if quest.exit_open() else head, 8, GOLD))
	for row in quest.log.rows():
		if stage != "" and row.stage != stage:
			continue
		var state: StringName = row.state
		var mark := "[x]" if state == &"done" else "[ ]"
		var text := "%s %s%s" % [mark, row.label, "" if row.main else " (optional)"]
		var color := DONE if state == &"done" else (OPEN if state == &"open" else LOCKED)
		var label := _line(text, 7, color)
		if str(row.id) == next:
			label.add_theme_color_override("font_color", GOLD)
		add_child(_with_icon(label, row.icon, state == &"done"))
		if row.clue != "":
			add_child(_line(row.clue, 7, CLUE))
	_add_carried(quest.log)


## The step's picture at the end of its line (dimmed once it's done).
func _with_icon(label: Label, icon: StringName, faded: bool) -> Control:
	if icon == &"":
		return label
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 3)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.custom_minimum_size.x = WIDTH - ICON - 3.0
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(label)
	var picture := QuestIcon.create(icon, ICON)
	picture.modulate.a = 0.45 if faded else 1.0
	line.add_child(picture)
	return line


## The quest items in your pocket right now, as a row of pictures.
func _add_carried(log: QuestLog) -> void:
	var carried := log.carried()
	if carried.is_empty():
		return
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := _line("CARRYING", 7, GOLD)
	label.custom_minimum_size.x = 60.0
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	for c in carried:
		row.add_child(QuestIcon.create(c.icon, CARRIED))
	add_child(row)


## In a campaign hub: which way the story goes, or that this is as far as it goes for now.
func _onward() -> String:
	var c := CampaignState.current
	if c == null or not CampaignState.is_hub(c.map_id):
		return ""
	var to := CampaignState.map(c.gate_towards(c.map_id))
	if to:
		return "Take the gate to %s" % to.display_name
	return "The road ends here for now. Act 3, Ashgate, isn't built yet." if c.next_place() == &"" else ""


func _add_form() -> void:
	if Contracts.current.is_empty():
		return
	add_child(_line("FORM 7B  -  %d GOLD EACH" % Contracts.pay, 8, FORM))
	for c in Contracts.current:
		var ok := Contracts.met(c, Contracts.counters)
		var final := bool(c.at_most)
		var mark := "[x]" if ok and not final else ("[!]" if not ok and final else "[ ]")
		add_child(_line("%s %s (%s)" % [mark, c.title, Contracts.progress(c, Contracts.counters)], 7,
			DONE if ok and not final else (LOCKED if not ok else OPEN)))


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
