class_name PlaytestLog
extends Node
## Watches one floor (or campaign map) played by a HumanBrain and prints what a balance question needs as one
## `[play] {json}` line: who did the hurting, how low health got and whether there was anything to drink, how
## long things took to kill, what the gold was spent on, and how a death came about. PlaytestReport adds the
## lines of many runs up. Only listens; it never changes the game.
## A person's own floors are written the same way, to MY_RUNS on their computer and nowhere else (the "record_runs" setting):
## `dev.gd -- playtest --from=FILE` reads them, so the bots can be held up to somebody real.

const LOW := 0.35
const HALF := 0.5
const CLOSE_CALL := 0.2
## A death is described by what landed in the seconds before it.
const DEATH_WINDOW := 4.0
## No enemy in sight for this long ends a fight.
const FIGHT_OVER := 2.0
## A floor nobody has finished after this long: the bot is stuck, which says nothing about balance.
const FLOOR_TIMEOUT := 1200.0
const MY_RUNS := "user://my_runs.jsonl"
const PERSON := &"person"
## Where a person's floors go (the scenarios point it elsewhere).
static var path := MY_RUNS
## Floors kept; the oldest go first.
const KEEP := 1000
## Looking in and leaving again says nothing about a floor.
const WORTH_KEEPING := 20.0

var _game: Node
var _director: RunDirector
var _person := false
var _closed := false
var _row := {}
var _first_hit := {}
var _recent: Array = []
var _low_since := false
var _fight_quiet := FIGHT_OVER
var _quiet := 0.0
var _potions := {}
var _orbs := 0
var _clock_in := 0.0


func setup(p_game: Node, skill: StringName) -> PlaytestLog:
	_game = p_game
	_director = p_game.get("director") as RunDirector
	_person = skill == PERSON
	_row = {"depth": _director.plan.depth, "place": place_of(_director), "skill": String(skill), "class": "", "result": "", "time": 0.0,
		"level_in": 0, "level_out": 0, "gap": 0.0, "damage": 0, "bars": 0.0, "damage_by": {}, "min_health": 1.0, "low_time": 0.0,
		"dry_time": 0.0, "half_dry": false, "close_calls": 0, "healed": {"orb": 0, "potion": 0, "other": 0}, "potions_in": 0,
		"potions_used": 0, "potions_got": 0, "gold_in": 0, "gold_got": 0, "gold_out": 0, "shop_had": 0, "shop_left": -1, "fights": 0, "fight_time": 0.0,
		"words": StoryBook.for_run(_director.run).words(_director.plan.depth), "billed": StoryBook.for_run(_director.run).minutes,
		"season": StoryBook.for_run(_director.run).written if _director.campaign == null else 0, "longest_quiet": 0.0, "kills": {}, "blows": {}, "casts": {}, "deaths": [], "tells": 0, "tells_missed": 0}
	if _person:
		var run := _director.run
		_row["when"] = Time.get_datetime_string_from_system()
		_row["run"] = str(run.run_seed)
		_row["again"] = again(_director)
		_row["difficulty"] = Settings.get_value("difficulty")
		_clock_in = _clock()
	return self


## How long this campaign map has taken all told (CampaignClock), dialogue and menus included.
func _clock() -> float:
	return float(_director.campaign.times.get(String(_director.campaign.map_id), 0.0)) if _director.campaign else 0.0


## The game options that play this place again.
static func again(director: RunDirector) -> Array:
	if director.campaign:
		return ["--campaign", "--campaign-map=%s" % director.campaign.map_id]
	var story := StoryBook.for_run(director.run)
	return ["--org=%s" % director.org.id, "--story-season=%d" % maxi(1, story.written), "--rerun=%d" % director.run.story_rerun, "--depth=%d" % director.plan.depth]


func _ready() -> void:
	name = "PlaytestLog"
	EventBus.damage_dealt.connect(_on_damage)
	EventBus.entity_died.connect(_on_died)
	EventBus.enemy_attacked.connect(_on_enemy_attacked)
	# The death is announced before the blow that caused it: look once that has been written down too.
	EventBus.player_died.connect(func(p: Node) -> void: _on_player_died.call_deferred(p))
	EventBus.pickup_collected.connect(func(_p: Node, kind: StringName, amount: int) -> void:
		if kind == Pickup.HEALTH:
			_orbs += 1
		elif kind == Pickup.GOLD:
			_row.gold_got += amount)
	EventBus.loot_box_opened.connect(func(p: Node, _tier: int, contents: Dictionary) -> void:
		_row.gold_got += int(contents.get("gold", 0))
		_at_shop(p))
	EventBus.potion_used.connect(_on_potion_used)
	EventBus.skill_cast.connect(func(_p: Node, id: StringName) -> void: _bump(_row.casts, String(id), 1))
	EventBus.stairs_used.connect(func(_depth: int) -> void: close("cleared"))
	if _person:
		EventBus.run_ended.connect(func(victory: bool) -> void: close("victory" if victory else "died"))
		tree_exiting.connect(func() -> void: close("died" if _director.campaign and not (_row.deaths as Array).is_empty() else "left"))
	# What was in the purse on the way into the Green Room, and once the shopping was done.
	EventBus.green_room_entered.connect(func(p: Node) -> void: _at_shop(p))
	EventBus.item_bought.connect(func(p: Node, _id: String) -> void: _at_shop(p))
	_begin.call_deferred()


