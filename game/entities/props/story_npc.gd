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
## Costumes by `outfit` (StoryBook.NPC_OUTFITS): ContestantLook colours.
const OUTFITS := {
	"intern": {"skin": Color("e2b896"), "hair": Color("2e2420"), "jacket": Color("2b2630"), "shirt": Color("e8e4da"),
		"shoes": Color("1c1a1e"), "accent": Color("b08a3a")},
	"gatekeeper": {"skin": Color("d8a888"), "hair": Color("8c8c8e"), "jacket": Color("c8c832"), "shirt": Color("e0e4ec"),
		"shoes": Color("2a2420"), "accent": Color("9a2a2a"), "body": "stripes"},
	"scientist": {"skin": Color("e0b294"), "hair": Color("4a4444"), "jacket": Color("e8e6dc"), "shirt": Color("343a4c"),
		"shoes": Color("2a2628"), "accent": Color("b8903c"), "body_type": "female"},
	"charcoal": {"skin": Color("b88a6c"), "hair": Color("5a2e1e"), "jacket": Color("4a4038"), "shirt": Color("8c7a5a"),
		"shoes": Color("241e1a"), "accent": Color("c86a2a"), "body_type": "female"},
	"drains": {"skin": Color("8a5a3e"), "hair": Color("1e1a1c"), "jacket": Color("d86a24"), "shirt": Color("3e5262"),
		"shoes": Color("2c4a34"), "accent": Color("e8d24a"), "body_type": "female", "head": Color("e8d24a"), "head_shape": "brim", "body": "stripes"},
	"farmer": {"skin": Color("d8a07c"), "hair": Color("c8c4b8"), "jacket": Color("5e6a3a"), "shirt": Color("c8b48a"),
		"shoes": Color("3a4a30"), "accent": Color("8a3a2a"), "body_type": "female", "head": Color("d8b860"), "head_shape": "brim"},
	"villager": {"skin": Color("c89878"), "hair": Color("6a4a2a"), "jacket": Color("6e4a5a"), "shirt": Color("d8cdb0"),
		"shoes": Color("3a2c22"), "accent": Color("a08040")},
	"miller": {"skin": Color("e4c0a4"), "hair": Color("d8d4cc"), "jacket": Color("d0c8b4"), "shirt": Color("ece6d4"),
		"shoes": Color("5a4a3a"), "accent": Color("7a94a8")},
}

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
