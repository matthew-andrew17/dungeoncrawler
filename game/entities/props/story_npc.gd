class_name StoryNpc
extends Node2D
## A story character standing on the floor (a chapter's `npc`, StoryBook.floor_npc): the people a plot
## talks about, met in person. Drawn on the contestant rig in a costume (OUTFITS), with a name tag and a
## speech mark until someone has talked to them. Walk up and press Interact: with a person playing, the
## lines play in the dialogue box (EventBus.story_dialogue); in automated runs they're read one at a time
## over their head instead, so nothing ever waits on a button. Not a combatant: enemies ignore them.

const TALK_RADIUS := 30.0
const LABEL_RADIUS := 80.0
const TAG := Color(1.0, 0.9, 0.6)
## Costumes by `outfit` (StoryBook.NPC_OUTFITS), one for each person, after their painted portrait: ContestantLook
## colours, plus the pieces a contestant never wears (`dress`, NpcDress). `ghost`: you can see the wall through them.
const OUTFITS := {
	"intern": {"skin": Color("e2b896"), "hair": Color("2e2420"), "jacket": Color("2b2630"), "shirt": Color("e8e4da"),
		"shoes": Color("1c1a1e"), "accent": Color("2b2630"), "dress": {&"key": Color("e0b040")}},
	"edmund": {"skin": Color("e8c0a0"), "hair": Color("5a3a28"), "jacket": Color("4a6490"), "shirt": Color("ece8dc"),
		"shoes": Color("4a3426"), "accent": Color("f0ece0")},
	"temp": {"skin": Color("c88a68"), "hair": Color("3e2a22"), "jacket": Color("8a88c0"), "shirt": Color("c8c8d8"),
		"shoes": Color("e8e4da"), "accent": Color("6a68a0"), "dress": {&"hood": Color("7a78b4"), &"lanyard": Color("d83a4a")}},
	"archivist": {"skin": Color("e8c4ac"), "hair": Color("b8b8c4"), "jacket": Color("7ab494"), "shirt": Color("f0ece0"),
		"shoes": Color("5a4038"), "accent": Color("f0ece0"), "body_type": "female", "dress": {&"bun": Color("c4c4d0"), &"glasses": Color("5a4048")}},
	"foreman": {"skin": Color("8ad0c4"), "hair": Color("6ab4b0"), "jacket": Color("4a9a98"), "shirt": Color("a8e4d8"),
		"shoes": Color("347878"), "accent": Color("a8e4d8"), "ghost": true, "dress": {&"tricorn": Color("3a8484"), &"pipe": Color("c8f4ea")}},
	"gatekeeper": {"skin": Color("d8a888"), "hair": Color("d8d8d4"), "jacket": Color("6e6238"), "shirt": Color("a89a78"),
		"shoes": Color("2a2420"), "accent": Color("a89a78"), "dress": {&"long_beard": Color("e4e2dc"), &"scarf": Color("a89a78"), &"wool_hat": Color("b0402e")}},
	"scientist": {"skin": Color("e0b294"), "hair": Color("5a4a4a"), "jacket": Color("e8e6dc"), "shirt": Color("343a4c"),
		"shoes": Color("2a2628"), "accent": Color("b8903c"), "body_type": "female", "dress": {&"wild": Color("5a4a4a"), &"goggles": Color("4ad8c8")}},
	"charcoal": {"skin": Color("d8a078"), "hair": Color("c85a2a"), "jacket": Color("5e4a34"), "shirt": Color("8c7a5a"),
		"shoes": Color("241e1a"), "accent": Color("c8a040"), "body_type": "female", "dress": {&"scarf": Color("d0a83e"), &"head_scarf": Color("3a8a88")}},
	"wick": {"skin": Color("e4b08c"), "hair": Color("c89a4a"), "jacket": Color("8a7048"), "shirt": Color("b8a478"),
		"shoes": Color("3a2c22"), "accent": Color("6a86a8"), "dress": {&"spikes": Color("c89a4a"), &"scarf": Color("6a86a8")}},
	"drains": {"skin": Color("8a5a3e"), "hair": Color("1e1a1c"), "jacket": Color("d86a24"), "shirt": Color("3e5262"),
		"shoes": Color("2c4a34"), "accent": Color("e8d24a"), "body_type": "female", "head": Color("e8c030"), "head_shape": "brim", "body": "stripes", "dress": {&"lamp": Color("c8a040")}},
	"farmer": {"skin": Color("d8a07c"), "hair": Color("c8c4b8"), "jacket": Color("5e6a3a"), "shirt": Color("c8b48a"),
		"shoes": Color("3a4a30"), "accent": Color("c03a2e"), "body_type": "female", "head": Color("e8c050"), "head_shape": "brim", "dress": {&"scarf": Color("c83a30")}},
	"hob": {"skin": Color("e8b090"), "hair": Color("e8c860"), "jacket": Color("e0d4b4"), "shirt": Color("e0d4b4"),
		"shoes": Color("5a3c28"), "accent": Color("e0d4b4"), "dress": {&"dungarees": Color("3e64a4"), &"fringe": Color("e8c860")}},
	"perrin": {"skin": Color("d8a080"), "hair": Color("e8e4dc"), "jacket": Color("6a5a34"), "shirt": Color("8a8050"),
		"shoes": Color("3a2c22"), "accent": Color("6a5a34"), "dress": {&"long_beard": Color("f0eee8"), &"wide_hat": Color("7a6238")}},
	"cobb": {"skin": Color("e4ac90"), "hair": Color("7a4e30"), "jacket": Color("f0f0f4"), "shirt": Color("f0f0f4"),
		"shoes": Color("c86a78"), "accent": Color("d8dce8"), "dress": {&"stripes": Color("7a9ad0"), &"moustache": Color("7a4e30"), &"nightcap": Color("d8586a")}},
	"clem": {"skin": Color("c4b8cc"), "hair": Color("7a5038"), "jacket": Color("e4e8ec"), "shirt": Color("c8d2dc"),
		"shoes": Color("3a3c4a"), "accent": Color("8fb4c8"), "dress": {&"scarf": Color("b04038"), &"apron": Color("b8cad8"), &"toque": Color("f0f4f6")}},
	"miller": {"skin": Color("e4c0a4"), "hair": Color("f0ece4"), "jacket": Color("b8a888"), "shirt": Color("ece6d4"),
		"shoes": Color("5a4a3a"), "accent": Color("b8a888"), "dress": {&"apron": Color("f4f0e6"), &"moustache": Color("fbf8f0"), &"toque": Color("fbf8f0")}},
	"lamplighter": {"skin": Color("8a5a3e"), "hair": Color("241a20"), "jacket": Color("34486a"), "shirt": Color("5a5040"),
		"shoes": Color("201c22"), "accent": Color("e0a030"), "body_type": "female", "dress": {&"scarf": Color("e0a030"), &"flat_cap": Color("6a5e4a")}},
	"bargewoman": {"skin": Color("c88a68"), "hair": Color("b4b0b4"), "jacket": Color("7a3a4a"), "shirt": Color("2c4a5c"),
		"shoes": Color("3a2c26"), "accent": Color("c83c34"), "body_type": "female", "dress": {&"dungarees": Color("35586c"), &"plaits": Color("bcb8bc"), &"head_scarf": Color("c83c34")}},
	"constable": {"skin": Color("ecc0a0"), "hair": Color("a06a3a"), "jacket": Color("2a3a6a"), "shirt": Color("2a3a6a"),
		"shoes": Color("14141c"), "accent": Color("d0d4e0"), "dress": {&"custodian": Color("2c386a")}},
	"registrar": {"skin": Color("e8b498"), "hair": Color("e8b498"), "jacket": Color("5c4438"), "shirt": Color("ece4d2"),
		"shoes": Color("2a2020"), "accent": Color("8a2f4a"), "dress": {&"whiskers": Color("e6e0d6"), &"eyeshade": Color("3aa060")}},
	"lift_attendant": {"skin": Color("6a4030"), "hair": Color("e8e4e0"), "jacket": Color("8c2434"), "shirt": Color("8c2434"),
		"shoes": Color("18141a"), "accent": Color("e8b848"), "dress": {&"moustache": Color("f0ece8"), &"pillbox": Color("a02c3e")}},
	"baker": {"skin": Color("5c3424"), "hair": Color("20141a"), "jacket": Color("3a7a78"), "shirt": Color("3a7a78"),
		"shoes": Color("4a3428"), "accent": Color("f0b02c"), "body_type": "female", "dress": {&"apron": Color("f2ecdc"), &"wrap": Color("f0b02c")}},
	"pip": {"skin": Color("a86c4c"), "hair": Color("38222a"), "jacket": Color("c84a3c"), "shirt": Color("c84a3c"),
		"shoes": Color("5a3a28"), "accent": Color("5aa0a8"), "body_type": "female", "size": 0.74, "dress": {&"scarf": Color("5aa0a8"), &"puffs": Color("4a2e36")}},
	"docker": {"skin": Color("8a5438"), "hair": Color("20161c"), "jacket": Color("363c50"), "shirt": Color("a8a090"),
		"shoes": Color("2a2020"), "accent": Color("6a4a34"), "dress": {&"beard": Color("20161c"), &"scarf": Color("6a4a34")}},
}

