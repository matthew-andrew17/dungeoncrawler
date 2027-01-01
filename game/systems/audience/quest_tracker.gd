class_name QuestTracker
extends Node
## The floor's quest in play (QuestLog over the chapter's `steps`, docs/QUEST_PLAN.md). Quest objects
## (QuestItem, QuestTarget, QuestLock, the StoryProp, the StoryNpc) ask it what's revealed and call
## complete(); it saves done steps in the floor checkpoint, plays each step's dialogue, pays side steps a
## box and tells the stairs whether the exit is open (every main step done). Bots read bot_goal().

const GROUP := &"quest_tracker"

var log: QuestLog
## What the quest is called on the banner: the story's title, or the campaign map's name.
var title := ""
var depth := 1
## The floor checkpoint (RunState.checkpoint); done step ids live under "quest".
var checkpoint: Dictionary = {}
## Loot box tier a side step pays (OrgDefinition.story_box; -1 = none).
var side_box := -1
## Where each step's object stands (world position), for bots and the "go here" hints.
var positions := {}
## The campaign map whose tickets (CampaignQuests) hold the exit and the boss's gates too ("" = none).
var ticket_map: StringName = &""
## In a side place (CampaignMap.side_of): you can leave whenever you like, and come back for the rest.
var optional := false
## Puzzles whose next move changes as you go: step id -> Callable(from: Vector2) -> {position, interact, push?
## (walk this way: lean on a crate)}.
var guides := {}
## Puzzles in several places: step id -> Callable() -> Array[Vector2], the parts still to work. The map marks them all
## alike, so it never gives a puzzle's order away (playtest 2026-12-31: the map was the only way to know it).
var spots := {}


static func of(tree: SceneTree) -> QuestTracker:
	return tree.get_first_node_in_group(GROUP) as QuestTracker if tree else null


## True when a floor has a quest whose main steps still hold the exit shut.
static func blocks_exit(tree: SceneTree) -> bool:
	var q := of(tree)
	return q != null and not q.lets_out()


## Nothing left to do here: every main step, and every ticket raised for this map.
func exit_open() -> bool:
	return log.main_done() and tickets_left().is_empty()


## Whether the way out opens for you.
func lets_out() -> bool:
	return optional or exit_open()


## Everything that comes before the boss is done, tickets included (a ticket for the boss itself doesn't count).
func boss_open() -> bool:
	return log.ready_for_boss() and tickets_left(true).is_empty()


## This map's tickets still open (ids). `before_boss` leaves out the one the boss closes.
func tickets_left(before_boss: bool = false) -> Array[String]:
	if ticket_map == &"" or CampaignState.current == null:
		return []
	return CampaignQuests.open_on(CampaignState.current, ticket_map, before_boss)


func setup(p_story: StoryBook, p_depth: int, p_checkpoint: Dictionary, p_side_box: int = -1) -> QuestTracker:
	depth = p_depth
	setup_steps(p_story.steps(depth), p_story.title, p_checkpoint, p_side_box)
	log.prop = p_story.chapter(depth).get("prop", {})
	return self


## Any list of steps, wherever it comes from (a campaign map's: CampaignMap.steps). Done ones are read from and
## kept in `p_checkpoint`.
func setup_steps(steps: Array, p_title: String, p_checkpoint: Dictionary, p_side_box: int = -1) -> QuestTracker:
	title = p_title
	checkpoint = p_checkpoint
	side_box = p_side_box
	log = QuestLog.from_steps(steps, checkpoint.get("quest", []))
	name = "QuestTracker"
	return self


func _ready() -> void:
	add_to_group(GROUP)
	EventBus.story_found.connect(func(player: Node, _org: StringName, at_depth: int) -> void:
		if at_depth != depth or CampaignState.current != null:
			return
		for s in log.steps:
			if str(s.get("kind", "")) == "read":
				complete(str(s.id), player))


## Where the map marks a step.
func places(id: String) -> Array[Vector2]:
	if spots.has(id):
		return (spots[id] as Callable).call()
	var out: Array[Vector2] = []
	if positions.has(id):
		out.append(positions[id])
	return out


## Somebody read a puzzle's clue: said once, then kept with its step. False when it was known already.
func read_clue(id: String) -> bool:
	if log.clues.has(id) or str(log.step(id).get("clue", "")) == "":
		return false
	log.clues[id] = true
	EventBus.announcer_line.emit(str(log.step(id).clue))
	EventBus.campaign_quest_changed.emit("")
	return true


func is_revealed(id: String) -> bool:
	return log.is_revealed(id)


## Does a step (true when it changed anything): saves it, tells everyone, plays its lines.
func complete(id: String, by: Node = null) -> bool:
	if not log.complete(id):
		return false
	checkpoint["quest"] = log.done_ids()
	var s := log.step(id)
	EventBus.quest_step.emit(depth, id, str(s.get("label", id)))
	var lines := StoryBook._lines(s.get("dialogue", []))
	if s.get("prop", null) is Dictionary:
		# The document is held up beside the lines about it.
		for i in lines.size():
			lines[i] = lines[i].merged({"item": s.prop})
	else:
		lines = with_item(s, lines)
	_pop_item(s, by)
	if not lines.is_empty():
		if StoryDialogue.enabled:
			EventBus.story_dialogue.emit(lines, "", "")
		else:
			var text := str(lines[0].get("text", ""))
			EventBus.story_line.emit(text, title, StoryBook.read_time(text))
	if not QuestLog.is_main(s) and side_box >= 0:
		for p in PlayerRegistry.get_players():
			if p is PlayerCharacter:
				ShowTracker.award_box(p as PlayerCharacter, side_box, "finding a side lead")
	if str(s.get("reward", "")) != "":
		_give(StringName(str(s.reward)))
	announce_exit()
	return true


