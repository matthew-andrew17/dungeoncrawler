class_name CastPortrait
extends Control
## A cast member's little portrait (the premiere's STARRING cards and the pause menu's Cast tab): the
## member's "sprite" (an ActorSprite sheet, shown at rest) or a code-drawn bust named by "look"
## (StoryBook.PORTRAIT_LOOKS). Busts are drawn on a 48x56 canvas and scaled to the control. The
## A "retiree" entry (a Profile record) is drawn as that retiree. The "contestant" look is the player's own sprite, dressed like them (species, colours, gear), when a
## contestant is on the floor; otherwise a drawn stand-in.

const CANVAS := Vector2(48, 56)
const PLATE := Color(0.09, 0.1, 0.14)

var member: Dictionary = {}
var accent := Color(0.8, 0.8, 0.9)
var _tex: Texture2D
var _has_actor := false


## Builds a portrait for a cast entry ({name, role, line, sprite or look}).
static func create(p_member: Dictionary, p_size: Vector2, p_accent: Color) -> CastPortrait:
	var p := CastPortrait.new()
	p.member = p_member
	p.accent = p_accent
	p.custom_minimum_size = p_size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sprite := str(p_member.get("sprite", ""))
	if sprite != "":
		p._tex = ActorSprite.still(StringName(sprite))
	elif p_member.has("retiree"):
		p._dress_as_retiree(p_member.retiree)
	elif p.look() == "contestant":
		p._dress_as_player()
	return p


## The first contestant's own sprite and look, standing in the portrait, feet on the plate's floor.
func _dress_as_player() -> void:
	var players := PlayerRegistry.get_players()
	var pc := players[0] as PlayerCharacter if not players.is_empty() else null
	if pc == null:
		return
	_dress(pc.look())


## A retiree's own sprite (species, body, class collar and the gear they retired in), from their Profile
## record: the barman and the lounge regulars speak as themselves.
func _dress_as_retiree(record: Dictionary) -> void:
	_dress(ContestantLook.for_retiree(record, GameContent.item_bases()))


func _dress(look_now: ContestantLook) -> void:
	var actor := ActorSprite.create(&"contestant")
	if actor == null:
		return
	clip_contents = true
	actor.set_look(look_now)
	actor.set_facing(Vector2.DOWN)
	actor.play(&"idle")
	var k := (custom_minimum_size.y - 6.0) / 28.0
	actor.scale = Vector2(look_now.width, look_now.height) * k
	actor.position = Vector2(custom_minimum_size.x * 0.5, custom_minimum_size.y - 3.0)
	add_child(actor)
	_has_actor = true


func look() -> String:
	return str(member.get("look", ""))


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, PLATE)
	# A spotlight behind whoever it is.
	var glow := accent
	glow.a = 0.16
	draw_circle(size * Vector2(0.5, 0.42), size.x * 0.42, glow)
	if _tex:
		var t := Vector2(_tex.get_size())
		var s := minf((size.x - 6) / t.x, (size.y - 4) / t.y)
		s = maxf(1.0, floorf(s)) if s >= 1.0 else s
		var dst := Rect2((size - t * s) * Vector2(0.5, 1.0) - Vector2(0, 2), t * s)
		draw_texture_rect(_tex, dst, false)
	elif not _has_actor:
		var k := minf(size.x / CANVAS.x, size.y / CANVAS.y)
		draw_set_transform((size - CANVAS * k) * 0.5, 0.0, Vector2(k, k))
		match look():
			"corporate_bro": _draw_corporate_bro()
			"system_ai": _draw_system_ai()
			"auteur": _draw_auteur()
			"missing_poster": _draw_missing_poster()
			"intern": _draw_intern()
			"solicitor": _draw_solicitor()
			"cousin": _draw_cousin()
			"temp": _draw_temp()
			"facilities": _draw_facilities()
			"commissioner": _draw_commissioner()
			"inspector": _draw_inspector()
			"scientist": _draw_scientist()
			"warden": _draw_warden()
			"farmer": _draw_farmer()
			"drains": _draw_drains()
			"miller": _draw_miller()
			"keeper": _draw_keeper()
			"executive": _draw_executive()
			"duchess": _draw_duchess()
			_: _draw_contestant()
		draw_set_transform(Vector2.ZERO)
	var edge := accent
	edge.a = 0.6
	draw_rect(r, edge, false, 1.0)


func _poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func _shoulders(color: Color) -> void:
	_poly([Vector2(4, 56), Vector2(7, 44), Vector2(15, 39), Vector2(33, 39), Vector2(41, 44), Vector2(44, 56)], color)


