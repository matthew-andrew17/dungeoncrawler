extends SceneTree
## One entry point for developers, AI agents and CI. Every run is error-checked (see checked_run.gd):
## any SCRIPT ERROR / ERROR line, a timeout, a non-zero exit or missing expected output fails it.
##
##   godot --headless --path game -s res://tools/dev.gd -- <command> [args]
##
## Commands:
##   setup            import the project (the first command after cloning, and after adding class_name scripts)
##   test             unit tests
##   smoke [suite..]  bot smoke tests; suites: floor, floors3, coop, arena, season, classes, classes2, gravemark, bureau, campaign, prologue, human
##                    (default: all)
##   scenario [name..] in-game scripted UI / system checks; scenarios: menus, show, title, lot, dev, campaign (default: all)
##   ci               setup + test + every scenario + every smoke suite + the tour + the roll call (GitHub CI runs the same, split into jobs)
##   bench [N]        difficulty benchmark: the bot plays N full seasons (default 3) and prints the
##                    average damage taken, time and level per floor (should rise gently)
##   playtest [N] [--skill=casual|regular|expert] [--class=A,B,..] [game args..]
##                    balance playtest: bots that play like people (HumanBrain) play N seasons (default 4) per class
##                    (default: all six bases), several at a time, and the report says what a playtester would
##                    (PlaytestReport). e.g. playtest 4 --org=gravemark, or one campaign map:
##                    playtest 4 --campaign --campaign-map=test_grounds --level=3 --ranks=1 --items=4 --floors=1
##   playtest --from=my_runs.jsonl [--bots]
##                    the same report on a person's own floors (the game's save folder keeps them); --bots has the bots play the
##                    same floors and says which of them that person plays like
##   trial [N] [--base=origin/master] [--only=word,..] [--try=id,..]
##                    tries what this branch adds or changes in data/ (TrialPlan reads it from git): mortal human-like bots play N
##                    runs (default 3) wherever contestants meet it, here and as the game was at the base, and the report puts it next
##                    to its neighbours and next to before (TrialReport). It informs; only a script error fails it. Campaign
##                    maps are also played without gear, as on the walk back to a body. --try=groundskeeper,test_grounds tries
##                    those, changed or not (no before)
##   tour [--part=i/n] [--only=word,..]
##                    the human-like bot (which can't die here) plays every floor of every season and every campaign map, read
##                    from the data (TourPlan); a stop fails on an error, if the bot can't finish, or on a long freeze
##   rollcall FILE.. [--write]
##                    what no automated run met (RollCall), from the output that `--log=FILE` on tour, smoke and scenario
##                    writes: anything new in data/ that nothing reached fails. --write brings tests/roll_call.json up to date
##   balance [N]      M3 balance table: expected level, kit DPS and seconds-to-kill per class and enemy
##                    for depths 1..N (default 5), from the data (no game run)
##   run <args..>     any game run, error-checked (e.g. run --seed=7 --smoke-test --players=4)
##   dump <args..>    print a generated floor (forwards to tools/dump_floor.gd)
##   help             this text
##
## smoke, bench, playtest and run also print how long the bots' frames took by place, and which place or fight is
## slow (FrameReport); that never fails a run.

const CheckedRun = preload("res://tools/checked_run.gd")

