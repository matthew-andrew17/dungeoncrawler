class_name QuestItemCard
extends PanelContainer
## The quest item someone was just handed or picked up, held up big with its name and what it's for
## (QuestLog.card). In the dialogue box it stays while the lines about it play; on the HUD (a step without
## lines, or nobody watching the dialogue) it slides in beside the action and fades.

const WIDTH := 150.0
const SCALE := 3
const HOLD := 3.0
## Longer when there is a description to read.
const HOLD_ABOUT := 6.0

## Held by a dialogue box: stays until the box takes it down.
var stays := false
var _hold := HOLD


func setup(card: Dictionary) -> QuestItemCard:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("quest_item_cards")
	var style := Broadcast.box(Color(Broadcast.NAVY, 0.94), Vector4(8, 6, 8, 7))
	style.border_color = QuestObject.GLOW
	style.set_border_width_all(1)
	style.border_width_top = 3
	add_theme_stylebox_override("panel", style)
	custom_minimum_size.x = WIDTH
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	col.add_child(_centred(Broadcast.wrapped("QUEST ITEM" if bool(card.get("main", true)) else "SIDE FIND", 7, QuestObject.GLOW, WIDTH - 16, &"bold")))
	var picture := QuestIcon.create(StringName(str(card.get("icon", ""))), QuestItemArtMeta.SIZE * SCALE)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(picture)
	col.add_child(_centred(Broadcast.wrapped(str(card.get("title", "")).to_upper(), 14, Color.WHITE, WIDTH - 16, &"head")))
	if str(card.get("note", "")) != "":
		col.add_child(_centred(Broadcast.wrapped(str(card.note), 8, Color(0.82, 0.86, 0.95), WIDTH - 16)))
	if str(card.get("about", "")) != "":
		col.add_child(_centred(Broadcast.wrapped("\"%s\"" % card.about, 8, Term.CYAN, WIDTH - 16)))
		_hold = HOLD_ABOUT
	return self


static func _centred(label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _ready() -> void:
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.15)
	if stays:
		return
	tween.tween_interval(_hold)
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
	tween.tween_callback(queue_free)
