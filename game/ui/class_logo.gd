class_name ClassLogo
extends Control
## A class's painted logo (art/class_art.py -> ClassArtMeta): the badge shape is the base class, the symbol the
## class itself, a gold star means promoted. `draw_on` puts one on any canvas; the control is the same as a node.

## Held for good: a canvas doesn't keep the textures drawn on it alive.
static var _sheet: Texture2D

var id: StringName = &"":
	set(value):
		id = value
		queue_redraw()


static func create(p_id: StringName, side: float) -> ClassLogo:
	var logo := ClassLogo.new()
	logo.id = p_id
	logo.custom_minimum_size = Vector2(side, side)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return logo


static func has(p_id: StringName) -> bool:
	return ClassArtMeta.RECTS.has(p_id)


static func draw_on(canvas: CanvasItem, p_id: StringName, rect: Rect2, tint: Color = Color.WHITE) -> void:
	if _sheet == null:
		_sheet = load(ClassArtMeta.PATH) as Texture2D
	if has(p_id):
		canvas.draw_texture_rect_region(_sheet, rect, Rect2(ClassArtMeta.RECTS[p_id]), tint)


func _draw() -> void:
	var side := minf(size.x, size.y)
	draw_on(self, id, Rect2(((size - Vector2(side, side)) * 0.5).floor(), Vector2(side, side)))
