class_name LightMap
extends RefCounted
## Per-cell light on a dark (Gravemark) floor: 1 = fully lit, down to 1 - darkness in unlit corners.
## Lamps light the start, the stairs, the Green Room and some rooms (hashed from the floor seed, so
## the RNG streams never shift). Pure; the fog shrinks contestant vision with it and enemies notice
## contestants standing in the dark later. A floor with darkness 0 has no LightMap at all.

## Vision radius at zero light (lerps to the fog's full radius at light 1).
const DARK_VISION := 150.0
## Enemy notice radius multiplier at zero light (lerps to 1 at full light).
const DARK_NOTICE := 0.55
## Share of ordinary rooms that get a lamp.
const ROOM_LAMP_CHANCE := 0.5
## Loot reads in the dark (Dec 8 playtest: "I didn't notice chests"): a candle by every vault chest
## (hidden vaults too; the fog keeps them sealed until the wall opens) and one on the near side of
## every cracked wall, so the secret is findable without a torch.
const CHEST_LAMP_RADIUS := 3.0
const SECRET_LAMP_RADIUS := 2.5
## Unlit cells get a DARK_COLOR wash (drawn by the fog shader) of opacity (1 - light) * DARK_TINT:
## deliberately cool and blue so "dark" never reads as the black fog of war.
const DARK_TINT := 1.0
const DARK_COLOR := Color(0.05, 0.07, 0.26)

## The floor in play (null when lit); enemies and the fog read it.
static var current: LightMap = null

var width: int = 0
var height: int = 0
var darkness: float = 0.0
## [{cell: Vector2i, radius: float (cells)}]
var lamps: Array[Dictionary] = []
## Light with no lamp of its own (a campfire in the dressing): {cell, radius}.
var glows: Array[Dictionary] = []
var _light := PackedFloat32Array()
## Optional, for world-position queries (ArenaMap).
var map: Node = null


## Light around each boss-arena gate (cells): the way in should read from across the room.
const BOSS_GATE_LAMP_RADIUS := 3.0
## Light round dressing that burns (a campfire): no lamp stand, the piece is its own light.
const FIRE_RADIUS := 6.0
## Light round a hub's Pod, shop and quest-giver.
const HUB_SPOT_RADIUS := 4.5


static func from_plan(plan: FloorPlan, p_darkness: float) -> LightMap:
	var lm := LightMap.new()
	lm.width = plan.width
	lm.height = plan.height
	lm.darkness = clampf(p_darkness, 0.0, 0.9)
	lm.add_lamp(plan.start_cell, 6.0)
	if plan.gates.is_empty():
		lm.add_lamp(plan.stairs_cell, 5.0)
	for i in plan.rooms.size() if plan.gates.is_empty() else 0:
		var room: Dictionary = plan.rooms[i]
		var rect: Rect2i = room.rect
		if room.get("hidden", false):
			continue
		var lit: bool = i == plan.green_room or i == plan.guild_room or room.get("role", "") in ["start", "stairs", "boss"]
		if not lit and absf(float(hash("lamp:%d:%d" % [plan.floor_seed, i]) % 1000)) / 1000.0 >= ROOM_LAMP_CHANCE:
			continue
		lm.add_lamp(room.get("center", rect.get_center()), maxf(rect.size.x, rect.size.y) * 0.5 + 2.0)
	# The boss arena's gates are lit like a stage entrance so they read on the darkest set.
	for gate: Array in plan.boss_gates:
		if not gate.is_empty():
			lm.add_lamp(gate[gate.size() / 2], BOSS_GATE_LAMP_RADIUS)
	for p: Dictionary in plan.props:
		if p.has("skin") and not (SpriteMeta.PROPS.get(p.skin, {}).get("flames", []) as Array).is_empty():
			lm.glows.append({"cell": p.cell, "radius": FIRE_RADIUS})
	# A campaign hub is lit by what people come for, not by a candelabra on every lawn.
	for c in plan.gates:
		lm.glows.append({"cell": c, "radius": FIRE_RADIUS})
	if not plan.gates.is_empty():
		for c: Vector2i in plan.pods + [plan.terminal_cell, plan.npc_cell]:
			if c.x >= 0:
				lm.glows.append({"cell": c, "radius": HUB_SPOT_RADIUS})
	# A light puzzle's lamp and target can be made out before anyone gets there.
	for key: String in plan.quest_cells:
		if key.ends_with("@lamp") or key.ends_with("@eye"):
			lm.glows.append({"cell": plan.quest_cells[key], "radius": FIRE_RADIUS})
	for c: Vector2i in plan.props_of(&"chest"):
		lm.add_lamp(c, CHEST_LAMP_RADIUS)
	var layout := plan.layout() if not plan.secrets.is_empty() else null
	for run: Array in plan.secrets:
		var outside := secret_approach(plan, layout, run)
		if outside.x >= 0:
			lm.add_lamp(outside, SECRET_LAMP_RADIUS)
	lm.bake()
	return lm


