class_name Outfall
extends Node2D
## Where a river comes from: a barred brick pipe mouth low on the wall it runs out of. Only a river that starts
## at a back wall gets one (the grid's left and top sides); at a front wall you would be looking at its back.

var _frame := 0


## One in the middle of each stretch of wall `river` starts at.
static func add_to(river: Dictionary, map: ArenaMap, world: Node2D) -> void:
	var flow: Vector2i = river.flow
	for run in mouths(river, map.layout):
		var pipe := Outfall.new()
		pipe._frame = SewerWorks.OUTFALL_X if flow.x != 0 else SewerWorks.OUTFALL_Y
		var middle := (map.cell_to_world(run[0]) + map.cell_to_world(run[-1])) * 0.5
		# The wall's foot: half a cell upstream of the first water, and a hair in front of the wall itself.
		pipe.position = middle - (map.cell_to_world(run[0] + flow) - map.cell_to_world(run[0])) * 0.5 + Vector2(0, 1)
		pipe.name = "Outfall_%d_%d" % [run[0].x, run[0].y]
		world.add_child(pipe)


## Stretches of river cells, at least two wide, with a full wall right upstream.
static func mouths(river: Dictionary, layout: ArenaLayout) -> Array[Array]:
	var flow: Vector2i = river.flow
	var side := Vector2i(flow.y, flow.x)
	var first := {}
	for c: Vector2i in river.cells:
		if layout.is_wall(c - flow) and not layout.is_front_edge(c - flow):
			first[c] = true
	var out: Array[Array] = []
	for c: Vector2i in first:
		if first.has(c - side):
			continue
		var run: Array[Vector2i] = [c]
		while first.has(run[-1] + side):
			run.append(run[-1] + side)
		if run.size() >= 2:
			out.append(run)
	return out


func _draw() -> void:
	SewerWorks.draw(self, SewerWorks.FIXED, _frame)