const HEADLESS_GAME: Array[String] = ["--headless", "--fixed-fps", "60", "--disable-vsync", "--"]
## name: [game args, timeout seconds, expected output regex]
const SMOKE_SUITES := {
	# Bailouts: seasons start with none, and the unclassed folding-chair bot can lose a fight on floor 1.
	# Bot runs are frame-exact (the bot's coin flips are seeded, hit-stop counts frames), so a seed plays
	# the same every time, but any gameplay change can still tip one fight. These suites check
	# generate / play / descend, not balance.
	"floor": [["--smoke-test", "--seed=43", "--bailouts=2"], 300.0, "\\[smoke\\] result=descended"],
	"floors3": [["--smoke-test", "--seed=7", "--floors=3", "--bailouts=2"], 600.0, "\\[smoke\\] result=descended .*floors=3"],
	"coop": [["--smoke-test", "--seed=11", "--players=2", "--bailouts=2"], 300.0, "\\[smoke\\] result=descended"],
	"arena": [["--smoke-test", "--seed=42", "--arena"], 300.0, "\\[smoke\\] result=cleared"],
	# The whole Velocorp mini-season with the boss. Also checks the XP target: the bot ends floor 4
	# (i.e. reaches floor 5) at level 4-6 (M3 feedback rebalance; was 6-8). Three bailouts: since the
	# post-tutorial difficulty step (fifth M4 playtest) the bot often needs two, and bot combat isn't
	# frame-exact. This suite checks the season loop and XP pace, not balance; use bench for that.
	"season": [["--smoke-test", "--seed=15", "--floors=99", "--bailouts=3"], 900.0, "\\[smoke\\] result=victory .*levels=\\d+,\\d+,\\d+,[4-6],\\d+"],
	# Three bots with one class each (skills, mana, items and level-up offers all exercised).
	"classes": [["--smoke-test", "--seed=24", "--players=3", "--floors=2", "--class=fighter,pyromancer,hunter"], 600.0,
		"\\[smoke\\] result=descended .*floors=2 .*casts=[1-9]\\d* .*classes=fighter,pyromancer,hunter"],
	# The three newer bases (Bard, Rogue, Monk): their own suite so the older `classes` seed stays put.
	"classes2": [["--smoke-test", "--seed=19", "--players=3", "--floors=2", "--bailouts=2", "--class=bard,rogue,monk"], 600.0,
		"\\[smoke\\] result=descended .*floors=2 .*casts=[1-9]\\d* .*classes=bard,rogue,monk"],
	# Gravemark (M4): dark floors with lamps, pack leaders, HR reps raising ghouls from depth 2.
	"gravemark": [["--smoke-test", "--seed=12", "--floors=3", "--org=gravemark", "--class=hunter", "--bailouts=2"], 600.0,
		"\\[smoke\\] result=descended .*floors=3"],
	# The Bureau: Form 7B contracts on every floor, the Archive's silverfish, inkblots and shredders.
	"bureau": [["--smoke-test", "--seed=10", "--floors=2", "--org=bureau", "--class=fighter", "--bailouts=2"], 600.0,
		"\\[smoke\\] result=descended .*floors=2"],
	# Campaign step C3: a hand-built CampaignMap on the Grounds set, its quest and tickets done and left by its exit.
	# --god: this checks that the map builds, plays and travels; zone balance is not this suite's job.
	"campaign": [["--smoke-test", "--seed=7", "--floors=1", "--campaign", "--campaign-map=test_grounds", "--god"], 600.0,
		"\\[smoke\\] result=descended .*floors=1"],
	# The campaign's Prologue as a player meets it: a new campaign from the Vat to the camp's doorstep
	# (vat_room, old_lab, service_shaft, overflow_drain). --god: bots don't fetch their corpse, so one death
	# would leave the exit shut (the maps were tuned without it: a level-1 bot usually arrives alive).
	"prologue": [["--smoke-test", "--campaign", "--seed=7", "--floors=4", "--class=fighter", "--god"], 600.0,
		"\\[smoke\\] result=descended .*floors=4"],
	# A crate puzzle and a mirror puzzle, worked by a bot that really leans on crates and turns mirrors (--god: it
	# starts deep in a season; the mirror floor at the level a season gets there with, or a dungeon this tough outlasts it).
	# On about a third of seeds the bot backs into a corner of the mirror floor and dodges there for good; 3 is not one.
	"crates": [["--smoke-test", "--seed=5", "--org=velocorp", "--story-season=2", "--depth=3", "--floors=1", "--god"], 600.0,
		"\\[smoke\\] result=descended .*floors=1"],
	"mirrors": [["--smoke-test", "--seed=3", "--org=gravemark", "--story-season=1", "--depth=4", "--floors=1", "--level=4", "--ranks=2", "--god"], 600.0,
		"\\[smoke\\] result=descended .*floors=1"],
	# The human-like playtest bot (HumanBrain): it explores, fights, shops and leaves, and every floor prints its
	# [play] line for dev.gd playtest. --god: this checks the bot and the log, not whether it wins.
	"human": [["--smoke-test", "--human", "--seed=7", "--floors=2", "--class=fighter", "--god"], 600.0,
		"(?s)\\[play\\] \\{.*\\[play\\] \\{.*\\[smoke\\] result=descended .*floors=2"],
	# Campaign Act 2: the swallowed fields in the dark (a bell, a cow, a light puzzle), and the station (its sluice
	# wheels, its river and its own boss). Each is one map, played to its exit. (Station on seed 8: on 7 this bot swings at
	# rats through the wall of the Middle Race for good; eight other seeds and classes get through.)
	"lowfield": [["--smoke-test", "--seed=7", "--floors=1", "--campaign", "--campaign-map=floor_31", "--level=12", "--ranks=2", "--items=8", "--class=fighter", "--god"], 600.0,
		"\\[smoke\\] result=descended .*floors=1"],
	"station": [["--smoke-test", "--seed=8", "--floors=1", "--campaign", "--campaign-map=pumping_station", "--level=12", "--ranks=2", "--items=8", "--class=fighter", "--god"], 600.0,
		"\\[smoke\\] result=descended .*floors=1"],
	# Campaign Act 3: the canal (a lock, three lamps, a boom of crates) and the tower (a lift, call plates, the Chair).
	"quays": [["--smoke-test", "--seed=7", "--floors=1", "--campaign", "--campaign-map=canal_quays", "--level=13", "--ranks=2", "--items=8", "--class=hunter", "--god"], 600.0,
		"\\[smoke\\] result=descended .*floors=1"],
	"tower": [["--smoke-test", "--seed=7", "--floors=1", "--campaign", "--campaign-map=boards_tower", "--level=16", "--ranks=2", "--items=8", "--class=fighter", "--god"], 600.0,
		"\\[smoke\\] result=descended .*floors=1"],
}
## In-game scripted checks (world/scenario_runner.gd): they drive real UI buttons and systems that the
## bots never touch. Same format as SMOKE_SUITES.
const SCENARIO_SUITES := {
	# Every button on every Concierge tab and pause page, every loot box tier opened through its
	# button, then the level-up picker (M4 crash: a box row freed itself mid-press).
	"menus": [["--seed=7", "--class=hunter", "--items=10", "--ranks=2", "--scenario=menus"], 300.0,
		"\\[scenario\\] menus result=pass"],
	# Hype + finisher, patron tiers, box opening, and an HR rep raising ghouls up to its cap (M4 crash:
	# ghoul list prune).
	"show": [["--seed=13", "--org=gravemark", "--class=hunter", "--scenario=show"], 300.0,
		"\\[scenario\\] show result=pass"],
	# Title screen (pickers, every Options tab and button) -> New Season -> Casting Call -> in play.
	# Saves, settings and controls are redirected to user://scenario_* files.
	"title": [["--scenario=title"], 300.0, "\\[scenario\\] title result=pass"],
	# The Lot (M5): every booth, purchases, Stage Door -> outfitted season -> won -> Residuals ->
	# Retire -> back in The Lot. The career profile is in memory only.
	"lot": [["--scenario=lot"], 300.0, "\\[scenario\\] lot result=pass"],
	# Options > Game: Dev tools, Reset career (in memory), launcher -> floor 3 -> Dev Tools page -> floor 4.
	"dev": [["--scenario=dev"], 300.0, "\\[scenario\\] dev result=pass"],
	# Every boss's signature (BossSignature), short and whole, in a real locked arena: it runs and cleans up,
	# it catches a contestant who stands still, and one who reads the floor gets through.
	"bosses": [["--seed=7", "--depth=3", "--class=fighter", "--scenario=bosses"], 300.0, "\\[scenario\\] bosses result=pass"],
	# Every class and subclass uses every attack it has, and each attack does what sets it apart (AttackChecks).
	"attacks": [["--seed=7", "--depth=3", "--class=fighter", "--scenario=attacks"], 300.0, "\\[scenario\\] attacks result=pass"],
	# Furniture stops contestants and lets wide mobs by, and barrels burst, burn and hurt everybody (PropChecks).
	"props": [["--seed=7", "--depth=3", "--class=fighter", "--scenario=props"], 300.0, "\\[scenario\\] props result=pass"],
	"campaign": [["--scenario=campaign", "--campaign", "--seed=5"], 300.0, "\\[scenario\\] campaign result=pass"],
	# The ones that open windows, again with the largest text: whatever opens has to fit the screen and still work (WindowWatch).
	"menus_large": [["--seed=7", "--class=hunter", "--items=10", "--ranks=2", "--scenario=menus", "--text-size=1.5"], 300.0,
		"\\[scenario\\] menus result=pass"],
	"show_large": [["--seed=13", "--org=gravemark", "--class=hunter", "--scenario=show", "--text-size=1.5"], 300.0,
		"\\[scenario\\] show result=pass"],
	"title_large": [["--scenario=title", "--text-size=1.5"], 300.0, "\\[scenario\\] title result=pass"],
	"lot_large": [["--scenario=lot", "--text-size=1.5"], 300.0, "\\[scenario\\] lot result=pass"],
	"campaign_large": [["--scenario=campaign", "--campaign", "--seed=5", "--text-size=1.5"], 300.0, "\\[scenario\\] campaign result=pass"],
}


