class_name CampaignState
extends RefCounted
## The campaign save (docs/CAMPAIGN.md section 5, step C4): a separate mode beside the roguelike seasons,
## with its own file (user://campaign.json) that never touches the season save. One persistent character
## travels hand-built maps (CampaignMap), wakes at its hub's Continuity Pod and recovers its corpse on death
## (CorpseRules). Inside it is a RunState that is never persisted on its own: the floor code reads the
## character records and the checkpoint from it as it does for a season. Pure: no scene or autoload access.

const VERSION := 2
const SAVE_PATH := "user://campaign.json"
## Where a new campaign begins: the Prologue, in Dr. Vask's Vat behind the Tavern (then the service shaft
## up through the Sewers to the camp).
const FIRST_MAP := &"vat_room"
## The first hub (the Gatehouse Camp): its gates lead to the campaign's maps, a death on a gate map sends the
## party home, and every gate map's exit leads back (PLAYTEST_PLAN_2026-12-19 Plan B).
const HUB := &"camp"
## Every hub, in the order the story reaches them. Lowfield (Act 2) is a gate of the camp and a hub itself: its
## gate maps lead back to it, and its road leads back to the camp.
const HUBS: Array[StringName] = [HUB, &"lowfield", &"ashgate"]
## The story's acts, for the arrival title, the Journal and "where next". Each stays in one region and is finished
## before the next opens (playtest 2026-12-27: "whole things need more structure"). A hub isn't a part of its act.
const ACTS: Array[Dictionary] = [
	{"title": "Prologue", "name": "Out of the Vat", "maps": [&"vat_room", &"old_lab", &"service_shaft", &"overflow_drain"]},
	{"title": "Act 1", "name": "The Doctor in the Woods", "hub": &"camp",
		"maps": [&"test_grounds", &"wychwood_edge", &"deep_wychwood", &"hollow_hill", &"vask_lab"]},
	{"title": "Act 2", "name": "Follow the Water", "hub": &"lowfield",
		"maps": [&"thresh_farm", &"mill_hill", &"floor_31", &"pumping_station"]},
	{"title": "Act 3", "name": "Last Lamps", "hub": &"ashgate",
		"maps": [&"canal_quays", &"market_ward", &"hall_of_records", &"boards_tower"]},
]
## The show whose rules (enemy scaling, loot) the campaign borrows until it has its own.
const RULES_ORG := &"gravemark"

static var save_path: String = SAVE_PATH
## The campaign being played (null in the roguelike seasons).
static var current: CampaignState = null

var run: RunState
var map_id: StringName = FIRST_MAP
## The last Continuity Pod used: {"map": id, "cell": [x, y]} (empty = the map's start).
var pod: Dictionary = {}
## Every Pod ever activated, as "map:x,y" (fast travel later).
var pods: Array[String] = []
## Unrecovered corpses, by player index ("0".."3"): {"map", "x", "y" (world position), "held"
## (CorpseRules.held_to_dict)}. Written at every campaign save, rebuilt when that map loads.
var corpses: Dictionary = {}
## Quest tickets (CampaignQuests): id -> {"state", "count"}.
var quests: Dictionary = {}
## Continuity secrets paid out at a Pod (ContinuitySecrets id -> true), and the flags they opened for
## later acts (e.g. "board_lift" -> true).
var claimed: Dictionary = {}
var flags: Dictionary = {}
## Hub gates that are open (map ids). Gates no map opens are open from the start; reaching a map's exit
## opens its `unlocks` (clear_map).
var open_gates: Array[String] = []
## Gates opened since the party last stood in the hub (not saved: the hub announces them on arrival).
var just_opened: Array[String] = []
## Quest steps done on each map (CampaignMap.steps): map id -> {"quest": [step ids]}. They outlast dying and
## trips to the hub; taking the map's exit clears them (clear_map), so a replay starts over.
var map_quests: Dictionary = {}
## What has been seen of each map: map id -> {"rows": hash of the map's rows, "fog": RunState.pack_bytes of the fog's
## explored mask}. Going back to a place you know doesn't black out its map (playtest 2026-12-27).
var explored: Dictionary = {}
## While the party is in a side place: the level they stepped off, {"map", "cell" ([x, y] of the door), "dead", "broken",
## "cleared"} (the level's checkpoint), so they come back to the same spot and nobody there has got up again.
var away: Dictionary = {}
## The side door just come back through, for the level about to load (not saved: loading a save starts at the map's start).
var back_at := Vector2i(-1, -1)
## How long each map has taken so far: map id -> seconds of somebody actually playing (CampaignClock).
var times: Dictionary = {}
## Times the party has come back to a hub: each trip refills the hub shops' shelves.
var trips := 0
## The shelf as the party left it: {"key" (hub and trip), "restocks", "sold" (places on the shelf)}.
var shop: Dictionary = {}
## Automated runs (bots, smoke tests) play a campaign without ever writing the save.
var persist := true


