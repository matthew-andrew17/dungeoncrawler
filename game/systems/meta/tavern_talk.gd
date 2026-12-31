class_name TavernTalk
extends RefCounted
## What the barman talks about besides the STAFF ONLY door (The Holding Pen's TALK section): the rumours
## about the season the player will play next, and the lounge's gossip. Pure: the caller hands over the
## facts (StoryBook fields, retiree names) and gets StoryDialogue lines back ({speaker, text}); the hub
## dresses each speaker as their retiree. The barman is a retiree: dry, friendly, tired. The System AI
## stays out of it: people talking to people (docs/STORY_GUIDE.md "The System AI in stories"). Show self-reference stays low (docs/STORY_GUIDE.md "Tone").

const MAX_CHARS := 200


## Rumours about the next season. info: {title, blurb, objective, rerun} (all optional; a show with no
## story gives the shrug).
static func rumour_lines(barman: String, info: Dictionary) -> Array[Dictionary]:
	var title := str(info.get("title", ""))
	var out: Array[Dictionary] = []
	if title == "":
		out.append(_line(barman, "I haven't heard any rumours. Whoever you're working for hasn't told anybody anything, and that's how you know it's bad."))
		out.append(_line(barman, "Have one before you go, then. You can tell me what it was when you get back."))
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
	out.append(_line(barman, "That's only what I hear, mind. Come back after and tell me how it really went."))
	return out


## The lounge's gossip. regulars: [{name, bark}] retirees looking for work (not the barman); staff:
## [{name, post}] retirees at work elsewhere (post is the facility's name). pick rotates who is talked about.
static func gossip_lines(barman: String, regulars: Array, staff: Array, pick: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if regulars.is_empty() and staff.is_empty():
		out.append(_line(barman, "There's nobody in tonight. It's just me and the jukebox and a very full barrel. It's quite restful, as long as I don't think about it."))
		out.append(_line(barman, "Hardly anybody lives long enough to retire. I did, and I still look up every time that door opens."))
		return out
	if not regulars.is_empty():
		var who: Dictionary = regulars[posmod(pick, regulars.size())]
		out.append(_line(barman, "%s's in again, and they've had that same drink since Tuesday. Go on, ask them how they are." % who.name))
		out.append(_line(str(who.name), str(who.get("bark", "I'm fine. Please don't ask."))))
		if regulars.size() > 1:
			var other: Dictionary = regulars[posmod(pick + 1, regulars.size())]
			out.append(_line(barman, "%s over there is just the same, only louder. They're still waiting on a job, but then aren't we all?" % other.name))
	else:
		out.append(_line(barman, "Nobody in here's looking for work any more. They've all got jobs, and I've got nobody to pour for."))
	if not staff.is_empty():
		var worker: Dictionary = staff[posmod(pick, staff.size())]
		out.append(_line(barman, "%s is working at %s now. They send their regards. Well, they shout them across the Plaza." % [worker.name, worker.post]))
	return out


static func _line(speaker: String, text: String) -> Dictionary:
	return {"speaker": speaker, "text": text.substr(0, MAX_CHARS)}