## The `[met]` lines of this command's runs (ContentLog), for `rollcall`; `--log=FILE` keeps them.
var _logged := ""
var _log_path := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var command := args[0] if not args.is_empty() else "help"
	var rest := PackedStringArray()
	for arg in args.slice(1):
		if arg.begins_with("--log="):
			_log_path = arg.get_slice("=", 1)
		else:
			rest.append(arg)
	var ok := true
	match command:
		"setup":
			ok = _setup()
		"test":
			ok = _test()
		"smoke":
			ok = _smoke(rest)
		"scenario":
			ok = _scenario(rest)
		"ci":
			ok = _setup() and _test() and _scenario(PackedStringArray()) and _smoke(PackedStringArray()) and _tour(PackedStringArray()) \
				and _roll_call(_logged)
		"bench":
			ok = _bench(int(rest[0]) if not rest.is_empty() and rest[0].is_valid_int() else 3)
		"playtest":
			ok = _playtest(rest)
		"trial":
			ok = _trial(rest)
		"tour":
			ok = _tour(rest)
		"rollcall":
			for path in rest:
				if path != "--write":
					_logged += FileAccess.get_file_as_string(path) + "\n"
			ok = _roll_call(_logged, "--write" in rest)
		"balance":
			_balance(int(rest[0]) if not rest.is_empty() and rest[0].is_valid_int() else 5)
		"run":
			var game_args := PackedStringArray(HEADLESS_GAME)
			game_args.append_array(rest)
			var check := CheckedRun.new()
			ok = check.run("run", game_args, 900.0, "", true)
			_print_frames([[check.output, "this run"]])
		"dump":
			var dump_args := PackedStringArray(["--headless", "-s", "res://tools/dump_floor.gd", "--"])
			dump_args.append_array(rest)
			ok = CheckedRun.new().run("dump", dump_args, 300.0, "", true)
		_:
			print(_help())
			ok = command == "help"
	if _log_path != "":
		var file := FileAccess.open(_log_path, FileAccess.WRITE)
		if file:
			file.store_string(_logged)
		else:
			print("[dev] can't write %s" % _log_path)
			ok = false
	print("[dev] %s: %s" % [command, "OK" if ok else "FAILED"])
	quit(0 if ok else 1)


