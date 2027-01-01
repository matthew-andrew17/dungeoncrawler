class_name ArenaFloor
extends Node2D
## The painted floor in the middle of a boss's arena (art/arena_art.py): the Curator's clock face, the
## Dock Master's weighbridge. Looks only. It is laid cell by cell, so it stops at a wall or a pit.

const SHEET := preload("res://assets/sprites/arena_floors.png")
const FRAME := Vector2(224, 112)
## Rows of the sheet (art/arena_art.py FLOORS).
const ORDER: Array[StringName] = [&"regional_manager", &"vp_of_synergy", &"dock_master", &"gordon_reach_truck", &"lady_hollowmere",
	&"ossuary_curator", &"topiary_dragon", &"the_gravy", &"the_great_file", &"clerk_of_records", &"warden_ashby",
	&"threshing_engine", &"mr_penstock", &"the_founder", &"chair_calloway"]
## Cells from the middle that the picture reaches.
const REACH := 5

var _row := 0
var _cells: Array[Vector2] = []


## Lays a boss's floor around a cell (nothing for a boss without one).
static func lay(world: Node, map: ArenaMap, boss_id: StringName, center: Vector2i) -> void:
	var row := ORDER.find(boss_id)
	if row < 0:
		return
	var piece := ArenaFloor.new()
	piece._row = row
	piece.position = map.cell_to_world(center)
	for x in range(-REACH, REACH + 1):
		for y in range(-REACH, REACH + 1):
			var cell := center + Vector2i(x, y)
			if map.layout.is_walkable(cell):
				piece._cells.append(map.cell_to_world(cell) - piece.position)
	SkillZone.ground_layer(world).add_child(piece)


func _draw() -> void:
	var half := Vector2(ArenaTiles.TILE_SIZE) * 0.5
	var sheet_size := Vector2(SHEET.get_size())
	var frame := Rect2(-FRAME * 0.5, FRAME)
	for at in _cells:
		# A cell's diamond, cut to the picture.
		for piece in Geometry2D.intersect_polygons(
				PackedVector2Array([at + Vector2(0, -half.y), at + Vector2(half.x, 0), at + Vector2(0, half.y), at + Vector2(-half.x, 0)]),
				PackedVector2Array([frame.position, Vector2(frame.end.x, frame.position.y), frame.end, Vector2(frame.position.x, frame.end.y)])):
			var uvs := PackedVector2Array()
			for p in piece:
				uvs.append((p + FRAME * 0.5 + Vector2(0, FRAME.y * _row)) / sheet_size)
			draw_colored_polygon(piece, Color.WHITE, uvs, SHEET)
