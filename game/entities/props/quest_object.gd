class_name QuestObject
extends Node2D
## Base for a quest step's thing on the floor (QuestTracker, docs/QUEST_PLAN.md): it knows its step and
## asks the tracker whether it's in play. QuestItem (find: walk over it), QuestTarget (use: press Interact
## by it) and QuestLock (use: a locked doorway) extend it. Drawn in code, in the art-pixel style of the
## StoryProp. Not a combatant: enemies ignore it.

const LABEL_RADIUS := 70.0
const USE_RADIUS := 26.0
const NAG_COOLDOWN := 2.5
const GLOW := Color(1.0, 0.92, 0.55)
const BRASS := Color("c9a24a")
const BRASS_DARK := Color("7a5a22")
const OUTLINE := Color(0.08, 0.07, 0.1)

var step: Dictionary = {}
var step_id := ""
var tracker: QuestTracker
var _t := 0.0
var _last_nag := -100.0
var _prompt: WorldPrompt


func setup_step(p_position: Vector2, p_step: Dictionary) -> QuestObject:
	position = p_position
	step = p_step
	step_id = str(step.get("id", ""))
	name = "Quest_%s" % step_id
	return self


func _ready() -> void:
	add_to_group("quest_objects")
	tracker = QuestTracker.of(get_tree())
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -26)
	_prompt.color = GLOW
	add_child(_prompt)


func is_done() -> bool:
	return tracker != null and tracker.log.is_done(step_id)


func is_available() -> bool:
	return tracker != null and tracker.log.is_available(step_id)


## What's still missing, for the prompt: the items of required find steps not yet found, else their labels.
func needs_text() -> String:
	if tracker == null:
		return ""
	var missing := PackedStringArray()
	for r: Variant in step.get("requires", []):
		if tracker.log.is_done(str(r)):
			continue
		var req := tracker.log.step(str(r))
		missing.append(str(req.get("item", req.get("label", r))))
	return ", ".join(missing)


## The nearest living contestant within `radius`, or null.
func _player_near(radius: float) -> PlayerCharacter:
	var best: PlayerCharacter = null
	var best_d := radius
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc == null:
			continue
		var d := pc.global_position.distance_to(global_position)
		if d <= best_d:
			best_d = d
			best = pc
	return best


func _nag(text: String) -> void:
	if _t - _last_nag >= NAG_COOLDOWN:
		_last_nag = _t
		EventBus.announcer_line.emit(text)


## Pixel helpers: an outlined rectangle on the art grid.
func _box(r: Rect2, fill: Color) -> void:
	draw_rect(r.grow(1.0), OUTLINE)
	draw_rect(r, fill)


func _shadow(width: float) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, width, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
