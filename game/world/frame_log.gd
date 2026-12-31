class_name FrameLog
extends Node
## Times every frame of a bot run and prints one `[frames] {json}` line a floor (FrameStats.row), with what was going
## on in its slowest second. `dev.gd` adds the lines up (FrameReport). Only looks; it never changes the game.
## The bots' own thinking is taken out and told apart (`bot_ms`): a person doesn't cost that.
## In a headless `--fixed-fps` run a frame is the game's own work and nothing else; with a window it is the real
## frame, vsync and drawing included.

## The first frames of a floor still pay for building it.
const WARM_UP := 30

var _stats := FrameStats.new()
var _place := ""
var _set := ""
var _skip := WARM_UP
var _last := 0
var _thought := 0
var _closed := false
var _yardstick := 0.0


func setup(place: String, set_id: String) -> FrameLog:
	_place = place
	_set = set_id
	return self


func _ready() -> void:
	name = "FrameLog"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_yardstick = FrameStats.yardstick()


func _exit_tree() -> void:
	close()


func _process(_delta: float) -> void:
	# The wall clock, not delta (a fixed-fps run's delta is always the same). It goes nowhere but the log.
	var now := Time.get_ticks_usec()
	var before := _last
	_last = now
	var bot := BotBrain.thinking_usec - _thought
	_thought = BotBrain.thinking_usec
	# A menu that pauses the game isn't a frame of the game.
	if get_tree().paused:
		_last = 0
		return
	if _skip > 0:
		_skip -= 1
		return
	if before > 0 and _stats.add(maxi(0, now - before - bot) / 1000.0, bot / 1000.0):
		_end_window()
		# Looking around for the log is not the game's time.
		_last = Time.get_ticks_usec()


func _end_window() -> void:
	var hunting := {}
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e and e.is_alive() and e.target != null and e.definition:
			var id := String(e.definition.id)
			hunting[id] = int(hunting.get(id, 0)) + 1
	_stats.end_window(not hunting.is_empty(), float(_stats.frames + WARM_UP) / FrameStats.WINDOW, _describe.bind(hunting))


func _describe(hunting: Dictionary) -> Dictionary:
	var enemies := get_tree().get_nodes_in_group("enemies")
	var awake := 0
	for node in enemies:
		awake += 0 if (node as EnemyBase).is_asleep() else 1
	return {"hunting": hunting, "enemies": enemies.size(), "awake": awake, "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))}


## Prints the line, once. A floor left before its first full second has nothing to say.
func close() -> void:
	if _closed or _stats.frames < FrameStats.WINDOW:
		return
	_closed = true
	var row := {"place": _place, "set": _set, "headless": DisplayServer.get_name() == "headless", "yardstick": snappedf(_yardstick, 0.01)}
	row.merge(_stats.row())
	print("[frames] ", JSON.stringify(row))