## Chad: tan, a blond swoop, aviators, a smirk, a fleece quarter-zip vest over a popped collar and a
## Bluetooth earpiece. Corporate bro.
func _draw_corporate_bro() -> void:
	var skin := Color(0.93, 0.68, 0.48)
	_poly([Vector2(3, 56), Vector2(6, 45), Vector2(15, 39), Vector2(33, 39), Vector2(42, 45), Vector2(45, 56)], Color(0.62, 0.78, 0.95))
	# Vest: navy fleece over the shirt, open at the chest, with a little V logo.
	_poly([Vector2(3, 56), Vector2(6, 45), Vector2(15, 39), Vector2(20, 41), Vector2(22, 56)], Color(0.13, 0.17, 0.32))
	_poly([Vector2(45, 56), Vector2(42, 45), Vector2(33, 39), Vector2(28, 41), Vector2(26, 56)], Color(0.13, 0.17, 0.32))
	draw_line(Vector2(22, 46), Vector2(22, 56), Color(0.75, 0.75, 0.8), 1.0)
	draw_line(Vector2(33, 47), Vector2(35, 50), Color(1.0, 0.78, 0.3), 1.0)
	draw_line(Vector2(35, 50), Vector2(37, 47), Color(1.0, 0.78, 0.3), 1.0)
	draw_rect(Rect2(20, 34, 8, 7), skin.darkened(0.08))
	# Popped collar.
	_poly([Vector2(16, 40), Vector2(19, 33), Vector2(23, 41)], Color(0.96, 0.97, 1.0))
	_poly([Vector2(32, 40), Vector2(29, 33), Vector2(25, 41)], Color(0.96, 0.97, 1.0))
	# Head and jaw.
	_poly([Vector2(14, 18), Vector2(34, 18), Vector2(34, 28), Vector2(30, 34), Vector2(18, 34), Vector2(14, 28)], skin)
	draw_rect(Rect2(12, 22, 3, 5), skin.darkened(0.1))
	draw_rect(Rect2(33, 22, 3, 5), skin.darkened(0.1))
	draw_rect(Rect2(34, 23, 3, 4), Color(0.25, 0.27, 0.3))
	# The swoop: gelled blond, swept up and over to one side.
	_poly([Vector2(13, 21), Vector2(13, 13), Vector2(18, 8), Vector2(28, 6), Vector2(38, 8), Vector2(36, 12), Vector2(30, 13),
		Vector2(35, 18), Vector2(26, 15), Vector2(18, 17), Vector2(15, 21)], Color(0.96, 0.82, 0.42))
	draw_line(Vector2(18, 11), Vector2(30, 8), Color(1.0, 0.94, 0.7), 1.0)
	# Aviators.
	_poly([Vector2(15, 21), Vector2(23, 21), Vector2(22, 26), Vector2(17, 26)], Color(0.1, 0.1, 0.14))
	_poly([Vector2(25, 21), Vector2(33, 21), Vector2(31, 26), Vector2(26, 26)], Color(0.1, 0.1, 0.14))
	draw_line(Vector2(23, 21.5), Vector2(25, 21.5), Color(0.95, 0.78, 0.35), 1.0)
	draw_line(Vector2(17, 22), Vector2(19, 22), Color(0.6, 0.7, 0.9), 1.0)
	draw_line(Vector2(27, 22), Vector2(29, 22), Color(0.6, 0.7, 0.9), 1.0)
	# Smirk: a one-sided grin with too many teeth.
	_poly([Vector2(20, 29), Vector2(30, 28), Vector2(28, 31), Vector2(21, 30)], Color(0.98, 0.98, 0.95))
	draw_line(Vector2(19, 29), Vector2(31, 27), Color(0.55, 0.3, 0.25), 1.0)


## The System AI: a beige terminal with a cyan face on a green-black screen.
func _draw_system_ai() -> void:
	draw_rect(Rect2(14, 44, 20, 4), Color(0.55, 0.52, 0.45))
	draw_rect(Rect2(8, 48, 32, 6), Color(0.7, 0.67, 0.58))
	draw_rect(Rect2(6, 8, 36, 36), Color(0.78, 0.75, 0.66))
	draw_rect(Rect2(6, 8, 36, 36), Color(0.45, 0.43, 0.38), false, 1.0)
	draw_rect(Rect2(10, 12, 28, 24), Color(0.02, 0.07, 0.07))
	var cyan := Term.CYAN
	for y in range(13, 36, 2):
		draw_line(Vector2(10, y), Vector2(38, y), Color(cyan, 0.08), 1.0)
	draw_rect(Rect2(15, 18, 6, 3), cyan)
	draw_rect(Rect2(27, 18, 6, 3), cyan)
	draw_line(Vector2(16, 29), Vector2(32, 29), cyan, 1.0)
	draw_rect(Rect2(34, 39, 3, 2), Color(0.3, 1.0, 0.45))


## Viktor Gravemark: pale, black beret and turtleneck, round dark glasses, goatee, a long red scarf.
func _draw_auteur() -> void:
	var skin := Color(0.9, 0.82, 0.74)
	_shoulders(Color(0.08, 0.08, 0.1))
	_poly([Vector2(17, 36), Vector2(31, 36), Vector2(32, 42), Vector2(16, 42)], Color(0.62, 0.08, 0.1))
	_poly([Vector2(27, 40), Vector2(33, 40), Vector2(31, 56), Vector2(26, 56)], Color(0.62, 0.08, 0.1))
	_poly([Vector2(15, 17), Vector2(33, 17), Vector2(33, 28), Vector2(28, 35), Vector2(20, 35), Vector2(15, 28)], skin)
	draw_circle(Vector2(19.5, 23), 3.2, Color(0.05, 0.05, 0.07))
	draw_circle(Vector2(28.5, 23), 3.2, Color(0.05, 0.05, 0.07))
	draw_line(Vector2(22.5, 23), Vector2(25.5, 23), Color(0.05, 0.05, 0.07), 1.0)
	_poly([Vector2(21, 31), Vector2(27, 31), Vector2(25, 36), Vector2(23, 36)], Color(0.2, 0.17, 0.15))
	draw_line(Vector2(21, 29), Vector2(27, 29), Color(0.45, 0.3, 0.3), 1.0)
	# The beret, worn at a festival angle.
	_poly([Vector2(11, 17), Vector2(14, 11), Vector2(22, 8), Vector2(32, 9), Vector2(37, 13), Vector2(34, 17)], Color(0.1, 0.1, 0.13))
	draw_line(Vector2(24, 8), Vector2(25, 5), Color(0.1, 0.1, 0.13), 2.0)


## Edmund: nobody has a photo, so a MISSING poster with a silhouette and a question mark.
func _draw_missing_poster() -> void:
	draw_rect(Rect2(5, 3, 38, 50), Color(0.86, 0.8, 0.66))
	draw_rect(Rect2(5, 3, 38, 50), Color(0.5, 0.42, 0.3), false, 1.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(5, 12), "MISSING", HORIZONTAL_ALIGNMENT_CENTER, 38, 8, Color(0.45, 0.08, 0.08))
	draw_rect(Rect2(10, 15, 28, 28), Color(0.7, 0.64, 0.52))
	_poly([Vector2(12, 43), Vector2(15, 36), Vector2(20, 34), Vector2(28, 34), Vector2(33, 36), Vector2(36, 43)], Color(0.25, 0.22, 0.2))
	draw_circle(Vector2(24, 27), 6.5, Color(0.25, 0.22, 0.2))
	draw_string(font, Vector2(10, 31), "?", HORIZONTAL_ALIGNMENT_CENTER, 28, 10, Color(0.9, 0.85, 0.7))
	draw_string(font, Vector2(5, 51), "20 YRS", HORIZONTAL_ALIGNMENT_CENTER, 38, 6, Color(0.3, 0.25, 0.2))
	draw_circle(Vector2(24, 4), 1.5, Color(0.75, 0.2, 0.2))


