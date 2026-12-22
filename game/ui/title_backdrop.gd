class_name TitleBackdrop
extends Control
## The title screen's key art ("Prime Time", art/title_art.py): the lit Sewers set, a contestant with a
## raised sword under one work lamp, and interns closing in around them. The set and the hero are baked
## stills; the interns hold one pose from their own sheets (a frozen tableau: the playtest found the looping
## wind-ups frantic) at the light level baked for their spot. Only the lamp flickers now and then and dust
## drifts slowly through its cone. ColdOpen directs the same set before the menu shows (stage_close,
## light_stage, face_hero, show_eyes, then stage_title). Purely decorative: no input, no
## gameplay state, so it may read the wall clock.

const CONE_COLOR := Color(1.0, 0.84, 0.5)
const CONE_ALPHA := 0.1
const CONE_HALF_TOP := 12.0
const CONE_HALF_BOTTOM := 130.0
const CONE_BOTTOM := TitleArtMeta.PANEL_TOP
const MOTES := 18
## Where each pose's eyes are, in frame pixels: what ColdOpen shows of an intern standing in the dark.
const EYES := {
	&"unpaid_intern/idle": [Rect2(15, 13, 2, 2), Rect2(18, 13, 2, 2)],
	&"unpaid_intern/windup": [Rect2(15, 13, 2, 2), Rect2(18, 13, 2, 2)],
	&"sewer_spitter/windup": [Rect2(14, 6, 2, 2), Rect2(18, 6, 2, 2)],
	&"rehired_intern/idle": [Rect2(14, 7, 2, 2), Rect2(18, 7, 2, 2)],
	&"rehired_intern/windup": [Rect2(12, 9, 2, 2), Rect2(16, 9, 2, 2)],
}
const EYE_COLOR := Color(0.86, 1.0, 0.55)
## The feet's spot in a sheet frame, and the frame's width (for the mirrored ones).
const FRAME_FEET := Vector2(16, 29)
const FRAME_WIDTH := 32.0

var _time := 0.0
var _flicker := 1.0
var _actors: Node2D
var _interns: Array[ActorSprite] = []
var _motes: Array[Vector3] = []
var _front: Control
var _back: TextureRect
var _hero: Sprite2D
## The lamp when ColdOpen runs it (0..1); below 0 it flickers on its own.
var _lamp := -1.0
var _eyes_open: Array[bool] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := TextureRect.new()
	back.texture = load(TitleArtMeta.BACKDROP)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(back)
	_back = back
	_actors = Node2D.new()
	_actors.y_sort_enabled = true
	add_child(_actors)
	var phase := 0.0
	for row: Dictionary in TitleArtMeta.INTERNS:
		var s := ActorSprite.create(row["sheet"])
		if s == null:
			continue
		var holder := Node2D.new()
		holder.position = row["feet"]
		holder.scale = Vector2.ONE * TitleArtMeta.INTERN_SCALE
		_actors.add_child(holder)
		holder.add_child(s)
		s.flip_h = row["mirrored"]
		s.play(row["anim"])
		s.advance(phase)
		phase += 0.37
		var lit: float = row["light"]
		s.modulate = Color(lit, lit, lit * 1.05)
		_interns.append(s)
		_eyes_open.append(false)
	var hero := Sprite2D.new()
	hero.texture = load(TitleArtMeta.HERO)
	hero.centered = false
	hero.offset = Vector2(-TitleArtMeta.HERO_SIZE.x / 2.0, -TitleArtMeta.HERO_SIZE.y)
	hero.position = TitleArtMeta.HERO_FEET
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_actors.add_child(hero)
	_hero = hero
	# A front layer for the lamp cone, the fixture and the dust, drawn over the actors.
	var front := Control.new()
	_front = front
	# A real size, not only anchors: a Control is culled by its rect once ColdOpen moves the set.
	front.size = Vector2(640, 360)
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.draw.connect(_draw_front.bind(front))
	add_child(front)
	var seed_rng := RandomNumberGenerator.new()
	seed_rng.seed = 7
	for i in MOTES:
		_motes.append(Vector3(seed_rng.randf(), seed_rng.randf(), seed_rng.randf_range(0.4, 1.0)))


# --- Directed by ColdOpen ---

## The close shot: the set `zoom` times nearer around `centre`, the hero at rest, nobody else in sight.
func stage_close(zoom: float, centre: Vector2) -> void:
	scale = Vector2.ONE * zoom
	position = (get_viewport_rect().size / 2.0 - centre * zoom).round()
	_hero.texture = load(TitleArtMeta.HERO_READY)
	_hero.offset = TitleArtMeta.HERO_READY_OFFSET
	for s in _interns:
		s.hide()


