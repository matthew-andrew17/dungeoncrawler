class_name CampaignQuests
extends RefCounted
## Campaign quest tickets, v0 (docs/CAMPAIGN.md "towns"; GAME_DESIGN §8 QuestDefinition): data in
## data/campaign/quests.json, issued by a quest-giver (CampaignNpc) as System AI tickets. Every ticket is about one
## map, and belongs to it (playtest 2026-12-27: "dangling quests from regions I had gone past"): talking to its giver
## raises it, and so does setting foot on its map; the map's exit and its boss's gates wait for it; and it closes and
## pays for itself on the spot when the last kill lands. Nothing has to be carried back, so nothing is left behind.
## The giver still has their `done` lines for whoever drops by. Progress lives in CampaignState.quests:
## id -> {"state": "active" | "done", "count": n, "told": true once the giver has heard}. Pure: no scene or autoload
## access.

const PATH := "res://data/campaign/quests.json"
const STATES: Array[String] = ["", "active", "done"]

static var _defs: Dictionary = {}


## Every ticket by id (in file order: Dictionary keeps insertion order).
static func all(path: String = PATH) -> Dictionary:
	if path == PATH and not _defs.is_empty():
		return _defs
	var out := {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if parsed is Dictionary:
		for q: Variant in (parsed as Dictionary).get("quests", []):
			if q is Dictionary and str(q.get("id", "")) != "":
				out[str(q.id)] = q
	if path == PATH:
		_defs = out
	return out


static func def(id: String) -> Dictionary:
	return all().get(id, {})


static func state(c: CampaignState, id: String) -> String:
	return str((c.quests.get(id, {}) as Dictionary).get("state", ""))


static func count(c: CampaignState, id: String) -> int:
	return int((c.quests.get(id, {}) as Dictionary).get("count", 0))


## The map a ticket's work is on ("" = anywhere).
static func map_of(id: String) -> String:
	return str((def(id).get("goal", {}) as Dictionary).get("map", ""))


## The ticket a giver has something to say about: one just closed that they haven't heard about, else one they
## can raise (its map's road is open and still ahead), else the first still being worked on. "" = out of work.
static func offer_for(c: CampaignState, giver: String) -> String:
	var fresh := ""
	var working := ""
	for id: String in all():
		if str(all()[id].get("giver", "")) != giver:
			continue
		match state(c, id):
			"done":
				if not told(c, id):
					return id
			"active":
				working = id if working == "" else working
			"":
				if fresh == "" and _is_due(c, map_of(id)):
					fresh = id
	return fresh if fresh != "" else working


static func _is_due(c: CampaignState, map_id: String) -> bool:
	return map_id == "" or String(c.map_id) == map_id or (c.is_gate_open(StringName(map_id)) and not c.flags.has("cleared:%s" % map_id))


## The giver has heard that the ticket is closed.
static func told(c: CampaignState, id: String) -> bool:
	return bool((c.quests.get(id, {}) as Dictionary).get("told", false))


static func tell(c: CampaignState, id: String) -> void:
	if state(c, id) == "done":
		c.quests[id]["told"] = true


static func accept(c: CampaignState, id: String) -> bool:
	if def(id).is_empty() or state(c, id) != "":
		return false
	c.quests[id] = {"state": "active", "count": 0}
	return true


## Raises every ticket for a map the party has just walked onto, unless they have finished with the place.
## Returns the new ones.
static func raise_for(c: CampaignState, map_id: StringName) -> Array[String]:
	var out: Array[String] = []
	if c.flags.has("cleared:%s" % map_id):
		return out
	for id: String in all():
		if map_of(id) == String(map_id) and accept(c, id):
			out.append(id)
	return out


## The tickets still open on a map: its exit waits for them. `before_boss` leaves out the ones about a boss, which
## can't hold that boss's own gates shut.
static func open_on(c: CampaignState, map_id: StringName, before_boss: bool = false) -> Array[String]:
	var out: Array[String] = []
	for id: String in all():
		if state(c, id) == "active" and map_of(id) == String(map_id) and not (before_boss and is_boss(id)):
			out.append(id)
	return out


## The ticket is for a boss.
static func is_boss(id: String) -> bool:
	var enemy := load("res://data/enemies/%s.tres" % str((def(id).get("goal", {}) as Dictionary).get("kill", ""))) as EnemyDefinition
	return enemy != null and enemy.behavior == &"boss"


## A kill of `enemy_id` on `map_id`: advances matching active tickets. Returns the ids it closed (pay reward_of).
static func record_kill(c: CampaignState, map_id: StringName, enemy_id: StringName) -> Array[String]:
	var closed: Array[String] = []
	for id: String in c.quests:
		if state(c, id) != "active":
			continue
		var goal: Dictionary = def(id).get("goal", {})
		if str(goal.get("kill", "")) != String(enemy_id):
			continue
		if str(goal.get("map", "")) != "" and str(goal.map) != String(map_id):
			continue
		var n := count(c, id) + 1
		c.quests[id].count = n
		if n >= int(goal.get("count", 1)):
			c.quests[id].state = "done"
			closed.append(id)
	return closed


## What a ticket pays: {gold, xp}.
static func reward_of(id: String) -> Dictionary:
	return def(id).get("reward", {})


## Tickets an older save left hanging: finished but never handed in ("ready"), or open on a map already left
## behind. They close now, and the caller pays them.
static func settle(c: CampaignState) -> Array[String]:
	var out: Array[String] = []
	for id: String in c.quests:
		var s := state(c, id)
		if s == "ready" or (s == "active" and c.flags.has("cleared:%s" % map_of(id))):
			c.quests[id].state = "done"
			out.append(id)
	return out


## The open tickets for the HUD: [{title, text, progress, state}].
static func rows(c: CampaignState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in all():
		var s := state(c, id)
		if s == "" or s == "done":
			continue
		var q: Dictionary = all()[id]
		var goal: Dictionary = q.get("goal", {})
		out.append({"id": id, "title": str(q.get("title", id)), "text": str(q.get("text", "")), "state": s,
			"progress": "%d/%d" % [mini(count(c, id), int(goal.get("count", 1))), int(goal.get("count", 1))]})
	return out


## Problems with the quest file (empty = fine).
static func validate(path: String = PATH) -> PackedStringArray:
	var errors := PackedStringArray()
	var defs := all(path)
	if defs.is_empty():
		errors.append("no quests in %s" % path)
	for id: String in defs:
		var q: Dictionary = defs[id]
		for key: String in ["giver", "title", "text", "goal", "reward", "offer", "done"]:
			if not q.has(key):
				errors.append("quest %s: missing %s" % [id, key])
		var goal: Dictionary = q.get("goal", {})
		if str(goal.get("kill", "")) == "" or int(goal.get("count", 0)) < 1:
			errors.append("quest %s: goal needs a kill and a count >= 1" % id)
		elif not ResourceLoader.exists("res://data/enemies/%s.tres" % goal.kill):
			errors.append("quest %s: unknown enemy %s" % [id, goal.kill])
		if str(goal.get("map", "")) == "":
			errors.append("quest %s: every ticket belongs to a map" % id)
		elif not ResourceLoader.exists("res://data/campaign/%s.tres" % goal.map):
			errors.append("quest %s: unknown map %s" % [id, goal.map])
		for key: String in ["offer", "waiting", "done"]:
			for line: Variant in q.get(key, []):
				if not line is Dictionary or str(line.get("text", "")).length() > 200 or str(line.get("speaker", "")) == "":
					errors.append("quest %s: bad %s line" % [id, key])
	return errors