## The Intern: young and tired, dark hair falling over his eyes, a shabby black waistcoat over a
## once-white shirt, and a brass winding key on a string round his neck.
func _draw_intern() -> void:
	var skin := Color(0.89, 0.72, 0.59)
	_shoulders(Color(0.9, 0.88, 0.82))
	_poly([Vector2(4, 56), Vector2(7, 44), Vector2(15, 39), Vector2(20, 41), Vector2(21, 56)], Color(0.17, 0.15, 0.19))
	_poly([Vector2(44, 56), Vector2(41, 44), Vector2(33, 39), Vector2(28, 41), Vector2(27, 56)], Color(0.17, 0.15, 0.19))
	draw_rect(Rect2(22, 48, 1, 1), Color(0.75, 0.62, 0.3))
	draw_rect(Rect2(22, 52, 1, 1), Color(0.75, 0.62, 0.3))
	draw_rect(Rect2(20, 34, 8, 6), skin.darkened(0.1))
	_poly([Vector2(15, 17), Vector2(33, 17), Vector2(33, 28), Vector2(29, 34), Vector2(19, 34), Vector2(15, 28)], skin)
	# Hair: overgrown, a fringe over one eye.
	_poly([Vector2(13, 24), Vector2(13, 14), Vector2(19, 9), Vector2(29, 9), Vector2(35, 14), Vector2(35, 22), Vector2(32, 17),
		Vector2(28, 25), Vector2(25, 18), Vector2(17, 18), Vector2(15, 24)], Color(0.18, 0.14, 0.12))
	draw_rect(Rect2(18, 23, 3, 2), Color(0.12, 0.1, 0.1))
	draw_line(Vector2(17, 26), Vector2(21, 26), skin.darkened(0.18), 1.0)
	draw_line(Vector2(21, 30), Vector2(26, 30), Color(0.5, 0.32, 0.28), 1.0)
	# The key on its string.
	draw_line(Vector2(19, 40), Vector2(24, 47), Color(0.35, 0.3, 0.25), 1.0)
	draw_line(Vector2(29, 40), Vector2(24, 47), Color(0.35, 0.3, 0.25), 1.0)
	draw_circle(Vector2(24, 48.5), 2.0, Color(0.85, 0.66, 0.25))
	draw_rect(Rect2(23.5, 50, 1, 5), Color(0.85, 0.66, 0.25))
	draw_rect(Rect2(24.5, 53, 2, 1), Color(0.85, 0.66, 0.25))


## Mr. Thrushwood: old and thin, grey side-whiskers, a bald crown, pince-nez on a ribbon, a black
## frock coat with a high white collar, and a pocket watch chain (he bills by the minute).
func _draw_solicitor() -> void:
	var skin := Color(0.88, 0.78, 0.68)
	_shoulders(Color(0.08, 0.08, 0.1))
	_poly([Vector2(19, 39), Vector2(29, 39), Vector2(27, 50), Vector2(21, 50)], Color(0.95, 0.95, 0.92))
	draw_rect(Rect2(22, 40, 4, 3), Color(0.2, 0.2, 0.24))
	draw_line(Vector2(30, 47), Vector2(37, 50), Color(0.85, 0.68, 0.28), 1.0)
	draw_circle(Vector2(37.5, 51), 1.6, Color(0.85, 0.68, 0.28))
	draw_rect(Rect2(20, 34, 8, 6), skin.darkened(0.12))
	_poly([Vector2(16, 15), Vector2(32, 15), Vector2(32, 28), Vector2(28, 35), Vector2(20, 35), Vector2(16, 28)], skin)
	draw_circle(Vector2(24, 15), 8.0, skin.lightened(0.05))
	# Side-whiskers and the fringe of grey hair round a bald crown.
	_poly([Vector2(14, 14), Vector2(17, 14), Vector2(18, 30), Vector2(15, 28)], Color(0.72, 0.72, 0.74))
	_poly([Vector2(34, 14), Vector2(31, 14), Vector2(30, 30), Vector2(33, 28)], Color(0.72, 0.72, 0.74))
	# Pince-nez on a ribbon.
	draw_arc(Vector2(20.5, 23), 2.4, 0, TAU, 10, Color(0.2, 0.2, 0.22), 1.0)
	draw_arc(Vector2(27.5, 23), 2.4, 0, TAU, 10, Color(0.2, 0.2, 0.22), 1.0)
	draw_line(Vector2(22.9, 23), Vector2(25.1, 23), Color(0.2, 0.2, 0.22), 1.0)
	draw_line(Vector2(18, 24), Vector2(16, 38), Color(0.1, 0.1, 0.12), 1.0)
	draw_line(Vector2(21, 31), Vector2(27, 31), Color(0.5, 0.32, 0.3), 1.0)


