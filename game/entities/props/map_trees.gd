class_name MapTrees
extends Node2D
## The trees of an outdoor campaign map (art/tree_art.py): ones you walk between ('^' and '&' on the map: a slim trunk
## that stops bodies and shots but not the eye) and the wood standing along the tops of its border walls. A tree's
## crown goes see-through while a contestant is behind it.

const SHEET := preload("res://assets/sprites/trees.png")
const FRAME := Vector2i(72, 96)
## The foot of the trunk in a frame.
const FOOT := Vector2(36, 86)
const TRUNK_RADIUS := 4.5
## One border wall cell in this many (out of 100) has a tree on it.
const EDGE_DENSITY := 52
## The same for what stands on a city's roofs: the houses are the picture (Terrace), a chimney too many is clutter.
const ROOF_DENSITY := 9
## Open ground this close behind a border wall (cells up the screen) keeps trees off it: they'd stand over the fight.
const EDGE_CLEAR := 5
## The same round a gate: nothing grows out of the wall it's set in, so its arch stands against the sky.
const GATE_ALONG := 5
const GATE_BEHIND := 2
const FADED := 0.32
const FADE_RATE := 5.0
## How far up the screen a crown reaches, in diagonal cells.
const REACH := 6

var map: ArenaMap
var _world: Node2D
var _sprites := {}  # Vector2i cell -> Sprite2D
var _faded := {}  # Vector2i cell -> true while it isn't fully solid
var _solid: Array[Vector2i] = []
var _gate_walls := {}  # Vector2i cell -> true: the wall a gate stands in


## `standing`: the plan's tree props ({cell, skin}); `edge`: the kinds that grow on the border walls ([] = none), unless
## the `plan` says which grow in each part of the map.
func setup(standing: Array[Dictionary], edge: Array[StringName], p_map: ArenaMap, world: Node2D, plan: FloorPlan = null) -> MapTrees:
	name = "MapTrees"
	map = p_map
	_world = world
	for t in standing:
		_plant(t.cell, StringName(t.skin), 0.0)
		_solid.append(t.cell)
	if plan:
		for cell: Vector2i in plan.gates + ([plan.stairs_cell] as Array[Vector2i]):
			_keep_clear(cell)
	var density := ROOF_DENSITY if edge.has(&"chimney") else EDGE_DENSITY
	if not edge.is_empty():
		for y in map.layout.height:
			for x in map.layout.width:
				var cell := Vector2i(x, y)
				var h := absi(hash(cell))
				if h % 100 < density and is_edge(cell):
					var kinds: Array = edge
					if plan and not plan.place_map.is_empty():
						var place := plan.place_map[y * map.layout.width + x]
						if place > 0:
							kinds = plan.place_trees[place - 1]
					_plant(cell, kinds[h / 100 % kinds.size()], map.wall_height(cell))
	return self


func _keep_clear(gate: Vector2i) -> void:
	var back := Stairs.wall_behind(map.layout, gate) - gate
	var along := Vector2i(back.y, back.x)
	for i in range(-GATE_ALONG, GATE_ALONG + 1):
		for j in range(1, GATE_BEHIND + 1):
			_gate_walls[gate + along * i + back * j] = true


## A wall cell a tree may stand on: hedge or bank, not a building's, with no open ground close behind it.
func is_edge(cell: Vector2i) -> bool:
	if map.layout.cell_char(cell) != ArenaLayout.WALL or map.building_walls.has(cell) or _gate_walls.has(cell):
		return false
	for i in range(1, EDGE_CLEAR + 1):
		for c: Vector2i in [cell - Vector2i(i, i), cell - Vector2i(i, i - 1), cell - Vector2i(i - 1, i)]:
			var ch := map.layout.cell_char(c)
			if ch != ArenaLayout.WALL and ch != ArenaLayout.VOID:
				return false
	return true


func _plant(cell: Vector2i, kind: StringName, lift: float) -> void:
	var s := Sprite2D.new()
	s.texture = SHEET
	s.region_enabled = true
	s.region_rect = Rect2(Vector2(maxi(0, CampaignMap.TREE_KINDS.find(kind)) * FRAME.x, 0), FRAME)
	s.centered = false
	s.flip_h = absi(hash(cell)) % 2 == 0
	s.offset = -FOOT - Vector2(0, lift)
	# A hair in front of its own wall block.
	s.position = map.cell_to_world(cell) + Vector2(0, 0.5)
	_sprites[cell] = s
	_world.add_child(s)


func _ready() -> void:
	if _solid.is_empty():
		return
	var body := StaticBody2D.new()
	body.name = "Trunks"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	add_child(body)
	for c in _solid:
		var shape := CircleShape2D.new()
		shape.radius = TRUNK_RADIUS
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = map.cell_to_world(c)
		body.add_child(col)
		map.set_cell_blocked(c, true)


func _process(delta: float) -> void:
	var behind := {}
	for p in PlayerRegistry.get_alive_players():
		var at := map.world_to_cell(p.global_position)
		for i in range(1, REACH + 1):
			for d: Vector2i in [Vector2i(i, i), Vector2i(i + 1, i), Vector2i(i, i + 1), Vector2i(i + 1, i - 1), Vector2i(i - 1, i + 1)]:
				if _sprites.has(at + d):
					behind[at + d] = true
	for c: Vector2i in behind:
		_faded[c] = true
	for c: Vector2i in _faded.keys():
		var s := _sprites[c] as Sprite2D
		s.modulate.a = move_toward(s.modulate.a, FADED if behind.has(c) else 1.0, FADE_RATE * delta)
		if s.modulate.a >= 1.0:
			_faded.erase(c)
