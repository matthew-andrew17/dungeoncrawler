extends RefCounted
## What a branch adds or changes in data/, and the runs that show it to a player: `dev.gd -- trial` has mortal,
## human-like bots play each thing where contestants meet it. Pure logic. No class_name: dev.gd loads it on a fresh clone.

const TOUR := preload("res://systems/progress/tour_plan.gd")
const FIRST_SEED := 100
## Places tried for each thing: the first and the last it turns up in, since those differ most.
const PLACES := 2
const GOWN_KINDS: Array[String] = ["enemy", "set", "map"]
## `<folder under data/>` -> what its files are.
const FOLDERS := {"enemies": "enemy", "biomes": "set", "skills": "skill", "classes": "class", "items/bases": "weapon", "campaign": "map", "campaign/maps": "map"}


## The things in `git diff --name-status` lines ("A\tgame/data/enemies/x.tres"): [{kind, id, isnew}]. A show's story file
## holds every season it has: `seasons_changed` says which.
static func things(diff: PackedStringArray) -> Array[Dictionary]:
	var out := {}
	for line in diff:
		var parts := line.split("\t", false)
		if parts.size() < 2 or parts[0].begins_with("D"):
			continue
		var path := parts[1].trim_prefix("game/")
		if not path.begins_with("data/"):
			continue
		var kind := str(FOLDERS.get(path.trim_prefix("data/").get_base_dir(), ""))
		if kind == "":
			continue
		var id := path.get_file().get_slice(".", 0)
		if kind == "map":
			id = _map_of(id)
		if kind == "weapon" and not _is_weapon(id):
			continue
		var isnew := parts[0].begins_with("A") and path.ends_with(".tres")
		if id != "" and not out.has(kind + id):
			out[kind + id] = {"kind": kind, "id": id, "isnew": isnew}
		elif isnew:
			out[kind + id].isnew = true
	var found: Array[Dictionary] = []
	found.assign(out.values())
	return found


static func seasons_changed(org: String, before: String, after: String) -> Array[Dictionary]:
	var old := {}
	var was: Variant = JSON.parse_string(before) if before.strip_edges() != "" else null
	if was is Dictionary:
		for season: Dictionary in was.seasons:
			old[int(season.season)] = season
	var out: Array[Dictionary] = []
	for season: Dictionary in (JSON.parse_string(after) as Dictionary).seasons:
		var n := int(season.season)
		if not old.has(n) or old[n] != season:
			out.append({"kind": "season", "id": "%s s%d" % [org, n], "isnew": not old.has(n)})
	return out


## The things named on the command line (`--try=groundskeeper,test_grounds`), changed or not.
static func named(ids: PackedStringArray) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in ids:
		for folder: String in FOLDERS:
			if folder != "campaign/maps" and ResourceLoader.exists("res://data/%s/%s.tres" % [folder, id]) and (FOLDERS[folder] != "weapon" or _is_weapon(id)):
				out.append({"kind": FOLDERS[folder], "id": id, "isnew": false, "asked": true})
	return out


## The runs that try one thing: [{name, place, class, seed, args, gown}]. On a campaign map a death leaves all your gear on
## the body, so what fights back there is also tried by someone who has lost everything and is walking back to it (`gown`).
static func runs(thing: Dictionary, seeds: int) -> Array[Dictionary]:
	var stops := places(thing)
	if stops.size() > PLACES and not thing.kind in ["map", "season"]:
		stops = [stops[0], stops[-1]]
	var out: Array[Dictionary] = []
	for stop: Dictionary in stops:
		for i in seeds:
			var klass := _class_for(thing, i)
			var args := PackedStringArray()
			for arg: String in stop.args:
				if arg == "--god" or arg.begins_with("--seed=") or arg.begins_with("--class="):
					continue
				args.append(arg)
			args.append_array(["--seed=%d" % (FIRST_SEED + i), "--class=" + klass])
			if thing.kind == "weapon":
				args.append("--weapon=" + str(thing.id))
			var promoted := _promotion(thing)
			if promoted != &"":
				args.append("--promote=" + promoted)
			var run := {"name": "%s, %s, seed %d" % [stop.name, klass, FIRST_SEED + i], "place": stop.name, "class": klass, "seed": FIRST_SEED + i, "args": args, "gown": false}
			out.append(run)
			if "--campaign" in args and thing.kind in GOWN_KINDS:
				var bare := args.duplicate()
				bare.append("--gown")
				out.append(run.merged({"name": str(run.name) + ", without gear", "args": bare, "gown": true}, true))
	return out


