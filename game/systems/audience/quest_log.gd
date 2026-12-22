class_name QuestLog
extends RefCounted
## A chapter's quest steps (StoryBook chapter `steps`) and which are done: the pure half of the floor's
## quest (QuestTracker is the scene half). On a story-led show a floor is a short quest rather than one
## page on the floor (docs/QUEST_PLAN.md): you find things, use them on things, talk to people and read
## what turns up. A step is available once every step it `requires` is done; the exit opens once every
## `main` step is done. Unit tested.
##
## Step: {id, kind (KINDS), label (the checklist line), main (default true), requires: [ids], at (where it
## is placed: AT_PLACES or a room prefab id or "near:<step id>"), item (find: what you pick up), look (how
## its object is drawn: LOOKS), verb (use: the prompt), lock (use at the vault: its doorways are locked),
## trail (footprints from the start to it), dialogue ([{speaker, text}], played when it's done)}.
## `read` is the chapter's story prop (its document); `talk` is the chapter's npc.
## Puzzles (Matt, 2026-12-20: "finding and fetching seems dull and samey"): `sequence` (2-4 `parts` in one
## room, worked with Interact in the right order; the order is hinted by `clue`; a wrong one resets them all)
## and `timed` (2-4 `parts` (plates) to step on within `time` seconds). Either can take `hazards` (0-2 moving
## hazards that sweep the room between the parts, drawn as `hazard_look`). QuestPuzzle is the pure state.

const KINDS: Array[String] = ["find", "use", "talk", "read", "sequence", "timed"]
const PUZZLE_KINDS: Array[String] = ["sequence", "timed"]
## How a moving hazard looks (MovingHazard): a swinging blade, a runaway filing cart, a floor polisher,
## a cleaver on a chain, a mower, a forklift, a rolling sludge barrel, a wrecking ball, a swinging censer,
## a log on ropes. Sets use them outside quests too (BiomeDefinition.hazard_look).
const HAZARD_LOOKS: Array[String] = ["blade", "cart", "polisher", "cleaver", "mower", "forklift", "barrel",
	"wrecking", "censer", "log", "bale"]
const AT_PLACES: Array[String] = ["start", "combat", "far", "vault"]
## How quest objects are drawn (QuestItem for find, QuestTarget for use).
const LOOKS: Array[String] = ["key", "solvent", "note", "portrait", "lock", "tomb", "gate", "lift",
	"lever", "brazier", "stamp", "valve", "plate", "reader"]
const MAX_STEPS := 6

var steps: Array[Dictionary] = []
var done := {}


static func from_steps(raw: Variant, p_done: Array = []) -> QuestLog:
	var log := QuestLog.new()
	if raw is Array:
		for s: Variant in raw:
			if s is Dictionary and str(s.get("id", "")) != "":
				log.steps.append(s)
	for id: Variant in p_done:
		if log.has(str(id)):
			log.done[str(id)] = true
	return log


func is_empty() -> bool:
	return steps.is_empty()


func has(id: String) -> bool:
	return not step(id).is_empty()


func step(id: String) -> Dictionary:
	for s in steps:
		if str(s.id) == id:
			return s
	return {}


func is_done(id: String) -> bool:
	return done.has(id)


static func is_main(s: Dictionary) -> bool:
	return bool(s.get("main", true))


## Not done yet, and everything it needs is.
func is_available(id: String) -> bool:
	if not has(id) or is_done(id):
		return false
	for r: Variant in step(id).get("requires", []):
		if not is_done(str(r)):
			return false
	return true


## Its object is in play: available, or done (a used lock stays open, a found key stays found).
func is_revealed(id: String) -> bool:
	return is_done(id) or is_available(id)


## Marks a step done if it's available; true when that changed anything.
func complete(id: String) -> bool:
	if not is_available(id):
		return false
	done[id] = true
	return true


## Every main step done: the exit may open.
func main_done() -> bool:
	for s in steps:
		if is_main(s) and not is_done(str(s.id)):
			return false
	return true


## The next main step to work on ({} when all are done): the first available one, in order.
func next_main() -> Dictionary:
	for s in steps:
		if is_main(s) and is_available(str(s.id)):
			return s
	return {}


## The checklist: [{id, label, state: &"done" / &"open" / &"locked", main}], in order.
func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in steps:
		var id := str(s.id)
		var state := &"done" if is_done(id) else (&"open" if is_available(id) else &"locked")
		out.append({"id": id, "label": str(s.get("label", id)), "state": state, "main": is_main(s)})
	return out


