extends RefCounted
## Holds what the automated runs met (`[met]` lines, ContentLog) against everything in `data/`. Content nobody met fails
## `dev.gd -- rollcall`: a new enemy, attack, weapon, quest step or place needs a run that reaches it. Pure logic. No class_name: dev.gd loads it on a fresh clone.

const TOUR := preload("res://systems/progress/tour_plan.gd")
const REPORT := preload("res://systems/progress/tour_report.gd")
## {"known": {kind: [ids]}, "gaps": {kind: [ids]}}, written by `rollcall --write`. Known: some run has met it. When a later
## one doesn't (a bot took another way), that is only worth a line: failing would punish whoever tipped it. Gaps: what no run
## met when the roll call was introduced; they may only get fewer (`test_tour`).
const BOOK := "res://tests/roll_call.json"
const KINDS: Array[String] = ["places", "enemies", "skills", "weapons", "steps"]
## These only count in a real place, not when a scenario stands them in front of the contestant.
const MET_IN_PLAY: Array[String] = ["enemies", "steps", "places"]


## kind -> {id: true}: everything there is to meet.
static func expected() -> Dictionary:
	var out := {}
	for kind in KINDS:
		out[kind] = {}
	for file in DirAccess.get_files_at("res://data/enemies"):
		if file.ends_with(".tres"):
			out.enemies[file.get_basename()] = true
	for id: StringName in GameContent.skills():
		out.skills[String(id)] = true
	for base: ItemBaseDefinition in GameContent.item_bases().values():
		if base.slot == &"weapon":
			out.weapons[String(base.id)] = true
	for stop in TOUR.stops():
		out.places[str(stop.name)] = true
		for step: String in stop.steps:
			out.steps["%s: %s" % [stop.name, step]] = true
	return out


## The same shape, from the output of any number of runs. The tour stamps its stop's name on each row ("stop").
static func met(output: String) -> Dictionary:
	var out := {}
	for kind in KINDS:
		out[kind] = {}
	for row in REPORT.rows(output, "[met] "):
		var staged := bool(row.get("staged", false))
		var stop := str(row.get("stop", ""))
		for kind in KINDS:
			if staged and kind in MET_IN_PLAY:
				continue
			if kind == "places":
				if stop != "":
					out.places[stop] = true
				continue
			for id: String in row.get(kind, []):
				if kind != "steps":
					out[kind][id] = true
				elif stop != "":
					out.steps["%s: %s" % [stop, id]] = true
	return out


static func book(path: String = BOOK) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data if data is Dictionary else {}


## {"missing": new and nobody met it (fails), "stale": in the book but not in data/ (fails), "quiet": known, but not met this
## time, "new": met for the first time, "closed": gaps that were met}, each a list of "enemies: x"
static func compare(all: Dictionary, seen: Dictionary, p_book: Dictionary) -> Dictionary:
	var out := {"missing": PackedStringArray(), "stale": PackedStringArray(), "quiet": PackedStringArray(), "new": PackedStringArray(), "closed": PackedStringArray()}
	for kind in KINDS:
		var known: Array = (p_book.get("known", {}) as Dictionary).get(kind, [])
		var gaps: Array = (p_book.get("gaps", {}) as Dictionary).get(kind, [])
		var ids: Array = (all[kind] as Dictionary).keys()
		ids.sort()
		for id: String in ids:
			var is_met: bool = seen[kind].has(id)
			var said := "%s: %s" % [kind, id]
			if id in gaps:
				if is_met:
					out.closed.append(said)
			elif id in known:
				if not is_met:
					out.quiet.append(said)
			elif is_met:
				out.new.append(said)
			else:
				out.missing.append(said)
		for id: String in known + gaps:
			if not all[kind].has(id):
				out.stale.append("%s: %s" % [kind, id])
	return out


## The book brought up to date: what was met is known, gaps that were met are closed, what is gone is out. Things nobody
## met stay out of it, so they keep failing.
static func updated(all: Dictionary, seen: Dictionary, p_book: Dictionary) -> Dictionary:
	var out := {"known": {}, "gaps": {}}
	for kind in KINDS:
		var known: Array = (p_book.get("known", {}) as Dictionary).get(kind, [])
		var gaps: Array = (p_book.get("gaps", {}) as Dictionary).get(kind, [])
		out.known[kind] = []
		out.gaps[kind] = []
		var ids: Array = (all[kind] as Dictionary).keys()
		ids.sort()
		for id: String in ids:
			if seen[kind].has(id) or id in known:
				out.known[kind].append(id)
			elif id in gaps:
				out.gaps[kind].append(id)
	return out
