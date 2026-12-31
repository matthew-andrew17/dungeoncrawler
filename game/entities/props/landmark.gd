class_name Landmark
extends Node2D
## A building too tall for the prop sheet, seen from half the map away (CampaignMap.landmark, at 'o'): Lowfield's
## windmill, Ashgate's town clock. Its 3x3 footprint is wall in the layout, so it needs no body of its own; this only draws it, standing
## at the front of the footprint so whoever walks behind it is behind it. Painted by art/landmark_art.py.

const WINDMILL: Texture2D = preload("res://assets/sprites/windmill.png")
const CLOCK_TOWER: Texture2D = preload("res://assets/sprites/clock_tower.png")
## Where the frame meets the ground, and where the sails turn, in its own pixels.
const KINDS := {
	&"windmill": {"art": WINDMILL, "foot": Vector2(48, 112), "hub": Vector2(48, 34)},
	&"clock_tower": {"art": CLOCK_TOWER, "foot": Vector2(56, 182), "square": true},
}
## From the middle of the footprint to just past its front corner, so its own wall cells sort behind it.
const FRONT := Vector2(0, 27)
const SAIL := 44.0
const WOOD := Color("5a4028")
const CLOTH := Color("e8e0c8")
const FRAME := 1.0 / 20.0

var kind: StringName = &"windmill"
var _turn := 0.3
var _wait := 0.0
var _sails: Node2D


func setup(p_kind: StringName, middle: Vector2) -> Landmark:
	kind = p_kind
	position = middle + FRONT
	name = "Landmark"
	y_sort_enabled = true
	# The tower in strips round its foot, so it doesn't cover whoever stands beside it (the sails do: they're out in front).
	var foot := -FRONT + Vector2(0, 14)
	var ground := func(x: float) -> float:
		if KINDS[kind].has("square"):
			return foot.y + 10.0 - absf(x) * 0.5
		return foot.y + 8.0 * sqrt(maxf(0.0, 1.0 - pow(x / 28.0, 2.0)))
	var wide := (KINDS[kind].art as Texture2D).get_width() * 0.5
	# In step with the wall tiles under it (StandingStrips.WIDTH).
	wide = ceilf(wide / StandingStrips.WIDTH) * StandingStrips.WIDTH
	add_child(StandingStrips.new().setup(-wide, wide, ground, _paint_tower))
	var shade := Node2D.new()
	shade.position = Vector2(0, -64)
	shade.draw.connect(func() -> void:
		shade.draw_set_transform(foot - shade.position, 0.0, Vector2(1.0, 0.5))
		FastDraw.disc(shade, Vector2.ZERO, 34.0, Color(0, 0, 0, 0.35)))
	add_child(shade)
	if not KINDS[kind].has("hub"):
		return self
	var sails := Node2D.new()
	sails.draw.connect(_draw_sails.bind(sails))
	add_child(sails)
	_sails = sails
	return self


func _process(delta: float) -> void:
	if _sails == null:
		return
	_turn += delta * 0.55
	_wait -= delta
	if _wait <= 0.0:
		_wait = FRAME
		_sails.queue_redraw()


## The top left corner of the painted frame.
func _corner() -> Vector2:
	return -FRONT - (KINDS[kind].foot as Vector2) + Vector2(0, 14)


func _paint_tower(on: StandingStrips.Strip) -> void:
	var art: Texture2D = KINDS[kind].art
	StandingStrips.draw_slice(on, art, Rect2(Vector2.ZERO, art.get_size()), _corner())


func _draw_sails(on: Node2D) -> void:
	var hub := (_corner() + (KINDS[kind].hub as Vector2)).round()
	for i in 4:
		# Seen a little from the side, so the wheel is narrower than it is tall.
		var d := Vector2.from_angle(_turn + TAU * i / 4.0)
		var along := Vector2(d.x * 0.86, d.y)
		var side := Vector2(-d.y * 0.86, d.x) * 9.0
		var root := hub + along * 10.0
		var tip := hub + along * SAIL
		on.draw_colored_polygon(PackedVector2Array([root, tip, tip + side, root + side]), CLOTH if i % 2 == 0 else CLOTH.darkened(0.08))
		for k in 5:
			var rung := root.lerp(tip, k / 4.0)
			on.draw_line(rung, rung + side, WOOD, 1.0)
		on.draw_line(root + side, tip + side, WOOD, 1.0)
		on.draw_line(hub, tip, WOOD.darkened(0.3), 3.0)
		on.draw_line(hub, tip, WOOD.lightened(0.15), 1.0)
	on.draw_circle(hub, 3.0, Color("2a2a30"))
	on.draw_circle(hub + Vector2(-1, -1), 1.0, Color("9aa0a8"))
