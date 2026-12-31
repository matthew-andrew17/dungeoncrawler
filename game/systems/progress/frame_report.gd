extends RefCounted
## Adds up the `[frames]` lines of bot runs (FrameLog) by place and says which place or fight is slow. Pure logic;
## every `dev.gd` command that plays the game prints it. No class_name and none used here: dev.gd loads this before
## a fresh clone's classes are registered.
## The times are a headless run's: the game's own work, without the graphics card, on the machine that ran it. So
## compare runs made on one machine, and read the limits as "worth a look", never as a failed check.

## The limits are for a machine that does FrameStats.yardstick in this many ms (the cloud one they were set on); on a
## slower or busier one they grow to match.
const YARDSTICK := 0.68
## Average ms a frame. The big campaign maps take 2.4 to 2.8; the Hollowmere Grounds slowdown Matt felt (2026-12-29)
## comes to 4.9 here.
const SLOW := 4.0
## Average ms a frame over the slowest second. A crowd on Mill Hill takes 5.
const SLOW_SECOND := 8.0
## One frame this long is a freeze you can see.
const FREEZE := 80.0
## A place this many times as slow as the usual one stands out, once it costs something at all.
const HEAVY := 2.0
const HEAVY_FROM := 3.0
const HEAVY_PLACES := 3
## Share of frames over the whole 16.7 ms.
const STUTTER := 0.005

## place -> {runs, frames, total, over, fight_frames, fight_total, p99, slowest, slowest_at, slowest_run, freezes (runs with one), worst, worst_run, yardstick (sum)}
var places := {}


## `run` says how to play it again ("fighter seed 100").
func add(output: String, run: String) -> void:
	for line in output.split("\n"):
		if not line.begins_with("[frames] "):
			continue
		var row: Variant = JSON.parse_string(line.substr(9))
		if not row is Dictionary or int(row.get("frames", 0)) <= 0:
			continue
		var p: Dictionary = places.get_or_add(str(row.place), {"runs": 0, "frames": 0, "total": 0.0, "over": 0, "bot": 0.0, "fight_frames": 0, "fight_total": 0.0,
			"p99": 0.0, "slowest": 0.0, "slowest_at": 0.0, "slowest_run": "", "freezes": 0, "yardstick": 0.0, "worst": {}, "worst_run": ""})
		p.runs += 1
		p.frames += int(row.frames)
		p.total += float(row.ms) * float(row.frames)
		p.over += int(row.over)
		p.bot += float(row.get("bot_ms", 0.0)) * float(row.frames)
		p.fight_frames += int(row.fight_frames)
		p.fight_total += float(row.fight_ms) * float(row.fight_frames)
		p.p99 = maxf(p.p99, float(row.p99))
		var yard := float(row.get("yardstick", YARDSTICK))
		p.yardstick += yard
		p.freezes += 1 if float(row.slowest) >= FREEZE * yard / YARDSTICK else 0
		if float(row.slowest) > float(p.slowest):
			p.slowest = float(row.slowest)
			p.slowest_at = float(row.get("slowest_at", 0.0))
			p.slowest_run = run
		if float((row.worst as Dictionary).get("ms", 0.0)) > float(p.worst.get("ms", 0.0)):
			p.worst = row.worst
			p.worst_run = run


static func average(p: Dictionary) -> float:
	return float(p.total) / maxi(1, int(p.frames))


## The average of the place in the middle: what is usual for these runs on this machine.
func usual() -> float:
	var all: Array[float] = []
	for id: String in places:
		all.append(average(places[id]))
	all.sort()
	return all[all.size() / 2] if not all.is_empty() else 0.0


func lines() -> PackedStringArray:
	var out := PackedStringArray()
	if places.is_empty():
		return out
	out.append("frame times (ms)       runs  average  in fights  1 in 100  slowest  over 16.7   bot   slowest second")
	for id: String in places:
		var p: Dictionary = places[id]
		out.append("%-22s %4d %8.1f %10.1f %9.1f %8.1f %9.2f%% %5.1f   %s" % [id, p.runs, average(p), float(p.fight_total) / maxi(1, int(p.fight_frames)),
			p.p99, p.slowest, 100.0 * int(p.over) / int(p.frames), float(p.bot) / int(p.frames), _second(p)])
	out.append("the game's own work on this machine, without the graphics card or the bot's thinking (\"bot\", on top): compare with runs made here")
	return out


## The findings, in plain words. Empty = nothing stands out.
func findings() -> PackedStringArray:
	var out := PackedStringArray()
	var typical := usual()
	for id: String in places:
		var p: Dictionary = places[id]
		var ms := average(p)
		var pace := float(p.yardstick) / int(p.runs) / YARDSTICK
		if ms >= SLOW * pace:
			out.append("SLOW PLACE: %s takes %.1f ms a frame on average." % [id, ms])
		elif places.size() >= HEAVY_PLACES and ms >= HEAVY_FROM * pace and ms >= typical * HEAVY:
			out.append("HEAVY PLACE: %s takes %.1f ms a frame, the usual place %.1f." % [id, ms, typical])
		if ms < SLOW * pace and float(p.worst.get("ms", 0.0)) >= SLOW_SECOND * pace:
			out.append("SLOW %s: %s, %s." % ["MOMENT" if (p.worst.get("hunting", {}) as Dictionary).is_empty() else "FIGHT", id, _second(p)])
		if int(p.freezes) > 0:
			out.append("FREEZE: %s stops for %.0f ms at %.0f s (%s); %d of %d runs have one." % [id, p.slowest, p.slowest_at, p.slowest_run, p.freezes, p.runs])
		if float(p.over) / int(p.frames) >= STUTTER:
			out.append("STUTTER: %.1f%% of the frames on %s miss 60 a second." % [100.0 * int(p.over) / int(p.frames), id])
	return out


static func _second(p: Dictionary) -> String:
	var w: Dictionary = p.worst
	if w.is_empty():
		return "-"
	var foes: Dictionary = w.get("hunting", {})
	var ids := foes.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return foes[a] > foes[b] if foes[a] != foes[b] else a < b)
	var parts := PackedStringArray()
	for id: String in ids.slice(0, 3):
		parts.append("%d %s" % [int(foes[id]), id])
	if ids.size() > 3:
		parts.append("others")
	return "%.1f ms at %.0f s (%s; %s)" % [w.ms, w.at, "fighting " + ", ".join(parts) if not parts.is_empty() else "no fight", p.worst_run]