func _balance(depths: int) -> void:
	var enemies: Array = []
	for file in DirAccess.get_files_at("res://data/enemies"):
		if file.ends_with(".tres"):
			enemies.append(load("res://data/enemies/" + file))
	# Untyped on purpose: dev.gd must parse on a fresh clone, before the import has registered the
	# project's class_name scripts, or `setup` itself could never run.
	var balance_sim: Script = load("res://systems/build/balance_sim.gd")
	var org: Resource = load("res://data/orgs/velocorp.tres")
	var header := "depth  lvl  class          dps"
	for e: Resource in enemies:
		header += "  %16s" % String(e.id)
	print(header + "   (seconds to kill)")
	for row: Dictionary in balance_sim.call("table", enemies, org, depths):
		var line := "%5d  %3d  %-12s %5.1f" % [row.depth, row.level, row["class"], row.dps]
		for e: Resource in enemies:
			line += "  %16.1f" % float(row[String(e.id)])
		print(line)
	print("\npromotion check (kit DPS with three skills slotted, bonus and downside included)")
	for level in [3, 6]:
		for row: Dictionary in balance_sim.call("promotion_table", level):
			print("  lvl %d  %-10s %-16s %5.1f  %4.0f%% of base" % [level, row.base, row["sub"] if row["sub"] != &"" else "(stay base)", row.dps, row.vs_base * 100.0])


func _setup() -> bool:
	return CheckedRun.new().run("import", PackedStringArray(["--headless", "--import"]), 300.0)


func _test() -> bool:
	return CheckedRun.new().run("unit tests", PackedStringArray(["--headless", "-s", "res://tests/run_tests.gd"]),
		900.0, "\\d+ tests, 0 failed")


func _smoke(names: PackedStringArray) -> bool:
	return _suites("smoke", SMOKE_SUITES, names)


func _scenario(names: PackedStringArray) -> bool:
	return _suites("scenario", SCENARIO_SUITES, names)


func _suites(kind: String, table: Dictionary, names: PackedStringArray) -> bool:
	if names.is_empty():
		names = PackedStringArray(table.keys())
	var ok := true
	var played := []
	for suite_name in names:
		if not table.has(suite_name):
			print("[dev] unknown %s suite '%s' (known: %s)" % [kind, suite_name, ", ".join(table.keys())])
			return false
		var suite: Array = table[suite_name]
		var game_args := PackedStringArray(HEADLESS_GAME)
		game_args.append_array(suite[0])
		var check := CheckedRun.new()
		ok = check.run(kind + " " + suite_name, game_args, suite[1], suite[2]) and ok
		played.append([check.output, "smoke " + suite_name])
		_keep_met(check.output)
	_print_frames(played)
	return ok


