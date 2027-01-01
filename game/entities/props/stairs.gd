class_name Stairs
extends Node2D
## The way to the next floor: a doorway in the wall behind it, built of what the set is built of, with a flight of
## steps, a ladder or a shut door in it (style, from the biome's exit_styles; art/gatehouse_art.py). Until 2027-01-01 it
## was a hatch or a stair to nowhere in the middle of the room. On an outdoor campaign level it's a gate (ExitGate).
## A grille shuts it while the boss or the quest does. Up or down follows
## the sets' elevation (StoryBook.exit_goes_up): the sewers are under the office, so you climb out. A contestant standing on it presses Interact to end the floor, as long as
## the whole (living) cast is gathered nearby and nobody has a level-up left to spend. Deliberate input, so fights near the hatch never
## end a floor by accident. On the season's final floor it's the finale exit, sealed while the boss
## lives. Lives on the floor-decal layer, under actors.

const RADIUS := 26.0
const GATHER_RADIUS := 140.0
const NAG_COOLDOWN := 3.0

var depth: int = 1
var used := false
## The season finale exit (final floor): using it wins the run.
var final := false
## "stairs", "ladder" or "door" (looks and wording only).
var style := "stairs"
## The set's look and names for it (BiomeDefinition.EXIT_THEMES, THEMES): "office", "sewer", "manor", "crypt".
var theme := "office"
## Campaign: the name of the place this leads to, on its signpost instead of the set's own names. "road" (style)
## is an outdoor way on: a gate in the wall behind it (`gate`, an ExitGate), not a hole in the grass.
var leads_to := ""
var homeward := false
## The next floor is above this one (stairs rise, the ladder goes up to a manhole).
var up := false
## Offset from the exit cell's centre to the face of the wall behind it, where the doorway stands.
var wall_offset := Vector2(8, -4)
## The set it's in (GateWings.SETS): what the doorway is built of.
var set_id: StringName = &"sewers"
## The doorway: on the y-sorted world layer (this node lies on the floor, under everything standing).
var _doorway: Node2D = null
var _strips: Array[Node] = []
var _lamp: Node2D = null
var _shut := false
## The arch at the end of an outdoor level, which opens when the exit does.
var gate: ExitGate = null
## While this boss is alive the hatch is sealed.
var locked_by: Node = null
var _someone_on := false
var _t := 0.0
var _last_nag := -100.0
var _prompt: WorldPrompt


func setup(p_position: Vector2, p_depth: int) -> Stairs:
	position = p_position
	depth = p_depth
	return self


func _ready() -> void:
	add_to_group("stairs")
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(wall_offset.x, -(GATE_NAME_UP if style == "road" else NAME_UP))
	_prompt.seen_at = global_position
	add_child(_prompt)


const SHEET: Texture2D = preload("res://assets/sprites/exits.png")
## One frame of the sheet, and the middle of the doorway's foot in it (art/gatehouse_art.py).
const FRAME := Vector2(72, 104)
const ANCHOR := Vector2(31, 84)
## Its rows (WAYS in the painter); the same again mirrored, for a wall on the up-left.
const WAYS: Array[String] = ["stairs_down", "stairs_up", "ladder_down", "ladder_up", "door"]
## The lit plate over the way through, and how high the exit's name stands over it.
const PLATE_UP := 43.0
const NAME_UP := 66.0
const GATE_NAME_UP := 108.0


## The back wall an exit cell stands against (up-right of it, or up-left). Up-right when there's none: the doorway
## then stands on its own at the back of the cell.
static func wall_behind(layout: ArenaLayout, cell: Vector2i) -> Vector2i:
	for back: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0)]:
		if layout.is_wall(cell + back):
			return cell + back
	return cell + Vector2i(0, -1)


func make_doorway() -> Node2D:
	_doorway = Node2D.new()
	_doorway.name = "ExitDoorway"
	_doorway.position = position + wall_offset
	_doorway.y_sort_enabled = true
	var mirrored := wall_offset.x < 0.0
	var strips := StandingStrips.new().setup(-40.0, 40.0, GateWings.ground.bind(mirrored), _paint_doorway)
	_doorway.add_child(strips)
	_strips = strips.get_children()
	_lamp = Node2D.new()
	_lamp.position = Vector2(0, 12)
	_lamp.draw.connect(_draw_lamp)
	_doorway.add_child(_lamp)
	return _doorway


func _paint_doorway(strip: StandingStrips.Strip) -> void:
	var mirrored := wall_offset.x < 0.0
	var way := style if style == "door" else "%s_%s" % [style, "up" if up else "down"]
	var foot := Vector2(FRAME.x - ANCHOR.x, ANCHOR.y) if mirrored else ANCHOR
	var at := Vector2(maxi(0, GateWings.SETS.find(set_id)), maxi(0, WAYS.find(way)) + (WAYS.size() if mirrored else 0))
	StandingStrips.draw_slice(strip, SHEET, Rect2(at * FRAME, FRAME), -foot)
	if _shut:
		StandingStrips.draw_slice(strip, SHEET, Rect2(Vector2(GateWings.SETS.size(), 1 if mirrored else 0) * FRAME, FRAME), -foot)


