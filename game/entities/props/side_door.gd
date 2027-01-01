class_name SideDoor
extends CampaignGate
## A door off a campaign level to a side place (CampaignMap.sides): a short visit that isn't in the story's way. It's
## set in a wall like a gate and never locked. The whole living party goes through together (EventBus.side_door_used,
## RunDirector travels) and comes back out to this spot, with the level as they left it.

var cell := Vector2i.ZERO
var _last_nag := -100.0


func setup_door(spot: Dictionary, to: CampaignMap, p_cell: Vector2i, p_cleared: bool) -> SideDoor:
	setup(spot, to, true, false, "", p_cleared)
	cell = p_cell
	name = "SideDoor_%s" % to.id
	return self


func state_text() -> String:
	return "DONE" if cleared else "OPTIONAL, %s" % band_text()


func use(by: Node) -> void:
	for p in PlayerRegistry.get_alive_players():
		if p.global_position.distance_to(global_position) > Stairs.GATHER_RADIUS:
			if _t - _last_nag >= Stairs.NAG_COOLDOWN:
				_last_nag = _t
				EventBus.announcer_line.emit("You all go in or nobody does. It's a small door, and I'm not keeping two lists.")
			return
	EventBus.side_door_used.emit(by, target.id, cell)
