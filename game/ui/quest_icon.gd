class_name QuestIcon
extends Control
## A picture of a quest item or a story document (art/quest_item_art.py -> QuestItemArtMeta), by icon id:
## a step's `icon`, or a document's (QuestLog.doc_icon). The same picture everywhere the item turns up: on
## the floor (`on_floor`), over the lock that wants it, on the HUD checklist, on the pickup card and in the
## pause menu.

static var _sheet: Texture2D = null

var icon: StringName = &""


static func create(p_icon: StringName, side: float) -> QuestIcon:
	var out := QuestIcon.new()
	out.icon = p_icon
	out.custom_minimum_size = Vector2(side, side)
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


func _draw() -> void:
	paint(self, Rect2(Vector2.ZERO, size), icon)


## Draws an icon, square, in the middle of `rect`. An id without a picture draws nothing (the validators
## don't let one through).
static func paint(ci: CanvasItem, rect: Rect2, id: StringName, tint: Color = Color.WHITE) -> void:
	if not QuestItemArtMeta.RECTS.has(id):
		return
	if _sheet == null:
		_sheet = load(QuestItemArtMeta.PATH) as Texture2D
	var side := minf(rect.size.x, rect.size.y)
	ci.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ci.draw_texture_rect_region(_sheet, Rect2(rect.position + (rect.size - Vector2(side, side)) * 0.5, Vector2(side, side)),
		Rect2(QuestItemArtMeta.RECTS[id]), tint)


## Something to pick up, lying on the floor at the node's origin: a pool of light, the item bobbing over its
## shadow at the art's own pixel size, and a few sparkles. `t` is the node's clock.
static func on_floor(ci: CanvasItem, id: StringName, t: float, glow: Color) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 2.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(ci, Vector2.ZERO, 17.0, Color(glow, 0.10 + 0.08 * pulse))
	FastDraw.disc(ci, Vector2.ZERO, 10.0, Color(glow, 0.14 + 0.08 * pulse))
	FastDraw.disc(ci, Vector2.ZERO, 7.0, Color(0, 0, 0, 0.35))
	ci.draw_set_transform(Vector2.ZERO)
	var s := float(QuestItemArtMeta.SIZE)
	var bob := roundf(-3.0 - 2.0 * sin(t * 2.0))
	paint(ci, Rect2(-s * 0.5, bob - s, s, s), id)
	for i in 3:
		var a := t * 1.7 + i * TAU / 3.0
		var at := Vector2(cos(a) * 15.0, bob - s * 0.5 + sin(a) * 7.0)
		ci.draw_rect(Rect2(at - Vector2.ONE * 0.5, Vector2.ONE), Color(glow, 0.5 + 0.5 * sin(t * 4.0 + i)))


## What you're carrying for this floor's quest (QuestLog.carried): a picture and a name each.
static func carried_row(log: QuestLog, font_size: int, color: Color) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in log.carried():
		var chip := HBoxContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(create(c.icon, QuestItemArtMeta.SIZE))
		var label := Label.new()
		label.text = c.item
		label.add_theme_font_size_override("font_size", UiUtil.font_size(font_size))
		label.add_theme_color_override("font_color", color)
		chip.add_child(label)
		row.add_child(chip)
	return row