## The walkable cell in front of a cracked wall run, on the side away from the hidden room
## (Vector2i(-1, -1) if there is none).
static func secret_approach(plan: FloorPlan, layout: ArenaLayout, run: Array) -> Vector2i:
	if run.is_empty() or layout == null:
		return Vector2i(-1, -1)
	var mid: Vector2i = run[run.size() / 2]
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n := mid + d
		if not layout.is_walkable(n):
			continue
		var room := plan.room_at(n)
		if room >= 0 and plan.rooms[room].get("hidden", false):
			continue
		return n
	return Vector2i(-1, -1)


func add_lamp(cell: Vector2i, radius: float) -> void:
	for lamp in lamps:
		if lamp.cell == cell:
			return
	lamps.append({"cell": cell, "radius": radius})


## Computes every cell's light (call after adding lamps).
func bake() -> void:
	_light.resize(width * height)
	var base := 1.0 - darkness
	_light.fill(base)
	for lamp in lamps + glows:
		_spread(lamp.cell, lamp.radius)


## A lamp lit while the floor is in play: its light joins what's there (LampRow).
func add_glow(cell: Vector2i, radius: float) -> void:
	glows.append({"cell": cell, "radius": radius})
	_spread(cell, radius)


func _spread(c: Vector2i, r: float) -> void:
	var base := 1.0 - darkness
	var ri := int(ceil(r))
	for y in range(maxi(0, c.y - ri), mini(height, c.y + ri + 1)):
		for x in range(maxi(0, c.x - ri), mini(width, c.x + ri + 1)):
			var d := Vector2(x - c.x, y - c.y).length()
			if d > r:
				continue
			# Full light within half the radius, then a falloff to the floor's base light.
			var t := clampf((r - d) / (r * 0.5), 0.0, 1.0)
			var i := y * width + x
			_light[i] = maxf(_light[i], lerpf(base, 1.0, t))


func light_at(cell: Vector2i) -> float:
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height or _light.is_empty():
		return 1.0 - darkness
	return _light[cell.y * width + cell.x]


func light_index(i: int) -> float:
	return _light[i] if i >= 0 and i < _light.size() else 1.0


## Contestant vision radius standing in `light`.
static func vision_for(light: float, full_radius: float) -> float:
	return lerpf(minf(DARK_VISION, full_radius), full_radius, clampf(light, 0.0, 1.0))


static func notice_factor_for(light: float) -> float:
	return lerpf(DARK_NOTICE, 1.0, clampf(light, 0.0, 1.0))


## Light at a world position (1 on lit floors).
static func light_at_world(world_position: Vector2) -> float:
	if current == null or current.map == null:
		return 1.0
	return current.light_at(current.map.world_to_cell(world_position))


## HUD wording for a light level: "" on lit floors, else LIT / DIM / DARK.
static func label_for(light: float) -> String:
	if current == null:
		return ""
	if light >= 0.9:
		return "LIT"
	return "DIM" if light >= 1.0 - current.darkness * 0.5 else "DARK"


## Enemy notice multiplier for a target at a world position (1 on lit floors).
static func notice_factor(world_position: Vector2) -> float:
	if current == null or current.map == null:
		return 1.0
	return notice_factor_for(current.light_at(current.map.world_to_cell(world_position)))
