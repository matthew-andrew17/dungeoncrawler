class_name StoryProp
extends Node2D
## A floor's story prop (StoryBook): a memo, script page or letter the show-runner "accidentally"
## left on set, under a little spotlight. Walk over it to pick it up: it files the chapter in the
## Notebook and pays the finder some hype (EventBus.story_found). One per floor; each
## kind of document has its own picture (QuestIcon).

const PICKUP_RADIUS := 12.0
const LABEL_RADIUS := 70.0
const GLOW := Color(1.0, 0.92, 0.55)

var depth := 1
var org: StringName = &""
var kind := "memo"
## Its picture (QuestLog.doc_icon).
var icon: StringName = &"doc_memo"
var title := ""
var _t := 0.0
var _taken := false
var _prompt: WorldPrompt
## The quest's read step this prop is (QuestTracker); it stays hidden until that step is in play.
var read_step := ""
var _tracker: QuestTracker
## A document of the step's own (a campaign map's read step): {kind, title, text}. Taking it does the step.
var document := {}


func setup(p_position: Vector2, p_org: StringName, p_depth: int, p_document: Dictionary) -> StoryProp:
	position = p_position
	org = p_org
	depth = p_depth
	kind = str(p_document.get("kind", "memo"))
	title = str(p_document.get("title", ""))
	icon = QuestLog.doc_icon(p_document)
	name = "StoryProp"
	return self


func setup_step(p_position: Vector2, step: Dictionary, p_depth: int) -> StoryProp:
	document = step.prop
	read_step = str(step.id)
	return setup(p_position, &"", p_depth, document)


func _ready() -> void:
	add_to_group("story_props")
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -34)
	_prompt.color = GLOW
	add_child(_prompt)


func _physics_process(delta: float) -> void:
	_t += delta
	if _taken:
		return
	if read_step != "":
		if _tracker == null:
			_tracker = QuestTracker.of(get_tree())
		var live := _tracker == null or _tracker.log.is_revealed(read_step)
		visible = live
		if not live:
			return
	var near := false
	for p in PlayerRegistry.get_alive_players():
		var d := p.global_position.distance_to(global_position)
		if d <= LABEL_RADIUS:
			near = true
		if d <= PICKUP_RADIUS:
			take(p)
			return
	_prompt.text = title.to_upper() if near else ""
	queue_redraw()


## Picked up by a contestant (or a scenario check): emits story_found once and fades out.
func take(by: Node) -> void:
	if _taken:
		return
	if read_step != "" and QuestTracker.of(get_tree()) and not QuestTracker.of(get_tree()).log.is_revealed(read_step):
		return
	_taken = true
	_prompt.text = ""
	if document.is_empty():
		EventBus.story_found.emit(by, org, depth)
	else:
		EventBus.document_read.emit(document)
		QuestTracker.of(get_tree()).complete(read_step, by)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
	tween.parallel().tween_property(self, "position:y", position.y - 10.0, 0.4)
	tween.tween_callback(queue_free)


func _draw() -> void:
	QuestIcon.on_floor(self, icon, _t, GLOW)
