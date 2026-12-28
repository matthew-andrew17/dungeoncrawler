class_name QuestItem
extends QuestObject
## A quest `find` step: a thing to pick up (a key, a bottle of solvent, a packed lunch), glinting on the floor
## once the step is in play, drawn as its own icon (QuestIcon). Walk over it to take it; it's carried as the done step (QuestLog), which is
## what later `use` steps ask for.

const PICKUP_RADIUS := 12.0

var _taken := false


func _ready() -> void:
	super._ready()
	_prompt.position = Vector2(0, -34)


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
	QuestIcon.on_floor(self, tracker.log.icon(step_id), _t, GLOW)
