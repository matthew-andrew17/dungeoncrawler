extends RefCounted
## What the runs of a trial say about one new or changed thing, next to its neighbours in the same runs and next to the
## same runs before the change. It informs: nothing here fails a check, because three bots are a hint and not a verdict.
## Pure logic. No class_name: dev.gd loads it on a fresh clone.

const PLAYTEST := preload("res://systems/progress/playtest_report.gd")
const FRAMES := preload("res://systems/progress/frame_report.gd")
## An enemy that does this many times the usual damage per one killed, or takes this many times as long to kill.
const HARSH := 2.0
const SPONGE := 2.0
## Share of all damage or deaths that one ordinary enemy may take before it is named.
const HOG := 0.35
const FEW_KILLS := 5
## A change this big between before and after is worth a line of its own.
const SHIFT := 0.25
const SLOWER := 0.25


## [{output, seed, class}] -> the two reports.
static func read(jobs: Array) -> Dictionary:
	var play := PLAYTEST.new()
	var frames := FRAMES.new()
	for job: Dictionary in jobs:
		play.add(job.output, job.seed, job["class"], "regular")
		frames.add(job.output, str(job.name))
	return {"play": play, "frames": frames, "jobs": jobs.size()}


## Lines about `thing` ({kind, id, isnew}); `before` is {} when there is nothing to compare with. Findings start with "- ".
static func lines(thing: Dictionary, after: Dictionary, before: Dictionary = {}) -> PackedStringArray:
	var out := PackedStringArray()
	var now := _numbers(after)
	var was := _numbers(before) if not before.is_empty() else {}
	out.append("%s %s (%s): %d runs%s" % [thing.kind, thing.id, "new" if thing.isnew else "changed", int(after.jobs), ", and as many before the change" if not was.is_empty() else ""])
	if thing.kind == "enemy":
		_enemy(str(thing.id), after, before, out)
	for row: Array in [["died in", "died", "%.0f%%", 100.0], ["health bars lost", "bars", "%.1f", 1.0], ["minutes", "minutes", "%.1f", 1.0], ["ms a frame", "ms", "%.2f", 1.0]]:
		var text := ("  %-18s " + str(row[2])) % [row[0], float(now[row[1]]) * float(row[3])]
		if not was.is_empty():
			text += ("   before " + str(row[2])) % (float(was[row[1]]) * float(row[3]))
		out.append(text)
	if int(now.unfinished) > 0:
		out.append("- STUCK: %d of %d runs never got to the end" % [now.unfinished, after.jobs])
	if not was.is_empty():
		if float(now.died) - float(was.died) >= SHIFT:
			out.append("- DEADLIER: %.0f%% of the runs die, %.0f%% before" % [now.died * 100.0, was.died * 100.0])
		elif float(was.died) - float(now.died) >= SHIFT:
			out.append("- EASIER: %.0f%% of the runs die, %.0f%% before" % [now.died * 100.0, was.died * 100.0])
		elif _shift(now.bars, was.bars) >= SHIFT:
			out.append("- %s: %.1f health bars lost a run, %.1f before" % ["HARDER" if now.bars > was.bars else "EASIER", now.bars, was.bars])
		if float(was.ms) > 0.0 and float(now.ms) > float(was.ms) * (1.0 + SLOWER):
			out.append("- SLOWER: %.2f ms a frame, %.2f before (this machine, no graphics)" % [now.ms, was.ms])
	for line: String in (after.frames as RefCounted).call("findings"):
		out.append("- " + line)
	return out


static func _enemy(id: String, after: Dictionary, before: Dictionary, out: PackedStringArray) -> void:
	var here: Dictionary = (after.play as RefCounted).call("enemies")
	if not here.has(id):
		out.append("- NEVER MET: no run came across it, so nobody has tried it yet")
		return
	var it: Dictionary = here[id]
	var others: Array[Dictionary] = []
	for other: String in here:
		if other != id and bool(here[other].boss) == bool(it.boss) and int(here[other].kills) >= FEW_KILLS:
			others.append(here[other])
	out.append("  %d killed, %.0f%% of all damage, main cause of %d deaths" % [it.kills, it.damage_share * 100.0, it.deaths])
	var toll := float(it.damage) / maxi(1, int(it.kills))
	var text := "  %.0f damage for each one killed, %.1f s to kill" % [toll, it.ttk]
	var usual_toll := _middle(others, func(e: Dictionary) -> float: return float(e.damage) / maxi(1, int(e.kills)))
	var usual_ttk := _middle(others, func(e: Dictionary) -> float: return float(e.ttk))
	if not others.is_empty():
		text += "; its neighbours: %.0f and %.1f s" % [usual_toll, usual_ttk]
	var old: Dictionary = ((before.play as RefCounted).call("enemies") as Dictionary).get(id, {}) if not before.is_empty() else {}
	if not old.is_empty():
		text += "; before: %.0f and %.1f s" % [float(old.damage) / maxi(1, int(old.kills)), old.ttk]
	out.append(text)
	if bool(it.boss):
		return
	if int(it.kills) < FEW_KILLS:
		out.append("- HARDLY MET: only %d killed, too few to judge" % it.kills)
	if not others.is_empty() and toll > usual_toll * HARSH and int(it.kills) >= FEW_KILLS:
		out.append("- HITS HARD: %.1f times the damage its neighbours do for each one killed" % (toll / maxf(0.1, usual_toll)))
	if not others.is_empty() and it.ttk > usual_ttk * SPONGE and int(it.kills) >= FEW_KILLS:
		out.append("- SPONGE: takes %.1f times as long to kill as its neighbours" % (it.ttk / maxf(0.1, usual_ttk)))
	if it.damage_share >= HOG:
		out.append("- DAMAGE HOG: %.0f%% of everything that hurt came from it" % (it.damage_share * 100.0))
	if it.death_share >= HOG and int(it.deaths) >= 2:
		out.append("- KILLER: behind %d deaths, %.0f%% of them" % [it.deaths, it.death_share * 100.0])


## {died, bars, minutes, ms, unfinished}: averages over the runs.
static func _numbers(side: Dictionary) -> Dictionary:
	var out := {"died": 0.0, "bars": 0.0, "minutes": 0.0, "ms": 0.0, "unfinished": 0}
	var floors := 0
	for run: Dictionary in (side.play as RefCounted).get("runs"):
		if str(run.outcome) in PLAYTEST.STUCK or (run.floors as Array).is_empty():
			out.unfinished += 1
		for row: Dictionary in run.floors:
			floors += 1
			out.died += 1.0 if not (row.deaths as Array).is_empty() else 0.0
			out.bars += float(row.bars)
			out.minutes += float(row.time) / 60.0
	for key: String in ["died", "bars", "minutes"]:
		out[key] /= maxi(1, floors)
	var frames := 0
	for place: Dictionary in ((side.frames as RefCounted).get("places") as Dictionary).values():
		frames += int(place.frames)
		out.ms += float(place.total)
	out.ms /= maxi(1, frames)
	return out


static func _middle(of: Array[Dictionary], value: Callable) -> float:
	var all: Array[float] = []
	for each in of:
		all.append(float(value.call(each)))
	all.sort()
	return all[all.size() / 2] if not all.is_empty() else 0.0


static func _shift(now: float, was: float) -> float:
	return absf(now - was) / maxf(0.5, was)
