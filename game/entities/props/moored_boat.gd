class_name MooredBoat
extends Node2D
## A narrowboat on a campaign map's water (CampaignMap.boats). It rocks at its mooring, and once the quest step it waits
## for is done it casts off, runs a few cells along the canal and is gone. Scenery: it blocks nothing and nothing hits it.

const SPRITE := &"v_barge"
## Cells a second, once it's under way.
const SPEED := 1.6
## It fades over its last cells rather than sailing through a bridge.
const FADE_CELLS := 2.5

var after := ""
var under_way := false
var _step := Vector2.ZERO
var _cells := 0.0
var _gone := 0.0
var _clock := 0.0
var _home := Vector2.ZERO


## `row`: {cell, after (a quest step), run (cells it can go), dir (the way it goes)}.
func setup(row: Dictionary, map: ArenaMap) -> MooredBoat:
	var cell: Vector2i = row.cell
	after = str(row.get("after", ""))
	_home = map.cell_to_world(cell)
	_step = map.cell_to_world(cell + Vector2i(row.get("dir", Vector2i.LEFT))) - _home
	_cells = float(row.get("run", 6))
	_clock = float(absi(hash(cell)) % 100) / 10.0
	position = _home
	add_to_group("moored_boats")
	return self


func _ready() -> void:
	EventBus.quest_step.connect(func(_depth: int, id: String, _label: String) -> void:
		if id == after:
			cast_off())


func cast_off() -> void:
	under_way = true


func _process(delta: float) -> void:
	_clock += delta
	if under_way:
		_gone += SPEED * delta
		modulate.a = clampf((_cells - _gone) / FADE_CELLS, 0.0, 1.0)
		if _gone >= _cells:
			queue_free()
			return
	# On whole pixels: it rises and settles by one.
	position = (_home + _step * _gone + Vector2(0, 1.0 if sin(_clock * 1.3) > 0.3 else 0.0)).round()


func _draw() -> void:
	PropSprite.draw(self, SPRITE, Vector2.ZERO)
