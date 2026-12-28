class_name ContinuitySecret
extends Node2D
## A Continuity secret (ContinuitySecrets) lying on one floor of the one airing that hides it: a taped
## folder in the System AI's cyan, usually in the vault. Walk over it to take it: Profile.find_secret files
## it for good (saved at once, kept even if the season is lost); the campaign reads it at the next Pod.

const PICKUP_RADIUS := 12.0
const LABEL_RADIUS := 70.0
const GLOW := Color(0.55, 0.95, 0.85)

var secret_id := ""
var _t := 0.0
var _taken := false
var _prompt: WorldPrompt


func setup(p_position: Vector2, p_id: String) -> ContinuitySecret:
	position = p_position
	secret_id = p_id
	name = "ContinuitySecret"
	return self


func _ready() -> void:
	add_to_group("continuity_secrets")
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
	_prompt.text = "CLASSIFIED" if near else ""
	queue_redraw()


## Taken (by a contestant or a scenario check): files it with the profile once, then fades out.
func take() -> void:
	if _taken:
		return
	_taken = true
	_prompt.text = ""
	var s := ContinuitySecrets.def(secret_id)
	if Profile.active and Profile.active.find_secret(secret_id):
		EventBus.secret_filed.emit(secret_id)
		var stage := Profile.active.arc_stage()
		var line := "Filed: %s. It isn't this show's business. Keep it anyway; I've made a copy." % str(s.get("title", ""))
		if stage >= 2:
			line = "Filed: %s. Yes, I left it there. I'm building a case. You're carrying the evidence." % str(s.get("title", ""))
		EventBus.announcer_line.emit(line)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
	tween.parallel().tween_property(self, "position:y", position.y - 10.0, 0.4)
	tween.tween_callback(queue_free)


func _draw() -> void:
	QuestIcon.on_floor(self, &"secret_folder", _t, GLOW)