## How long the frames of these bot runs took ([output, how to play it again] each), and what is slow. Never fails a
## run: the numbers are this machine's. Loaded here, not preloaded: dev.gd must parse on a fresh clone (see _balance).
func _print_frames(played: Array) -> void:
	var report: RefCounted = (load("res://systems/progress/frame_report.gd") as Script).new()
	for p: Array in played:
		report.call("add", p[0], p[1])
	for line: String in report.call("lines"):
		print("[frames] " + line)
	for line: String in report.call("findings"):
		print("[frames] - " + line)


func _bench(seasons: int) -> bool:
	var re := RegEx.create_from_string("\\[bench\\] depth=(\\d+) time=([\\d.]+)s damage_taken=(\\d+) kills=(\\d+) level=(\\d+) potions_used=\\d+ gold_earned=(\\d+)")
	var totals := {}
	var wins := 0
	var played := []
	for i in seasons:
		var game_args := PackedStringArray(HEADLESS_GAME)
		game_args.append_array(["--smoke-test", "--seed=%d" % (100 + i), "--floors=99"])
		var check := CheckedRun.new()
		var ok := check.run("bench season %d" % (i + 1), game_args, 900.0, "\\[smoke\\] result=victory")
		if not ok and not check.errors.is_empty():
			return false
		wins += 1 if ok else 0
		played.append([check.output, "seed %d" % (100 + i)])
		for m in re.search_all(check.output):
			var depth := int(m.get_string(1))
			var t: Array = totals.get(depth, [0, 0.0, 0.0, 0.0, 0.0])
			totals[depth] = [t[0] + 1, t[1] + float(m.get_string(2)), t[2] + float(m.get_string(3)), t[3] + float(m.get_string(5)),
				t[4] + float(m.get_string(6))]
	print("[bench] %d/%d seasons won" % [wins, seasons])
	print("[bench] depth | runs | avg time | avg damage taken | avg level at exit | avg gold earned so far")
	var depths := totals.keys()
	depths.sort()
	for depth: int in depths:
		var t: Array = totals[depth]
		print("[bench] %5d | %4d | %7.1fs | %16.1f | %17.1f | %6.0f" % [depth, t[0], t[1] / t[0], t[2] / t[0], t[3] / t[0], t[4] / t[0]])
	_print_frames(played)
	return true


const PLAYTEST_CLASSES := "fighter,pyromancer,hunter,bard,rogue,monk"
const PLAYTEST_SEED := 100


## Runs the seasons side by side (threads that each watch one child Godot), then adds them up. Only a script error
## fails it: losing is what it is there to see.
func _playtest(rest: PackedStringArray) -> bool:
	var seeds := 4
	var first_seed := PLAYTEST_SEED
	var skill := "regular"
	var classes := PLAYTEST_CLASSES
	var extra := PackedStringArray()
	for arg in rest:
		if arg.begins_with("--from="):
			return _playtest_person(arg.get_slice("=", 1), "--bots" in rest)
	for arg in rest:
		if arg.is_valid_int():
			seeds = maxi(1, int(arg))
		elif arg.begins_with("--skill="):
			skill = arg.get_slice("=", 1)
		elif arg.begins_with("--class="):
			classes = arg.get_slice("=", 1)
		elif arg.begins_with("--seed="):
			first_seed = int(arg.get_slice("=", 1))
		else:
			extra.append(arg)
	if not skill in ["casual", "regular", "expert"]:
		print("[dev] unknown skill '%s' (known: casual, regular, expert)" % skill)
		return false
	if not Array(extra).any(func(a: String) -> bool: return a.begins_with("--floors=")):
		extra.append("--floors=99")
	var jobs: Array[Dictionary] = []
	for i in seeds:
		for klass in classes.split(",", false):
			var job_args := PackedStringArray(["--smoke-test", "--human=" + skill, "--seed=%d" % (first_seed + i), "--class=" + klass])
			job_args.append_array(extra)
			jobs.append({"name": "%s seed %d" % [klass, first_seed + i], "seed": first_seed + i, "class": klass, "args": job_args})
	print("[playtest] %d runs as a %s player, %d at a time" % [jobs.size(), skill, _lanes()])
	_side_by_side(jobs)
	# Loaded here, not preloaded: dev.gd must parse on a fresh clone (see _balance).
	var report: RefCounted = (load("res://systems/progress/playtest_report.gd") as Script).new()
	var frames: RefCounted = (load("res://systems/progress/frame_report.gd") as Script).new()
	var ok := true
	for job in jobs:
		report.call("add", job.output, job.seed, job["class"], skill)
		frames.call("add", job.output, "%s seed %d" % [job["class"], job.seed])
		ok = ok and (job.errors as PackedStringArray).is_empty()
	print("")
	for line: String in report.call("lines"):
		print("[playtest] " + line)
	print("[playtest]")
	for line: String in frames.call("lines"):
		print("[playtest] " + line)
	var findings: PackedStringArray = report.call("findings")
	findings.append_array(frames.call("findings"))
	print("[playtest]\n[playtest] WHAT STANDS OUT")
	for line in findings:
		print("[playtest] - " + line)
	if findings.is_empty():
		print("[playtest] nothing, by the limits in PlaytestReport and FrameReport")
	return ok


