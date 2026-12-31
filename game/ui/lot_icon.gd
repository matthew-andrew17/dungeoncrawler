class_name LotIcon
extends Control
## A little picture in a vendor's menu: a Lot emblem (art/lot_icons.py), an item, a class or skill
## emblem, or a person. Rows name theirs with an `icon` spec:
##   &"potion" (LotIconMeta)  |  Item  |  {"emblem": key, "color": Color} (CardArt)  |
##   {"class": id} (ClassLogo)  |  {"member": CastPortrait entry}

static var _sheet: Texture2D

var spec: Variant = null
var accent := Color.WHITE


static func create(p_spec: Variant, p_size: Vector2, p_accent: Color) -> Control:
	if p_spec is Dictionary and (p_spec as Dictionary).has("member"):
		var portrait := CastPortrait.create((p_spec as Dictionary).member, p_size, p_accent, true)
		portrait.size = p_size
		return portrait
	var icon := LotIcon.new()
	icon.spec = p_spec
	icon.accent = p_accent
	icon.custom_minimum_size = p_size
	icon.size = p_size
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if spec is Item:
		ItemIcon.paint(self, rect, spec as Item, (spec as Item).slot)
	elif spec is Dictionary and (spec as Dictionary).has("emblem"):
		var side := minf(size.x, size.y)
		CardArt.draw(self, str(spec.emblem), size.x * 0.5, size.y * 0.5, side * 0.9, (spec as Dictionary).get("color", accent))
	elif spec is Dictionary and (spec as Dictionary).has("class"):
		var side := minf(size.x, size.y)
		ClassLogo.draw_on(self, spec["class"], Rect2(((size - Vector2(side, side)) * 0.5).floor(), Vector2(side, side)))
	elif spec is StringName or spec is String:
		paint(self, rect, StringName(spec))


## Draws an emblem into rect on any canvas item (the world signs and the map use it too).
static func paint(ci: CanvasItem, rect: Rect2, id: StringName, tint := Color.WHITE) -> void:
	var index := LotIconMeta.ORDER.find(id)
	if index < 0:
		return
	if _sheet == null:
		_sheet = load(LotIconMeta.PATH) as Texture2D
	if _sheet == null:
		return
	var side := minf(rect.size.x, rect.size.y)
	var target := Rect2(rect.position + (rect.size - Vector2(side, side)) * 0.5, Vector2(side, side))
	ci.draw_texture_rect_region(_sheet, target, Rect2(index * LotIconMeta.SIZE, 0, LotIconMeta.SIZE, LotIconMeta.SIZE), tint)
