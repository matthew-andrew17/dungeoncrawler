class_name CastPortrait
extends Control
## A speaker's portrait: the dialogue box, the premiere's STARRING cards and the pause menu's Cast tab. The
## picture is painted by art/portrait_art.py and named by the entry's "look", or by its "sprite" for a boss.
## The "contestant" look is whoever is playing, and a "retiree" entry (a Profile record) that retiree: a bust
## of their species and body in the colours they wear (ContestantLook). Small portraits show the middle of
## the picture at half size, so faces stay readable.

const PLATE := Color(0.09, 0.1, 0.14)
## Narrower than this, a contestant is their sprite in full: there is no room for a face.
const BUST_WIDTH := 36.0
## The painters' ramp (art/portrait_paint.py `ramp` and `skin`): what shadows and lights lean to, and how far.
const SHADE := Color("1c1230")
const LIGHT := Color("fff2d0")
const SKIN_SHADE := Color("4a1830")
const SKIN_LIGHT := Color("fff0d2")
const KEEP_BUSTS := 24

## Recoloured busts, by everything that decides their colours.
static var _busts: Dictionary = {}

var member: Dictionary = {}
var accent := Color(0.8, 0.8, 0.9)
var _tex: Texture2D
## Where the portrait is on `_tex` (no area: all of it).
var _at := Rect2()
var _has_actor := false


## Builds a portrait for a cast entry ({name, role, line, sprite or look}). full_body shows a contestant as
## their sprite, gear and all, instead of their face.
static func create(p_member: Dictionary, p_size: Vector2, p_accent: Color, full_body := false) -> CastPortrait:
	var p := CastPortrait.new()
	p.member = p_member
	p.accent = p_accent
	p.custom_minimum_size = p_size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if p_member.has("retiree"):
		p._dress(ContestantLook.for_retiree(p_member.retiree, GameContent.item_bases()), full_body)
	elif p.look() == "contestant":
		p._dress(_player_look(), full_body)
	else:
		p._show_painted(painted_id(p_member))
	return p


## The painted portrait a cast entry uses (&"" = none: a contestant, or a sprite nobody has painted).
static func painted_id(p_member: Dictionary) -> StringName:
	for key: String in ["look", "sprite"]:
		var id := StringName(str(p_member.get(key, "")))
		if PortraitArtMeta.AT.has(id):
			return id
	return &""


func look() -> String:
	return str(member.get("look", ""))


func _show_painted(id: StringName) -> void:
	if id != &"":
		_tex = load(PortraitArtMeta.PATH) as Texture2D
		_at = Rect2(PortraitArtMeta.AT[id], PortraitArtMeta.SIZE)
	elif str(member.get("sprite", "")) != "":
		_tex = ActorSprite.still(StringName(str(member.sprite)))


## The first contestant on the floor, or somebody new.
static func _player_look() -> ContestantLook:
	var players := PlayerRegistry.get_players()
	var pc := players[0] as PlayerCharacter if not players.is_empty() else null
	return pc.look() if pc else ContestantLook.new()


func _dress(who: ContestantLook, full_body: bool) -> void:
	if not full_body and custom_minimum_size.x >= BUST_WIDTH:
		_tex = bust(who)
		if _tex:
			return
	var actor := ActorSprite.create(&"contestant")
	if actor == null:
		return
	clip_contents = true
	actor.set_look(who)
	actor.set_facing(Vector2.DOWN)
	actor.play(&"idle")
	var k := (custom_minimum_size.y - 6.0) / 28.0
	actor.scale = Vector2(who.width, who.height) * k
	actor.position = Vector2(custom_minimum_size.x * 0.5, custom_minimum_size.y - 3.0)
	add_child(actor)
	_has_actor = true


## Which painted bust a look is: species (its ears and beard tell), body, and the shape of what is on the head.
static func bust_id(who: ContestantLook) -> StringName:
	var race := "goblin" if who.ears != &"" else "hill_dwarf" if who.beard else "human"
	var id := "%s_%s" % [race, who.body_type]
	if who.head.a > 0.0:
		id += "_" + (String(who.head_shape) if who.head_shape != &"" else "cap")
	return StringName(id)


