class_name QuestLog
extends RefCounted
## A chapter's quest steps (StoryBook chapter `steps`) and which are done: the pure half of the floor's
## quest (QuestTracker is the scene half). On a story-led show a floor is a short quest rather than one
## page on the floor (docs/QUEST_PLAN.md): you find things, use them on things, talk to people and read
## what turns up. A step is available once every step it `requires` is done; the exit opens once every
## `main` step is done. Unit tested.
##
## Step: {id, kind (KINDS), label (the checklist line), main (default true), requires: [ids], at (where it
## is placed: AT_PLACES or a room prefab id or "near:<step id>"), item (what doing the step puts in your
## hands: what a find step picks up, or what a puzzle or a person hands over), icon (the item's picture, an id
## in QuestItemArtMeta; every item has its own), look (how a use or puzzle step's object is drawn: LOOKS), verb (use: the prompt), lock (use at the vault: its doorways are locked),
## trail (footprints from the start to it), dialogue ([{speaker, text}], played when it's done)}.
## `read` is the chapter's story prop (its document); `talk` is the chapter's npc.
## Puzzles (Matt, 2026-12-20: "finding and fetching seems dull and samey"): `sequence` (2-4 `parts` in one
## room, worked with Interact in the right order; the order is hinted by `clue`; a wrong one resets them all)
## and `timed` (2-4 `parts` (plates) to step on within `time` seconds). Either can take `hazards` (0-2 moving
## hazards that sweep the room between the parts, drawn as `hazard_look`). QuestPuzzle is the pure state.
## `push` (1-3 `parts`, the things you shove, each onto its own plate; `look` is any SpriteMeta.PROPS sprite;
## CratePuzzle) and `beam` (1-3 `parts`, mirrors you turn until the lamp's light reaches the target; `look` is
## one of BEAM_LOOKS; BeamPuzzle) take the same `clue` and `hazards`.
## On a campaign map (CampaignMap.steps) a `read` step carries its own document as `prop` {kind, title, text, icon?},
## and a `talk` step may name `who` it wants (an npc's label). `boss` is done when the map's boss falls; steps in
## a later stage than it happen after the fight.
## `stage` (a short title) groups a longer quest: a step only opens once every main step of the stages before its
## own is done, and the HUD shows one stage at a time.
## A campaign map's step may have a `reward`: a unique (UniqueDefinition, usually `reward_only`) for every contestant.
## A `clue` is said once and then stays under its step on the HUD and in the pause menu (`clues`). A `windlass` step on a
## campaign map can have a `gate` (true): an arch in the wall at `<id>@gate` whose hurdle it lifts (WinchGate).

const KINDS: Array[String] = ["find", "use", "talk", "read", "sequence", "timed", "push", "beam", "boss"]
const PUZZLE_KINDS: Array[String] = ["sequence", "timed", "push", "beam"]
## How a beam puzzle is dressed: a lantern, brass mirrors and a sun seal; or a projector and a photocell.
const BEAM_LOOKS: Array[String] = ["mirror", "projector"]
## How a moving hazard looks (MovingHazard): a swinging blade, a runaway filing cart, a floor polisher,
## a cleaver on a chain, a mower, a forklift, a sludge skip on rails, a wrecking ball, a swinging censer,
## a log on ropes. Sets use them outside quests too (BiomeDefinition.hazard_look).
const HAZARD_LOOKS: Array[String] = ["blade", "cart", "polisher", "cleaver", "mower", "forklift", "skip",
	"wrecking", "censer", "log", "bale", "wagon"]
const AT_PLACES: Array[String] = ["start", "combat", "far", "vault"]
## How the things you work are drawn (QuestTarget, PuzzlePart). What you pick up has an `icon` instead.
const LOOKS: Array[String] = ["portrait", "lock", "tomb", "gate", "lift", "counter",
	"lever", "brazier", "stamp", "valve", "plate", "reader", "panel", "windlass", "sun_lamp", "gas_lamp", "bell"]
