class_name GroundCover
extends TileMapLayer
## What the ground is made of on a campaign map (CampaignMap.ground_file): ploughed earth, rows of crops, a farmyard,
## leaf litter, all painted flat on the floor (art/ground_art.py). Looks only: nothing here blocks a step or a view,
## which is the point. A field you can see across reads as a field; tall grass everywhere read as walls.

const SHEET := preload("res://assets/tiles/ground_cover.png")
const VARIANTS := 3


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
	return self