## The tour's stops where a contestant meets this.
static func places(thing: Dictionary) -> Array[Dictionary]:
	return TOUR.stops().filter(func(s: Dictionary) -> bool: return _has(s, thing))


static func _has(stop: Dictionary, thing: Dictionary) -> bool:
	var id := StringName(str(thing.id))
	match str(thing.kind):
		"map":
			return stop.name == str(id)
		"season":
			return str(stop.name).begins_with("%s floor" % id)
		"set":
			return _set_of(stop).id == id
		"enemy":
			return id in _locals(stop)
	# What a contestant carries can be tried anywhere: on the first show, or on the set it belongs to.
	var home: Array[StringName] = []
	if thing.kind == "weapon":
		home = _base(id).home_biomes
	return str(stop.name).begins_with("velocorp s1") if home.is_empty() else _set_of(stop).id in home


# --- reading ---

static func _where(stop: Dictionary) -> Dictionary:
	var out := {}
	for arg: String in stop.args:
		out[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	return out


static func _map(stop: Dictionary) -> CampaignMap:
	var at := _where(stop)
	return load("res://data/campaign/%s.tres" % at["--campaign-map"]) as CampaignMap if at.has("--campaign-map") else null


static func _set_of(stop: Dictionary) -> BiomeDefinition:
	var map := _map(stop)
	if map:
		return load("res://data/biomes/%s.tres" % map.biome) as BiomeDefinition
	var at := _where(stop)
	return StoryBook.load_for(StringName(at["--org"]), int(at["--story-season"])).biome_for(GameContent.org(StringName(at["--org"])), int(at["--depth"]))


## Who can be met there, the boss only where there is one.
static func _locals(stop: Dictionary) -> Array[StringName]:
	var home := _set_of(stop)
	if _map(stop):
		home = _map(stop).set_for(home)
	var out: Array[StringName] = []
	for def: EnemyDefinition in home.enemies.values():
		out.append(def.id)
		if def.spawns:
			out.append(def.spawns.id)
	var map := _map(stop)
	if map:
		if map.arena.has_area():
			out.append(map.boss if map.boss != &"" else home.boss.id)
	else:
		var at := _where(stop)
		if home.boss and StoryBook.load_for(StringName(at["--org"]), int(at["--story-season"])).is_boss_floor(GameContent.org(StringName(at["--org"])), int(at["--depth"])):
			out.append(home.boss.id)
	return out


static func _promotion(thing: Dictionary) -> StringName:
	var id := StringName(str(thing.id))
	if thing.kind == "class" and _class(id).is_subclass():
		return id
	return _subclass_with(id) if thing.kind == "skill" else &""


static func _class_for(thing: Dictionary, i: int) -> String:
	var fits: Array[String] = []
	var id := StringName(str(thing.id))
	var promoted := _promotion(thing)
	if promoted != &"":
		return String(_class(promoted).promotes_from)
	if thing.kind == "class":
		return String(id)
	for base: String in TOUR.CLASSES:
		var def := _class(StringName(base))
		if thing.kind == "weapon" and StringName(base) in _base(id).class_affinity:
			fits.append(base)
		elif thing.kind == "skill" and id in def.skill_pool:
			fits.append(base)
	if fits.is_empty():
		fits = TOUR.CLASSES
	return fits[i % fits.size()]


static func _class(id: StringName) -> ClassDefinition:
	return load("res://data/classes/%s.tres" % id) as ClassDefinition


static func _base(id: StringName) -> ItemBaseDefinition:
	return load("res://data/items/bases/%s.tres" % id) as ItemBaseDefinition


## The subclass whose own skill this is, or &"" for a base class's or anybody's.
static func _subclass_with(skill: StringName) -> StringName:
	for def: ClassDefinition in GameContent.classes().values():
		if def.is_subclass() and skill in def.skill_pool:
			return def.id
	return &""


static func _is_weapon(id: String) -> bool:
	var base := _base(StringName(id))
	return base != null and base.slot == &"weapon"


## maps/<id>.txt and its ground file belong to the map that reads them.
static func _map_of(file: String) -> String:
	for id in DirAccess.get_files_at(TOUR.MAP_DIR):
		if id.ends_with(".tres") and (file == id.get_basename() or file.begins_with(id.get_basename() + "_")):
			return id.get_basename()
	return ""