func _lanes() -> int:
	return clampi(OS.get_processor_count() - 1, 1, 8)


## A person's floors (PlaytestLog.MY_RUNS), in the same report as the bots'; with --bots, the bots of each skill then play the same
## floors with the same class and level, to see which of them that person plays like.
func _playtest_person(path: String, with_bots: bool) -> bool:
	var script: Script = load("res://systems/progress/playtest_report.gd")
	var rows: Array[Dictionary] = script.call("person_rows", FileAccess.get_file_as_string(path))
	if rows.is_empty():
		print("[playtest] no floors in %s" % path)
		return false
	var report: RefCounted = script.new()
	report.call("add_person", rows)
	for line: String in report.call("lines"):
		print("[playtest] " + line)
	for line: String in report.call("findings"):
		print("[playtest] - " + line)
	if not with_bots:
		return true
	var jobs: Array[Dictionary] = []
	for skill: String in ["casual", "regular", "expert"]:
		for i in rows.size():
			var row := rows[i]
			if not str(row.result) in ["cleared", "victory", "died"]:
				continue
			var args := PackedStringArray(["--smoke-test", "--human=" + skill, "--floors=1", "--seed=%s" % row.run, "--ranks=2", "--items=%d" % (int(row.level_in) * 2),
				"--level=%d" % maxi(1, int(row.level_in))])
			args.append_array(PackedStringArray(row.again))
			if str(row["class"]) != "contestant":
				args.append("--class=" + str(row["class"]))
			jobs.append({"name": "%s at %s" % [skill, row.place], "args": args, "skill": skill, "row": i})
	print("[playtest] %d bot runs over the same floors, %d at a time" % [jobs.size(), _lanes()])
	_side_by_side(jobs)
	for line: String in script.call("likeness", rows, jobs):
		print("[playtest] " + line)
	return true



## Plays jobs ({"name", "args"}) several at a time (threads that each watch one child Godot) and puts "output" and
## "errors" in each.
func _side_by_side(jobs: Array[Dictionary]) -> void:
	var queue := {"next": 0}
	var mutex := Mutex.new()
	var threads: Array[Thread] = []
	for lane in mini(_lanes(), jobs.size()):
		var thread := Thread.new()
		thread.start(_lane.bind(jobs, queue, mutex))
		threads.append(thread)
	for thread in threads:
		thread.wait_to_finish()


func _lane(jobs: Array[Dictionary], queue: Dictionary, mutex: Mutex) -> void:
	while true:
		mutex.lock()
		var i: int = queue.next
		queue.next = i + 1
		mutex.unlock()
		if i >= jobs.size():
			return
		var job := jobs[i]
		var game_args := PackedStringArray(HEADLESS_GAME)
		game_args.append_array(job.args)
		var check := CheckedRun.new()
		check.quiet = true
		check.project = str(job.get("project", ""))
		check.run(str(job.name), game_args, 900.0)
		job.output = check.output
		job.errors = check.errors


