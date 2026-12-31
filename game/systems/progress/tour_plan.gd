extends RefCounted
## Every place the game has, read from its data: each floor of each written season of every show and each campaign map
## that isn't a hub. `dev.gd -- tour` plays them all, so a new season, floor or map is on the tour the moment its data
## exists. Pure logic. No class_name: dev.gd loads it on a fresh clone.

const SEED := 7
## Contestants take turns, so every base class sees a share of the game.
const CLASSES: Array[String] = ["fighter", "pyromancer", "hunter", "bard", "rogue", "monk"]
const MAP_DIR := "res://data/campaign"


## [{"name": "gravemark s2 floor 3" or a map id, "class", "args": the game options that play it, "steps": [quest step ids]}]
static func stops() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for org: OrgDefinition in GameContent.org_list():
		for season in range(1, StoryBook.season_count(org.id) + 1):
			var book := StoryBook.load_for(org.id, season)
			for depth in range(1, book.floors(org) + 1):
				_add(out, "%s s%d floor %d" % [org.id, season, depth],
					["--org=%s" % org.id, "--story-season=%d" % season, "--depth=%d" % depth, "--level=%d" % (depth + 1)], book.steps(depth))
	for file in DirAccess.get_files_at(MAP_DIR):
		if not file.ends_with(".tres"):
			continue
		var map := load(MAP_DIR.path_join(file)) as CampaignMap
		# A hub is a town: nothing to clear and no way out but its gates (`scenario campaign` walks them).
		if map and not map.is_hub():
			_add(out, String(map.id), ["--campaign", "--campaign-map=%s" % map.id, "--level=%d" % map.level_max], map.steps)
	return out


static func _add(out: Array[Dictionary], named: String, where: Array, steps: Array) -> void:
	var klass := CLASSES[out.size() % CLASSES.size()]
	var args := PackedStringArray(["--smoke-test", "--human=regular", "--god", "--floors=1", "--seed=%d" % SEED, "--class=" + klass, "--ranks=2", "--items=6"])
	args.append_array(PackedStringArray(where))
	out.append({"name": named, "class": klass, "args": args, "steps": steps.map(func(s: Dictionary) -> String: return str(s.id))})


## Shares the stops between machines: the `part`th of `of` (from 1). Every nth, so each gets some of the big maps.
static func share(all: Array[Dictionary], part: int, of: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in all.size():
		if i % of == part - 1:
			out.append(all[i])
	return out
