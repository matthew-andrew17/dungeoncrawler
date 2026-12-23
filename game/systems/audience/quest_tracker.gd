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
## Puzzles whose next move changes as you go: step id -> Callable(from: Vector2) -> {position, interact, push?
## (walk this way: lean on a crate)}.
var guides := {}


static func of(tree: SceneTree) -> QuestTracker:
	return tree.get_first_node_in_group(GROUP) as QuestTracker if tree else null


## True when a floor has a quest whose main steps still hold the exit shut.
static func blocks_exit(tree: SceneTree) -> bool:
	var q := of(tree)
	return q != null and not q.log.main_done()


func setup(p_story: StoryBook, p_depth: int, p_checkpoint: Dictionary, p_side_box: int = -1) -> QuestTracker:
	depth = p_depth
	return setup_steps(p_story.steps(depth), p_story.title, p_checkpoint, p_side_box)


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
	if log.main_done():
		EventBus.announcer_line.emit("Exit unlocked. Paperwork complete. Leave before you find more of it.")
	return true


## What the stairs say while the exit is shut.
func blocker_text() -> String:
	var next := log.next_main()
	if next.is_empty():
		return "Exit locked. Something on this floor still wants doing. I'm not saying what. I'm not paid to."
	return "Exit locked until you %s." % _lower_first(str(next.get("label", "finish up here")))


## What a boss gate says while the floor's quest holds it shut (BossArena).
func gate_text() -> String:
	var next := log.next_main()
	if next.is_empty():
		return "SEALED. FINISH THE FLOOR'S BUSINESS FIRST"
	return "SEALED UNTIL YOU: %s" % str(next.get("label", "finish up here")).to_upper()


## Where a bot should go next ({} = nowhere): the next main step's object, and whether to press
## Interact there (talking, using a lock or a prop) rather than walk over it.
func bot_goal(from: Vector2 = Vector2.ZERO) -> Dictionary:
	var next := log.next_main()
	if not next.is_empty() and guides.has(str(next.id)):
		var guided: Dictionary = (guides[str(next.id)] as Callable).call(from)
		if not guided.is_empty():
			guided["id"] = str(next.id)
			if not guided.has("push"):
				positions[str(next.id)] = guided.position
		return guided
	if next.is_empty() or not positions.has(str(next.id)):
		return {}
	var kind := str(next.get("kind", ""))
	return {"position": positions[str(next.id)], "interact": kind == "talk" or kind == "use" or kind == "sequence", "id": str(next.id)}


static func _lower_first(text: String) -> String:
	return text.substr(0, 1).to_lower() + text.substr(1) if text != "" else text
