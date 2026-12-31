class_name QuestProps
extends RefCounted
## The painted sheet of the bigger things a quest has you work (art/quest_prop_art.py): row 0 the winch (no handle, then a
## turn of the crank in 8), row 1 the lawn's lamps (four unlit, four lit), row 2 the sundial (0-4 marks lit).

const SHEET: Texture2D = preload("res://assets/sprites/quest_props.png")
const FRAME := Vector2(64, 64)
const FEET := Vector2(32, 54)


static func draw(on: CanvasItem, row: int, column: int) -> void:
	on.draw_texture_rect_region(SHEET, Rect2(-FEET, FRAME), Rect2(Vector2(column, row) * FRAME, FRAME))
