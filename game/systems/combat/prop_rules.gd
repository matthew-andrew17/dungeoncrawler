class_name PropRules
extends RefCounted
## How much of a beating the things standing on a floor take, and which of them do something about it.
## Pure data: Breakable reads it, BarrelBurst acts on it.

## Made of: soft goods go in a blow, wood takes a few, stone and iron take a while. Health on floor 1.
const SOFT := 16.0
const WOOD := 55.0
const HARD := 120.0
## Contestants hit harder every floor; furniture keeps up, so a table is a table on floor 6 too.
const TOUGHER_PER_FLOOR := 0.2
const SOFT_SKINS: Array[StringName] = [&"plant", &"dust_sheet", &"skull_pile", &"candles", &"m_horse", &"k_sacks", &"o_urn",
	&"a_papers", &"w_mushroom", &"g_planter", &"f_cabbages", &"f_stake", &"f_theodolite", &"f_haystack", &"t_sign", &"f_sign", &"s_bin", &"v_trunks", &"v_notice", &"v_ledgers"]
const HARD_SKINS: Array[StringName] = [&"candelabra", &"k_range", &"o_tomb", &"g_statue", &"g_grave", &"g_bench", &"y_stone",
	&"y_kiln", &"c_mixer", &"c_bricks", &"w_pipe", &"l_vat", &"l_turbine", &"f_well", &"f_trough", &"p_pump", &"b_server",
	&"b_vending", &"pallet_rack", &"d_conveyor", &"a_cabinet", &"v_lamp", &"v_lamp_off", &"v_bollard", &"v_crane", &"v_postbox", &"v_fountain", &"v_plinth", &"v_rail_x", &"v_rail_y"]
## Office furniture that has its own Breakable kind.
const KIND_HEALTH := {&"crate": 18.0, &"chest": 60.0, &"desk": WOOD, &"plant": SOFT, &"cooler": 24.0, &"copier": 90.0}

## Barrels, by sprite. `fuse`: seconds between breaking and going off (0: at once). `blast`: radius of the
## explosion (0: none). `pool`: what's left on the floor, biting twice a second. Both hurt everybody.
const BARRELS := {
	&"w_barrel": {"name": "burst toxic drum", "health": 12.0, "fuse": 0.0, "blast": 0.0, "blast_damage": 0.0,
		"pool": 27.0, "pool_time": 6.0, "pool_damage": 6.0, "type": &"acid", "slow": 0.3, "color": Color("7ac83a")},
	&"k_barrel": {"name": "barrel of cooking brandy", "health": 12.0, "fuse": 0.9, "blast": 36.0, "blast_damage": 34.0,
		"pool": 20.0, "pool_time": 3.0, "pool_damage": 4.0, "type": &"fire", "slow": 0.0, "color": Color("ff8a30")},
}
## A flame doesn't wait for the fuse.
const FIRE_FUSE := 0.25
## What a contestant takes of it: they have one health bar, the locals come in packs.
const CONTESTANT_SHARE := 0.4


static func is_barrel(skin: StringName) -> bool:
	return BARRELS.has(skin)


static func health(kind: StringName, skin: StringName, depth: int) -> float:
	if BARRELS.has(skin):
		return float(BARRELS[skin].health)
	if kind == &"crate" or kind == &"chest":
		return float(KIND_HEALTH[kind])
	var base := WOOD
	if KIND_HEALTH.has(kind):
		base = float(KIND_HEALTH[kind])
	elif SOFT_SKINS.has(skin):
		base = SOFT
	elif HARD_SKINS.has(skin):
		base = HARD
	return base * depth_scale(depth)


static func depth_scale(depth: int) -> float:
	return 1.0 + TOUGHER_PER_FLOOR * maxi(0, depth - 1)


## Barrel damage on this floor: `key` is blast_damage or pool_damage.
static func barrel_damage(skin: StringName, key: String, depth: int, to_contestant: bool) -> float:
	return float(BARRELS[skin][key]) * depth_scale(depth) * (CONTESTANT_SHARE if to_contestant else 1.0)
