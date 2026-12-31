class_name BossPiece
extends Node2D
## One painted thing a boss signature throws around (a crate, a page, a clump of thorns): a frame of
## boss_fx.png (art/boss_fx_art.py) standing in the y-sorted World with a shadow under it. The
## BossSignature that made it moves it and frees it.

const SHEET_PATH := "res://assets/sprites/boss_fx.png"
const FRAME := Vector2(32, 40)
const FEET := 36.0
const FRAMES: Array[StringName] = [&"crate", &"flat_pack", &"pen", &"page_a", &"page_b", &"thorns_a", &"thorns_b", &"thorns_c",
	&"stamp", &"spout_a", &"spout_b", &"reel_a", &"reel_b", &"joint_a", &"joint_b",
	&"scissors_a", &"scissors_b", &"to_let"]

## Loaded on first use (a preload would fail to compile before the first import).
static var _sheet: Texture2D
## look -> the first painted row of its frame, so short things rise out of the floor as evenly as tall ones.
static var _tops := {}

var look: StringName = &"crate":
	set(value):
		if value != look:
			look = value
			queue_redraw()
## Height above the floor (the shadow stays put).
var lift := 0.0:
	set(value):
		if not is_equal_approx(value, lift):
			lift = value
			queue_redraw()
## 0..1: how far it has come up out of the floor.
var grown := 1.0:
	set(value):
		if not is_equal_approx(value, grown):
			grown = value
			queue_redraw()
var shadow := 9.0


func setup(p_look: StringName, at: Vector2, p_shadow: float = 9.0) -> BossPiece:
	look = p_look
	position = at
	shadow = p_shadow
	return self


func _draw() -> void:
	if shadow > 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		FastDraw.disc(self, Vector2.ZERO, shadow, Color(0, 0, 0, 0.35))
		draw_set_transform(Vector2.ZERO)
	if _sheet == null:
		_sheet = load(SHEET_PATH) as Texture2D
	var frame := Rect2(Vector2(FRAMES.find(look) * FRAME.x, 0.0), FRAME)
	var top := _top(frame)
	var shown := roundf((FEET - top) * clampf(grown, 0.0, 1.0))
	if shown < 1.0:
		return
	var src := Rect2(frame.position + Vector2(0.0, top), Vector2(FRAME.x, shown + (FRAME.y - FEET if grown >= 1.0 else 0.0)))
	draw_texture_rect_region(_sheet, Rect2(Vector2(-FRAME.x * 0.5, -shown - roundf(lift)), src.size), src)


func _top(frame: Rect2) -> float:
	if not _tops.has(look):
		var img := _sheet.get_image()
		_tops[look] = float(img.get_region(Rect2i(frame)).get_used_rect().position.y) if img else 0.0
	return _tops[look]