## Cousin Percival: ruddy and pleased with himself, a tweed hunting cap, a tweed jacket, a check
## waistcoat and a surveyor's measuring tape round his neck.
func _draw_cousin() -> void:
	var skin := Color(0.95, 0.7, 0.6)
	var tweed := Color(0.54, 0.48, 0.33)
	_shoulders(tweed)
	_poly([Vector2(18, 40), Vector2(30, 40), Vector2(29, 56), Vector2(19, 56)], Color(0.72, 0.36, 0.25))
	for y in range(42, 56, 3):
		draw_line(Vector2(19, y), Vector2(29, y), Color(0.55, 0.25, 0.18), 1.0)
	draw_line(Vector2(17, 39), Vector2(20, 54), Color(0.95, 0.82, 0.3), 2.0)
	draw_line(Vector2(31, 39), Vector2(28, 52), Color(0.95, 0.82, 0.3), 2.0)
	draw_rect(Rect2(20, 34, 8, 6), skin.darkened(0.1))
	_poly([Vector2(15, 17), Vector2(33, 17), Vector2(34, 28), Vector2(29, 35), Vector2(19, 35), Vector2(14, 28)], skin)
	draw_circle(Vector2(17, 29), 2.4, Color(0.95, 0.5, 0.45))
	draw_circle(Vector2(31, 29), 2.4, Color(0.95, 0.5, 0.45))
	draw_rect(Rect2(18, 23, 3, 2), Color(0.15, 0.12, 0.1))
	draw_rect(Rect2(27, 23, 3, 2), Color(0.15, 0.12, 0.1))
	_poly([Vector2(19, 30), Vector2(29, 30), Vector2(27, 32), Vector2(21, 32)], Color(0.98, 0.97, 0.94))
	# The hunting cap, with its peak forward.
	_poly([Vector2(13, 19), Vector2(14, 12), Vector2(22, 8), Vector2(32, 9), Vector2(35, 14), Vector2(35, 19)], tweed)
	_poly([Vector2(26, 18), Vector2(40, 17), Vector2(40, 20), Vector2(27, 21)], tweed.darkened(0.25))
	draw_line(Vector2(16, 13), Vector2(32, 12), tweed.darkened(0.2), 1.0)


## Temp #212: young and cheerful, a borrowed grey hoodie two sizes too big, messy hair and a
## VISITOR badge on a lanyard (he has been a visitor since 2019).
func _draw_temp() -> void:
	var skin := Color(0.78, 0.58, 0.44)
	_shoulders(Color(0.55, 0.56, 0.6))
	_poly([Vector2(16, 40), Vector2(24, 47), Vector2(32, 40), Vector2(30, 38), Vector2(18, 38)], Color(0.45, 0.46, 0.5))
	draw_rect(Rect2(20, 34, 8, 6), skin.darkened(0.1))
	_poly([Vector2(15, 16), Vector2(33, 16), Vector2(33, 28), Vector2(29, 34), Vector2(19, 34), Vector2(15, 28)], skin)
	_poly([Vector2(13, 21), Vector2(14, 12), Vector2(19, 8), Vector2(24, 11), Vector2(29, 7), Vector2(35, 12), Vector2(35, 21),
		Vector2(32, 16), Vector2(26, 15), Vector2(20, 17), Vector2(16, 16)], Color(0.2, 0.14, 0.1))
	draw_rect(Rect2(18, 22, 3, 2), Color(0.15, 0.12, 0.1))
	draw_rect(Rect2(27, 22, 3, 2), Color(0.15, 0.12, 0.1))
	# A big grin.
	_poly([Vector2(19, 29), Vector2(29, 29), Vector2(27, 32), Vector2(21, 32)], Color(0.98, 0.97, 0.94))
	draw_line(Vector2(19, 39), Vector2(23, 47), Color(0.85, 0.2, 0.2), 1.0)
	draw_line(Vector2(29, 39), Vector2(25, 47), Color(0.85, 0.2, 0.2), 1.0)
	draw_rect(Rect2(18, 47, 12, 8), Color(0.96, 0.96, 0.9))
	draw_rect(Rect2(18, 47, 12, 2), Color(0.85, 0.2, 0.2))
	draw_string(ThemeDB.fallback_font, Vector2(18, 54), "VISITOR", HORIZONTAL_ALIGNMENT_CENTER, 12, 4, Color(0.1, 0.1, 0.1))


## Gordon from Facilities: fifties, grey combover, square glasses, a hi-vis vest over a short-sleeved
## shirt and tie, a lanyard and a label maker in his top pocket.
func _draw_facilities() -> void:
	var skin := Color(0.91, 0.72, 0.6)
	_shoulders(Color(0.88, 0.9, 0.95))
	_poly([Vector2(4, 56), Vector2(7, 44), Vector2(15, 39), Vector2(20, 41), Vector2(20, 56)], Color(0.92, 0.9, 0.18))
	_poly([Vector2(44, 56), Vector2(41, 44), Vector2(33, 39), Vector2(28, 41), Vector2(28, 56)], Color(0.92, 0.9, 0.18))
	draw_rect(Rect2(6, 49, 14, 2), Color(0.85, 0.85, 0.85))
	draw_rect(Rect2(28, 49, 14, 2), Color(0.85, 0.85, 0.85))
	_poly([Vector2(22, 40), Vector2(26, 40), Vector2(25, 54), Vector2(23, 54)], Color(0.6, 0.12, 0.12))
	draw_rect(Rect2(30, 42, 5, 8), Color(0.25, 0.25, 0.3))
	draw_rect(Rect2(31, 43, 3, 2), Color(0.6, 0.8, 0.6))
	draw_rect(Rect2(20, 34, 8, 6), skin.darkened(0.12))
	_poly([Vector2(15, 17), Vector2(33, 17), Vector2(33, 28), Vector2(29, 35), Vector2(19, 35), Vector2(15, 28)], skin)
	# The combover.
	_poly([Vector2(14, 21), Vector2(15, 14), Vector2(22, 11), Vector2(33, 12), Vector2(34, 17), Vector2(18, 15), Vector2(16, 21)], Color(0.55, 0.55, 0.56))
	draw_rect(Rect2(17, 21, 6, 4), Color(0.15, 0.15, 0.18), false, 1.0)
	draw_rect(Rect2(25, 21, 6, 4), Color(0.15, 0.15, 0.18), false, 1.0)
	draw_line(Vector2(23, 22), Vector2(25, 22), Color(0.15, 0.15, 0.18), 1.0)
	draw_line(Vector2(21, 31), Vector2(27, 31), Color(0.45, 0.28, 0.25), 1.0)