func _at_shop(player: Node) -> void:
	var pc := player as PlayerCharacter
	if pc == null or pc != _first():
		return
	_row.shop_had = maxi(_row.shop_had, pc.gold)
	_row.shop_left = pc.gold


## What the reports call this floor.
static func place_of(director: RunDirector) -> String:
	if director.campaign:
		return String(director.campaign.map_id)
	return "%s floor %d" % [director.org.id, director.plan.depth]


func _begin() -> void:
	var pc := _first()
	if pc == null:
		return
	_row.level_in = pc.experience.level
	_row.potions_in = HumanBrain.healing_in_hand(pc)
	_row.gold_in = pc.gold
	for p in PlayerRegistry.get_players():
		(p as PlayerCharacter).health.changed.connect(_on_health_changed.bind(p))
		_potions[p] = {"health": (p as PlayerCharacter).health.current, "potions": HumanBrain.healing_in_hand(p as PlayerCharacter)}


func _first() -> PlayerCharacter:
	return PlayerRegistry.get_players()[0] as PlayerCharacter if PlayerRegistry.count() > 0 else null


func _physics_process(delta: float) -> void:
	if _closed:
		return
	_row.time += delta
	var in_fight := false
	var after := {}
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e and e.is_alive() and e.target != null and e.definition and HumanBrain.in_sight(e):
			in_fight = true
			_bump(after, String(e.definition.id), 1)
	for id: String in after:
		var b := _blows(id)
		b.at_once = maxi(b.at_once, after[id])
	if in_fight:
		if _fight_quiet >= FIGHT_OVER:
			_row.fights += 1
		_fight_quiet = 0.0
		_row.longest_quiet = maxf(_row.longest_quiet, _quiet)
		_quiet = 0.0
	else:
		_fight_quiet += delta
		_quiet += delta
	if _fight_quiet < FIGHT_OVER:
		_row.fight_time += delta
	for p in PlayerRegistry.get_alive_players():
		_watch(p as PlayerCharacter, delta)
	if _row.time > FLOOR_TIMEOUT and not _person:
		_game.call("_finish", 1, "stuck")


func _watch(pc: PlayerCharacter, delta: float) -> void:
	var share := float(pc.health.current) / float(maxi(1, pc.health.max_health))
	_row.min_health = minf(_row.min_health, share)
	if share < LOW:
		_row.low_time += delta
	if share < HALF and HumanBrain.healing_in_hand(pc) == 0:
		_row.dry_time += delta
		_row.half_dry = true
	if share < CLOSE_CALL:
		_low_since = true
	elif _low_since and share > LOW:
		_low_since = false
		_row.close_calls += 1
	var had: Dictionary = _potions.get(pc, {})
	if not had.is_empty():
		_row.potions_got += maxi(0, HumanBrain.healing_in_hand(pc) - int(had.potions))
		had.potions = HumanBrain.healing_in_hand(pc)
		had.pouring = pc.pouring_health() > 0


## Only healing bottles count: the report is about health, and a mana potion fires the same event.
func _on_potion_used(player: Node) -> void:
	var had: Dictionary = _potions.get(player, {})
	var left := HumanBrain.healing_in_hand(player as PlayerCharacter)
	if had.is_empty() or left >= int(had.potions):
		return
	had.potions = left
	_row.potions_used += 1


## Health going up, by where it came from. The event that explains it follows in the same call, so look a
## moment later.
func _on_health_changed(current: int, _maximum: int, pc: PlayerCharacter) -> void:
	var had: Dictionary = _potions.get(pc, {})
	if had.is_empty():
		return
	var up := current - int(had.health)
	had.health = current
	if up > 0 and pc.is_alive():
		_credit.call_deferred(up, int(_row.potions_used), _orbs, bool(had.get("pouring", false)))


func _credit(amount: int, potions_before: int, orbs_before: int, pouring: bool) -> void:
	var from := "orb" if _orbs > orbs_before else ("potion" if pouring or int(_row.potions_used) > potions_before else "other")
	_row.healed[from] += amount


