extends TestCase
## Frame times of bot runs: the sums (FrameStats) and what the report makes of them (FrameReport).

const REPORT := preload("res://systems/progress/frame_report.gd")


func _line(place: String, ms: float, over: Dictionary = {}) -> String:
	var row := {"place": place, "frames": 1000, "ms": ms, "p99": ms * 2.0, "slowest": ms * 3.0, "over": 0, "fight_frames": 500, "fight_ms": ms,
		"worst": {"ms": ms, "at": 12.0, "hunting": {"rat": 2, "clerk": 5}}}
	row.merge(over, true)
	return "noise\n[frames] %s\n[smoke] result=victory" % JSON.stringify(row)


func _report(lines: Array) -> RefCounted:
	var report := REPORT.new()
	for line: String in lines:
		report.add(line, "bard seed 3")
	return report


func test_stats_add_up_and_find_the_slowest_second() -> void:
	var stats := FrameStats.new()
	var windows := 0
	for i in FrameStats.WINDOW * 3:
		if stats.add(20.0 if i / FrameStats.WINDOW == 1 else 2.0):
			windows += 1
			stats.end_window(windows == 2, float(windows), func() -> Dictionary: return {"note": windows})
	assert_eq(windows, 3)
	var row := stats.row()
	assert_eq(row.frames, FrameStats.WINDOW * 3)
	assert_almost(row.ms, 8.0)
	assert_eq(row.over, FrameStats.WINDOW, "only the slow second misses 60 a second")
	assert_eq(row.fight_frames, FrameStats.WINDOW)
	assert_almost(row.fight_ms, 20.0)
	assert_almost(row.worst.ms, 20.0)
	assert_almost(row.worst.at, 2.0)
	assert_eq(row.worst.note, 2)


func test_the_bots_thinking_is_kept_apart() -> void:
	var stats := FrameStats.new()
	stats.add(2.0, 6.0)
	stats.add(2.0)
	assert_almost(stats.row().ms, 2.0)
	assert_almost(stats.row().bot_ms, 3.0)
	assert_true(_report([_line("a", 2.0, {"bot_ms": 30.0})]).findings().is_empty(), "a slow bot isn't a slow game")


func test_percentiles() -> void:
	var stats := FrameStats.new()
	for i in 100:
		stats.add(500.0 if i == 99 else 1.05)
	assert_almost(stats.percentile(0.99), 1.1)
	assert_almost(stats.percentile(1.0), 200.0, 0.01)
	assert_almost(FrameStats.new().percentile(0.99), 0.0)


func test_quick_places_have_no_findings() -> void:
	var report := _report([_line("a", 2.0), _line("b", 2.2), _line("c", 3.0)])
	assert_eq(report.findings(), PackedStringArray())
	assert_eq(report.lines().size(), 5, "a header, a line a place and the caveat")
	assert_eq(REPORT.new().lines().size(), 0, "no frames, nothing to print")


func test_slow_places_and_fights_are_named() -> void:
	var slow: String = "\n".join(_report([_line("a", 12.0)]).findings())
	assert_true(slow.contains("SLOW PLACE: a"), slow)
	assert_false(slow.contains("SLOW FIGHT"), "said once")
	var heavy: String = "\n".join(_report([_line("a", 1.5), _line("b", 1.5), _line("c", 3.5)]).findings())
	assert_true(heavy.contains("HEAVY PLACE: c"), heavy)
	var fight: String = "\n".join(_report([_line("a", 2.0), _line("a", 2.0, {"worst": {"ms": 11.0, "at": 40.0, "hunting": {"rat": 2, "clerk": 5}}})]).findings())
	assert_true(fight.contains("SLOW FIGHT: a, 11.0 ms at 40 s (fighting 5 clerk, 2 rat; bard seed 3)"), fight)
	assert_true("\n".join(_report([_line("a", 2.0, {"over": 20})]).findings()).contains("STUTTER"))


func test_a_freeze_is_told_apart_from_a_slow_second() -> void:
	var stats := FrameStats.new()
	for i in FrameStats.WINDOW:
		if stats.add(500.0 if i == 30 else 2.0):
			stats.end_window(false, 1.0, func() -> Dictionary: return {})
	assert_almost(stats.row().worst.ms, 2.0)
	assert_almost(stats.row().slowest_at, 0.5)
	var says: String = "\n".join(_report([_line("a", 2.0, {"slowest": 470.0, "slowest_at": 287.0}), _line("a", 2.0)]).findings())
	assert_eq(says, "FREEZE: a stops for 470 ms at 287 s (bard seed 3); 1 of 2 runs have one.")


func test_limits_follow_the_machine() -> void:
	var slower := {"yardstick": REPORT.YARDSTICK * 2.0}
	assert_true(_report([_line("a", 6.0, slower)]).findings().is_empty(), "twice as slow a machine, twice the limit")
	assert_false(_report([_line("a", 6.0)]).findings().is_empty())


func test_runs_of_one_place_are_averaged_by_frames() -> void:
	var report := _report([_line("a", 2.0), _line("a", 6.0, {"frames": 3000})])
	assert_eq(report.places.a.runs, 2)
	assert_almost(REPORT.average(report.places.a), 5.0)