## The plate over the door glows: red while the exit is shut, green when it's open, gold on the season's last.
func _draw_lamp() -> void:
	var beat := 0.6 + 0.4 * sin(_t * 4.0)
	FastDraw.disc(_lamp, Vector2(0, -PLATE_UP - _lamp.position.y), 7.0, Color(state_color(), 0.42 * beat))
	FastDraw.disc(_lamp, Vector2(0, -PLATE_UP - _lamp.position.y), 13.0, Color(state_color(), 0.14 * beat))


## Waiting for the floor's quest (not for the boss).
func is_held() -> bool:
	var quest := QuestTracker.of(get_tree())
	return not is_locked() and quest != null and not quest.exit_open()


func state_color() -> Color:
	if _shut:
		return Color(1.0, 0.35, 0.3)
	return Color(1.0, 0.85, 0.3) if final else Color(0.3, 1.0, 0.6)


func _exit_tree() -> void:
	if is_instance_valid(_doorway):
		_doorway.queue_free()


## Opens or shuts what's across the way through to match the exit.
func _update_shut() -> void:
	var shut := is_locked() or is_held()
	if gate:
		gate.open = not shut
	if shut == _shut:
		return
	_shut = shut
	if _t > 1.0:
		EventBus.prop_sounded.emit(&"gate", global_position)
	for strip in _strips:
		strip.queue_redraw()


func _physics_process(delta: float) -> void:
	_t += delta
	_update_shut()
	if is_instance_valid(_lamp):
		_lamp.queue_redraw()
	if used:
		return
	_someone_on = false
	var alive := PlayerRegistry.get_alive_players()
	for p in alive:
		var pc := p as PlayerCharacter
		if pc and is_on_hatch(pc.global_position):
			_someone_on = true
			if pc.input.interact_pressed:
				_try_use(alive)
	queue_redraw()


func is_on_hatch(point: Vector2) -> bool:
	var d := point - global_position
	return Vector2(d.x, d.y * 2.0).length() <= RADIUS


func is_locked() -> bool:
	return is_instance_valid(locked_by) and locked_by.has_method("is_alive") and locked_by.is_alive()


func locked_by_name() -> String:
	var boss := locked_by as EnemyBase
	return boss.definition.display_name.to_upper() if boss and boss.definition else "THE BOSS"


func _try_use(alive: Array[Node2D]) -> void:
	if used:
		return
	if is_locked():
		if _t - _last_nag >= NAG_COOLDOWN:
			_last_nag = _t
			EventBus.announcer_line.emit("The exit's locked until you've had a meeting with the management. That's the large angry one over there.")
		return
	# A story-led floor's quest (QuestTracker): the exit opens once its main steps are done.
	var quest := QuestTracker.of(get_tree())
	if quest and not quest.exit_open():
		if _t - _last_nag >= NAG_COOLDOWN:
			_last_nag = _t
			EventBus.announcer_line.emit(quest.blocker_text())
		return
	for p in alive:
		if p.global_position.distance_to(global_position) > GATHER_RADIUS:
			if _t - _last_nag >= NAG_COOLDOWN:
				_last_nag = _t
				EventBus.announcer_line.emit("You can't go down yet. I need everybody who's still alive to be standing here, and I count fewer than that.")
			return
	# Corpse runs: nobody leaves their gear behind on a floor they'll never see again.
	for c in get_tree().get_nodes_in_group("player_corpses"):
		var corpse := c as PlayerCorpse
		if corpse and is_instance_valid(corpse.owner_player) and not corpse.is_queued_for_deletion():
			if _t - _last_nag >= NAG_COOLDOWN:
				_last_nag = _t
				EventBus.announcer_line.emit("You can't leave yet. P%d's corpse is still on this floor, and it's wearing all their gear. Go and get it, or pay the Green Room's Retrieval Service to do it for you." % (corpse.owner_player.player_index + 1))
			return
	# Level-ups are spent before the floor ends (playtest 2026-12-07): the picker opens for whoever owes one.
	var owing: PlayerCharacter = null if final else level_up_owed()
	if owing:
		if _t - _last_nag >= NAG_COOLDOWN:
			_last_nag = _t
			EventBus.announcer_line.emit("You can't go down yet, because P%d still has a level-up to spend. I'm not sending unopened paperwork downstairs." % (owing.player_index + 1))
		EventBus.level_up_requested.emit(owing)
		return
	used = true
	EventBus.stairs_used.emit(depth)


## The first living human contestant with a level-up (card pick or attribute points) still banked;
## null when everyone has spent theirs. Bots spend their own as they level.
static func level_up_owed() -> PlayerCharacter:
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc and pc.input.source != PlayerInput.Source.BOT and pc.build.has_level_up():
			return pc
	return null


