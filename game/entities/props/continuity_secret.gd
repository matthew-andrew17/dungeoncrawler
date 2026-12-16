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
	_prompt.position = Vector2(0, -22)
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
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 15.0, Color(GLOW, 0.10 + 0.08 * pulse))
	FastDraw.disc(self, Vector2.ZERO, 5.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	var bob := -7.0 - 2.0 * sin(_t * 1.8)
	var o := Vector2(0, bob)
	# A manila folder with a red CLASSIFIED band and a strip of tape.
	draw_rect(Rect2(o + Vector2(-7, -6), Vector2(14, 10)), Color(0.86, 0.72, 0.42))
	draw_rect(Rect2(o + Vector2(-7, -8), Vector2(6, 2)), Color(0.78, 0.63, 0.35))
	draw_rect(Rect2(o + Vector2(-7, -2), Vector2(14, 2)), Color(0.8, 0.22, 0.2))
	draw_rect(Rect2(o + Vector2(2, -9), Vector2(3, 6)), Color(0.9, 0.92, 0.85, 0.8))
	for i in 3:
		var a := _t * 1.5 + i * TAU / 3.0
		var at := Vector2(cos(a) * 9.0, bob - 2.0 + sin(a) * 4.0)
		draw_rect(Rect2(at - Vector2.ONE * 0.5, Vector2.ONE), Color(GLOW, 0.5 + 0.5 * sin(_t * 4.0 + i)))