## A fresh campaign on `org` rules (the run is never saved on its own).
static func create(p_seed: int, org: OrgDefinition) -> CampaignState:
	var c := CampaignState.new()
	c.run = RunState.create(p_seed, org)
	c.run.persist = false
	c.run.campaign = true
	c.run.default_bailouts = 0
	c.run.season_floors = 999
	c.ensure_gates()
	return c


## Opens the campaign for play: the saved one unless `fresh`, else a new one on its first map (seed and
## rules org given). Sets `current`. `persist` false never writes the save (automated runs).
static func begin(p_seed: int, fresh: bool, p_persist: bool) -> CampaignState:
	var c: CampaignState = null if fresh else load_from()
	if c == null:
		c = create(p_seed, GameContent.org(RULES_ORG))
		var first := map(c.map_id)
		c.run.begin_floor(first.depth if first else 1)
	c.ensure_gates()
	c.persist = p_persist
	current = c
	return c


## The checkpoint cell on `p_map` (a Pod there was the last one used), or (-1, -1).
func pod_cell(p_map: StringName) -> Vector2i:
	if pod.is_empty() or StringName(str(pod.map)) != p_map:
		return Vector2i(-1, -1)
	var c: Array = pod.cell
	return Vector2i(int(c[0]), int(c[1]))


## Where the party stands when `p_map` loads: the side door they came back through, else the last Pod used, else (-1, -1).
func wake_cell(p_map: StringName) -> Vector2i:
	var door := back_at
	back_at = Vector2i(-1, -1)
	return door if door.x >= 0 else pod_cell(p_map)


## A Pod was used: it becomes the checkpoint (and joins the network).
func activate_pod(p_map: StringName, cell: Vector2i) -> void:
	pod = {"map": String(p_map), "cell": [cell.x, cell.y]}
	var key := "%s:%d,%d" % [p_map, cell.x, cell.y]
	if not pods.has(key):
		pods.append(key)


## Leaves for another map: what was cleared here comes back next time (CAMPAIGN.md "Cleared areas stay
## mostly cleared; packs come back when you leave the map and return").
## Going through a gate starts the map at its start: a Pod on another map stops being where you wake (the
## hub's own Pod stays, so a trip home wakes there).
func travel(to_map: StringName) -> void:
	if is_hub(to_map) and not is_hub(map_id):
		trips += 1
	if not pod.is_empty() and StringName(str(pod.map)) != to_map and not is_hub(StringName(str(pod.map))):
		pod = {}
	map_id = to_map
	ensure_gates()
	run.begin_floor(_depth_of(to_map))
	back_at = Vector2i(-1, -1)
	if str(away.get("map", "")) == String(to_map):
		# Back from a side place: the level is as they left it, and they're at its door.
		for key: String in LEFT_AS_IS:
			run.checkpoint[key] = away.get(key, run.checkpoint[key])
		var c: Array = away.get("cell", [-1, -1])
		back_at = Vector2i(int(c[0]), int(c[1]))
	away = {}


## What a level keeps of itself while the party is in one of its side places (RunState.checkpoint).
const LEFT_AS_IS: Array[String] = ["dead", "broken", "cleared"]


## Through a level's door at `cell` into a side place.
func enter_side(to_map: StringName, cell: Vector2i) -> void:
	var left := {"map": String(map_id), "cell": [cell.x, cell.y]}
	for key in LEFT_AS_IS:
		left[key] = run.checkpoint[key]
	travel(to_map)
	away = left


static func is_side(p_map: StringName) -> bool:
	var m := map(p_map)
	return m != null and m.is_side()


## The level a side place is off (any other map is its own).
static func main_of(p_map: StringName) -> StringName:
	var m := map(p_map)
	return m.side_of if m and m.is_side() else p_map


## The party leaves a side place. It counts as done once its quest is (`finished`), and keeps its steps either way: what
## was given there is given once.
func leave_side(p_map: StringName, finished: bool) -> void:
	if finished:
		flags["cleared:%s" % p_map] = true


## The depth a map plays at (CampaignMap.depth): loot, the finisher lock and promotions read it off the run.
static func _depth_of(p_map: StringName) -> int:
	var m := map(p_map)
	return m.depth if m else 1