const GHOST := Color(0.7, 1.0, 0.95, 0.72)

static var _props_sheet: Texture2D

var label := ""
var outfit := "intern"
## Drawn as a set-dressing sprite instead of on the rig (Duchess is a cow).
var prop := &""
## [{speaker, text}], played when talked to.
var lines: Array[Dictionary] = []
## What they say after a quest step is done: step id -> [{speaker, text}] (the latest done step wins).
var after := {}
## The exchange being read over their head in automated runs.
var _said: Array[Dictionary] = []
## A talk step is in play: the speech mark comes back.
var _news := false
var talked := false
var _line := -1
var _near := false
var _t := 0.0
var _sprite: ActorSprite
var _prompt: WorldPrompt


func setup(p_position: Vector2, npc: Dictionary) -> StoryNpc:
	position = p_position
	label = str(npc.get("label", ""))
	outfit = str(npc.get("outfit", "intern"))
	prop = StringName(str(npc.get("sprite", "")))
	for l: Variant in npc.get("lines", []):
		if l is Dictionary:
			lines.append(l)
	var raw_after: Variant = npc.get("after", {})
	if raw_after is Dictionary:
		after = raw_after
	name = "StoryNpc"
	return self


static func look_for(p_outfit: String) -> ContestantLook:
	var look := ContestantLook.new()
	var dress: Dictionary = OUTFITS.get(p_outfit, OUTFITS.intern)
	look.skin = dress.skin
	look.hair = dress.hair
	look.outfit = dress.jacket
	look.jacket = dress.jacket
	look.shirt = dress.shirt
	look.shoes = dress.shoes
	look.accent = dress.accent
	look.body_type = StringName(str(dress.get("body_type", "male")))
	look.head = dress.get("head", Color(0, 0, 0, 0))
	look.head_shape = StringName(str(dress.get("head_shape", "")))
	if dress.has("body"):
		look.body = dress.jacket
		look.body_shape = StringName(str(dress.body))
	look.dress = dress.get("dress", {})
	# Pip is eight.
	look.width *= float(dress.get("size", 1.0))
	look.height *= float(dress.get("size", 1.0))
	return look


