class_name QuestTarget
extends QuestObject
## A quest `use` step on a thing in the room (a portrait, a tomb, a gate, the bone lift): always there to
## find, but it only does something once its `requires` are done (the solvent for the portrait). Press
## Interact beside it. Its look changes once used (the portrait gets its face back).

const WIND_TIME := 2.4
const WIND_TURNS := 3.0

## A windlass: how far it is wound (0..1). It takes a moment, and the step is done when the gate is up.
var wound := 0.0
## The gate it lifts, if there is one (FloorBuilder).
var gate: WinchGate
var _winding := false
var _winder: Node = null


func _ready() -> void:
	super._ready()
	if is_windlass():
		_prompt.position.y = -52.0
		PropBody.add_to(self, 6.0)
		if is_done():
			_set_wound(1.0)


func is_windlass() -> bool:
	return str(step.get("look", "")) == "windlass"


func _set_wound(to: float) -> void:
	wound = to
	if gate:
		gate.lift = to


func _wind(delta: float) -> void:
	_set_wound(minf(1.0, wound + delta / WIND_TIME))
	if wound >= 1.0:
		_winding = false
		EventBus.prop_sounded.emit(&"gate", gate.global_position if gate else global_position)
		tracker.complete(step_id, _winder if is_instance_valid(_winder) else null)


func _physics_process(delta: float) -> void:
	_t += delta
	if _winding:
		_prompt.text = ""
		_prompt.icon = &""
		_wind(delta)
		queue_redraw()
		return
	if is_windlass() and is_done() and wound < 1.0:
		_set_wound(1.0)
	var near := _player_near(LABEL_RADIUS)
	var close := _player_near(USE_RADIUS)
	if is_done():
		_prompt.text = ""
	elif close:
		_show_needed()
		if is_available():
			_prompt.text = "[%s] %s" % [Keybinds.short_label(&"interact"), str(step.get("verb", "USE")).to_upper()]
		else:
			_prompt.text = "NEEDS: %s" % needs_text().to_upper()
		if close.input.interact_pressed and get_tree().get_first_node_in_group("modal_prompt") == null:
			use(close)
	else:
		_prompt.icon = &""
		_prompt.text = str(step.get("label", "")).to_upper() if near else ""
	queue_redraw()


## Used (Interact, or a scenario check): does the step when it's in play, else says what's missing. A windlass starts
## turning, and does its step once it's wound.
func use(by: Node) -> bool:
	if tracker == null or is_done():
		return false
	if not is_available():
		_nag("Access denied. Required: %s. I don't make the rules. I enforce them, which is worse." % needs_text())
		return false
	if is_windlass():
		if not _winding:
			_winding = true
			_winder = by
			EventBus.prop_sounded.emit(&"winch", global_position)
		return true
	return tracker.complete(step_id, by)


func _draw() -> void:
	var done := is_done()
	var live := is_available()
	if live and not done:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		FastDraw.disc(self, Vector2.ZERO, 14.0, Color(GLOW, 0.08 + 0.06 * sin(_t * 2.5)))
		draw_set_transform(Vector2.ZERO)
	match str(step.get("look", "portrait")):
		"windlass":
			_shadow(26.0)
			var fitted := _winding or done
			QuestProps.draw(self, 0, 1 + int(wound * WIND_TURNS * 8.0) % 8 if fitted else 0)
			if gate:
				_draw_rope(Vector2(-10, -34), to_local(gate.pulley()))
			if live and not fitted:
				# The empty socket glints: that's where the handle goes.
				FastDraw.disc(self, Vector2(10, -24), 3.0 + sin(_t * 4.0), Color(GLOW, 0.45))
		"tomb":
			_shadow(12.0)
			_box(Rect2(-11, -10, 22, 10), Color("7d776c"))
			draw_rect(Rect2(-11, -10, 22, 2), Color("a49d8e"))
			_box(Rect2(-7, -16, 14, 6), Color("8d877b") if not done else Color("504b43"))
			draw_rect(Rect2(-5, -14, 10, 1), Color(0.2, 0.18, 0.15))
			draw_rect(Rect2(-4, -12, 8, 1), Color(0.2, 0.18, 0.15))
		"gate", "lift":
			_shadow(12.0)
			var bars := Color("4a4640") if not done else Color("2a2824")
			_box(Rect2(-12, -26, 2, 26), Color("5a554c"))
			_box(Rect2(10, -26, 2, 26), Color("5a554c"))
			_box(Rect2(-12, -28, 24, 3), Color("5a554c"))
			if not done:
				for i in 5:
					draw_rect(Rect2(-8 + i * 4, -25, 1, 24), bars)
				_box(Rect2(-2, -14, 4, 4), BRASS)
			else:
				for i in 5:
					draw_rect(Rect2(-8 + i * 4, -25, 1, 5), bars)
		"lock":
			_shadow(9.0)
			_box(Rect2(-8, -12, 16, 12), Color("5a3a22"))
			draw_rect(Rect2(-8, -12, 16, 2), Color("7a5232"))
			if not done:
				_box(Rect2(-2, -8, 4, 4), BRASS)
				draw_rect(Rect2(-1, -7, 1, 2), OUTLINE)
		"lever", "brazier", "stamp", "valve", "plate", "reader", "counter", "panel", "gas_lamp", "bell":
			_draw_fixture(str(step.look), done)
		_:
			# A portrait on an easel: a gilt frame round a boy whose face has been painted out (or not).
			_shadow(9.0)
			draw_line(Vector2(-6, 0), Vector2(-3, -20), Color("4a2a1a"), 1.0)
			draw_line(Vector2(6, 0), Vector2(3, -20), Color("4a2a1a"), 1.0)
			_box(Rect2(-9, -34, 18, 22), BRASS)
			draw_rect(Rect2(-7, -32, 14, 18), Color("2a3040"))
			draw_rect(Rect2(-5, -20, 10, 6), Color("3a2a4a"))
			var skin := Color("e2b896")
			if done:
				draw_rect(Rect2(-3, -29, 6, 7), skin)
				draw_rect(Rect2(-3, -30, 6, 2), Color("2e2420"))
				draw_rect(Rect2(-2, -26, 1, 1), OUTLINE)
				draw_rect(Rect2(1, -26, 1, 1), OUTLINE)
				# ...holding a brass winding key.
				draw_rect(Rect2(2, -18, 4, 1), BRASS)
				draw_rect(Rect2(5, -19, 2, 3), BRASS)
			else:
				draw_rect(Rect2(-4, -30, 8, 9), Color("6a5a50"))
				draw_line(Vector2(-4, -30), Vector2(4, -22), Color("4a3a34"), 1.0)
				draw_line(Vector2(4, -30), Vector2(-4, -22), Color("4a3a34"), 1.0)
			draw_rect(Rect2(-9, -34, 18, 1), Color("f0d27a"))


## The rope from the drum to the gate, its lay running along it as the drum turns.
func _draw_rope(from: Vector2, to: Vector2) -> void:
	draw_line(from, to, OUTLINE, 3.0)
	draw_line(from, to, Color("d8bc84"), 1.0)
	var along := (to - from).normalized()
	var length := from.distance_to(to)
	var at := fposmod(-wound * 60.0, 5.0)
	while at < length:
		draw_rect(Rect2((from + along * at).round(), Vector2(1, 1)), Color("7a5a30"))
		at += 5.0