## A campaign map by id (null if there is none).
static func map(p_id: StringName) -> CampaignMap:
	var path := "res://data/campaign/%s.tres" % p_id
	return load(path) as CampaignMap if ResourceLoader.exists(path) else null


static func is_hub(p_map: StringName) -> bool:
	return HUBS.has(p_map)


## A hub's gates, in order (map ids).
static func hub_gates(hub_id: StringName = HUB) -> Array[StringName]:
	var hub := map(hub_id)
	return hub.gates if hub else ([] as Array[StringName])


## The hub a map hangs off: the one with a gate to it, else the last one reached.
func home_of(p_map: StringName) -> StringName:
	p_map = main_of(p_map)
	for h in HUBS:
		if hub_gates(h).has(p_map) and not is_hub(p_map):
			return h
	for i in range(HUBS.size() - 1, -1, -1):
		if flags.has("seen:%s" % HUBS[i]):
			return HUBS[i]
	return HUB


## The map whose exit opens gate `p_id` ("" for the first gate, or none).
static func opener_of(p_id: StringName) -> StringName:
	for h in HUBS:
		for g in hub_gates(h):
			var m := map(g)
			if m and m.unlocks.has(p_id):
				return g
	return &""


## The map's step record, for QuestTracker to read and write in place.
func map_quest(p_map: StringName) -> Dictionary:
	if not map_quests.get(String(p_map), null) is Dictionary:
		map_quests[String(p_map)] = {}
	return map_quests[String(p_map)]


## Remembers how much of `m` has been explored (VisionGrid.explored_mask).
func remember_explored(m: CampaignMap, mask: PackedByteArray) -> void:
	explored[String(m.id)] = {"rows": hash(m.source_rows()), "fog": RunState.pack_bytes(mask)}


## What was explored of `m` before; empty if it's new, or has been redrawn since.
func explored_on(m: CampaignMap) -> PackedByteArray:
	var seen: Variant = explored.get(String(m.id))
	if not seen is Dictionary or int(seen.get("rows", 0)) != hash(m.source_rows()) or not seen.get("fog") is Dictionary:
		return PackedByteArray()
	return RunState.unpack_bytes(seen.fog)


## Opens the starting gates (those no map's exit opens) of the first hub and of each hub reached, and for an
## old save every gate map it already reached, or whose opener it cleared before this build had the gate.
func ensure_gates() -> void:
	for h in HUBS:
		var here := h == HUB or map_id == h or flags.has("seen:%s" % h)
		for g in hub_gates(h):
			var opener := opener_of(g)
			var earned := flags.has("seen:%s" % g) or map_id == g or flags.has("cleared:%s" % opener)
			if ((here and opener == &"") or earned) and not open_gates.has(String(g)):
				open_gates.append(String(g))


## Somebody of a map's `folk` is there from the flag they `need` `until` the one that sends them elsewhere.
func is_about(who: Dictionary) -> bool:
	var needs := str(who.get("needs", ""))
	return (needs == "" or flags.has(needs)) and not flags.has(str(who.get("until", "")))


func is_gate_open(p_id: StringName) -> bool:
	return open_gates.has(String(p_id))


## The party reached `p_map`'s exit: its `unlocks` open. Returns the gates opened just now.
func clear_map(p_map: StringName) -> Array[String]:
	var out: Array[String] = []
	flags["cleared:%s" % p_map] = true
	map_quests.erase(String(p_map))
	var m := map(p_map)
	if m == null:
		return out
	for g in m.unlocks:
		if not open_gates.has(String(g)):
			open_gates.append(String(g))
			out.append(String(g))
	just_opened.append_array(out)
	return out


## Whether a death on `p_map` sends the party home to its hub (home_of): any death once the camp has been reached
## (Matt, 2026-12-20). Before that, in the Prologue, you wake at the last Pod or the map's start.
func home_on_death(p_map: StringName) -> bool:
	return not is_hub(p_map) and flags.has("seen:%s" % HUB)


## True the first time a map is reached (then marks it seen): its intro plays once per campaign.
func first_visit(p_map: StringName) -> bool:
	var key := "seen:%s" % p_map
	if flags.has(key):
		return false
	flags[key] = true
	return true


## Whether a contestant's body, with their gear on it, is on record on some map (one that's still in the game).
func body_waiting(index: int) -> bool:
	var rec: Variant = corpses.get(str(index))
	if not rec is Dictionary or not (rec as Dictionary).get("held") is Dictionary or map(StringName(str(rec.get("map", "")))) == null:
		return false
	return not CorpseRules.is_empty(CorpseRules.held_from_dict(rec.held))