## What a branch adds or changes, tried where players meet it, now and before (TrialPlan, TrialReport).
func _trial(rest: PackedStringArray) -> bool:
	var plan: Script = load("res://systems/progress/trial_plan.gd")
	var report: Script = load("res://systems/progress/trial_report.gd")
	var seeds := 3
	var base := "origin/master"
	var only := PackedStringArray()
	var tried := PackedStringArray()
	for arg in rest:
		if arg.is_valid_int():
			seeds = maxi(1, int(arg))
		elif arg.begins_with("--try="):
			tried = arg.get_slice("=", 1).split(",", false)
		elif arg.begins_with("--base="):
			base = arg.get_slice("=", 1)
		elif arg.begins_with("--only="):
			only = arg.get_slice("=", 1).split(",", false)
		else:
			print("[dev] unknown trial option '%s'" % arg)
			return false
	var from := _git(["merge-base", base, "HEAD"]).strip_edges()
	if from == "":
		print("[trial] git can't find where this branch left %s" % base)
		return false
	var diff := _git(["diff", "--name-status", "--no-renames", "--relative", from, "--", "data"]).split("\n", false)
	for path in _git(["ls-files", "--others", "--exclude-standard", "--", "data"]).split("\n", false):
		diff.append("A\t" + path)
	var things: Array[Dictionary] = plan.call("things", diff)
	for line in diff:
		var path := line.get_slice("\t", 1)
		if path.begins_with("data/stories/"):
			things.append_array(plan.call("seasons_changed", path.get_file().get_basename(), _git(["show", "%s:game/%s" % [from, path]]),
				FileAccess.get_file_as_string("res://" + path)))
	if not tried.is_empty():
		things = plan.call("named", tried)
		if things.size() < tried.size():
			print("[trial] data/ doesn't have all of %s" % ", ".join(tried))
			return false
	if not only.is_empty():
		things = things.filter(func(t: Dictionary) -> bool: return Array(only).any(func(w: String) -> bool: return str(t.id).contains(w)))
	if things.is_empty():
		print("[trial] nothing in data/ that a contestant would meet differs from %s" % base)
		return true
	var was := "" if not tried.is_empty() or things.all(func(t: Dictionary) -> bool: return t.isnew) else _checkout(from)
	# One run can show several things: the same place, class and seed is played once a side.
	var jobs := {}
	for thing in things:
		thing.now = []
		thing.before = []
		for run: Dictionary in plan.call("runs", thing, seeds):
			for side: String in (["now", "before"] if was != "" and not thing.isnew and not run.gown else ["now"]):
				var key := side + " ".join(run.args)
				if not jobs.has(key):
					jobs[key] = run.merged({"project": was if side == "before" else "", "name": "%s: %s" % [side, run.name]}, true)
				(thing[side] as Array).append(jobs[key])
	var all: Array[Dictionary] = []
	all.assign(jobs.values())
	print("[trial] %d things to try, %d runs, %d at a time" % [things.size(), all.size(), _lanes()])
	_side_by_side(all)
	var ok := true
	for job in all:
		if not (job.errors as PackedStringArray).is_empty() and not job.name.begins_with("before"):
			print("[trial] FAIL %s: %s" % [job.name, job.errors[0]])
			ok = false
	print("")
	for thing in things:
		# A run that broke says nothing about the change.
		thing.before = (thing.before as Array).filter(func(j: Dictionary) -> bool: return (j.errors as PackedStringArray).is_empty())
		if (thing.now as Array).is_empty():
			print("[trial] %s %s: no floor or map has it" % [thing.kind, thing.id])
			continue
		var bare: Array = (thing.now as Array).filter(func(j: Dictionary) -> bool: return j.gown)
		for side: String in ["now", "before"]:
			thing[side] = (thing[side] as Array).filter(func(j: Dictionary) -> bool: return not j.gown)
		for line: String in report.call("lines", thing, report.call("read", thing.now), report.call("read", thing.before) if not (thing.before as Array).is_empty() else {}):
			print("[trial] " + line)
		if not bare.is_empty():
			var geared: Array = (thing.now as Array).filter(func(j: Dictionary) -> bool: return bare.any(func(b: Dictionary) -> bool: return b.place == j.place))
			for line: String in report.call("gown_lines", thing, report.call("read", geared), report.call("read", bare)):
				print("[trial] " + line)
		print("[trial]     again: dev.gd -- run %s" % " ".join(thing.now[0].args))
	return ok


func _git(args: PackedStringArray) -> String:
	var out := []
	var all := PackedStringArray(["-C", ProjectSettings.globalize_path("res://")])
	all.append_array(args)
	return str(out[0]) if OS.execute("git", all, out) == 0 and not out.is_empty() else ""


## The game as it was at `commit`, imported, next to this project's other temporary files; "" if that can't be done.
func _checkout(commit: String) -> String:
	var folder := OS.get_cache_dir().path_join("dungeon-trial-" + commit.left(12))
	if not DirAccess.dir_exists_absolute(folder):
		print("[trial] fetching the game as it was at %s" % commit.left(12))
		_git(["worktree", "prune"])
		_git(["worktree", "add", "--detach", folder, commit])
	var game := folder.path_join("game")
	if not FileAccess.file_exists(game.path_join("project.godot")):
		print("[trial] git couldn't check it out, so there is no before to compare with")
		return ""
	if not DirAccess.dir_exists_absolute(game.path_join(".godot/imported")):
		var check := CheckedRun.new()
		check.project = game
		check.quiet = true
		if not check.run("import the old game", PackedStringArray(["--headless", "--import"]), 600.0):
			print("[trial] the old game can't be imported, so there is no before to compare with")
			return ""
	return game


