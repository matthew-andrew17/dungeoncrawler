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


## The item this step wants, over the prompt: the first one still missing, else the one you're about to use.
func _show_needed() -> void:
	_prompt.icon = &""
	if tracker == null:
		return
	for r: Variant in step.get("requires", []):
		if str(tracker.log.step(str(r)).get("item", "")) == "":
			continue
		_prompt.icon = tracker.log.icon(str(r))
		_prompt.icon_missing = not tracker.log.is_done(str(r))
		if _prompt.icon_missing:
			return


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


## A thing you work, by its look (QuestLog.LOOKS): shared by a puzzle's parts and a use step's target. `lit` is
## worked or done; `index` keeps a row of them from flickering in step.
func _draw_fixture(look: String, lit: bool, index: int = 0) -> void:
	var on := Color(1.0, 0.75, 0.3) if lit else Color(0.35, 0.33, 0.3)
	match look:
		"sun_lamp":
			_shadow(10.0)
			if lit:
				var glow := 0.9 + 0.1 * sin(_t * 7.0 + index)
				FastDraw.disc(self, Vector2(0, -38), 20.0, Color(1.0, 0.8, 0.4, 0.13 * glow))
				FastDraw.disc(self, Vector2(0, -38), 11.0, Color(1.0, 0.85, 0.5, 0.2 * glow))
			QuestProps.draw(self, 1, (index % 4) + (4 if lit else 0))
		"gas_lamp":
			if lit:
				var flare := 0.9 + 0.1 * sin(_t * 6.0 + index)
				FastDraw.disc(self, Vector2(0, -45), 26.0, Color(1.0, 0.78, 0.4, 0.14 * flare))
				FastDraw.disc(self, Vector2(0, -45), 12.0, Color(1.0, 0.85, 0.5, 0.22 * flare))
			PropSprite.draw(self, &"v_lamp" if lit else &"v_lamp_off", Vector2.ZERO)
		"bell":
			PropSprite.draw(self, &"v_bell", Vector2(sin(_t * 18.0) * 0.6 if lit else 0.0, 0.0))
		"plate", "reader":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
			FastDraw.disc(self, Vector2.ZERO, 11.0, OUTLINE)
			FastDraw.disc(self, Vector2.ZERO, 10.0, Color("6c675e") if not lit else Color("a8925a"))
			FastDraw.disc(self, Vector2.ZERO, 6.0, on)
			draw_set_transform(Vector2.ZERO)
			if look == "reader":
				_box(Rect2(-3, -14, 6, 10), Color("3a3d44"))
				draw_rect(Rect2(-2, -12, 4, 2), Color(0.3, 1.0, 0.5) if lit else Color(1.0, 0.25, 0.2))
		"brazier":
			_shadow(8.0)
			_box(Rect2(-1, -12, 2, 12), Color("4a4640"))
			_box(Rect2(-6, -16, 12, 4), Color("5a554c"))
			if lit:
				var h := 6.0 + 2.0 * sin(_t * 9.0 + index)
				draw_colored_polygon(PackedVector2Array([Vector2(-4, -16), Vector2(4, -16), Vector2(0, -16 - h)]), Color(1.0, 0.55, 0.15))
				draw_colored_polygon(PackedVector2Array([Vector2(-2, -16), Vector2(2, -16), Vector2(0, -16 - h * 0.6)]), Color(1.0, 0.9, 0.5))
		"stamp":
			_shadow(10.0)
			_box(Rect2(-9, -8, 18, 8), Color("6b4f34"))
			_box(Rect2(-5, -10, 10, 2), Color(0.95, 0.94, 0.88))
			var y := -12.0 if not lit else -10.0
			_box(Rect2(-2, y - 6, 4, 6), Color("2c2c30"))
			if lit:
				draw_rect(Rect2(-3, -10, 6, 1), Color(0.8, 0.15, 0.15))
		"valve":
			_shadow(8.0)
			_box(Rect2(-1, -10, 2, 10), Color("5a5d63"))
			for k in 4:
				var d := Vector2.from_angle((PI * 0.25 if lit else 0.0) + k * PI * 0.5) * 5.0
				draw_line(Vector2(0, -12), Vector2(0, -12) + Vector2(d.x, d.y * 0.5), Color("b33a2a") if not lit else Color("3aa05a"), 2.0)
		"counter":
			# A service counter: a desk, a bell and the number now being served.
			_shadow(13.0)
			_box(Rect2(-13, -11, 26, 11), Color("6b4f34"))
			draw_rect(Rect2(-13, -11, 26, 2), Color("93704c"))
			draw_rect(Rect2(-10, -7, 9, 5), Color("5a4029"))
			draw_rect(Rect2(1, -7, 9, 5), Color("5a4029"))
			_box(Rect2(5, -14, 4, 2), BRASS)
			_box(Rect2(-10, -30, 1, 18), Color("5a5d63"))
			_box(Rect2(-12, -33, 19, 9), Color("20242e"))
			var number := Color(0.3, 1.0, 0.5) if lit else Color(1.0, 0.35, 0.25)
			for x: int in [-9, -6, -2, 2]:
				draw_rect(Rect2(x, -31, 1, 5), number)
			draw_rect(Rect2(-8, -31, 2, 1), number)
			draw_rect(Rect2(2, -31, 2, 1), number)
			draw_rect(Rect2(2, -27, 2, 1), number)
		"panel":
			# A flat-pack board: lying with its screws beside it, then stood up and fixed.
			if lit:
				_shadow(7.0)
				_box(Rect2(-6, -22, 12, 22), Color("d8b98a"))
				draw_rect(Rect2(-6, -22, 2, 22), Color("f0d8ac"))
				draw_rect(Rect2(3, -13, 1, 4), Color("5a5d63"))
			else:
				var board := PackedVector2Array([Vector2(-12, -2), Vector2(0, -8), Vector2(12, -2), Vector2(0, 4)])
				var edge := PackedVector2Array([Vector2(-12, -2), Vector2(0, 4), Vector2(12, -2), Vector2(12, 0), Vector2(0, 6), Vector2(-12, 0)])
				draw_colored_polygon(edge, Color("9c7a4c"))
				draw_colored_polygon(board, Color("d8b98a"))
				board.append(board[0])
				draw_polyline(board, OUTLINE, 1.0)
				for p: Vector2 in [Vector2(-7, -2), Vector2(0, -5), Vector2(6, -2), Vector2(0, 1)]:
					draw_rect(Rect2(p, Vector2(1, 1)), OUTLINE)
		_:
			_shadow(8.0)
			_box(Rect2(-6, -6, 12, 6), Color("5a554c"))
			var tip := Vector2(5, -16) if lit else Vector2(-5, -16)
			draw_line(Vector2(0, -6), tip, Color("2a2824"), 2.0)
			FastDraw.disc(self, tip, 2.0, on)
