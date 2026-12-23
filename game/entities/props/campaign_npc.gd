class_name CampaignNpc
extends StoryNpc
## A campaign town's quest-giver (CampaignMap.npc): talking issues their next ticket (CampaignQuests),
## nags while it's open, and pays out when it's ready. Out of work, they say their plain `lines`.

## Their id in data/campaign/quests.json ("giver").
var giver := ""


func setup_giver(p_position: Vector2, npc: Dictionary) -> CampaignNpc:
	setup(p_position, npc)
	giver = str(npc.get("giver", ""))
	name = "CampaignNpc"
	return self


func current_lines() -> Array[Dictionary]:
	var c := CampaignState.current
	var id := CampaignQuests.offer_for(c, giver) if c else ""
	if id == "":
		return super.current_lines()
	var key := {"": "offer", "active": "waiting", "ready": "done"}.get(CampaignQuests.state(c, id), "offer") as String
	var out: Array[Dictionary] = []
	for l: Variant in CampaignQuests.def(id).get(key, []):
		if l is Dictionary:
			out.append(l)
	return out if not out.is_empty() else lines


## Talked to: say the ticket's lines, then accept it or turn it in (RunDirector pays and saves).
## The map's own talk step (CampaignMap.steps) comes before any ticket.
func talk() -> void:
	if not _talk_step(QuestTracker.of(get_tree())).is_empty():
		super.talk()
		return
	var said := current_lines()
	var c := CampaignState.current
	var id := CampaignQuests.offer_for(c, giver) if c else ""
	if id != "":
		match CampaignQuests.state(c, id):
			"":
				CampaignQuests.accept(c, id)
				EventBus.campaign_quest_changed.emit(id)
				EventBus.announcer_line.emit("New ticket: %s" % str(CampaignQuests.def(id).get("title", id)))
			"ready":
				var reward := CampaignQuests.turn_in(c, id)
				EventBus.campaign_quest_turned_in.emit(id, reward)
	talked = true
	queue_redraw()
	if said.is_empty():
		return
	if StoryDialogue.enabled:
		EventBus.story_dialogue.emit(said.duplicate(), "", "")
	else:
		_said = said
		_line = (_line + 1) % said.size()
