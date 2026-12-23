class_name SewerWorks
extends RefCounted
## The Sewers' machinery sheet (art/hazard_art.py): the sludge skip, its rails and stops, river outfalls.

const SHEET: Texture2D = preload("res://assets/sprites/sewer_works.png")
const FRAME := Vector2(48, 64)
const ANCHOR := Vector2(24, 56)
## Rows of the sheet.
const SKIP_X := 0
const SKIP_Y := 1
const RAIL := 2
const FIXED := 3
const SKIP_FRAMES := 4
## Pictures on the FIXED row after the four track stops.
const OUTFALL_X := 4
const OUTFALL_Y := 5


static func draw(on: CanvasItem, row: int, frame: int, at := Vector2.ZERO) -> void:
	on.draw_texture_rect_region(SHEET, Rect2(at - ANCHOR, FRAME), Rect2(Vector2(frame, row) * FRAME, FRAME))