## The act a map belongs to ({} for none).
static func act_of(p_map: StringName) -> Dictionary:
	p_map = main_of(p_map)
	for act in ACTS:
		if (act.maps as Array).has(p_map) or act.get("hub", &"") == p_map:
			return act
	return {}


## "ACT 1  -  PART 2 OF 5" for the arrival title ("ACT 1  -  THE DOCTOR IN THE WOODS" for a hub, "ACT 1  -  OFF THE
## HOLLOWMERE GROUNDS" for a side place).
static func part_label(p_map: StringName) -> String:
	var act := act_of(p_map)
	if act.is_empty():
		return ""
	if is_side(p_map):
		return ("%s  -  Off %s" % [act.title, map(main_of(p_map)).display_name]).to_upper()
	var i := (act.maps as Array).find(p_map)
	var tail := str(act.name) if i < 0 else "Part %d of %d" % [i + 1, (act.maps as Array).size()]
	return ("%s  -  %s" % [act.title, tail]).to_upper()


## The place the story goes next: the first map not cleared after the furthest one that is (&"" = that's all there is so
## far). A level added to the game behind the party is there to go back to, and the story doesn't wait for it.
func next_place() -> StringName:
	return next_in(_acts_in_order(), flags)


static func _acts_in_order() -> Array[StringName]:
	var out: Array[StringName] = []
	for act in ACTS:
		out.append_array(act.maps)
	return out


static func next_in(order: Array[StringName], p_flags: Dictionary) -> StringName:
	var at := 0
	for i in order.size():
		if p_flags.has("cleared:%s" % order[i]):
			at = i + 1
	if p_flags.has("seen:%s" % HUB):
		at = maxi(at, (ACTS[0].maps as Array).size())
	return order[at] if at < order.size() else &""


## Which of a hub's gates leads there: the place itself, or the hub it hangs off (&"" = none of them).
func gate_towards(hub_id: StringName) -> StringName:
	var to := next_place()
	if to == &"" or not is_hub(hub_id):
		return &""
	var gates := hub_gates(hub_id)
	if gates.has(to):
		return to
	var home := home_of(to)
	return home if gates.has(home) else &""


## What the hub `p_map` has to say about the maps cleared since last time (CampaignMap.outros), told once each.
func homecoming(p_map: StringName) -> Array:
	var out: Array = []
	var m := map(p_map)
	if m == null:
		return out
	for from: String in m.outros:
		if flags.has("cleared:%s" % from) and not flags.has("told:%s" % from):
			flags["told:%s" % from] = true
			out.append_array(m.outros[from])
	return out


## Pays out the season secrets not yet claimed (`found`: Profile.secrets): marks them claimed and sets
## their flags. Returns the secrets just claimed (the caller pays gold, XP and keepsakes).
func claim_secrets(found: Dictionary) -> Array[Dictionary]:
	var out := ContinuitySecrets.unclaimed(found, claimed)
	for s in out:
		claimed[str(s.id)] = true
		flags[str(s.opens)] = true
	return out


## Every map in the order the story meets them: the road from FIRST_MAP to the hub, the hub, then its gate
## maps in the order they open (a gate that is a hub itself brings its own).
static func story_order() -> Array[StringName]:
	var out: Array[StringName] = []
	var at := FIRST_MAP
	while at != &"" and not out.has(at):
		out.append(at)
		var m := map(at)
		at = m.next_map if m and at != HUB else &""
	var opened: Array[StringName] = []
	for g in hub_gates():
		if opener_of(g) == &"":
			opened.append(g)
	while not opened.is_empty():
		var g: StringName = opened.pop_front()
		if out.has(g):
			continue
		out.append(g)
		opened.append_array(map(g).unlocks)
		if is_hub(g):
			opened.append_array(hub_gates(g).filter(func(x: StringName) -> bool: return opener_of(x) == &""))
	# A side place comes right after the level it's off.
	var all: Array[StringName] = []
	for id in out:
		all.append(id)
		var m := map(id)
		if m:
			all.append_array(m.sides)
	return all


## The story so far, for the pause menu's Journal: a row per map reached, {id, title, text, here, cleared}.
func journal() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in story_order():
		var m := map(id)
		if m == null or not (id == map_id or flags.has("seen:%s" % id)):
			continue
		var cleared := flags.has("cleared:%s" % id)
		out.append({"id": id, "act": str(act_of(id).get("title", "")), "title": m.display_name, "here": id == map_id, "cleared": cleared, "side": m.is_side(), "time": float(times.get(String(id), 0.0)),
			"text": m.journal_done if cleared and m.journal_done != "" else m.journal})
	return out


