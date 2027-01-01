class_name GateWings
extends RefCounted
## What sets a road gate (CampaignGate, ExitGate, WinchGate) into the place it stands in (Matt, 2027-01-01: gates
## "float in the middle of nowhere"): a stretch of wall either side of the arch that runs down into the hedge or the
## houses, and worn paving from under the arch out to the road, both in the set's own materials. Painted by
## art/gatehouse_art.py; the gate draws the wall in its own strips (`paint`), the paving lies on the ground (`lay`).

const SHEET: Texture2D = preload("res://assets/sprites/gate_wings.png")
const APRONS: Texture2D = preload("res://assets/sprites/gate_aprons.png")
## The columns of both sheets (WINGS in the painter), and the sets of boss_gates.png and exits.png (SETS).
const KINDS: Array[StringName] = [&"grounds", &"wychwood", &"lowfield", &"ashgate", &"drawer"]
const SETS: Array[StringName] = [&"sewers", &"cubicle_farm", &"hollowmere_manor", &"ossuary_set", &"kitchens", &"loading_docks",
	&"showroom", &"condemned_wing", &"archive", &"grounds", &"wychwood", &"lowfield", &"ashgate"]
const FRAME := Vector2(164, 148)
const ANCHOR := Vector2(76, 104)
## From the middle of the gate to the far end of a wing, and how many cells of straight wall that takes each way.
const REACH := 72.0
const RUN := 4
## The strips a gate is drawn in start here: they have to line up with the wall tiles behind it.
const STRIPS := 88.0


## The column for a set ("" where its gates have no walls of their own: indoors). A place dug out of the Dungeon
## with its own tiles (Floor 31) has the Dungeon's masonry.
static func kind_for(biome: StringName, tile_art: StringName = &"") -> StringName:
	if tile_art == &"floor_31":
		return &"drawer"
	return biome if KINDS.has(biome) else &""


static func _region(kind: StringName, mirrored: bool) -> Rect2:
	return Rect2(Vector2(KINDS.find(kind), 1 if mirrored else 0) * FRAME, FRAME)


static func _foot(mirrored: bool) -> Vector2:
	return Vector2(FRAME.x - ANCHOR.x, ANCHOR.y) if mirrored else ANCHOR


static func paint(strip: StandingStrips.Strip, kind: StringName, mirrored: bool) -> void:
	if KINDS.has(kind):
		StandingStrips.draw_slice(strip, SHEET, _region(kind, mirrored), -_foot(mirrored))


## The ground under the front of a gate and its walls at x, from the middle of the gate.
static func ground(x: float, mirrored: bool) -> float:
	return (-x if mirrored else x) * 0.5


static func lay(kind: StringName, at: Vector2, mirrored: bool, world: Node) -> void:
	if not KINDS.has(kind):
		return
	var s := Sprite2D.new()
	s.name = "GateApron"
	s.texture = APRONS
	s.region_enabled = true
	s.region_rect = _region(kind, mirrored)
	s.centered = false
	s.offset = -_foot(mirrored)
	s.position = at
	SkillZone.ground_layer(world).add_child(s)