## A step's thanks (`reward`: a unique), one for every contestant; at their feet if their bag is full.
func _give(id: StringName) -> void:
	var def := GameContent.uniques().get(id) as UniqueDefinition
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if def == null or pc == null:
			continue
		var item := LootRoller.make_unique(Rng.stream(&"loot"), def, depth)
		if pc.take_item(item) == "full" and get_parent():
			get_parent().add_child.call_deferred(Pickup.new().setup_item(item, pc.global_position, Rng.stream(&"loot")))


## The boss fell: its step is done.
func boss_fell(by: Node = null) -> void:
	for s in log.steps:
		if str(s.get("kind", "")) == "boss":
			complete(str(s.id), by)


## Says so when the last thing holding the exit has just been done.
func announce_exit() -> void:
	if exit_open() and not optional:
		EventBus.announcer_line.emit("Exit unlocked. Paperwork complete. Leave before you find more of it.")


## A step's lines with its item held up beside them (QuestItemCard). Someone who hands it over says their
## first line before it comes out.
func with_item(s: Dictionary, lines: Array[Dictionary]) -> Array[Dictionary]:
	var card := log.card(str(s.get("id", "")))
	if card.is_empty():
		return lines
	var out: Array[Dictionary] = []
	for i in lines.size():
		var late := str(s.get("kind", "")) == "talk" and i == 0 and lines.size() > 1
		out.append(lines[i] if late else lines[i].merged({"item": card}))
	return out


## An item from a puzzle or a person, or one just used, shows over the spot (a find step's is on the floor).
func _pop_item(s: Dictionary, by: Node) -> void:
	var icon: StringName = &""
	match str(s.get("kind", "")):
		"find", "read":
			return
		"use":
			for r: Variant in s.get("requires", []):
				if str(log.step(str(r)).get("item", "")) != "":
					icon = log.icon(str(r))
		_:
			icon = log.icon(str(s.id))
	var at: Vector2 = positions.get(str(s.id), (by as Node2D).global_position if by is Node2D else Vector2.INF)
	if icon != &"" and at != Vector2.INF and get_parent() is Node2D:
		get_parent().add_child.call_deferred(QuestItemPop.new().setup(at + Vector2(0, -30), icon))


## What the stairs say while the exit is shut.
func blocker_text() -> String:
	var next := log.next_main()
	if next.is_empty() and not tickets_left().is_empty():
		return "Exit locked. Open ticket: %s" % str(CampaignQuests.def(tickets_left()[0]).get("text", ""))
	if next.is_empty():
		return "Exit locked. Something on this floor still wants doing. I'm not saying what. I'm not paid to."
	return "Exit locked until you %s." % _lower_first(str(next.get("label", "finish up here")))


## What a boss gate says while the floor's quest holds it shut (BossArena).
func gate_text() -> String:
	var next := log.next_main()
	if next.is_empty() or str(next.get("kind", "")) == "boss":
		if not tickets_left(true).is_empty():
			return "SEALED UNTIL YOU: %s" % str(CampaignQuests.def(tickets_left(true)[0]).get("text", "")).to_upper()
		return "SEALED. FINISH THE FLOOR'S BUSINESS FIRST"
	return "SEALED UNTIL YOU: %s" % str(next.get("label", "finish up here")).to_upper()


## How close a bot walks before it presses Interact. A lock works from further off (QuestLock), and has to: rounded
## walls can keep you from standing in its doorway.
const BOT_REACH := 20.0
const BOT_LOCK_REACH := QuestObject.USE_RADIUS + 8.0


## Where a bot should go next ({} = nowhere): the next main step's object, and whether to press
## Interact there (talking, using a lock or a prop) rather than walk over it.
func bot_goal(from: Vector2 = Vector2.ZERO) -> Dictionary:
	var next := log.next_main()
	if (next.is_empty() and not exit_open()) or (str(next.get("kind", "")) == "boss" and not boss_open()):
		return _ticket_goal(from)
	if not next.is_empty() and guides.has(str(next.id)):
		var guided: Dictionary = (guides[str(next.id)] as Callable).call(from)
		if not guided.is_empty():
			guided["id"] = str(next.id)
			if not guided.has("push") and not spots.has(str(next.id)):
				positions[str(next.id)] = guided.position
		return guided
	if next.is_empty() or not positions.has(str(next.id)):
		return {}
	var kind := str(next.get("kind", ""))
	return {"position": positions[str(next.id)], "interact": kind == "talk" or kind == "use" or kind == "sequence", "id": str(next.id),
		"reach": BOT_LOCK_REACH if next.get("lock", false) else BOT_REACH}


## The nearest enemy an open ticket asks for.
func _ticket_goal(from: Vector2) -> Dictionary:
	var left := tickets_left()
	if left.is_empty():
		return {}
	var wanted := str((CampaignQuests.def(left[0]).get("goal", {}) as Dictionary).get("kill", ""))
	var best := {}
	var best_d := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e and e.definition and String(e.definition.id) == wanted and e.health.is_alive():
			var d := from.distance_squared_to(e.global_position)
			if d < best_d:
				best_d = d
				best = {"position": e.global_position, "interact": false, "id": left[0]}
	return best


static func _lower_first(text: String) -> String:
	return text.substr(0, 1).to_lower() + text.substr(1) if text != "" else text