## The Bureau's Assistant Commissioner: grey suit, lanyard, a neat grey bun and half-moon glasses.
func _draw_commissioner() -> void:
	var skin := Color(0.9, 0.74, 0.64)
	_shoulders(Color(0.42, 0.44, 0.48))
	_poly([Vector2(20, 40), Vector2(28, 40), Vector2(26, 52), Vector2(22, 52)], Color(0.92, 0.92, 0.95))
	draw_line(Vector2(19, 39), Vector2(24, 48), Color(0.3, 0.55, 0.85), 1.0)
	draw_line(Vector2(29, 39), Vector2(24, 48), Color(0.3, 0.55, 0.85), 1.0)
	draw_rect(Rect2(21, 48, 6, 6), Color(0.95, 0.95, 0.9))
	draw_rect(Rect2(20, 34, 8, 6), skin.darkened(0.12))
	_poly([Vector2(15, 17), Vector2(33, 17), Vector2(33, 28), Vector2(29, 35), Vector2(19, 35), Vector2(15, 28)], skin)
	var hair := Color(0.66, 0.66, 0.7)
	_poly([Vector2(14, 24), Vector2(14, 15), Vector2(20, 10), Vector2(28, 10), Vector2(34, 15), Vector2(34, 24), Vector2(32, 17), Vector2(16, 17)], hair)
	_poly([Vector2(20, 5), Vector2(28, 5), Vector2(29, 10), Vector2(19, 10)], hair.darkened(0.1))
	# Half-moon glasses, low on the nose.
	draw_line(Vector2(17, 25), Vector2(22, 25), Color(0.8, 0.7, 0.3), 1.0)
	draw_line(Vector2(26, 25), Vector2(31, 25), Color(0.8, 0.7, 0.3), 1.0)
	draw_rect(Rect2(18, 22, 3, 2), Color(0.15, 0.12, 0.12))
	draw_rect(Rect2(27, 22, 3, 2), Color(0.15, 0.12, 0.12))
	draw_line(Vector2(21, 31), Vector2(27, 31), Color(0.55, 0.3, 0.3), 1.0)


## The missing inspector: a white hard hat, a hi-vis tabard and a clipboard held to his chest.
func _draw_inspector() -> void:
	var skin := Color(0.86, 0.66, 0.54)
	_shoulders(Color(0.35, 0.36, 0.4))
	_poly([Vector2(6, 56), Vector2(9, 43), Vector2(19, 39), Vector2(29, 39), Vector2(39, 43), Vector2(42, 56)], Color(0.95, 0.85, 0.15))
	draw_rect(Rect2(8, 48, 32, 2), Color(0.88, 0.88, 0.88))
	draw_rect(Rect2(27, 44, 9, 11), Color(0.62, 0.45, 0.26))
	draw_rect(Rect2(28, 46, 7, 8), Color(0.96, 0.96, 0.92))
	draw_rect(Rect2(30, 43, 3, 2), Color(0.7, 0.7, 0.72))
	draw_rect(Rect2(20, 34, 8, 6), skin.darkened(0.12))
	_poly([Vector2(15, 18), Vector2(33, 18), Vector2(33, 28), Vector2(29, 35), Vector2(19, 35), Vector2(15, 28)], skin)
	_poly([Vector2(13, 19), Vector2(15, 11), Vector2(20, 7), Vector2(28, 7), Vector2(33, 11), Vector2(35, 19)], Color(0.96, 0.96, 0.94))
	draw_rect(Rect2(11, 18, 26, 2), Color(0.85, 0.85, 0.82))
	draw_rect(Rect2(18, 23, 3, 2), Color(0.15, 0.12, 0.1))
	draw_rect(Rect2(27, 23, 3, 2), Color(0.15, 0.12, 0.1))
	draw_rect(Rect2(19, 29, 10, 2), Color(0.55, 0.55, 0.55))
	draw_line(Vector2(21, 32), Vector2(27, 32), Color(0.5, 0.3, 0.25), 1.0)


## Dr. Ottoline Vask: a scorched lab coat over a dark jumper, brass goggles pushed up into wild grey-streaked
## hair, and a soldering burn on one cheek.
func _draw_scientist() -> void:
	var skin := Color(0.88, 0.7, 0.58)
	_shoulders(Color(0.93, 0.92, 0.88))
	_poly([Vector2(19, 40), Vector2(29, 40), Vector2(27, 56), Vector2(21, 56)], Color(0.2, 0.22, 0.3))
	draw_line(Vector2(19, 40), Vector2(16, 56), Color(0.7, 0.68, 0.64), 1.0)
	draw_line(Vector2(29, 40), Vector2(32, 56), Color(0.7, 0.68, 0.64), 1.0)
	draw_rect(Rect2(33, 46, 5, 1), Color(0.35, 0.3, 0.25))
	draw_rect(Rect2(10, 50, 6, 2), Color(0.55, 0.5, 0.42))
	draw_rect(Rect2(20, 34, 8, 6), skin.darkened(0.12))
	_poly([Vector2(15, 17), Vector2(33, 17), Vector2(33, 28), Vector2(29, 35), Vector2(19, 35), Vector2(15, 28)], skin)
	var hair := Color(0.3, 0.27, 0.27)
	_poly([Vector2(11, 30), Vector2(12, 14), Vector2(18, 7), Vector2(30, 6), Vector2(37, 13), Vector2(37, 30), Vector2(33, 18), Vector2(15, 18)], hair)
	draw_line(Vector2(14, 12), Vector2(20, 7), Color(0.75, 0.75, 0.78), 1.0)
	draw_line(Vector2(31, 8), Vector2(36, 15), Color(0.75, 0.75, 0.78), 1.0)
	# Goggles pushed up on the forehead.
	draw_rect(Rect2(14, 13, 20, 2), Color(0.35, 0.25, 0.15))
	draw_circle(Vector2(19, 14), 3.0, Color(0.72, 0.55, 0.25))
	draw_circle(Vector2(29, 14), 3.0, Color(0.72, 0.55, 0.25))
	draw_circle(Vector2(19, 14), 2.0, Color(0.55, 0.85, 0.8))
	draw_circle(Vector2(29, 14), 2.0, Color(0.55, 0.85, 0.8))
	draw_rect(Rect2(18, 23, 3, 2), Color(0.15, 0.12, 0.1))
	draw_rect(Rect2(27, 23, 3, 2), Color(0.15, 0.12, 0.1))
	draw_rect(Rect2(30, 28, 2, 1), Color(0.7, 0.35, 0.3))
	draw_line(Vector2(21, 31), Vector2(27, 30), Color(0.5, 0.3, 0.25), 1.0)


