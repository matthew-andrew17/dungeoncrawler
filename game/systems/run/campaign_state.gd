class_name CampaignState
extends RefCounted
## The campaign save (docs/CAMPAIGN.md section 5, step C4): a separate mode beside the roguelike seasons,
## with its own file (user://campaign.json) that never touches the season save. One persistent character
## travels hand-built maps (CampaignMap), checkpoints at Continuity Pods and recovers its corpse on death
## (CorpseRules). Inside it is a RunState that is never persisted on its own: the floor code reads the
## character records and the checkpoint from it as it does for a season. Pure: no scene or autoload access.

const VERSION := 1
const SAVE_PATH := "user://campaign.json"
## Where a new campaign begins: the Prologue, in Dr. Vask's Vat behind the Tavern (then the service shaft
## up through the Sewers to the camp).
const FIRST_MAP := &"vat_room"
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
	return c


## Opens the campaign for play: the saved one unless `fresh`, else a new one on its first map (seed and
## rules org given). Sets `current`. `persist` false never writes the save (automated runs).
static func begin(p_seed: int, fresh: bool, p_persist: bool) -> CampaignState:
	var c: CampaignState = null if fresh else load_from()
	if c == null:
		c = create(p_seed, GameContent.org(RULES_ORG))
		var first := load("res://data/campaign/%s.tres" % c.map_id) as CampaignMap
		c.run.begin_floor(first.depth if first else 1)
	c.persist = p_persist
	current = c
	return c


## The checkpoint cell on `p_map` (a Pod there was the last one used), or (-1, -1).
func pod_cell(p_map: StringName) -> Vector2i:
	if pod.is_empty() or StringName(str(pod.map)) != p_map:
		return Vector2i(-1, -1)
	var c: Array = pod.cell
	return Vector2i(int(c[0]), int(c[1]))


## A Pod was used: it becomes the checkpoint (and joins the network).
func activate_pod(p_map: StringName, cell: Vector2i) -> void:
	pod = {"map": String(p_map), "cell": [cell.x, cell.y]}
	var key := "%s:%d,%d" % [p_map, cell.x, cell.y]
	if not pods.has(key):
		pods.append(key)


## Leaves for another map: what was cleared here comes back next time (CAMPAIGN.md "Cleared areas stay
## mostly cleared; packs come back when you leave the map and return").
func travel(to_map: StringName) -> void:
	map_id = to_map
	run.begin_floor(run.depth)


## True the first time a map is reached (then marks it seen): its intro plays once per campaign.
func first_visit(p_map: StringName) -> bool:
	var key := "seen:%s" % p_map
	if flags.has(key):
		return false
	flags[key] = true
	return true


## Pays out the season secrets not yet claimed (`found`: Profile.secrets): marks them claimed and sets
## their flags. Returns the secrets just claimed (the caller pays gold, XP and keepsakes).
func claim_secrets(found: Dictionary) -> Array[Dictionary]:
	var out := ContinuitySecrets.unclaimed(found, claimed)
	for s in out:
		claimed[str(s.id)] = true
		flags[str(s.opens)] = true
	return out


func to_dict() -> Dictionary:
	return {"version": VERSION, "map": String(map_id), "pod": pod, "pods": pods, "quests": quests, "claimed": claimed, "flags": flags, "corpses": corpses,
		"run": run.to_dict()}


## Brings an older save up to VERSION, or returns {} for one this build can't read (a newer one).
## When the format changes: bump VERSION and add a step here, so players keep their campaign.
static func migrate(d: Dictionary) -> Dictionary:
	var version := int(d.get("version", 0))
	if version < 1 or version > VERSION:
		return {}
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
	c.pod = d.get("pod", {}) if d.get("pod", {}) is Dictionary else {}
	c.quests = d.get("quests", {}) if d.get("quests", {}) is Dictionary else {}
	c.claimed = d.get("claimed", {}) if d.get("claimed", {}) is Dictionary else {}
	c.flags = d.get("flags", {}) if d.get("flags", {}) is Dictionary else {}
	c.corpses = d.get("corpses", {}) if d.get("corpses", {}) is Dictionary else {}
	c.pods.assign(Array(d.get("pods", [])).map(func(v: Variant) -> String: return str(v)))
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
