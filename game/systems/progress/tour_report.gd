extends RefCounted
## Judges the stops of a bot tour (`dev.gd -- tour`): did the bot get to the end, without errors and without the game
## freezing? Pure logic. No class_name: dev.gd loads it on a fresh clone.

const FINISHED: Array[String] = ["descended", "victory"]
## One frame this long (ms) fails the stop, on a machine as fast as the one FrameReport's limits were set on. Well above
## FrameReport.FREEZE on purpose: that one says "worth a look", this one stops a merge.
const FREEZE := 250.0
## A freeze has to come back at the same moment of a second run (bot runs are frame-exact; a busy machine isn't).
const SAME_MOMENT := 2.0

const FRAMES := preload("res://systems/progress/frame_report.gd")


## What is wrong with this run, in plain words ("" = nothing).
static func problem(output: String, errors: PackedStringArray) -> String:
	if not errors.is_empty():
		return "%d error line(s): %s" % [errors.size(), errors[0].strip_edges()]
	var result := outcome(output)
	if result == "":
		return "the run ended without a result (it crashed, hung or ran out of time)"
	if not result in FINISHED:
		return "the bot never got to the end (%s)" % result
	return ""


static func outcome(output: String) -> String:
	var found := RegEx.create_from_string("\\[smoke\\] result=(\\w+)").search(output)
	return found.get_string(1) if found else ""


## The longest frame over the limit: {"ms", "at"}, or {} if there was none.
static func freeze(output: String) -> Dictionary:
	var worst := {}
	for row in rows(output, "[frames] "):
		var pace := maxf(1.0, float(row.get("yardstick", FRAMES.YARDSTICK)) / FRAMES.YARDSTICK)
		if float(row.get("slowest", 0.0)) >= FREEZE * pace and float(row.slowest) > float(worst.get("ms", 0.0)):
			worst = {"ms": float(row.slowest), "at": float(row.get("slowest_at", 0.0))}
	return worst


## Is it the game (the same moment froze twice) and not the machine?
static func is_real(first: Dictionary, second: Dictionary) -> bool:
	return not first.is_empty() and not second.is_empty() and absf(float(first.at) - float(second.at)) <= SAME_MOMENT


static func rows(output: String, tag: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line in output.split("\n"):
		if line.begins_with(tag):
			var row: Variant = JSON.parse_string(line.substr(tag.length()))
			if row is Dictionary:
				out.append(row)
	return out