## Warden Ashby, dressed as their boss sprite (art/enemy_art.py warden_ashby): a grey greatcoat under a shoulder
## cape, an oxblood muffler, a hound whistle on a brass chain, a tweed flat cap with the Board's badge and a
## heavy grey moustache.
func _draw_warden() -> void:
	var skin := Color("c8a083")
	var cape := Color("434852")
	var brass := Color("d8b040")
	var muffler := Color("7e2a30")
	var tweed := Color("4a4238")
	var grey := Color("c4c4c0")
	_shoulders(Color("565c66"))
	_poly([Vector2(3, 53), Vector2(7, 43), Vector2(18, 38), Vector2(30, 38), Vector2(41, 43), Vector2(45, 53), Vector2(25, 50)], cape)
	draw_line(Vector2(3, 53), Vector2(25, 50), cape.darkened(0.35), 1.0)
	draw_line(Vector2(25, 50), Vector2(45, 53), cape.darkened(0.35), 1.0)
	draw_line(Vector2(25, 42), Vector2(25, 50), cape.darkened(0.35), 1.0)
	draw_rect(Rect2(21, 52, 2, 2), brass)
	draw_rect(Rect2(28, 52, 2, 2), brass)
	# The whistle, on its chain.
	draw_polyline(PackedVector2Array([Vector2(33, 43), Vector2(28, 47), Vector2(20, 47), Vector2(15, 44)]), brass, 1.0)
	draw_rect(Rect2(14, 43, 3, 6), Color("e4e8ee"))
	draw_rect(Rect2(14, 45, 2, 1), Color("8a8e96"))
	# A long, lean face.
	_poly([Vector2(16, 17), Vector2(33, 17), Vector2(33, 29), Vector2(29, 38), Vector2(20, 38), Vector2(16, 29)], skin)
	_poly([Vector2(16, 27), Vector2(19, 31), Vector2(20, 38), Vector2(16, 30)], skin.darkened(0.18))
	_poly([Vector2(33, 27), Vector2(30, 31), Vector2(29, 38), Vector2(33, 30)], skin.darkened(0.18))
	draw_rect(Rect2(14, 18, 3, 10), grey.darkened(0.18))
	draw_rect(Rect2(32, 18, 2, 9), grey.darkened(0.18))
	_poly([Vector2(15, 37), Vector2(33, 37), Vector2(35, 40), Vector2(31, 44), Vector2(17, 44), Vector2(13, 40)], muffler)
	draw_line(Vector2(14, 41), Vector2(34, 41), muffler.darkened(0.3), 1.0)
	# The flat cap, its badge and its short peak.
	_poly([Vector2(12, 18), Vector2(13, 11), Vector2(21, 6), Vector2(31, 8), Vector2(37, 14), Vector2(37, 18)], tweed)
	draw_line(Vector2(21, 7), Vector2(18, 16), tweed.darkened(0.22), 1.0)
	_poly([Vector2(17, 17), Vector2(37, 16), Vector2(41, 20), Vector2(19, 20)], tweed.darkened(0.38))
	draw_rect(Rect2(25, 10, 5, 5), brass)
	draw_rect(Rect2(26, 11, 2, 2), brass.lightened(0.45))
	draw_rect(Rect2(19, 22, 5, 1), grey)
	draw_rect(Rect2(27, 22, 5, 1), grey)
	draw_rect(Rect2(20, 24, 3, 2), Color("1d1626"))
	draw_rect(Rect2(28, 24, 3, 2), Color("1d1626"))
	draw_rect(Rect2(25, 25, 2, 5), skin.darkened(0.2))
	_poly([Vector2(17, 34), Vector2(20, 30), Vector2(31, 30), Vector2(34, 34), Vector2(29, 33), Vector2(25, 32), Vector2(21, 33)], Color("dcdcd6"))


## You: a buzz cut, an orange contestant jumpsuit and a number on a lanyard.
func _draw_contestant() -> void:
	var skin := Color(0.85, 0.64, 0.5)
	_shoulders(Color(0.95, 0.5, 0.15))
	draw_rect(Rect2(20, 34, 8, 6), skin.darkened(0.1))
	_poly([Vector2(15, 16), Vector2(33, 16), Vector2(33, 28), Vector2(29, 34), Vector2(19, 34), Vector2(15, 28)], skin)
	_poly([Vector2(14, 20), Vector2(15, 13), Vector2(24, 10), Vector2(33, 13), Vector2(34, 20), Vector2(32, 16), Vector2(16, 16)], Color(0.3, 0.22, 0.16))
	draw_rect(Rect2(18, 22, 3, 2), Color(0.15, 0.12, 0.1))
	draw_rect(Rect2(27, 22, 3, 2), Color(0.15, 0.12, 0.1))
	draw_line(Vector2(21, 30), Vector2(27, 30), Color(0.5, 0.3, 0.25), 1.0)
	draw_line(Vector2(19, 39), Vector2(24, 46), Color(0.2, 0.35, 0.8), 1.0)
	draw_line(Vector2(29, 39), Vector2(24, 46), Color(0.2, 0.35, 0.8), 1.0)
	draw_rect(Rect2(19, 46, 10, 8), Color(0.95, 0.95, 0.9))
	draw_string(ThemeDB.fallback_font, Vector2(19, 53), "#?", HORIZONTAL_ALIGNMENT_CENTER, 10, 6, Color(0.1, 0.1, 0.1))


func _head(skin: Color) -> void:
	draw_rect(Rect2(20, 34, 8, 6), skin.darkened(0.12))
	_poly([Vector2(15, 17), Vector2(33, 17), Vector2(33, 28), Vector2(29, 35), Vector2(19, 35), Vector2(15, 28)], skin)