## Something in the world that shows a sequence's order (`clue_look`, on a campaign map, at `<id>@clue`; ClueStone).
const CLUE_LOOKS: Array[String] = ["sundial"]
const MAX_STEPS := 6
## A campaign map is a longer stay than a floor: more steps, in stages.
const MAX_MAP_STEPS := 14

var steps: Array[Dictionary] = []
var done := {}
## Puzzle clues read so far: step ids. Not saved: walking up to the puzzle again reads it again.
var clues := {}
## The chapter's story prop: what a `read` step without a document of its own reads.
var prop := {}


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


## The picture of a document ({kind, icon?}): its own, else its kind's.
static func doc_icon(document: Dictionary) -> StringName:
	return StringName(str(document.get("icon", "doc_%s" % document.get("kind", "memo"))))


## The picture of what a step gives you: its item's, or the document it reads; &"" when it gives nothing.
func icon(id: String) -> StringName:
	var s := step(id)
	if str(s.get("icon", "")) != "":
		return StringName(str(s.icon))
	if str(s.get("kind", "")) == "read":
		var document: Dictionary = s.get("prop", prop)
		return doc_icon(document) if not document.is_empty() else &""
	return &""


## The quest items in your pocket, in order: [{id, item, icon}]. An item is spent once every step that asks
## for it is done; one that nothing asks for is a keepsake and stays.
func carried() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in steps:
		var id := str(s.id)
		if str(s.get("item", "")) == "" or not is_done(id):
			continue
		var wanted := _wanted_by(id)
		if wanted.is_empty() or wanted.any(func(w: Dictionary) -> bool: return not is_done(str(w.id))):
			out.append({"id": id, "item": str(s.item), "icon": icon(id)})
	return out


## A step's item as QuestItemCard shows it: {title, icon, main, note (what it's for), about (the System AI's
## description of it: the one place it speaks in a story, docs/STORY_GUIDE.md)}; {} if it gives none.
func card(id: String) -> Dictionary:
	var s := step(id)
	if str(s.get("item", "")) == "":
		return {}
	var wanted := _wanted_by(id)
	return {"title": str(s.item), "icon": icon(id), "main": is_main(s),
		"note": "" if wanted.is_empty() else "For: %s" % str(wanted[0].get("label", "")),
		"about": str(s.get("about", ""))}