## How deep the party has got: the deepest map cleared, for what a hub's shop stocks and charges.
func progress_depth() -> int:
	var best := _depth_of(map_id)
	for flag: String in flags:
		if flag.begins_with("cleared:"):
			best = maxi(best, _depth_of(StringName(flag.trim_prefix("cleared:"))))
	return best


## This trip's shelf record for the hub the party stands in (`shop`), fresh after every trip.
func shelf() -> Dictionary:
	var key := "%s:%d" % [map_id, trips]
	if str(shop.get("key", "")) != key or not shop.get("sold") is Array:
		shop = {"key": key, "restocks": 0, "sold": []}
	return shop


func to_dict() -> Dictionary:
	return {"version": VERSION, "map": String(map_id), "pod": pod, "pods": pods, "quests": quests, "claimed": claimed, "flags": flags, "corpses": corpses, "gates": open_gates, "map_quests": map_quests, "explored": explored, "trips": trips, "shop": shop, "away": away, "times": times,
		"run": run.to_dict()}


## Brings an older save up to VERSION, or returns {} for one this build can't read (a newer one).
## When the format changes: bump VERSION and add a step here, so players keep their campaign.
static func migrate(d: Dictionary) -> Dictionary:
	var version := int(d.get("version", 0))
	if version < 1 or version > VERSION:
		return {}
	if version < 2:
		# Version 2 added hub gates: from_dict opens the first gate and every gate map already reached.
		d = d.duplicate()
		d["gates"] = []
		d["version"] = 2
	return d


static func from_dict(data: Dictionary) -> CampaignState:
	var d := migrate(data)
	if d.is_empty() or not d.get("run") is Dictionary:
		return null
	var c := CampaignState.new()
	c.run = RunState.from_dict(d.run)
	if c.run == null:
		return null
	c.run.persist = false
	c.run.campaign = true
	c.map_id = StringName(str(d.get("map", FIRST_MAP)))
	if map(c.map_id) == null:
		# A level this build no longer has: the party wakes at the camp, gates and all.
		c.map_id = HUB
		c.run.begin_floor(_depth_of(HUB))
	# Saves from before 2026-12-21 kept every map at depth 1.
	c.run.depth = _depth_of(c.map_id)
	c.pod = d.get("pod", {}) if d.get("pod", {}) is Dictionary else {}
	c.quests = d.get("quests", {}) if d.get("quests", {}) is Dictionary else {}
	c.claimed = d.get("claimed", {}) if d.get("claimed", {}) is Dictionary else {}
	c.trips = maxi(0, int(d.get("trips", 0)))
	c.shop = d.get("shop", {}) if d.get("shop", {}) is Dictionary else {}
	c.flags = d.get("flags", {}) if d.get("flags", {}) is Dictionary else {}
	c.map_quests = d.get("map_quests", {}) if d.get("map_quests", {}) is Dictionary else {}
	c.explored = d.get("explored", {}) if d.get("explored", {}) is Dictionary else {}
	c.away = d.get("away", {}) if d.get("away", {}) is Dictionary and is_side(c.map_id) else {}
	c.times = d.get("times", {}) if d.get("times", {}) is Dictionary else {}
	c.corpses = d.get("corpses", {}) if d.get("corpses", {}) is Dictionary else {}
	c.pods.assign(Array(d.get("pods", [])).map(func(v: Variant) -> String: return str(v)))
	c.open_gates.assign(Array(d.get("gates", []) if d.get("gates", []) is Array else []).map(func(v: Variant) -> String: return str(v)))
	c.ensure_gates()
	return c


func save(path: String = "") -> bool:
	return SaveFile.write_json(path if path != "" else save_path, to_dict())


static func has_save(path: String = "") -> bool:
	return SaveFile.exists(path if path != "" else save_path)


static func load_from(path: String = "") -> CampaignState:
	var p := path if path != "" else save_path
	if not SaveFile.exists(p):
		return null
	var parsed: Variant = SaveFile.read_json(p)
	var state: CampaignState = from_dict(parsed) if parsed is Dictionary else null
	if state == null:
		SaveFile.quarantine(p)
	return state


static func delete_save(path: String = "") -> void:
	var p := path if path != "" else save_path
	SaveFile.remove(p)
