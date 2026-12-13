class_name ContinuityPod
extends Node2D
## A Continuity Pod (campaign maps, CAMPAIGN.md "Continuity"): the campaign's checkpoint. A contestant
## presses Interact beside it to save the campaign; after a death the party wakes at the last Pod used
## (corpse runs: the gear waits where you fell). The System AI runs it, grudgingly.

const USE_RADIUS := 26.0
const LABEL_RADIUS := 110.0
const GLASS := Color(0.55, 0.95, 0.85)
const SHELL := Color("4a5560")
const SHELL_DARK := Color("2c333a")

var cell: Vector2i
## The Pod the party last used on this map (lit).
var active := false
var _prompt: WorldPrompt
var _t := 0.0


func setup(p_position: Vector2, p_cell: Vector2i, p_active: bool) -> ContinuityPod:
	position = p_position
	cell = p_cell
	active = p_active
	return self


func _ready() -> void:
	add_to_group("continuity_pods")
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -48)
	_prompt.color = GLASS
	add_child(_prompt)
	add_child(OwnedMarker.new().setup(14.0, GLASS))


func _physics_process(delta: float) -> void:
	_t += delta
	var close: PlayerCharacter = null
	var near := false
	for p in PlayerRegistry.get_alive_players():
		var d := p.global_position.distance_to(global_position)
		near = near or d <= LABEL_RADIUS
		if d <= USE_RADIUS:
			close = p as PlayerCharacter
	if close:
		_prompt.text = "[%s] %s" % [Keybinds.short_label(&"interact"), "SAVE PROGRESS" if active else "REGISTER WITH POD"]
		if close.input.interact_pressed and get_tree().get_first_node_in_group("modal_prompt") == null:
			use(close)
	else:
		_prompt.text = "CONTINUITY POD" if near else ""
	queue_redraw()


## Registers this Pod as the checkpoint (lights it, others on the map go dark) and asks for a save.
func use(by: Node) -> void:
	for p in get_tree().get_nodes_in_group("continuity_pods"):
		(p as ContinuityPod).active = p == self
	EventBus.pod_used.emit(by, self)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 13.0, Color(0, 0, 0, 0.35))
	if active:
		FastDraw.disc(self, Vector2.ZERO, 18.0, Color(GLASS, 0.10 + 0.05 * sin(_t * 2.0)))
	draw_set_transform(Vector2.ZERO)
	# Base plinth, then an upright capsule: shell, glass front, a status lamp.
	draw_rect(Rect2(-11, -6, 22, 6), SHELL_DARK)
	draw_rect(Rect2(-9, -38, 18, 32), SHELL)
	draw_rect(Rect2(-9, -38, 4, 32), SHELL_DARK)
	FastDraw.disc(self, Vector2(0, -38), 9.0, SHELL)
	var glass := Color(GLASS, 0.55 + 0.15 * sin(_t * 1.5)) if active else Color(0.3, 0.42, 0.45, 0.8)
	draw_rect(Rect2(-5, -34, 10, 24), glass)
	draw_rect(Rect2(-4, -33, 2, 22), Color(1, 1, 1, 0.25))
	draw_rect(Rect2(-2, -44, 4, 3), Color(0.4, 1.0, 0.5) if active else Color(0.9, 0.3, 0.2))