func _wanted_by(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in steps:
		if (s.get("requires", []) as Array).has(id):
			out.append(s)
	return out


## Every key a step uses in FloorPlan.quest_cells: its own id, a puzzle's further parts ("<id>#1"...), a push
## puzzle's plates ("<id>@0"...) and a beam puzzle's lamp, target and blocker ("<id>@lamp", "<id>@eye", "<id>@blocker"),
## what shows a sequence's order ("<id>@clue") and the gate a windlass lifts ("<id>@gate").
static func cell_keys(s: Dictionary) -> Array[String]:
	var id := str(s.get("id", ""))
	var kind := str(s.get("kind", ""))
	var out: Array[String] = [id]
	if PUZZLE_KINDS.has(kind):
		var count := (s.get("parts", []) as Array).size()
		for i in range(1, count):
			out.append("%s#%d" % [id, i])
		if kind == "push":
			for i in count:
				out.append("%s@%d" % [id, i])
		elif kind == "beam":
			out.append("%s@lamp" % id)
			out.append("%s@eye" % id)
			if s.get("blocker", null) is Dictionary:
				out.append("%s@blocker" % id)
	if s.has("clue_look"):
		out.append("%s@clue" % id)
	if bool(s.get("gate", false)):
		out.append("%s@gate" % id)
	return out


## Where a puzzle's parts stand, in order ([] if any is missing).
static func part_cells(s: Dictionary, quest_cells: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in (s.get("parts", []) as Array).size():
		var key := str(s.id) if i == 0 else "%s#%d" % [s.id, i]
		if not quest_cells.has(key):
			return [] as Array[Vector2i]
		out.append(quest_cells[key])
	return out


static func is_main(s: Dictionary) -> bool:
	return bool(s.get("main", true))


## The stage titles, in order ([] when the quest has none).
func stages() -> Array[String]:
	var out: Array[String] = []
	for s in steps:
		var title := str(s.get("stage", ""))
		if title != "" and not out.has(title):
			out.append(title)
	return out


## The stage being worked on: the first with a main step still to do ("" with none left, or no stages).
func stage() -> String:
	for s in steps:
		if is_main(s) and not is_done(str(s.id)):
			return str(s.get("stage", ""))
	return ""


## Every main step of the stages before this step's own is done.
func _stage_open(s: Dictionary) -> bool:
	var title := str(s.get("stage", ""))
	if title == "":
		return true
	for other in steps:
		if str(other.get("stage", "")) == title:
			return true
		if is_main(other) and not is_done(str(other.id)):
			return false
	return true


## Everything that has to be done before the boss is: its gates may open.
func ready_for_boss() -> bool:
	for s in steps:
		if str(s.get("kind", "")) == "boss":
			return is_done(str(s.id)) or is_available(str(s.id))
	return main_done()


## Steps that only open once the boss has fallen (their things may stand beyond its gates).
static func after_boss(raw: Array) -> Array[String]:
	var out: Array[String] = []
	var fell := false
	for s: Variant in raw:
		if fell and s is Dictionary:
			out.append(str(s.get("id", "")))
		elif s is Dictionary and str(s.get("kind", "")) == "boss":
			fell = true
	return out


## Not done yet, and everything it needs is.
func is_available(id: String) -> bool:
	if not has(id) or is_done(id) or not _stage_open(step(id)):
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


## The checklist: [{id, label, state: &"done" / &"open" / &"locked", main, icon, stage}], in order.
func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in steps:
		var id := str(s.id)
		var state := &"done" if is_done(id) else (&"open" if is_available(id) else &"locked")
		out.append({"id": id, "label": str(s.get("label", id)), "state": state, "main": is_main(s), "icon": icon(id), "stage": str(s.get("stage", "")),
			"clue": known_clue(id)})
	return out


## A puzzle's clue, once somebody has read it and until the puzzle is done; "" otherwise.
func known_clue(id: String) -> String:
	return str(step(id).get("clue", "")) if clues.has(id) and not is_done(id) else ""


## Done step ids, in order (what the floor checkpoint saves).
func done_ids() -> Array[String]:
	var out: Array[String] = []
	for s in steps:
		if is_done(str(s.id)):
			out.append(str(s.id))
	return out


## Problems with a chapter's steps; `has_npc` / `has_prop`: whether the chapter has someone to talk to
## and a document to read. Speakers and line lengths are checked by StoryBook. `own_props`: read steps bring their
## own documents (a campaign map), so there can be several.
## Characters in an item's `about`: it has to fit its card.
const ABOUT_MAX := 110


static func validate(raw: Variant, has_npc: bool, has_prop: bool, at: String, own_props: bool = false) -> PackedStringArray:
	var errors := PackedStringArray()
	if not (raw is Array):
		errors.append("%s: steps must be a list" % at)
		return errors
	var list: Array = raw
	var limit := MAX_MAP_STEPS if own_props else MAX_STEPS
	if list.size() > limit:
		errors.append("%s: %d steps; keep it to %d" % [at, list.size(), limit])
	var staged: Array[String] = []
	var boss_step := ""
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
		var about := str(s.get("about", ""))
		if about != "" and (str(s.get("item", "")) == "" or about.length() > ABOUT_MAX):
			errors.append("%s: about describes the step's item, in at most %d characters" % [where, ABOUT_MAX])
		var stage_title := str(s.get("stage", ""))
		if (stage_title == "") != staged.is_empty() and seen.size() > 0:
			errors.append("%s: give every step a stage, or none" % where)
		if stage_title != "" and (staged.is_empty() or staged.back() != stage_title):
			if staged.has(stage_title):
				errors.append("%s: keep the steps of '%s' together" % [where, stage_title])
			staged.append(stage_title)
		if boss_step != "" and stage_title == boss_step:
			errors.append("%s: what comes after the boss needs a stage of its own" % where)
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
		var looks := BEAM_LOOKS if kind == "beam" else LOOKS
		if kind == "push":
			if not SpriteMeta.PROPS.has(StringName(look)):
				errors.append("%s: a push step's look is a SpriteMeta.PROPS sprite" % where)
		elif look != "" and not looks.has(look):
			errors.append("%s: look must be one of %s" % [where, looks])
		var picture := str(s.get("icon", ""))
		if picture != "" and not QuestItemArtMeta.RECTS.has(StringName(picture)):
			errors.append("%s: no icon '%s' (paint it in art/quest_item_art.py)" % [where, picture])
		if str(s.get("item", "")) != "" and picture == "":
			errors.append("%s: an item needs its icon (art/quest_item_art.py)" % where)
		if s.get("prop", null) is Dictionary:
			errors.append_array(validate_doc_icon(s.prop, where))
		if s.has("gate") and (look != "windlass" or not own_props):
			errors.append("%s: only a campaign map's windlass lifts a gate" % where)
		if s.has("reward") and (not own_props or not ResourceLoader.exists("res://data/items/uniques/%s.tres" % s.reward)):
			errors.append("%s: reward is a unique (data/items/uniques), on a campaign map" % where)
		match kind:
			"find":
				if str(s.get("item", "")) == "":
					errors.append("%s: a find step names its item" % where)
			"use":
				if (s.get("requires", []) as Array).is_empty():
					errors.append("%s: a use step needs something first (requires)" % where)
				if bool(s.get("lock", false)) and place != "vault":
					errors.append("%s: only the vault's doorways can be locked (at: vault)" % where)
			"boss":
				if boss_step != "" or not own_props or not is_main(s) or stage_title == "":
					errors.append("%s: one boss step, on a campaign map, main and in a stage" % where)
				boss_step = stage_title
			"talk":
				if not has_npc:
					errors.append("%s: a talk step needs the chapter's npc" % where)
			"read":
				reads += 1
				var own: Variant = s.get("prop", null)
				if own_props and (not (own is Dictionary) or str(own.get("title", "")) == "" or str(own.get("text", "")) == ""):
					errors.append("%s: a read step needs its prop (kind, title, text)" % where)
				if not own_props and not has_prop:
					errors.append("%s: a read step needs the chapter's prop" % where)
			"sequence", "timed", "push", "beam":
				var parts: Variant = s.get("parts", [])
				var fewest := 1 if kind in ["push", "beam"] else 2
				var most := 3 if kind in ["push", "beam"] else 4
				if not (parts is Array) or (parts as Array).size() < fewest or (parts as Array).size() > most:
					errors.append("%s: a %s puzzle has %d-%d parts" % [where, kind, fewest, most])
				var blocker: Variant = s.get("blocker", null)
				if blocker != null:
					if kind != "beam":
						errors.append("%s: only a beam puzzle has a blocker" % where)
					elif not blocker is Dictionary or str(blocker.get("name", "")) == "" or not SpriteMeta.PROPS.has(StringName(str(blocker.get("look", "")))):
						errors.append("%s: a blocker needs a name and a look (a SpriteMeta.PROPS sprite)" % where)
				if s.has("clue_look") and (kind != "sequence" or not own_props or not CLUE_LOOKS.has(str(s.clue_look))):
					errors.append("%s: clue_look is for a campaign map's sequence, one of %s" % [where, CLUE_LOOKS])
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
	if reads > 1 and not own_props:
		errors.append("%s: one read step per chapter (it's the chapter's prop)" % at)
	if not list.is_empty() and mains == 0:
		errors.append("%s: at least one main step (they open the exit)" % at)
	return errors


## A document has a picture: its own icon, or one for its kind.
static func validate_doc_icon(document: Dictionary, at: String) -> PackedStringArray:
	if QuestItemArtMeta.RECTS.has(doc_icon(document)):
		return PackedStringArray()
	return PackedStringArray(["%s: no icon '%s' for its document (paint it in art/quest_item_art.py)" % [at, doc_icon(document)]])
