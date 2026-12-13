class_name VaskPart
extends Node2D
## One of the Vat's missing parts (VaskParts), hidden on a floor of a season that still owes one: an
## optional side job for the Tavern's barman. Walk over it to pick it up: Profile.find_part records it
## for the barman (saved at once, kept even if the season is lost). Drawn in code, green-lit.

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
	var pulse := 0.5 + 0.5 * sin(_t * 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 15.0, Color(GLOW, 0.10 + 0.08 * pulse))
	FastDraw.disc(self, Vector2.ZERO, 5.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	var bob := -7.0 - 2.0 * sin(_t * 2.0)
	var o := Vector2(0, bob)
	match index:
		0:  # a brass valve
			draw_rect(Rect2(o + Vector2(-6, -2), Vector2(12, 4)), Color(0.82, 0.64, 0.29))
			draw_rect(Rect2(o + Vector2(-2, -7), Vector2(4, 5)), Color(0.66, 0.5, 0.22))
			draw_rect(Rect2(o + Vector2(-5, -9), Vector2(10, 2)), Color(0.9, 0.3, 0.3))
		1:  # a copper coil
			for i in 4:
				draw_rect(Rect2(o + Vector2(-6 + i * 3, -6), Vector2(2, 10)), Color(0.85, 0.5, 0.25) if i % 2 == 0 else Color(0.65, 0.35, 0.18))
			draw_rect(Rect2(o + Vector2(-7, -1), Vector2(14, 2)), Color(0.45, 1.0, 0.6, 0.8))
		_:  # a tape reel
			FastDraw.disc(self, o, 6.0, Color(0.25, 0.27, 0.32))
			FastDraw.disc(self, o, 4.0, Color(0.45, 0.32, 0.22))
			FastDraw.disc(self, o, 1.5, Color(0.85, 0.88, 0.92))
	for i in 3:
		var a := _t * 1.7 + i * TAU / 3.0
		var at := Vector2(cos(a) * 9.0, bob - 2.0 + sin(a) * 4.0)
		draw_rect(Rect2(at - Vector2.ONE * 0.5, Vector2.ONE), Color(GLOW, 0.5 + 0.5 * sin(_t * 4.0 + i)))