## A contestant's face in their own colours. The sheet is painted in greys; its key sheet says what each pixel is.
static func bust(who: ContestantLook) -> Texture2D:
	var id := bust_id(who)
	if not PortraitArtMeta.CONTESTANT_AT.has(id):
		return null
	var colors := {&"skin": who.skin, &"hair": who.hair, &"jacket": who.jacket, &"accent": who.accent, &"shirt": who.shirt, &"hat": who.head}
	var key := String(id)
	for part: StringName in PortraitArtMeta.KEYS:
		key += (colors[part] as Color).to_html(false)
	if _busts.has(key):
		return _busts[key]
	var at := Rect2i(PortraitArtMeta.CONTESTANT_AT[id], PortraitArtMeta.SIZE)
	var paint := _cut(PortraitArtMeta.CONTESTANTS, at)
	var keys := _cut(PortraitArtMeta.CONTESTANT_KEYS, at)
	if paint == null or keys == null:
		return null
	var tones := PackedByteArray()
	for part: StringName in PortraitArtMeta.KEYS:
		for t in PortraitArtMeta.TONES:
			var c := tone(colors[part], t, part == &"skin")
			tones.append_array([c.r8, c.g8, c.b8])
	var data := paint.get_data()
	var what := keys.get_data()
	for i in range(0, data.size(), 3):
		var part := roundi(what[i] / 32.0)
		if part == 0:
			continue
		var from := ((part - 1) * PortraitArtMeta.TONES + roundi(what[i + 1] / 32.0)) * 3
		data[i] = tones[from]
		data[i + 1] = tones[from + 1]
		data[i + 2] = tones[from + 2]
	if _busts.size() >= KEEP_BUSTS:
		_busts.clear()
	_busts[key] = ImageTexture.create_from_image(Image.create_from_data(at.size.x, at.size.y, false, Image.FORMAT_RGB8, data))
	return _busts[key]


static func _cut(path: String, at: Rect2i) -> Image:
	var sheet := (load(path) as Texture2D).get_image()
	if sheet == null:
		return null
	var piece := sheet.get_region(at)
	piece.convert(Image.FORMAT_RGB8)
	return piece


## One tone (0 dark .. 6 light) of a colour, the way the portraits are painted.
static func tone(base: Color, t: int, is_skin := false) -> Color:
	var k := float(t) / (PortraitArtMeta.TONES - 1) * 2.0 - 1.0
	if k < 0.0:
		return base.lerp(SKIN_SHADE if is_skin else SHADE, (0.8 if is_skin else 0.78) * pow(-k, 1.05))
	return base.lerp(SKIN_LIGHT if is_skin else LIGHT, (0.6 if is_skin else 0.48) * pow(k, 1.25))


## The part of a portrait that a control of this size shows: all of it when it fits, else the middle at half size.
static func crop(control: Vector2) -> Rect2:
	var full := Vector2(PortraitArtMeta.SIZE)
	if control.x >= full.x and control.y >= full.y:
		return Rect2(Vector2.ZERO, full)
	var part := (control * 2.0).min(full).floor()
	return Rect2(((full - part) * Vector2(0.5, 0.35)).floor(), part)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, PLATE)
	var painted := _tex != null and (_at.has_area() or _tex.get_size() == Vector2(PortraitArtMeta.SIZE))
	if painted:
		var part := crop(size)
		var shown := part.size * (1.0 if part.size.x <= size.x else 0.5)
		# Half size: let the pixels blend, so no eye loses a row at an uneven window scale.
		texture_filter = TEXTURE_FILTER_NEAREST if shown == part.size else TEXTURE_FILTER_LINEAR
		draw_texture_rect_region(_tex, Rect2(((size - shown) * 0.5).floor(), shown), Rect2(_at.position + part.position, part.size))
	else:
		# A sprite stands in a spotlight.
		draw_circle(size * Vector2(0.5, 0.42), size.x * 0.42, Color(accent, 0.16))
		if _tex:
			var t := Vector2(_tex.get_size())
			var s := minf((size.x - 6) / t.x, (size.y - 4) / t.y)
			s = maxf(1.0, floorf(s)) if s >= 1.0 else s
			draw_texture_rect(_tex, Rect2((size - t * s) * Vector2(0.5, 1.0) - Vector2(0, 2), t * s), false)
	draw_rect(r, Color(accent, 0.6), false, 1.0)
