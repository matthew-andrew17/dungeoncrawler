class_name CampaignQuests
extends RefCounted
## Campaign quest tickets, v0 (docs/CAMPAIGN.md "towns"; GAME_DESIGN §8 QuestDefinition): data in
## data/campaign/quests.json, issued by a town's quest-giver (CampaignNpc) as System AI tickets. A ticket is
## accepted by talking to its giver, ticks forward on gameplay events (kills of one enemy kind on one map
## for now), and is turned in at the giver for gold and XP. Progress lives in CampaignState.quests:
## id -> {"state": "active" | "ready" | "done", "count": n}. Pure: no scene or autoload access.

const PATH := "res://data/campaign/quests.json"
const STATES: Array[String] = ["", "active", "ready", "done"]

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


## The ticket a giver has something to say about: the first of theirs that isn't done and whose
## `requires` is done. "" when they're out of work.
static func offer_for(c: CampaignState, giver: String) -> String:
	for id: String in all():
		var q: Dictionary = all()[id]
		if str(q.get("giver", "")) != giver or state(c, id) == "done":
			continue
		var needs := str(q.get("requires", ""))
		if needs == "" or state(c, needs) == "done":
			return id
	return ""


static func accept(c: CampaignState, id: String) -> bool:
	if def(id).is_empty() or state(c, id) != "":
		return false
	c.quests[id] = {"state": "active", "count": 0}
	return true


## A kill of `enemy_id` on `map_id`: advances matching active tickets. Returns the ids that just became ready.
static func record_kill(c: CampaignState, map_id: StringName, enemy_id: StringName) -> Array[String]:
	var ready: Array[String] = []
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
			c.quests[id].state = "ready"
			ready.append(id)
	return ready


## Turns in a ready ticket: returns its reward {gold, xp} (empty if it wasn't ready).
static func turn_in(c: CampaignState, id: String) -> Dictionary:
	if state(c, id) != "ready":
		return {}
	c.quests[id].state = "done"
	return def(id).get("reward", {})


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
		if str(goal.get("map", "")) != "" and not ResourceLoader.exists("res://data/campaign/%s.tres" % goal.map):
			errors.append("quest %s: unknown map %s" % [id, goal.map])
		var needs := str(q.get("requires", ""))
		if needs != "" and not defs.has(needs):
			errors.append("quest %s: requires unknown %s" % [id, needs])
		for key: String in ["offer", "waiting", "done"]:
			for line: Variant in q.get(key, []):
				if not line is Dictionary or str(line.get("text", "")).length() > 200 or str(line.get("speaker", "")) == "":
					errors.append("quest %s: bad %s line" % [id, key])
	return errors