## Mabel Thresh, who farms Lowfield: a straw hat older than the Dungeon, a waxed jacket, a red neckerchief and
## a face that has already heard your excuse.
func _draw_farmer() -> void:
	var skin := Color("d0906a")
	var straw := Color("dcbc64")
	_shoulders(Color("56623a"))
	_poly([Vector2(19, 40), Vector2(29, 40), Vector2(27, 56), Vector2(21, 56)], Color("c8b48a"))
	draw_line(Vector2(19, 40), Vector2(17, 56), Color("3a4426"), 1.0)
	draw_line(Vector2(29, 40), Vector2(31, 56), Color("3a4426"), 1.0)
	_head(skin)
	_poly([Vector2(16, 37), Vector2(32, 37), Vector2(25, 45), Vector2(23, 45)], Color("a83a2c"))
	_poly([Vector2(13, 31), Vector2(13, 19), Vector2(17, 17), Vector2(17, 28)], Color("c8c4b8"))
	_poly([Vector2(35, 31), Vector2(35, 19), Vector2(31, 17), Vector2(31, 28)], Color("b4b0a4"))
	_poly([Vector2(5, 19), Vector2(12, 14), Vector2(36, 14), Vector2(43, 19), Vector2(24, 21)], straw.darkened(0.18))
	_poly([Vector2(14, 15), Vector2(17, 6), Vector2(31, 6), Vector2(34, 15)], straw)
	draw_rect(Rect2(14, 13, 20, 2), Color("7a3a2a"))
	for i in 5:
		draw_line(Vector2(17 + i * 3.4, 7), Vector2(16 + i * 3.8, 12), straw.darkened(0.14), 1.0)
	# A straw, and one eyebrow up.
	draw_line(Vector2(26, 31), Vector2(35, 28), Color("e8d08a"), 1.0)
	draw_line(Vector2(17, 23), Vector2(21, 23), Color("6a5a4a"), 1.0)
	draw_line(Vector2(26, 21), Vector2(31, 22), Color("6a5a4a"), 1.0)
	draw_rect(Rect2(18, 25, 3, 1), Color("1d1626"))
	draw_rect(Rect2(27, 24, 3, 2), Color("1d1626"))
	draw_line(Vector2(20, 32), Vector2(27, 31), Color("7a3e30"), 1.0)


## Nell Cray, county drains: a yellow hard hat with a lamp on it, orange waterproofs, a dipstick over one shoulder.
func _draw_drains() -> void:
	var skin := Color("8a5a3e")
	var hat := Color("e8d24a")
	draw_line(Vector2(40, 56), Vector2(43, 4), Color("d8d8d0"), 2.0)
	for i in 8:
		draw_rect(Rect2(41, 8 + i * 6, 3, 1), Color("b83a2a"))
	_shoulders(Color("d86a24"))
	draw_rect(Rect2(6, 49, 36, 3), Color("e4e6d8"))
	_poly([Vector2(17, 40), Vector2(31, 40), Vector2(24, 48)], Color("3e5262"))
	_head(skin)
	_poly([Vector2(13, 32), Vector2(13, 18), Vector2(16, 18), Vector2(17, 30)], Color("1e1a1c"))
	_poly([Vector2(35, 32), Vector2(35, 18), Vector2(32, 18), Vector2(31, 30)], Color("1e1a1c"))
	_poly([Vector2(12, 18), Vector2(14, 9), Vector2(20, 5), Vector2(28, 5), Vector2(34, 9), Vector2(36, 18)], hat)
	draw_rect(Rect2(10, 17, 28, 2), hat.darkened(0.2))
	draw_rect(Rect2(22, 5, 4, 12), hat.lightened(0.2))
	draw_circle(Vector2(24, 12), 3.5, Color("3a3a40"))
	draw_circle(Vector2(24, 12), 2.5, Color("fff6c8"))
	draw_rect(Rect2(18, 23, 3, 2), Color("1a1214"))
	draw_rect(Rect2(27, 23, 3, 2), Color("1a1214"))
	draw_line(Vector2(20, 31), Vector2(28, 30), Color("5a2e22"), 1.0)


## Pell, the miller: flour to the eyebrows, a soft white cap and a moustache you could bake.
func _draw_miller() -> void:
	var skin := Color("e4c0a4")
	_shoulders(Color("cfc6b0"))
	_poly([Vector2(14, 41), Vector2(34, 41), Vector2(36, 56), Vector2(12, 56)], Color("ece6d6"))
	draw_line(Vector2(15, 41), Vector2(18, 37), Color("b0a68e"), 1.0)
	draw_line(Vector2(33, 41), Vector2(30, 37), Color("b0a68e"), 1.0)
	_head(skin)
	_poly([Vector2(12, 18), Vector2(10, 11), Vector2(16, 5), Vector2(30, 4), Vector2(38, 10), Vector2(36, 18)], Color("f2eee2"))
	draw_rect(Rect2(13, 16, 22, 3), Color("d6cfbc"))
	draw_rect(Rect2(17, 21, 5, 1), Color("f6f2e8"))
	draw_rect(Rect2(26, 21, 5, 1), Color("f6f2e8"))
	draw_rect(Rect2(18, 23, 3, 2), Color("2a2430"))
	draw_rect(Rect2(27, 23, 3, 2), Color("2a2430"))
	_poly([Vector2(14, 31), Vector2(20, 27), Vector2(24, 28), Vector2(28, 27), Vector2(34, 31), Vector2(28, 31), Vector2(24, 30), Vector2(20, 31)], Color("e6e0d0"))
	for at: Vector2 in [Vector2(16, 27), Vector2(31, 26), Vector2(28, 33), Vector2(12, 47), Vector2(34, 50)]:
		draw_rect(Rect2(at, Vector2(1, 1)), Color.WHITE)