func _on_damage(target: Node, result: DamageResult, source: Node) -> void:
	if _closed:
		return
	if target is PlayerCharacter:
		var by := "the strike timer's rigs" if source == null and _director.is_overtime() else culprit(source)
		_bump(_row.damage_by, by, result.amount)
		_row.damage += result.amount
		_row.bars += float(result.amount) / float(maxi(1, (target as PlayerCharacter).health.max_health))
		_recent.append([_row.time, by, result.amount])
		if source is EnemyBase:
			var b := _blows(by)
			b.landed += 1
			b.worst = maxf(b.worst, snappedf(float(result.amount) / float(maxi(1, (target as PlayerCharacter).health.max_health)), 0.01))
	elif target is EnemyBase and not _first_hit.has(target.get_instance_id()):
		_first_hit[target.get_instance_id()] = _row.time


## A swing counts for what it would have cost whether or not it lands: the bots dodge most of the slow ones.
func _on_enemy_attacked(enemy: Node) -> void:
	if _closed:
		return
	var b := _blows(culprit(enemy))
	b.thrown += 1
	var pc := _first()
	if pc and enemy is Grunt:
		b.worst = maxf(b.worst, snappedf(Damage.mitigate((enemy as Grunt).heaviest_blow(), pc.stats.get_value(StatBlock.ARMOR)) / float(maxi(1, pc.health.max_health)), 0.01))


## What one kind of enemy threw and what came of it: a mob whose swings are nearly always dodged does no damage here
## and can still end a run in two of them. `worst` is the biggest share of a full health bar one took or would have.
func _blows(id: String) -> Dictionary:
	return _row.blows.get_or_add(id, {"thrown": 0, "landed": 0, "worst": 0.0, "at_once": 0})


static func culprit(source: Node) -> String:
	if source is EnemyBase and (source as EnemyBase).definition:
		return String((source as EnemyBase).definition.id)
	if source == null:
		return "burning, poison and the like"
	return "the set (%s)" % String((source.get_script() as Script).get_global_name()) if source.get_script() else "the set"


func _on_died(entity: Node, _killer: Node) -> void:
	var e := entity as EnemyBase
	if e == null or e.definition == null or _closed:
		return
	var id := String(e.definition.id)
	var row: Dictionary = _row.kills.get(id, {"n": 0, "time": 0.0, "boss": e is Boss})
	row.n += 1
	row.time += float(_row.time) - float(_first_hit.get(e.get_instance_id(), _row.time))
	_row.kills[id] = row
	_row.gap += e.level_gap


func _on_player_died(player: Node) -> void:
	if _closed:
		return
	var pc := player as PlayerCharacter
	var by := {}
	for hit: Array in _recent:
		if float(_row.time) - float(hit[0]) <= DEATH_WINDOW:
			_bump(by, hit[1], hit[2])
	var near := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if (node as Node2D).global_position.distance_to(pc.global_position) < HumanBrain.FIGHT_RADIUS:
			near += 1
	_row.deaths.append({"at": snappedf(_row.time, 0.1), "by": by, "potions": HumanBrain.healing_in_hand(pc), "near": near,
		"last": _recent[-1][1] if not _recent.is_empty() else ""})
	# The campaign sends the dead home; for a playtest of one map that is the end of the attempt.
	if _director.campaign and not _person:
		_game.call("_finish", 1, "died")


## Prints the line, once.
func close(result: String) -> void:
	if _closed:
		return
	_closed = true
	var pc := _first()
	_row.result = result
	_row["overtime"] = _director.campaign == null and _director.is_overtime()
	_row.longest_quiet = maxf(_row.longest_quiet, _quiet)
	if pc:
		_row["class"] = String(pc.build.class_def().id)
		_row.level_out = pc.experience.level
		_row.gold_out = pc.gold
		if pc.input.bot is HumanBrain:
			_row.tells = (pc.input.bot as HumanBrain).tells
			_row.tells_missed = (pc.input.bot as HumanBrain).tells_missed
	var kills := 0
	for id: String in _row.kills:
		kills += int(_row.kills[id].n)
		_row.kills[id].time = snappedf(_row.kills[id].time, 0.01)
	_row.gap = snappedf(float(_row.gap) / maxi(1, kills), 0.01)
	for key: String in ["time", "bars", "min_health", "low_time", "dry_time", "fight_time", "longest_quiet"]:
		_row[key] = snappedf(_row[key], 0.01)
	if _person:
		if _director.campaign:
			_row["clock"] = roundf(_clock() - _clock_in)
		if _row.time >= WORTH_KEEPING and not DevTools.god_mode:
			keep(path, JSON.stringify(_row))
		return
	print("[play] ", JSON.stringify(_row))


## Adds a line to a file that never grows past KEEP lines.
static func keep(at: String, line: String) -> void:
	var all := FileAccess.get_file_as_string(at).split("\n", false) if FileAccess.file_exists(at) else PackedStringArray()
	all.append(line)
	var file := FileAccess.open(at, FileAccess.WRITE)
	if file:
		file.store_string("\n".join(all.slice(maxi(0, all.size() - KEEP))) + "\n")


static func _bump(into: Dictionary, key: String, by: int) -> void:
	into[key] = int(into.get(key, 0)) + by
