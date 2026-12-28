class_name VaskPart
extends Node2D
## One of the Vat's missing parts (VaskParts), hidden on a floor of a season that still owes one: an
## optional side job for the Tavern's barman. Walk over it to pick it up: Profile.find_part records it
## for the barman (saved at once, kept even if the season is lost). Its picture is a QuestIcon, green-lit.

const PICKUP_RADIUS := 12.0
const LABEL_RADIUS := 70.0
const GLOW := Color(0.45, 1.0, 0.6)

var index := 0
var org: StringName = &""
var story_season := 1
var _t := 0.0
var _taken := false
var _prompt: WorldPrompt


func setup(p_position: Vector2, p_index: int, p_org: StringName, p_story_season: int) -> VaskPart:
	position = p_position
	index = p_index
	org = p_org
	story_season = p_story_season
	name = "VaskPart"
	return self


func _ready() -> void:
	add_to_group("vask_parts")
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -34)
	_prompt.color = GLOW
	add_child(_prompt)


func _physics_process(delta: float) -> void:
	_t += delta
	if _taken:
		return
	var near := false
	for p in PlayerRegistry.get_alive_players():
		var d := p.global_position.distance_to(global_position)
		if d <= LABEL_RADIUS:
			near = true
		if d <= PICKUP_RADIUS:
			take()
			return
	_prompt.text = VaskParts.title(index).to_upper() if near else ""
	queue_redraw()


## Picked up (by a contestant or a scenario check): files it with the profile once, then fades out.
func take() -> void:
	if _taken:
		return
	_taken = true
	_prompt.text = ""
	if Profile.active and Profile.active.find_part(org, story_season) >= 0:
		EventBus.announcer_line.emit("Picked up: the %s. Property of Research, which no longer exists. The barman wants it. Everyone wants something." % VaskParts.title(index))
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
	tween.parallel().tween_property(self, "position:y", position.y - 10.0, 0.4)
	tween.tween_callback(queue_free)


func _draw() -> void:
	QuestIcon.on_floor(self, VaskParts.icon(index), _t, GLOW)