## Done step ids, in order (what the floor checkpoint saves).
func done_ids() -> Array[String]:
	var out: Array[String] = []
	for s in steps:
		if is_done(str(s.id)):
			out.append(str(s.id))
	return out


## Problems with a chapter's steps; `has_npc` / `has_prop`: whether the chapter has someone to talk to
## and a document to read. Speakers and line lengths are checked by StoryBook.
static func validate(raw: Variant, has_npc: bool, has_prop: bool, at: String) -> PackedStringArray:
	var errors := PackedStringArray()
	if not (raw is Array):
		errors.append("%s: steps must be a list" % at)
		return errors
	var list: Array = raw
	if list.size() > MAX_STEPS:
		errors.append("%s: %d steps; keep a floor's quest to %d" % [at, list.size(), MAX_STEPS])
	var seen := {}
	var reads := 0
	var mains := 0
	for s: Variant in list:
		if not (s is Dictionary):
			errors.append("%s: every step is an object" % at)
			continue
		var id := str(s.get("id", ""))
		var kind := str(s.get("kind", ""))
		var where := "%s step %s" % [at, id]
		if id == "" or seen.has(id):
			errors.append("%s: every step needs its own id" % at)
		if not KINDS.has(kind):
			errors.append("%s: kind must be one of %s" % [where, KINDS])
		if str(s.get("label", "")) == "":
			errors.append("%s: missing label (the checklist line)" % where)
		for r: Variant in s.get("requires", []):
			if not seen.has(str(r)):
				errors.append("%s: requires %s, which isn't an earlier step" % [where, r])
		if is_main(s):
			mains += 1
			for r: Variant in s.get("requires", []):
				if seen.has(str(r)) and not bool(seen[str(r)]):
					errors.append("%s: a main step can't wait on a side step (%s)" % [where, r])
		var place := str(s.get("at", ""))
		if place != "" and not AT_PLACES.has(place) and not place.begins_with("near:") and not place.begins_with("prefab:"):
			errors.append("%s: at must be one of %s, prefab:<room id> or near:<step id>" % [where, AT_PLACES])
		if place.begins_with("near:") and not seen.has(place.substr(5)):
			errors.append("%s: %s isn't an earlier step" % [where, place])
		var look := str(s.get("look", ""))
		if look != "" and not LOOKS.has(look):
			errors.append("%s: look must be one of %s" % [where, LOOKS])
		match kind:
			"find":
				if str(s.get("item", "")) == "":
					errors.append("%s: a find step names its item" % where)
			"use":
				if (s.get("requires", []) as Array).is_empty():
					errors.append("%s: a use step needs something first (requires)" % where)
				if bool(s.get("lock", false)) and place != "vault":
					errors.append("%s: only the vault's doorways can be locked (at: vault)" % where)
			"talk":
				if not has_npc:
					errors.append("%s: a talk step needs the chapter's npc" % where)
			"read":
				reads += 1
				if not has_prop:
					errors.append("%s: a read step needs the chapter's prop" % where)
			"sequence", "timed":
				var parts: Variant = s.get("parts", [])
				if not (parts is Array) or (parts as Array).size() < 2 or (parts as Array).size() > 4:
					errors.append("%s: a puzzle has 2-4 parts" % where)
				if kind == "sequence" and str(s.get("clue", "")) == "":
					errors.append("%s: a sequence needs a clue (the order, hinted)" % where)
				if kind == "timed" and (float(s.get("time", 0)) < 4.0 or float(s.get("time", 0)) > 30.0):
					errors.append("%s: a timed puzzle needs a time of 4-30 seconds" % where)
				if int(s.get("hazards", 0)) < 0 or int(s.get("hazards", 0)) > 2:
					errors.append("%s: 0-2 hazards" % where)
				if int(s.get("hazards", 0)) > 0 and not HAZARD_LOOKS.has(str(s.get("hazard_look", ""))):
					errors.append("%s: hazard_look must be one of %s" % [where, HAZARD_LOOKS])
				if place == "vault" or place.begins_with("near:"):
					errors.append("%s: a puzzle needs a room of its own (combat, far, start or prefab:)" % where)
		seen[id] = is_main(s)
	if reads > 1:
		errors.append("%s: one read step per chapter (it's the chapter's prop)" % at)
	if not list.is_empty() and mains == 0:
		errors.append("%s: at least one main step (they open the exit)" % at)
	return errors