## The lamp (0..1) and how lit the set and the hero are with it.
func light_stage(lamp: float, lit: float) -> void:
	_lamp = lamp
	_back.modulate = Color(lit, lit, lit)
	_hero.modulate = Color(lit, lit, lit)
	_front.queue_redraw()


func face_hero(left: bool) -> void:
	_hero.scale.x = -1.0 if left else 1.0


func show_eyes(intern: int, open: bool) -> void:
	if intern < _eyes_open.size():
		_eyes_open[intern] = open


## The title's own picture again: the whole set, sword up, interns closing in, the lamp on its own.
func stage_title() -> void:
	scale = Vector2.ONE
	position = Vector2.ZERO
	_hero.texture = load(TitleArtMeta.HERO)
	_hero.offset = Vector2(-TitleArtMeta.HERO_SIZE.x / 2.0, -TitleArtMeta.HERO_SIZE.y)
	light_stage(-1.0, 1.0)
	face_hero(false)
	_eyes_open.fill(false)
	_time = 0.0
	for s in _interns:
		s.show()


func _draw_eyes(canvas: Control) -> void:
	for i in _eyes_open.size():
		if not _eyes_open[i]:
			continue
		var row: Dictionary = TitleArtMeta.INTERNS[i]
		for eye: Rect2 in EYES.get(StringName("%s/%s" % [row["sheet"], row["anim"]]), []):
			var at := eye.position
			if row["mirrored"]:
				at.x = FRAME_WIDTH - at.x - eye.size.x
			var px := TitleArtMeta.INTERN_SCALE
			var corner: Vector2 = row["feet"] + (at - FRAME_FEET) * px
			canvas.draw_rect(Rect2(corner, eye.size * px), EYE_COLOR)


# --- Per frame ---

func _process(delta: float) -> void:
	_time += delta
	# A steady lamp with a short stutter every few seconds.
	var cycle := fmod(_time, 5.3)
	_flicker = 1.0
	if cycle > 4.6:
		_flicker = 0.35 if int(cycle * 20.0) % 3 == 0 else 0.85
	if _lamp >= 0.0:
		_flicker = _lamp
	_front.queue_redraw()


func _draw_front(canvas: Control) -> void:
	_draw_eyes(canvas)
	var lamp := TitleArtMeta.LAMP
	var cone := PackedVector2Array([lamp + Vector2(-CONE_HALF_TOP, 8), lamp + Vector2(CONE_HALF_TOP, 8),
		Vector2(lamp.x + CONE_HALF_BOTTOM, CONE_BOTTOM), Vector2(lamp.x - CONE_HALF_BOTTOM, CONE_BOTTOM)])
	canvas.draw_colored_polygon(cone, Color(CONE_COLOR, CONE_ALPHA * _flicker))
	var inner := PackedVector2Array([lamp + Vector2(-6, 8), lamp + Vector2(6, 8),
		Vector2(lamp.x + CONE_HALF_BOTTOM * 0.55, CONE_BOTTOM), Vector2(lamp.x - CONE_HALF_BOTTOM * 0.55, CONE_BOTTOM)])
	canvas.draw_colored_polygon(inner, Color(CONE_COLOR, CONE_ALPHA * 0.6 * _flicker))
	# the fixture: a housing and the lit tube
	canvas.draw_rect(Rect2(lamp.x - 18, 0, 36, 6), Color8(40, 40, 46))
	canvas.draw_rect(Rect2(lamp.x - 12, 6, 24, 3), Color8(255, 236, 170).lerp(Color8(120, 110, 90), 1.0 - _flicker))
	# dust in the beam: drifts down slowly, only drawn inside the cone
	for m in _motes:
		var t := fmod(m.y + _time * 0.02 * m.z, 1.0)
		var y := lerpf(12.0, CONE_BOTTOM - 6.0, t)
		var half := lerpf(CONE_HALF_TOP, CONE_HALF_BOTTOM, (y - 8.0) / (CONE_BOTTOM - 8.0))
		var x := lamp.x + (m.x * 2.0 - 1.0) * half * 0.8 + sin(_time * 0.7 + m.x * 9.0) * 3.0
		canvas.draw_rect(Rect2(floorf(x), floorf(y), 1, 1), Color(1.0, 0.93, 0.75, 0.55 * m.z * _flicker))