const STYLES := BiomeDefinition.EXIT_STYLES
const VERBS := {"stairs": "DESCEND", "ladder": "CLIMB DOWN", "door": "EXIT", "road": "TAKE THE ROAD"}
const VERBS_UP := {"stairs": "ASCEND", "ladder": "CLIMB UP", "door": "EXIT", "road": "TAKE THE ROAD"}
## Per exit theme: the signpost names (down / up, by style).
const THEMES := {
	"office": {
		"down": {"stairs": "STAIRS (DOWN, OBVIOUSLY)", "ladder": "LADDER (DOWN, CAREFULLY)", "door": "FIRE EXIT (STAFF ONLY)"},
		"up": {"stairs": "STAIRS (UP, FOR ONCE)", "ladder": "LADDER (UP, TOWARD MANAGEMENT)", "door": "FIRE EXIT (STAFF ONLY)"},
	},
	"sewer": {
		"down": {"stairs": "STORM DRAIN STEPS (DOWN, WADE)", "ladder": "MANHOLE (DOWN, HOLD YOUR BREATH)", "door": "SLUICE HATCH (AUTHORISED SLUDGE ONLY)"},
		"up": {"stairs": "MAINTENANCE STEPS (UP, TOWARD AIR)", "ladder": "MANHOLE (UP, TOWARD DAYLIGHT)", "door": "SLUICE HATCH (AUTHORISED SLUDGE ONLY)"},
	},
	"manor": {
		"down": {"stairs": "CELLAR STEPS (DOWN, MIND THE DAMP)", "ladder": "WINE CELLAR LADDER (DOWN)", "door": "SERVANTS' DOOR (NOT FOR FAMILY)"},
		"up": {"stairs": "BACK STAIRS (UP, SERVANTS' USE)", "ladder": "ATTIC LADDER (UP, PAST THE PORTRAITS)", "door": "SERVANTS' DOOR (NOT FOR FAMILY)"},
	},
	"crypt": {
		"down": {"stairs": "CRYPT STEPS (DOWN, NATURALLY)", "ladder": "BONE LADDER (DOWN, DON'T ASK WHOSE)", "door": "SEPULCHRE DOOR (OCCUPIED)"},
		"up": {"stairs": "CRYPT STEPS (UP, AGAINST TRADITION)", "ladder": "GRAVE SHAFT (UP, TOWARD THE LIVING)", "door": "SEPULCHRE DOOR (OCCUPIED)"},
	},
}


## The signpost name for this exit (theme, style, up or down).
func exit_name() -> String:
	if leads_to != "":
		return ("BACK TO %s" if homeward else "ON TO %s") % leads_to.to_upper()
	var names: Dictionary = (THEMES.get(theme, THEMES.office) as Dictionary)["up" if up else "down"]
	return String(names.get(style, names.stairs))


func _draw() -> void:
	var pulse := 0.6 + 0.4 * sin(_t * 4.0)
	var col := state_color()
	_draw_threshold(Color(col, pulse))
	if is_locked():
		_prompt.text = "SEALED: DEFEAT %s" % locked_by_name()
	elif is_held():
		var quest := QuestTracker.of(get_tree())
		_prompt.text = "%s (%s)" % [exit_name() if leads_to != "" else "EXIT LOCKED", "TICKETS FIRST" if quest.log.main_done() else "QUEST FIRST"]
	elif final:
		_prompt.text = "[%s] FINALE EXIT" % Keybinds.short_label(&"interact") if _someone_on else "EXIT (SEASON FINALE)"
	elif _someone_on and not final and level_up_owed():
		_prompt.text = "[%s] LEVEL UP FIRST" % Keybinds.short_label(&"level_up")
	else:
		var verbs := VERBS_UP if up else VERBS
		_prompt.text = "[%s] %s" % [Keybinds.short_label(&"interact"), verbs.get(style, "DESCEND")] if _someone_on else exit_name()
	_prompt.color = Color(col, 1.0 if _someone_on else pulse)


## Light from the way through, falling on the floor in front of it: where to stand.
func _draw_threshold(col: Color) -> void:
	var mirrored := wall_offset.x < 0.0
	var along := Vector2(-1, 0.5) if mirrored else Vector2(1, 0.5)
	var out := Vector2(1, 0.5) if mirrored else Vector2(-1, 0.5)
	var foot := wall_offset if gate == null else to_local(gate.global_position)
	for step: Array in [[13.0, 20.0, 0.10], [12.0, 13.0, 0.10], [11.0, 7.0, 0.12]]:
		var half := along * float(step[0])
		var reach := out * float(step[1])
		draw_colored_polygon(PackedVector2Array([foot - half, foot + half, foot + half * 1.25 + reach, foot - half * 1.25 + reach]), Color(col, col.a * float(step[2])))
