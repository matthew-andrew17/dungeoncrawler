class_name GroundCover
extends TileMapLayer
## What the ground is made of on a campaign map (CampaignMap.ground_file): ploughed earth, rows of crops, a farmyard,
## leaf litter, all painted flat on the floor (art/ground_art.py). Looks only: nothing here blocks a step or a view,
## which is the point. A field you can see across reads as a field; tall grass everywhere read as walls.

const SHEET := preload("res://assets/tiles/ground_cover.png")
const VARIANTS := 3
## Pavement (CampaignMap.GROUND) that gets a kerb.
const KERBED := "f"


func setup(rows: PackedStringArray, map: ArenaMap) -> GroundCover:
	name = "GroundCover"
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = map.floor_layer.tile_set.tile_layout
	ts.tile_size = ArenaTiles.TILE_SIZE
	var source := TileSetAtlasSource.new()
	source.texture = SHEET
	source.texture_region_size = ArenaTiles.TILE_SIZE
	for kind in CampaignMap.GROUND.size():
		for v in VARIANTS:
			source.create_tile(Vector2i(kind, v))
	ts.add_source(source, 0)
	tile_set = ts
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for y in rows.size():
		for x in rows[y].length():
			var cell := Vector2i(x, y)
			if CampaignMap.GROUND.has(rows[y][x]) and map.layout.in_bounds(cell) and map.layout.is_walkable(cell):
				set_cell(cell, 0, Vector2i(CampaignMap.GROUND[rows[y][x]], absi(hash(cell)) % VARIANTS))
	_lay_kerbs(rows, map)
	return self


## A kerbstone wherever a pavement ends at the street.
func _lay_kerbs(rows: PackedStringArray, map: ArenaMap) -> void:
	var paved := func(c: Vector2i) -> bool:
		return c.y >= 0 and c.y < rows.size() and c.x >= 0 and c.x < rows[c.y].length() and rows[c.y][c.x] == KERBED
	var half := Vector2(ArenaTiles.TILE_SIZE) * 0.5
	var stones := PackedVector2Array()
	var gutters := PackedVector2Array()
	for y in rows.size():
		for x in rows[y].length():
			var cell := Vector2i(x, y)
			if not paved.call(cell) or not map.layout.is_walkable(cell):
				continue
			var at := map.cell_to_world(cell)
			for side: Array in [[Vector2i(1, 0), Vector2(half.x, 0), Vector2(0, half.y)], [Vector2i(0, 1), Vector2(0, half.y), Vector2(-half.x, 0)],
					[Vector2i(-1, 0), Vector2(-half.x, 0), Vector2(0, -half.y)], [Vector2i(0, -1), Vector2(0, -half.y), Vector2(half.x, 0)]]:
				var next: Vector2i = cell + side[0]
				if paved.call(next) or not (map.layout.is_walkable(next) or map.layout.is_pit(next)):
					continue
				stones.append_array([at + side[1], at + side[2]])
				gutters.append_array([at + side[1] + Vector2(0, 2), at + side[2] + Vector2(0, 2)])
	if stones.is_empty():
		return
	var kerbs := Node2D.new()
	kerbs.name = "Kerbs"
	kerbs.draw.connect(func() -> void:
		kerbs.draw_multiline(gutters, Color(0.18, 0.19, 0.26), 2.0)
		kerbs.draw_multiline(stones, Color(0.68, 0.68, 0.72), 2.0))
	add_child(kerbs)
