class_name ContinuitySecrets
extends RefCounted
## Continuity secrets (docs/STORY_ARC_PLAN.md Part 3): things for the campaign hidden in specific seasons
## and reruns, so the roguelike feeds the RPG without being required. Each secret lives on exactly one
## airing (show, season and rerun level); on that airing it lies on one floor, in the vault if the floor
## has one. Picking it up files it on the Profile for good (like the Vat parts). The System AI left them:
## it is building its case against the Board. In the campaign, the next Continuity Pod you use reads
## them and pays out (CampaignState.claimed): gold, XP, a keepsake, and a flag later acts read.
## Pure: placement is hashed from the floor seed (no RNG stream is touched).

## `rerun` is the exact rerun level the secret airs on (0 = the first airing). `opens` is the campaign
## flag it sets (CampaignState.flags); `reward` pays at the next Pod.
const ALL: Array[Dictionary] = [
	{"id": "hollowmere_survey", "org": "gravemark", "season": 1, "rerun": 1, "title": "Hollowmere Survey Map",
		"text": "A surveyor's map of the Hollowmere estate, dated before the house was built. Someone has drawn the Dungeon on it in pencil, then a second, bigger Dungeon around the first. The second one has no edge.",
		"campaign": "The survey shows a dry culvert under the Grounds' east wall, and the Pods can use it as a way through now.",
		"opens": "grounds_culvert", "reward": {"gold": 120, "xp": 40, "rarity": 2}},
	{"id": "board_code", "org": "velocorp", "season": 2, "rerun": 1, "title": "Board Access Code",
		"text": "A sticky note, taped under a chair: BOARD LIFT - 0-0-0-1. The handwriting is a printer's. Printers do not have hands. It was left here on purpose, by someone who has no purpose but filing.",
		"campaign": "The Board's tower has a lift, and you've got the code for it. The tower isn't on any map yet, but it will be.",
		"opens": "board_lift", "reward": {"gold": 150, "xp": 60, "rarity": 3}},
	{"id": "charter_entry", "org": "gravemark", "season": 2, "rerun": 0, "title": "Catalogue Entry No. 1",
		"text": "A loose page from the Curator's catalogue: 'Item 1: the Dungeon's founding charter, copy, misfiled.' Under it, in a different hand: 'Original whereabouts: ask the Board. They will lie.'",
		"campaign": "So the charter does exist, and somebody has moved it. I've put that down as the first piece of evidence against the Board.",
		"opens": "charter_clue", "reward": {"gold": 150, "xp": 60, "rarity": 3}},
	{"id": "expired_permit", "org": "bureau", "season": 1, "rerun": 1, "title": "Form 0: Dungeon Permit (Expired)",
		"text": "The Dungeon's operating permit, stamped TEMPORARY, expired eleven years ago. Renewal box: blank. Inspector's note: 'Do not renew. It has started renewing itself.'",
		"campaign": "This proves that the Dungeon has never had a permit. I've started a second ledger to keep it in.",
		"opens": "expired_permit", "reward": {"gold": 200, "xp": 80, "rarity": 3}},
]


static func count() -> int:
	return ALL.size()


static func def(id: String) -> Dictionary:
	for s in ALL:
		if str(s.id) == id:
			return s
	return {}


## The secret hidden on this airing (show, season, rerun), or {} if none.
static func for_airing(org: StringName, story_season: int, rerun: int) -> Dictionary:
	for s in ALL:
		if StringName(str(s.org)) == org and int(s.season) == story_season and int(s.rerun) == maxi(0, rerun):
			return s
	return {}


## Where to look: "Velocorp, Season 2 (Rerun 1)" (needs the show's display name).
static func airing_label(s: Dictionary, show_name: String) -> String:
	var label := "%s, Season %d" % [show_name, int(s.season)]
	if int(s.rerun) > 0:
		label += " (Rerun %d)" % int(s.rerun)
	return label


## The floor of a season (2..season_floors, never the first) that hides its secret.
static func floor_for(run_seed: int, season_floors: int) -> int:
	if season_floors <= 1:
		return 1
	return 2 + absi(hash([run_seed, "continuity_secret"])) % (season_floors - 1)


## A free, reachable cell for it: the vault (hidden behind its lock or cracked wall) if the floor has
## one, else a combat room (VaskParts.pick_cell). (-1, -1) if none.
static func pick_cell(plan: FloorPlan, avoid: Array = []) -> Vector2i:
	var layout := plan.layout()
	var taken := {plan.start_cell: true, plan.stairs_cell: true, plan.terminal_cell: true, plan.guild_cell: true,
		plan.story_cell: true, plan.npc_cell: true}
	for c: Variant in avoid:
		taken[c] = true
	for p: Dictionary in plan.props:
		taken[p.cell] = true
	for f: Dictionary in plan.furniture:
		taken[f.cell] = true
	for c: Variant in plan.quest_cells.values():
		taken[c] = true
	for i in plan.rooms.size():
		if str(plan.rooms[i].role) != "vault":
			continue
		var rect: Rect2i = plan.rooms[i].rect
		for y in range(rect.position.y + 1, rect.end.y - 1):
			for x in range(rect.position.x + 1, rect.end.x - 1):
				var c := Vector2i(x, y)
				if not taken.has(c) and layout.is_walkable(c) and layout.is_passable(c) and not layout.door_cells.has(c):
					return c
	var fallback := VaskParts.pick_cell(plan)
	return fallback if not taken.has(fallback) else Vector2i(-1, -1)


## Secrets found in seasons (`found`: Profile.secrets) that the campaign hasn't paid out yet (`claimed`:
## CampaignState.claimed), in table order.
static func unclaimed(found: Dictionary, claimed: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in ALL:
		if found.has(str(s.id)) and not claimed.has(str(s.id)):
			out.append(s)
	return out


## Problems with the table (empty = fine): unique ids, one secret per airing, every field present.
static func validate(story_seasons: Dictionary = {}) -> PackedStringArray:
	var errors := PackedStringArray()
	var ids := {}
	var airings := {}
	for s in ALL:
		var id := str(s.get("id", ""))
		if id == "" or ids.has(id):
			errors.append("ContinuitySecrets: missing or duplicate id '%s'" % id)
		ids[id] = true
		for key in ["org", "title", "text", "campaign", "opens"]:
			if str(s.get(key, "")) == "":
				errors.append("ContinuitySecrets %s: needs %s" % [id, key])
		var airing := "%s:%d:%d" % [s.get("org", ""), int(s.get("season", 0)), int(s.get("rerun", -1))]
		if airings.has(airing):
			errors.append("ContinuitySecrets %s: airing %s already hides a secret" % [id, airing])
		airings[airing] = true
		if int(s.get("season", 0)) < 1 or int(s.get("rerun", -1)) < 0:
			errors.append("ContinuitySecrets %s: season must be 1+ and rerun 0+" % id)
		var org := str(s.get("org", ""))
		if story_seasons.has(org) and int(s.get("season", 0)) > int(story_seasons[org]):
			errors.append("ContinuitySecrets %s: %s has no season %d" % [id, org, int(s.season)])
		var reward: Dictionary = s.get("reward", {})
		if int(reward.get("gold", 0)) <= 0 and int(reward.get("xp", 0)) <= 0:
			errors.append("ContinuitySecrets %s: needs a reward" % id)
	return errors
