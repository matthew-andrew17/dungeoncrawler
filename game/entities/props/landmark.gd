class_name Landmark
extends Node2D
## A building too tall for the prop sheet, seen from half the map away (CampaignMap.landmark, at 'o'): Lowfield's
## windmill. Its 3x3 footprint is wall in the layout, so it needs no body of its own; this only draws it, standing
## at the front of the footprint so whoever walks behind it is behind it. Painted by art/landmark_art.py.

const WINDMILL: Texture2D = preload("res://assets/sprites/windmill.png")
## Where the frame meets the ground, and where the sails turn, in its own pixels.
const KINDS := {&"windmill": {"foot": Vector2(48, 112), "hub": Vector2(48, 34)}}
## From the middle of the footprint to just past its front corner, so its own wall cells sort behind it.
const FRONT := Vector2(0, 27)
const SAIL := 44.0
const WOOD := Color("5a4028")
const CLOTH := Color("e8e0c8")
const FRAME := 1.0 / 20.0

var kind: StringName = &"windmill"
var _turn := 0.3
var _wait := 0.0


func setup(p_kind: StringName, middle: Vector2) -> Landmark:
	kind = p_kind
	position = middle + FRONT
	name = "Landmark"
	return self


func _process(delta: float) -> void:
	_turn += delta * 0.55
	_wait -= delta
	if _wait <= 0.0:
		_wait = FRAME
		queue_redraw()


func _draw() -> void:
	var at: Dictionary = KINDS[kind]
	var corner := -FRONT - (at.foot as Vector2) + Vector2(0, 14)
	draw_set_transform(-FRONT + Vector2(0, 14), 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 34.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO)
	draw_texture(WINDMILL, corner)
	var hub := (corner + (at.hub as Vector2)).round()
	for i in 4:
		# Seen a little from the side, so the wheel is narrower than it is tall.
		var d := Vector2.from_angle(_turn + TAU * i / 4.0)
		var along := Vector2(d.x * 0.86, d.y)
		var side := Vector2(-d.y * 0.86, d.x) * 9.0
		var root := hub + along * 10.0
		var tip := hub + along * SAIL
		draw_colored_polygon(PackedVector2Array([root, tip, tip + side, root + side]), CLOTH if i % 2 == 0 else CLOTH.darkened(0.08))
		for k in 5:
			var rung := root.lerp(tip, k / 4.0)
			draw_line(rung, rung + side, WOOD, 1.0)
		draw_line(root + side, tip + side, WOOD, 1.0)
		draw_line(hub, tip, WOOD.darkened(0.3), 3.0)
		draw_line(hub, tip, WOOD.lightened(0.15), 1.0)
	draw_circle(hub, 3.0, Color("2a2a30"))
	draw_circle(hub + Vector2(-1, -1), 1.0, Color("9aa0a8"))