func _ready() -> void:
	add_to_group("story_npcs")
	var look := look_for(outfit)
	_sprite = ActorSprite.create(look.sheet()) if prop == &"" else null
	if _sprite:
		_sprite.set_look(look)
		_sprite.scale = Vector2(look.width, look.height)
		_sprite.set_facing(Vector2(-0.5, 1.0))
		_sprite.play(&"idle")
		if OUTFITS.get(outfit, {}).has("ghost"):
			_sprite.modulate = GHOST
		add_child(_sprite)
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -42)
	_prompt.color = TAG
	add_child(_prompt)


func _physics_process(delta: float) -> void:
	_t += delta
	if _sprite:
		_sprite.advance(delta)
	var was_near := _near
	_near = false
	var in_range := false
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc == null:
			continue
		var d := pc.global_position.distance_to(global_position)
		in_range = in_range or d <= LABEL_RADIUS
		if d <= TALK_RADIUS:
			_near = true
			if _sprite:
				_sprite.set_facing((pc.global_position - global_position).normalized() + Vector2(0, 0.3))
			if pc.input.interact_pressed and get_tree().get_first_node_in_group("modal_prompt") == null:
				talk()
	if was_near and not _near:
		_line = -1
	_prompt.text = _prompt_text(in_range)
	_prompt.color = TAG if _near else Color(TAG, 0.6)
	var news := not _talk_step(QuestTracker.of(get_tree())).is_empty()
	if not talked or news or news != _news:
		_news = news
		queue_redraw()


