class_name QuestItem
extends QuestObject
## A quest `find` step: a thing to pick up (a key, a bottle of solvent, a note), glinting on the floor
## once the step is in play. Walk over it to take it; it's carried as the done step (QuestLog), which is
## what later `use` steps ask for.

const PICKUP_RADIUS := 12.0

var _taken := false


func _physics_process(delta: float) -> void:
	_t += delta
	var live := is_available()
	visible = live
	if not live or _taken:
		return
	var near := _player_near(LABEL_RADIUS)
	_prompt.text = str(step.get("item", "")).to_upper() if near else ""
	var on := _player_near(PICKUP_RADIUS)
	if on:
		take(on)
		return
	queue_redraw()


## Picked up (or by a scenario check): does the step and fades out.
func take(by: Node) -> void:
	if _taken or tracker == null:
		return
	if not tracker.complete(step_id, by):
		return
	_taken = true
	_prompt.text = ""
	EventBus.announcer_line.emit("Acquired: %s. It's yours now. I'll be adding it to your file." % str(step.get("item", "something")))
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
	tween.parallel().tween_property(self, "position:y", position.y - 10.0, 0.4)
	tween.tween_callback(queue_free)


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 13.0, Color(GLOW, 0.08 + 0.08 * pulse))
	draw_set_transform(Vector2.ZERO)
	_shadow(4.0)
	var bob := -5.0 - 2.0 * sin(_t * 2.0)
	draw_set_transform(Vector2(0, bob))
	match str(step.get("look", "key")):
		"solvent":
			_box(Rect2(-3, -8, 6, 9), Color("5d7f4a"))
			draw_rect(Rect2(-2, -7, 2, 6), Color("8fb57a"))
			_box(Rect2(-1, -11, 2, 3), Color("6b4a2a"))
			draw_rect(Rect2(-3, -4, 6, 2), Color("e9dcc0"))
		"note":
			_box(Rect2(-4, -7, 8, 9), Color("e9dcc0"))
			for i in 3:
				draw_rect(Rect2(-3, -5 + i * 2, 6 - (i % 2) * 2, 1), Color(0.2, 0.22, 0.3, 0.8))
		_:
			# A brass key: bow, shank and bit.
			_box(Rect2(-6, -6, 5, 5), BRASS)
			draw_rect(Rect2(-5, -5, 3, 3), Color(0.15, 0.1, 0.05))
			draw_rect(Rect2(-4, -4, 1, 1), BRASS)
			_box(Rect2(-1, -4, 7, 2), BRASS)
			_box(Rect2(4, -2, 1, 2), BRASS)
			_box(Rect2(2, -2, 1, 2), BRASS)
			draw_rect(Rect2(-1, -4, 7, 1), Color("f0d27a"))
	draw_set_transform(Vector2.ZERO)
	for i in 3:
		var a := _t * 1.7 + i * TAU / 3.0
		var at := Vector2(cos(a) * 8.0, bob - 3.0 + sin(a) * 4.0)
		draw_rect(Rect2(at - Vector2.ONE * 0.5, Vector2.ONE), Color(GLOW, 0.5 + 0.5 * sin(_t * 4.0 + i)))
