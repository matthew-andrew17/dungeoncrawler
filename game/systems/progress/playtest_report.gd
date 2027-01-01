class_name PlaytestReport
extends RefCounted
## Adds up the `[play]` lines of many HumanBrain runs (PlaytestLog) and says what a playtester would: where
## people die and to what, whether there was any way to heal, what is a sponge or a pushover, whether gold had
## anywhere to go, which class is behind. Pure logic; `dev.gd -- playtest` prints it.
## The limits below are judgement calls about a REGULAR player; change them here, not in the wording.

## Too few tries at something say nothing about it.
const MIN_RUNS := 4
const MIN_KILLS := 12
## Share of the runs reaching a floor that end there.
const WALL := 0.4
## Nobody dies, and the average player never drops below this share of health.
const PUSHOVER := 0.55
## Share of visits where health fell below half with no potion in hand.
const NO_POTION := 0.5
## Potions found, bought or boxed per floor over the first floors.
const EARLY_FLOORS := 2
const EARLY_POTIONS := 0.5
## One enemy's share of all damage, or of all deaths.
const DAMAGE_HOG := 0.35
const DEATH_HOG := 0.35
## One blow's share of a full health bar. The bots step out of most slow swings, so an enemy like this can look harmless in
## every total here and still end a person's run in two (the Groundskeeper, 2026-12-31).
const HEAVY_BLOW := 0.5
const SPONGE := 7.0
const BOSS_SPONGE := 90.0
const POPS := 0.35
## Share of the gold brought to the shop that comes out again.
const HOARD := 0.6
const HOARD_GOLD := 120
const CLASS_GAP := 1.0
const LEVEL_RUSH := 2.5
const LONG_QUIET := 60.0
## Share of visits still on the floor when the strike timer runs out.
const LATE := 0.3
## A bot never stops to read, think or look around. A person needs its time on a floor times PACE, plus reading at
## WORDS_PER_MINUTE, a card per level and a browse in the Green Room (seconds). Set so that a Velocorp season
## comes to the 20 minutes or so it takes Matt.
const PACE := 1.5
const WORDS_PER_MINUTE := 180.0
const LEVEL_SECONDS := 10.0
const SHOP_SECONDS := 60.0
## How far a season may be from the minutes it's billed as (StoryBook.minutes).
const LENGTH_SLACK := 0.25
## Results that say the bot got lost, not that the game is hard.
const STUCK: Array[String] = ["stuck", "timeout", "crashed", "left"]

## {"seed", "class", "skill", "outcome", "floors": [PlaytestLog rows]}
var runs: Array[Dictionary] = []