func _prompt_text(in_range: bool) -> String:
	if _line >= 0 and _line < _said.size():
		return "%s: \"%s\"" % [str(_said[_line].get("speaker", label)), str(_said[_line].get("text", ""))]
	if _near:
		return "[%s] TALK TO %s" % [Keybinds.short_label(&"interact"), label.to_upper()]
	return label.to_upper() if in_range else ""


## Talked to (Interact, or a scenario check): the whole exchange in the dialogue box, or the next line
## over their head when nobody is watching the dialogue box.
func talk() -> void:
	var said := current_lines()
	if not talked:
		talked = true
		queue_redraw()
	# A talk step in play (QuestTracker) is done by talking; its own dialogue is what gets said.
	var quest := QuestTracker.of(get_tree())
	var step := _talk_step(quest)
	if not step.is_empty():
		var step_lines := StoryBook._lines(step.get("dialogue", []))
		if not step_lines.is_empty():
			said = quest.with_item(step, step_lines)
		_complete_quietly(quest, str(step.id), not step_lines.is_empty())
	if said.is_empty():
		return
	if StoryDialogue.enabled:
		EventBus.story_dialogue.emit(said.duplicate(), "", "")
	else:
		_said = said
		_line = (_line + 1) % said.size()


## What they say now: the lines after the latest done quest step that has some (`after`), else `lines`.
func current_lines() -> Array[Dictionary]:
	var quest := QuestTracker.of(get_tree()) if is_inside_tree() else null
	if quest and not after.is_empty():
		var best: Array[Dictionary] = []
		for s in quest.log.steps:
			var id := str(s.id)
			if quest.log.is_done(id) and after.has(id):
				best = StoryBook._lines(after[id])
		if not best.is_empty():
			return best
	return lines


## The first talk step in play, {} if none.
func _talk_step(quest: QuestTracker) -> Dictionary:
	if quest == null:
		return {}
	for s in quest.log.steps:
		if str(s.get("kind", "")) == "talk" and quest.log.is_available(str(s.id)) and str(s.get("who", label)) == label:
			return s
	return {}


## Does a talk step through the tracker; when the npc already said its dialogue, the tracker mustn't repeat it.
func _complete_quietly(quest: QuestTracker, id: String, said_here: bool) -> void:
	var step := quest.log.step(id)
	var held: Variant = step.get("dialogue", null)
	if said_here:
		step.erase("dialogue")
	quest.complete(id, self)
	if said_here:
		step["dialogue"] = held


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 7.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	if prop != &"":
		var art: Dictionary = SpriteMeta.PROPS[prop]
		var rect: Rect2i = art.rect
		if _props_sheet == null:
			_props_sheet = load(SpriteMeta.PROPS_PATH) as Texture2D
		draw_texture_rect_region(_props_sheet, Rect2(-Vector2(art.anchor as Vector2i), rect.size), rect)
	if talked and not _news:
		return
	# A speech mark over the head until someone talks to them (and again when a quest step wants a word).
	var at := Vector2(9, -38 - 1.5 * sin(_t * 3.0))
	draw_rect(Rect2(at + Vector2(-5, -4), Vector2(10, 7)), Color(0.97, 0.96, 0.92))
	draw_rect(Rect2(at + Vector2(-5, -4), Vector2(10, 7)), Color(0.08, 0.08, 0.13), false, 1.0)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-3, 3), at + Vector2(0, 3), at + Vector2(-4, 6)]), Color(0.97, 0.96, 0.92))
	for i in 3:
		draw_rect(Rect2(at + Vector2(-3 + i * 2.5, -1), Vector2(1, 1)), Color(0.08, 0.08, 0.13))