## Every place in the game, played to its end (TourPlan, TourReport).
func _tour(rest: PackedStringArray) -> bool:
	var plan: Script = load("res://systems/progress/tour_plan.gd")
	var report: Script = load("res://systems/progress/tour_report.gd")
	var stops: Array[Dictionary] = plan.call("stops")
	for arg in rest:
		if arg.begins_with("--part="):
			var part := int(arg.get_slice("=", 1).get_slice("/", 0))
			var of := int(arg.get_slice("/", 1))
			if of < 1 or part < 1 or part > of:
				print("[dev] --part=i/n, with i from 1 to n")
				return false
			stops = plan.call("share", stops, part, of)
		elif arg.begins_with("--only="):
			var words := arg.get_slice("=", 1).split(",", false)
			stops = stops.filter(func(s: Dictionary) -> bool: return Array(words).any(func(w: String) -> bool: return str(s.name).contains(w)))
		else:
			print("[dev] unknown tour option '%s'" % arg)
			return false
	if stops.is_empty():
		print("[tour] no such place")
		return false
	print("[tour] %d places, %d at a time" % [stops.size(), _lanes()])
	_side_by_side(stops)
	var again: Array[Dictionary] = []
	for stop in stops:
		if not (report.call("freeze", stop.output) as Dictionary).is_empty():
			again.append({"name": stop.name, "args": stop.args, "first": report.call("freeze", stop.output)})
	if not again.is_empty():
		print("[tour] %d of them froze: once more, to tell the game from the machine" % again.size())
		_side_by_side(again)
	var bad := PackedStringArray()
	var played := []
	for stop in stops:
		var trouble := str(report.call("problem", stop.output, stop.errors))
		for second in again:
			if second.name == stop.name and trouble == "" and report.call("is_real", second.first, report.call("freeze", second.output)):
				trouble = "the game freezes for %.0f ms at %.0f s" % [second.first.ms, second.first.at]
		print("[tour] %s %s (%s)%s" % ["ok  " if trouble == "" else "FAIL", stop.name, stop["class"], ": " + trouble if trouble != "" else ""])
		if trouble != "":
			bad.append("%s: %s\n[tour]     dev.gd -- run %s" % [stop.name, trouble, " ".join(stop.args)])
		played.append([stop.output, str(stop.name)])
		_keep_met(stop.output, str(stop.name))
	_print_frames(played)
	print("[tour] %d of %d places are fine" % [stops.size() - bad.size(), stops.size()])
	for line in bad:
		print("[tour] - " + line)
	return bad.is_empty()


func _keep_met(output: String, stop: String = "") -> void:
	for line in output.split("\n"):
		if line.begins_with("[met] "):
			var row: Variant = JSON.parse_string(line.substr(6))
			if row is Dictionary:
				row.stop = stop
				_logged += "[met] %s\n" % JSON.stringify(row)


## What is new and the runs in `output` never met (RollCall).
func _roll_call(output: String, write: bool = false) -> bool:
	var roll: Script = load("res://systems/progress/roll_call.gd")
	var all: Dictionary = roll.call("expected")
	var seen: Dictionary = roll.call("met", output)
	var book: Dictionary = roll.call("book")
	if write:
		book = roll.call("updated", all, seen, book)
		FileAccess.open("res://tests/roll_call.json", FileAccess.WRITE).store_string(JSON.stringify(book, "\t") + "\n")
	var found: Dictionary = roll.call("compare", all, seen, book)
	for kind: String in all:
		var hits := 0
		for id: String in all[kind]:
			hits += 1 if seen[kind].has(id) else 0
		print("[rollcall] %-8s %d of %d met" % [kind, hits, all[kind].size()])
	for line: String in found.quiet:
		print("[rollcall] met before, not this time: " + line)
	for line: String in found.closed:
		print("[rollcall] a gap that is closed now (record it with --write): " + line)
	for line: String in found.new:
		print("[rollcall] met for the first time (record it with --write): " + line)
	for line: String in found.stale:
		print("[rollcall] FAIL no longer exists (--write takes it out of tests/roll_call.json): " + line)
	for line: String in found.missing:
		print("[rollcall] FAIL new, and no automated run met it: " + line)
	return (found.missing as PackedStringArray).is_empty() and (found.stale as PackedStringArray).is_empty()


func _help() -> String:
	var lines := PackedStringArray()
	var source := (get_script() as Script).source_code
	for line in source.split("\n"):
		if line.begins_with("##"):
			lines.append(line.substr(3) if line.length() > 2 else "")
		elif not lines.is_empty():
			break
	return "\n".join(lines)
