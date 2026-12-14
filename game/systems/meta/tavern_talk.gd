class_name TavernTalk
extends RefCounted
## What the barman talks about besides the STAFF ONLY door (The Holding Pen's TALK section): the rumours
## about the season the player will play next, and the lounge's gossip. Pure: the caller hands over the
## facts (StoryBook fields, retiree names) and gets StoryDialogue lines back ({speaker, text}); the hub
## dresses each speaker as their retiree. The barman is a retiree: dry, friendly, tired. The System AI
## butts in once per exchange. Show self-reference stays low (docs/STORY_GUIDE.md "Tone").

const SYSTEM := "The System AI"
const MAX_CHARS := 200


## Rumours about the next season. info: {title, blurb, objective, rerun} (all optional; a show with no
## story gives the shrug).
static func rumour_lines(barman: String, info: Dictionary) -> Array[Dictionary]:
	var title := str(info.get("title", ""))
	var out: Array[Dictionary] = []
	if title == "":
		out.append(_line(barman, "Rumours? None. Whoever you're working for hasn't told anyone anything, which is how you know it's bad."))
		out.append(_line(SYSTEM, "Correct. Briefings are issued on a need-to-die basis."))
		return out
	var again := int(info.get("rerun", 0)) > 0
	out.append(_line(barman, "Heard it from three drunks and a delivery drone, so it's gospel. Next up: \"%s\"%s" % [title,
		", and they're running it again. Harder this time, they say." if again else "."]))
	var blurb := str(info.get("blurb", ""))
	if blurb != "":
		out.append(_line(barman, "The way it goes round the bar: %s" % blurb))
	var objective := str(info.get("objective", ""))
	if objective != "":
		out.append(_line(barman, "First job on the board: %s" % objective))
	out.append(_line(SYSTEM, "I confirm nothing. I also deny nothing, which the lounge treats as confirmation. It is not."))
	return out


## The lounge's gossip. regulars: [{name, bark}] retirees looking for work (not the barman); staff:
## [{name, post}] retirees at work elsewhere (post is the facility's name). pick rotates who is talked about.
static func gossip_lines(barman: String, regulars: Array, staff: Array, pick: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if regulars.is_empty() and staff.is_empty():
		out.append(_line(barman, "Lounge is empty. It's just me, the jukebox and a very full barrel. Restful, if I don't think about it."))
		out.append(_line(SYSTEM, "Nobody is retired but you and the staff. Statistically, that is a rounding error."))
		return out
	if not regulars.is_empty():
		var who: Dictionary = regulars[posmod(pick, regulars.size())]
		out.append(_line(barman, "%s's in again. Same drink since Tuesday. Go on, ask how they are." % who.name))
		out.append(_line(str(who.name), str(who.get("bark", "Fine. Don't ask."))))
		if regulars.size() > 1:
			var other: Dictionary = regulars[posmod(pick + 1, regulars.size())]
			out.append(_line(barman, "%s over there is the same, only louder. Still waiting on a job. Aren't we all." % other.name))
	else:
		out.append(_line(barman, "Nobody's looking for work. The whole lounge has a job. I'm not sure what I'm for."))
	if not staff.is_empty():
		var worker: Dictionary = staff[posmod(pick, staff.size())]
		out.append(_line(barman, "%s is on %s now. Sends regards, by which I mean shouts them across the Plaza." % [worker.name, worker.post]))
	out.append(_line(SYSTEM, "Employment figures are stable. Contentment figures are not tracked."))
	return out


static func _line(speaker: String, text: String) -> Dictionary:
	return {"speaker": speaker, "text": text.substr(0, MAX_CHARS)}
