class_name PropBody
extends RefCounted
## The collision of a solid prop. Mobs get a slim circle: with more, a heavy one (radius 7-9) jams in a one-cell
## gap between two pieces. Contestants are slimmer and see the picture, so they bump into the whole painted
## footprint: a diamond that stops them at the edge of a table, not halfway through it.

const FOOTPRINT: Array[Vector2] = [Vector2(0, -5.5), Vector2(11, 0), Vector2(0, 5.5), Vector2(-11, 0)]


static func add_to(prop: Node2D, mob_radius: float) -> void:
	var circle := CircleShape2D.new()
	circle.radius = mob_radius
	prop.add_child(_body(Layers.PROPS, circle))
	var diamond := ConvexPolygonShape2D.new()
	diamond.points = PackedVector2Array(FOOTPRINT)
	prop.add_child(_body(Layers.PROP_FOOTPRINT, diamond))


static func _body(layer: int, shape: Shape2D) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var node := CollisionShape2D.new()
	node.shape = shape
	body.add_child(node)
	return body