## Head Keeper Penstock, dressed as the boss sprite: blue serge, brass buttons, a peaked cap and mutton chops.
func _draw_keeper() -> void:
	var skin := Color("d49a80")
	var serge := Color("2e4258")
	var brass := Color("d8b040")
	_shoulders(serge)
	draw_line(Vector2(24, 40), Vector2(24, 56), serge.darkened(0.4), 1.0)
	for y: float in [43.0, 48.0, 53.0]:
		draw_rect(Rect2(20, y, 2, 2), brass)
		draw_rect(Rect2(27, y, 2, 2), brass)
	_poly([Vector2(17, 39), Vector2(31, 39), Vector2(29, 43), Vector2(19, 43)], serge.darkened(0.25))
	_head(skin)
	_poly([Vector2(13, 18), Vector2(18, 20), Vector2(19, 32), Vector2(15, 35), Vector2(12, 28)], Color("b8a890"))
	_poly([Vector2(35, 18), Vector2(30, 20), Vector2(29, 32), Vector2(33, 35), Vector2(36, 28)], Color("a4947c"))
	_poly([Vector2(12, 15), Vector2(11, 8), Vector2(18, 5), Vector2(32, 5), Vector2(38, 9), Vector2(36, 15)], serge.lightened(0.08))
	draw_rect(Rect2(12, 14, 24, 3), Color("1c2632"))
	_poly([Vector2(14, 17), Vector2(34, 17), Vector2(32, 20), Vector2(16, 20)], Color("14181e"))
	draw_rect(Rect2(22, 9, 4, 4), brass)
	draw_line(Vector2(18, 22), Vector2(22, 23), Color("7a6a54"), 1.0)
	draw_line(Vector2(26, 23), Vector2(30, 22), Color("7a6a54"), 1.0)
	draw_rect(Rect2(19, 24, 3, 2), Color("1d1626"))
	draw_rect(Rect2(26, 24, 3, 2), Color("1d1626"))
	draw_line(Vector2(21, 32), Vector2(27, 32), Color("6a3428"), 1.0)


## Chair Calloway of the Board, who owns the Dungeon's charter: silver hair cut like a decision, a charcoal suit,
## a chain of office and nothing at all behind the smile.
func _draw_executive() -> void:
	var skin := Color("e0bca6")
	_shoulders(Color("2c2c34"))
	_poly([Vector2(20, 39), Vector2(28, 39), Vector2(24, 50)], Color("eceae4"))
	_poly([Vector2(17, 39), Vector2(20, 39), Vector2(24, 50), Vector2(21, 54)], Color("1e1e26"))
	_poly([Vector2(31, 39), Vector2(28, 39), Vector2(24, 50), Vector2(27, 54)], Color("1e1e26"))
	draw_polyline(PackedVector2Array([Vector2(11, 43), Vector2(16, 51), Vector2(24, 54), Vector2(32, 51), Vector2(37, 43)]), Color("d8b040"), 2.0)
	draw_circle(Vector2(24, 54), 3.0, Color("e8c860"))
	draw_circle(Vector2(24, 54), 1.5, Color("7a1e2a"))
	_head(skin)
	var hair := Color("d2d4da")
	_poly([Vector2(13, 27), Vector2(13, 14), Vector2(20, 7), Vector2(31, 7), Vector2(36, 13), Vector2(35, 27), Vector2(33, 19), Vector2(22, 14), Vector2(16, 20)], hair)
	draw_line(Vector2(20, 9), Vector2(33, 13), hair.darkened(0.2), 1.0)
	draw_line(Vector2(17, 21), Vector2(21, 22), Color("8a8c94"), 1.0)
	draw_line(Vector2(27, 22), Vector2(31, 21), Color("8a8c94"), 1.0)
	draw_rect(Rect2(18, 24, 3, 1), Color("3a5a7a"))
	draw_rect(Rect2(27, 24, 3, 1), Color("3a5a7a"))
	draw_polyline(PackedVector2Array([Vector2(19, 30), Vector2(22, 32), Vector2(27, 32), Vector2(30, 29)]), Color("8a4038"), 1.0)
	draw_rect(Rect2(22, 31, 5, 1), Color.WHITE)


## Duchess, a cow. She was in Barn 7 when it went.
func _draw_duchess() -> void:
	var hide := Color("f0eadc")
	var patch := Color("5a3626")
	_poly([Vector2(6, 56), Vector2(10, 42), Vector2(38, 42), Vector2(42, 56)], hide)
	_poly([Vector2(28, 42), Vector2(38, 42), Vector2(42, 56), Vector2(32, 56)], patch)
	_poly([Vector2(4, 18), Vector2(13, 15), Vector2(14, 22), Vector2(7, 24)], patch)
	_poly([Vector2(44, 18), Vector2(35, 15), Vector2(34, 22), Vector2(41, 24)], hide.darkened(0.1))
	_poly([Vector2(14, 13), Vector2(11, 5), Vector2(17, 11)], Color("cbbf9e"))
	_poly([Vector2(34, 13), Vector2(37, 5), Vector2(31, 11)], Color("cbbf9e"))
	_poly([Vector2(13, 12), Vector2(35, 12), Vector2(33, 30), Vector2(31, 40), Vector2(17, 40), Vector2(15, 30)], hide)
	_poly([Vector2(13, 12), Vector2(22, 12), Vector2(20, 26), Vector2(15, 28)], patch)
	_poly([Vector2(16, 32), Vector2(32, 32), Vector2(32, 39), Vector2(28, 43), Vector2(20, 43), Vector2(16, 39)], Color("e0a49a"))
	draw_rect(Rect2(19, 35, 2, 3), Color("7a4038"))
	draw_rect(Rect2(27, 35, 2, 3), Color("7a4038"))
	draw_rect(Rect2(17, 21, 3, 3), Color("1d1626"))
	draw_rect(Rect2(28, 21, 3, 3), Color("1d1626"))
	draw_rect(Rect2(17, 21, 1, 1), Color.WHITE)
	draw_rect(Rect2(28, 21, 1, 1), Color.WHITE)
	draw_rect(Rect2(18, 45, 12, 2), Color("7a2a24"))
	draw_circle(Vector2(24, 50), 4.0, Color("d8b040"))
	draw_rect(Rect2(23, 51, 2, 3), Color("6a5018"))
