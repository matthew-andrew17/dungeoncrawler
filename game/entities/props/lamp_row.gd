class_name LampRow
extends Node
## Street lamps the Board put out (CampaignMap.unlit_lamps). When the quest step they wait for is done they come on one
## after another, from the lamp you lit outwards, and the light is real: contestants see by it and are seen by it.

const LIT := &"v_lamp"
## Seconds from one lamp to the next.
const BEAT := 0.45

var _map: ArenaMap
var _waiting: Array[Dictionary] = []
## [{cell, at (seconds from now)}]
var _coming: Array[Dictionary] = []
var _steps := {}


## `quest_cells`: where the steps are (FloorPlan). `done`: steps finished before the party came back.
func setup(rows: Array[Dictionary], quest_cells: Dictionary, map: ArenaMap, done: Dictionary) -> LampRow:
	name = "LampRow"
	add_to_group("lamp_rows")
	_map = map
	for row in rows:
		var after := str(row.after)
		_steps[after] = quest_cells.get(after, row.cell)
		if done.has(after):
			_coming.append({"cell": row.cell, "at": 0.0})
		else:
			_waiting.append(row)
	for after: String in _steps:
		if done.has(after):
			_coming.append({"cell": _steps[after], "at": 0.0})
	return self


func _ready() -> void:
	EventBus.quest_step.connect(func(_depth: int, id: String, _label: String) -> void: light(id))
	set_physics_process(not _coming.is_empty())


func dark() -> int:
	return _waiting.size()


func light(step: String) -> void:
	if not _steps.has(step):
		return
	var from: Vector2i = _steps[step]
	_coming.append({"cell": from, "at": 0.0})
	var mine: Array[Dictionary] = _waiting.filter(func(r: Dictionary) -> bool: return str(r.after) == step)
	mine.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (Vector2i(a.cell) - from).length_squared() < (Vector2i(b.cell) - from).length_squared())
	for i in mine.size():
		_coming.append({"cell": mine[i].cell, "at": BEAT * (i + 1)})
		_waiting.erase(mine[i])
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	for row: Dictionary in _coming.duplicate():
		row.at = float(row.at) - delta
		if float(row.at) <= 0.0:
			_coming.erase(row)
			_come_on(row.cell)
	if _coming.is_empty():
		set_physics_process(false)


func _come_on(cell: Vector2i) -> void:
	for n in get_tree().get_nodes_in_group("breakables"):
		var piece := n as Breakable
		if piece and piece.cell == cell and piece.skin == &"v_lamp_off":
			piece.skin = LIT
			piece.queue_redraw()
	if LightMap.current:
		LightMap.current.add_glow(cell, LightMap.FIRE_RADIUS)
	for n in get_tree().get_nodes_in_group("night_light"):
		(n as NightLight).add_light(cell, LightMap.FIRE_RADIUS)
