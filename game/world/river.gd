class_name River
extends Node2D
## The current on a river (FloorPlan.rivers, the Sewers): short pale ripples sliding along the flow
## over the channel's pit cells, so it reads as a river and not a long pond. One draw call a frame,
## redrawn RIPPLE_FPS times a second.

const RIPPLE_FPS := 12.0
const RIPPLES_PER_CELL := 2
const SPEED := 0.35  # cells a second
## River water, for a set whose pits aren't wet (CampaignMap.river_water: the Marrow under Vask's lab).
const WATER := Color("16303c")
const WATER_HI := Color("1f4250")

var cells: Array[Vector2i] = []
var flow := Vector2i(1, 0)
var map: ArenaMap
var tint := Color(0.5, 0.65, 0.35, 0.55)
var _time := 0.0
var _since := 0.0


func setup(river: Dictionary, p_map: ArenaMap, pit_colors: PackedColorArray) -> River:
	cells.assign(river.cells)
	flow = river.flow
	map = p_map
	if pit_colors.size() >= 2:
		var c := pit_colors[1].lightened(0.45)
		tint = Color(c.r, c.g, c.b, 0.55)
	name = "River"
	if bool(river.get("water", false)):
		tint = Color(0.6, 0.85, 0.9, 0.6)
		# Its own node: the water is drawn once, the ripples many times a second.
		var water := Node2D.new()
		water.show_behind_parent = true
		water.draw.connect(_draw_water.bind(water))
		add_child(water)
	return self


func _draw_water(on: Node2D) -> void:
	var half := Vector2(ArenaTiles.TILE_SIZE) * 0.5
	for c in cells:
		var at := map.cell_to_world(c)
		on.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -half.y), at + Vector2(half.x, 0), at + Vector2(0, half.y),
			at + Vector2(-half.x, 0)]), WATER if hash(c) % 3 else WATER_HI)


func _process(delta: float) -> void:
	_time += delta
	_since += delta
	if _since >= 1.0 / RIPPLE_FPS:
		_since = 0.0
		queue_redraw()


func _draw() -> void:
	if cells.is_empty() or map == null:
		return
	var origin := map.cell_to_world(Vector2i.ZERO)
	var ax := map.cell_to_world(Vector2i(1, 0)) - origin
	var ay := map.cell_to_world(Vector2i(0, 1)) - origin
	var along := ax if flow.x != 0 else ay
	var side := ay if flow.x != 0 else ax
	var lines := PackedVector2Array()
	var colors := PackedColorArray()
	for c in cells:
		var h := hash(c)
		var base := map.cell_to_world(c)
		for i in RIPPLES_PER_CELL:
			var phase := fposmod(_time * SPEED + float((h >> (i * 5)) & 31) / 32.0, 1.0)
			var offset := float(((h >> (i * 7 + 3)) & 7)) / 7.0 - 0.5
			var start := base + along * (phase - 0.5) + side * offset * 0.7
			lines.append(start)
			lines.append(start + along * 0.22)
			var fade := 1.0 - absf(phase - 0.5) * 2.0
			colors.append(Color(tint.r, tint.g, tint.b, tint.a * fade))
	draw_multiline_colors(lines, colors, 1.0)