## The `[play]` rows in a run's output, in order.
static func parse(output: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line in output.split("\n"):
		if line.begins_with("[play] "):
			var row: Variant = JSON.parse_string(line.substr(7))
			if row is Dictionary:
				out.append(row)
	return out


func add(output: String, seed_: int, klass: String, skill: String) -> void:
	var found := RegEx.create_from_string("\\[smoke\\] result=(\\w+)").search(output)
	runs.append({"seed": seed_, "class": klass, "skill": skill, "outcome": found.get_string(1) if found else "crashed", "floors": parse(output)})


## A person's floors, one JSON row a line (PlaytestLog.MY_RUNS); a line that can't be read is left out.
static func person_rows(text: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line in text.split("\n", false):
		var json := JSON.new()
		if json.parse(line) == OK and json.data is Dictionary and (json.data as Dictionary).has("place"):
			out.append(json.data)
	return out


## Floors of one season or campaign (the same seed, one after another) make a run.
func add_person(rows: Array[Dictionary]) -> void:
	var last := ""
	for row in rows:
		var key := "%s %s" % [row.get("run", ""), str(row.place).get_slice(" floor", 0)]
		if key != last or int(row.depth) == 1:
			runs.append({"seed": int(str(row.get("run", "0"))), "class": str(row["class"]), "skill": str(row.skill), "outcome": "", "floors": []})
		last = key
		(runs[-1].floors as Array).append(row)
		runs[-1].outcome = {"cleared": "descended", "left": "left"}.get(str(row.result), str(row.result))
		runs[-1]["class"] = str(row["class"])


## Fewer of a person's floors than this say little about how they play.
const ENOUGH_FLOORS := 10


## How the bots of each skill did on a person's floors (`jobs`: {skill, row, output}) next to that person, closest first.
static func likeness(rows: Array[Dictionary], jobs: Array) -> PackedStringArray:
	var sides := {}
	for job: Dictionary in jobs:
		var played := parse(job.output)
		if played.is_empty() or STUCK.has(str(played[0].result)):
			continue
		var side: Dictionary = sides.get_or_add(str(job.skill), {"person": [], "bot": []})
		side.person.append(rows[int(job.row)])
		side.bot.append(played[0])
	var out := PackedStringArray(["", "who plays like you      floors   time (you)   health bars lost (you)   died (you)"])
	var named: Array = []
	for skill: String in sides:
		var side: Dictionary = sides[skill]
		var time := func(r: Dictionary) -> float: return float(r.time)
		var bars := func(r: Dictionary) -> float: return float(r.bars)
		var off := absf(log(maxf(1.0, _mean(side.bot, time)) / maxf(1.0, _mean(side.person, time)))) \
			+ absf(log((_mean(side.bot, bars) + 0.25) / (_mean(side.person, bars) + 0.25)))
		named.append([off, "%-22s  %6d   %4.0fs (%.0fs)   %14.1f (%.1f)      %4.0f%% (%.0f%%)" % [skill, side.bot.size(), _mean(side.bot, time), _mean(side.person, time),
			_mean(side.bot, bars), _mean(side.person, bars), _share(side.bot, _died) * 100.0, _share(side.person, _died) * 100.0], skill])
	named.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for row: Array in named:
		out.append(row[1])
	if not named.is_empty():
		var floors: int = (sides[named[0][2]].bot as Array).size()
		out.append("closest: the %s bot%s" % [named[0][2],
			"" if floors >= ENOUGH_FLOORS else " (only %d floors: a guess until there are %d)" % [floors, ENOUGH_FLOORS]])
	return out


## Floors played to an end, by place, in the order they're reached.
func _by_place() -> Dictionary:
	var out := {}
	for run in runs:
		for row: Dictionary in run.floors:
			if STUCK.has(str(row.result)):
				continue
			if not out.has(row.place):
				out[row.place] = []
			(out[row.place] as Array).append(row)
	return out


static func _places(table: Dictionary) -> Array:
	var keys := table.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		var da := int(table[a][0].depth)
		var db := int(table[b][0].depth)
		return da < db if da != db else a < b)
	return keys


static func _mean(rows: Array, get_value: Callable) -> float:
	var total := 0.0
	for row: Dictionary in rows:
		total += float(get_value.call(row))
	return total / maxi(1, rows.size())


static func _share(rows: Array, test: Callable) -> float:
	return _mean(rows, func(r: Dictionary) -> float: return 1.0 if test.call(r) else 0.0)


## Roughly how long these floors would take a person, in minutes.
static func person_minutes(floors: Array) -> float:
	var seconds := 0.0
	for row: Dictionary in floors:
		seconds += float(row.time) * PACE + float(row.get("words", 0)) / WORDS_PER_MINUTE * 60.0
		seconds += (float(row.level_out) - float(row.level_in)) * LEVEL_SECONDS
		seconds += SHOP_SECONDS if int(row.shop_left) >= 0 else 0.0
	return seconds / 60.0


## How long the campaign took a person, by act and map: the whole visit by the clock (rows with a "clock"), every trip to
## a map added up within one campaign.
func campaign_times() -> PackedStringArray:
	var by_map := {}
	for run in runs:
		for row: Dictionary in run.floors:
			if row.has("clock"):
				var visits: Dictionary = by_map.get_or_add(str(row.place), {})
				visits[run.seed] = float(visits.get(run.seed, 0.0)) + float(row.clock)
	var out := PackedStringArray()
	var all := 0.0
	for act in CampaignState.ACTS:
		var sum := 0.0
		var maps := PackedStringArray()
		for id: StringName in CampaignState.story_order():
			if CampaignState.act_of(id) != act or not by_map.has(String(id)):
				continue
			var mean := _mean((by_map[String(id)] as Dictionary).values(), func(t: float) -> float: return t)
			sum += mean
			maps.append("%s %.0f" % [id, mean / 60.0])
		if not maps.is_empty():
			out.append("%s: %.0f minutes (%s)" % [act.title, sum / 60.0, ", ".join(maps)])
		all += sum
	if not out.is_empty():
		out.append("the campaign so far: %.1f hours" % (all / 3600.0))
	return out


## Won seasons by show and season: name -> {runs, bot, person (average minutes), billed}.
func lengths() -> Dictionary:
	var out := {}
	for run in runs:
		var floors: Array = run.floors
		if run.outcome != "victory" or floors.is_empty() or int(floors[0].get("billed", 0)) <= 0 or int(floors[0].depth) != 1:
			continue
		var key := "%s season %d" % [str(floors[0].place).get_slice(" floor", 0), int(floors[0].get("season", 1))]
		var l: Dictionary = out.get_or_add(key, {"runs": 0, "bot": 0.0, "person": 0.0, "billed": int(floors[0].billed)})
		l.runs += 1
		l.person += person_minutes(floors)
		for row: Dictionary in floors:
			l.bot += float(row.time) / 60.0
	for key: String in out:
		out[key].bot /= float(out[key].runs)
		out[key].person /= float(out[key].runs)
	return out


static func _died(row: Dictionary) -> bool:
	return not (row.deaths as Array).is_empty()


func lines() -> PackedStringArray:
	var out := PackedStringArray()
	var won := 0
	var stuck := PackedStringArray()
	for run in runs:
		won += 1 if run.outcome in ["victory", "descended"] else 0
		if STUCK.has(run.outcome):
			stuck.append("%s seed %d" % [run["class"], run.seed])
	out.append("%d runs, %d finished, %d ended in death" % [runs.size(), won, runs.size() - won - stuck.size()])
	if not stuck.is_empty():
		out.append("the bot got stuck, not counted there: %s" % ", ".join(stuck))
	out.append("")
	out.append("place                  runs  died   time  lowest hp  hp bars lost  no potion*  potions got  orbs/potion/other hp  gold left  level")
	var table := _by_place()
	for place: String in _places(table):
		var rows: Array = table[place]
		out.append("%-22s %4d %4.0f%% %5.0fs %9.0f%% %13.1f %10.0f%% %12.1f %21s %10.0f %6.1f" % [place, rows.size(), _share(rows, _died) * 100.0,
			_mean(rows, func(r: Dictionary) -> float: return r.time), _mean(rows, func(r: Dictionary) -> float: return r.min_health) * 100.0,
			_mean(rows, func(r: Dictionary) -> float: return r.bars), _share(rows, func(r: Dictionary) -> bool: return r.half_dry) * 100.0,
			_mean(rows, func(r: Dictionary) -> float: return r.potions_got),
			"%.0f/%.0f/%.0f" % [_mean(rows, func(r: Dictionary) -> float: return r.healed.orb), _mean(rows, func(r: Dictionary) -> float: return r.healed.potion),
				_mean(rows, func(r: Dictionary) -> float: return r.healed.other)],
			_mean(rows, func(r: Dictionary) -> float: return r.gold_out), _mean(rows, func(r: Dictionary) -> float: return r.level_out)])
	out.append("* runs that were below half health with no potion to drink")
	out.append("")
	var long := lengths()
	for key: String in long:
		var l: Dictionary = long[key]
		out.append("%s, won %d times: %.0f minutes for the bot, about %.0f for a person (billed as %d)" % [key, l.runs, l.bot, l.person, l.billed])
	if not long.is_empty():
		out.append("")
	var campaign := campaign_times()
	if not campaign.is_empty():
		out.append_array(campaign)
		out.append("")
	out.append("class            runs  finished  floors cleared")
	var classes := _class_depths()
	for id: String in classes:
		var c: Dictionary = classes[id]
		out.append("%-16s %4d %8d %15.1f" % [id, c.runs, c.won, c.cleared])
	out.append("")
	out.append("enemy                        kills  secs to kill  share of damage  deaths  blows landed  worst blow  at once")
	var foes := enemies()
	for id: String in foes:
		var f: Dictionary = foes[id]
		out.append("%-28s %5d %13.1f %15.0f%% %7d %13s %10.0f%% %8d" % [id, f.kills, f.ttk, f.damage_share * 100.0, f.deaths, "%d/%d" % [f.landed, f.thrown], f.worst * 100.0, f.at_once])
	return out


## class -> {runs, won, cleared (average floors cleared)}; stuck runs left out.
func _class_depths() -> Dictionary:
	var out := {}
	for run in runs:
		if STUCK.has(run.outcome):
			continue
		var c: Dictionary = out.get(run["class"], {"runs": 0, "won": 0, "cleared": 0.0})
		c.runs += 1
		c.won += 1 if run.outcome in ["victory", "descended"] else 0
		c.cleared += (run.floors as Array).filter(func(r: Dictionary) -> bool: return r.result in ["cleared", "descended"]).size()
		out[run["class"]] = c
	for id: String in out:
		out[id].cleared = float(out[id].cleared) / int(out[id].runs)
	return out


## culprit -> {kills, ttk, boss, damage, damage_share, deaths, death_share, thrown, landed, worst, at_once}, most damage first.
func enemies() -> Dictionary:
	var all := {}
	var total := 0.0
	var deaths := 0
	var blank := {"kills": 0, "ttk": 0.0, "boss": false, "damage": 0.0, "damage_share": 0.0, "deaths": 0, "death_share": 0.0,
		"thrown": 0, "landed": 0, "worst": 0.0, "at_once": 0}
	for run in runs:
		for row: Dictionary in run.floors:
			for id: String in row.kills:
				var f: Dictionary = all.get_or_add(id, blank.duplicate())
				f.kills += int(row.kills[id].n)
				f.ttk += float(row.kills[id].time)
				f.boss = bool(row.kills[id].boss)
			for id: String in row.damage_by:
				(all.get_or_add(id, blank.duplicate()) as Dictionary).damage += float(row.damage_by[id])
				total += float(row.damage_by[id])
			for id: String in row.get("blows", {}):
				var f: Dictionary = all.get_or_add(id, blank.duplicate())
				var b: Dictionary = row.blows[id]
				f.thrown += int(b.thrown)
				f.landed += int(b.landed)
				f.worst = maxf(f.worst, b.worst)
				f.at_once = maxi(f.at_once, int(b.at_once))
			for death: Dictionary in row.deaths:
				deaths += 1
				var worst := main_cause(death)
				if worst != "":
					(all.get_or_add(worst, blank.duplicate()) as Dictionary).deaths += 1
	for id: String in all:
		var f: Dictionary = all[id]
		f.ttk = float(f.ttk) / maxi(1, int(f.kills))
		f.damage_share = float(f.damage) / maxf(1.0, total)
		f.death_share = float(f.deaths) / maxi(1, deaths)
	var keys := all.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		return all[a].damage > all[b].damage if all[a].damage != all[b].damage else a < b)
	var out := {}
	for id: String in keys:
		out[id] = all[id]
	return out


