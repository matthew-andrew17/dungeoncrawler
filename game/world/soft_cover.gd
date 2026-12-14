class_name SoftCover
extends Node2D
## Tall grass on an outdoor floor (FloorPlan.cover): drawn once on the floor-decal layer, blocks the
## fog's line of sight (FogOfWar.add_soft_cover) and, from afar, enemy sight (a Layers.COVER body that
## nothing walks into: EnemyBase.can_see only adds it to the ray mask beyond COVER_SEE_RANGE).
## Not top_level: that would draw it over every actor (Matt saw grass over the player).

var cells: Array[Vector2i] = []
var map: ArenaMap
var base_color := Color(0.2, 0.3, 0.16)


func setup(p_cells: Array[Vector2i], p_map: ArenaMap, grass: Color) -> SoftCover:
	cells = p_cells
	map = p_map
	base_color = grass
	name = "SoftCover"
	return self


func _ready() -> void:
	var body := StaticBody2D.new()
	body.name = "CoverBody"
	body.collision_layer = Layers.COVER
	body.collision_mask = 0
	add_child(body)
	for c in cells:
		var poly := CollisionPolygon2D.new()
		poly.polygon = _diamond(map.cell_to_world(c), 1.0)
		body.add_child(poly)
	var fog := get_tree().get_first_node_in_group("fog_of_war") as FogOfWar
	if fog:
		fog.add_soft_cover(cells)


func _draw() -> void:
	var dark := base_color.darkened(0.25)
	var blades := PackedVector2Array()
	var colors := PackedColorArray()
	for c in cells:
		var p := map.cell_to_world(c)
		draw_colored_polygon(_diamond(p, 1.05), dark)
		var h := hash(c)
		for i in 7:
			var k := (h >> (i * 4)) & 15
			var at := p + Vector2((k - 7.5) * 1.6, float((h >> (i * 3 + 1)) % 9) - 4.0)
			var lean := float(((h >> (i * 2)) % 5) - 2)
			blades.append(at)
			blades.append(at + Vector2(lean, -6.0 - float((h >> i) % 4)))
			var tint := base_color.lightened(0.08 * float((h >> (i + 5)) % 4))
			colors.append(tint)
	if not blades.is_empty():
		draw_multiline_colors(blades, colors, 1.0)


static func _diamond(center: Vector2, scale_: float) -> PackedVector2Array:
	var hx := ArenaTiles.TILE_SIZE.x * 0.5 * scale_
	var hy := ArenaTiles.TILE_SIZE.y * 0.5 * scale_
	return PackedVector2Array([center + Vector2(0, -hy), center + Vector2(hx, 0), center + Vector2(0, hy), center + Vector2(-hx, 0)])