## What did most of the hurting in the seconds before a death.
static func main_cause(death: Dictionary) -> String:
	var best := str(death.get("last", ""))
	var most := 0.0
	var by: Dictionary = death.get("by", {})
	for id: String in by:
		if float(by[id]) > most:
			most = float(by[id])
			best = id
	return best


## The findings, in plain words, worst first within each kind. Empty = nothing stands out.
func findings() -> PackedStringArray:
	var out := PackedStringArray()
	var table := _by_place()
	var early := []
	for place: String in _places(table):
		var rows: Array = table[place]
		if int(rows[0].depth) <= EARLY_FLOORS:
			early.append_array(rows)
		if rows.size() < MIN_RUNS:
			continue
		var died := _share(rows, _died)
		var low := _mean(rows, func(r: Dictionary) -> float: return r.min_health)
		var dry := _share(rows, func(r: Dictionary) -> bool: return r.half_dry)
		if died >= WALL:
			out.append("TOO HARD: %s kills %d of the %d who reach it%s." % [place, roundi(died * rows.size()), rows.size(), _causes(rows)])
		elif died == 0.0 and low >= PUSHOVER:
			out.append("TOO EASY: nobody dies on %s, and health never drops below %d%% on average." % [place, roundi(low * 100.0)])
		if dry >= NO_POTION:
			out.append("NO HEALING: on %s, %d of %d runs were below half health with no potion to drink (%.0f s on average)." % [place,
				roundi(dry * rows.size()), rows.size(), _mean(rows, func(r: Dictionary) -> float: return r.dry_time)])
		var late := _share(rows, func(r: Dictionary) -> bool: return r.get("overtime", false))
		if late >= LATE:
			out.append("OUT OF TIME: the strike timer runs out on %s in %d of %d runs." % [place, roundi(late * rows.size()), rows.size()])
		var rise := _mean(rows, func(r: Dictionary) -> float: return float(r.level_out) - float(r.level_in))
		if rise >= LEVEL_RUSH:
			out.append("LEVELS TOO FAST: %s is worth %.1f levels." % [place, rise])
		var quiet := _mean(rows, func(r: Dictionary) -> float: return r.longest_quiet)
		if quiet >= LONG_QUIET:
			out.append("EMPTY STRETCH: %s has %.0f s in a row with nobody to fight." % [place, quiet])
		var shopped := rows.filter(func(r: Dictionary) -> bool: return int(r.shop_left) >= 0)
		var held := _mean(shopped, func(r: Dictionary) -> float: return r.shop_left)
		var had := _mean(shopped, func(r: Dictionary) -> float: return r.shop_had)
		if shopped.size() >= MIN_RUNS and held >= HOARD_GOLD and held >= had * HOARD:
			out.append("NOTHING TO BUY: people leave the shop on %s with %.0f of the %.0f gold they had." % [place, held, had])
	if early.size() >= MIN_RUNS:
		var got := _mean(early, func(r: Dictionary) -> float: return r.potions_got)
		if got < EARLY_POTIONS:
			out.append("NO POTIONS EARLY: the first %d floors give %.1f potions each." % [EARLY_FLOORS, got])
	var long := lengths()
	for key: String in long:
		var l: Dictionary = long[key]
		if int(l.runs) >= MIN_RUNS and absf(float(l.person) / int(l.billed) - 1.0) > LENGTH_SLACK:
			out.append("WRONG LENGTH: %s is billed as %d minutes and takes a person about %.0f." % [key, l.billed, l.person])
	var foes := enemies() if runs.size() >= MIN_RUNS else {}
	for id: String in foes:
		var f: Dictionary = foes[id]
		if not f.boss and f.damage_share >= DAMAGE_HOG:
			out.append("ONE ENEMY DOES IT ALL: %s deals %.0f%% of all damage." % [id, f.damage_share * 100.0])
		if int(f.deaths) >= 3 and f.death_share >= DEATH_HOG:
			out.append("MAIN KILLER: %s is behind %d deaths (%.0f%%)." % [id, f.deaths, f.death_share * 100.0])
		if not f.boss and f.worst >= HEAVY_BLOW:
			out.append("HEAVY BLOWS: one from %s is worth %.0f%% of a full health bar (%d of %d landed)." % [id, f.worst * 100.0, f.landed, f.thrown])
		if int(f.kills) < (MIN_RUNS if f.boss else MIN_KILLS):
			continue
		if f.ttk >= (BOSS_SPONGE if f.boss else SPONGE):
			out.append("SPONGE: %s takes %.0f s to kill." % [id, f.ttk])
		elif not f.boss and f.ttk <= POPS:
			out.append("POPS: %s dies in %.1f s." % [id, f.ttk])
		if f.damage == 0.0:
			out.append("HARMLESS: %s was killed %d times and never hurt anyone." % [id, f.kills])
	var best := ""
	var worst := ""
	var classes := _class_depths()
	for id: String in classes:
		if int(classes[id].runs) < MIN_RUNS:
			continue
		if best == "" or classes[id].cleared > classes[best].cleared:
			best = id
		if worst == "" or classes[id].cleared < classes[worst].cleared:
			worst = id
	if best != "" and classes[best].cleared - classes[worst].cleared >= CLASS_GAP:
		out.append("CLASS GAP: %s clears %.1f floors on average, %s only %.1f." % [best, classes[best].cleared, worst, classes[worst].cleared])
	return out


static func _causes(rows: Array) -> String:
	var by := {}
	for row: Dictionary in rows:
		for death: Dictionary in row.deaths:
			var c := main_cause(death)
			by[c] = int(by.get(c, 0)) + 1
	var keys := by.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return by[a] > by[b] if by[a] != by[b] else a < b)
	var parts := PackedStringArray()
	for id: String in keys.slice(0, 3):
		if id != "":
			parts.append("%s %d" % [id, by[id]])
	return ", mostly to %s" % ", ".join(parts) if not parts.is_empty() else ""
