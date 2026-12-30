class_name PerfOverlay
extends CanvasLayer
## The FPS readout (pause menu > Dev Tools > "FPS overview"): frame rate, the slowest frame of the last second, and
## where the time went (game code, physics, drawing on the CPU and the GPU), so a playtest can say what is slow.
## Remembered between sessions (Settings "show_fps"); hidden while Dev tools are off.

const REFRESH := 0.5
const GOOD := Color(0.55, 1.0, 0.6)
const FAIR := Color(1.0, 0.85, 0.4)
const POOR := Color(1.0, 0.45, 0.4)

var _label: Label
var _last := 0
var _time := 0.0
var _frames := 0
var _worst := 0.0


static func wanted() -> bool:
	return DevTools.enabled() and bool(Settings.get_value("show_fps"))


## Turns the readout on or off; returns whether it is on now.
static func toggle() -> bool:
	Settings.set_value("show_fps", not bool(Settings.get_value("show_fps")))
	return bool(Settings.get_value("show_fps"))


static func rate_color(fps: float) -> Color:
	return GOOD if fps >= 55.0 else (FAIR if fps >= 40.0 else POOR)


func _ready() -> void:
	name = "PerfOverlay"
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_constant_override("line_spacing", 0)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
	_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_label.visible = false
	add_child(_label)


func _process(_delta: float) -> void:
	var on := wanted()
	if on != _label.visible:
		_label.visible = on
		_label.text = ""
		_last = 0
		_time = 0.0
		_frames = 0
		_worst = 0.0
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), on)
	if not on:
		return
	# The wall clock, not delta: slow motion and hit-stop stretch delta.
	var now := Time.get_ticks_usec()
	if _last > 0:
		var frame := (now - _last) / 1000.0
		_time += frame
		_frames += 1
		_worst = maxf(_worst, frame)
	_last = now
	if _time < REFRESH * 1000.0:
		return
	var fps := _frames * 1000.0 / _time
	_label.text = report(fps, _worst)
	_label.add_theme_color_override("font_color", rate_color(fps))
	_time = 0.0
	_frames = 0
	_worst = 0.0


func report(fps: float, worst: float) -> String:
	var view := get_viewport().get_viewport_rid()
	var draw := RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu()
	# The engine's process time includes drawing: take it off, so "game" is the game's own code.
	var game := maxf(0.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0 - draw)
	var awake := 0
	var enemies := get_tree().get_nodes_in_group("enemies")
	for node in enemies:
		if not (node as EnemyBase).is_asleep():
			awake += 1
	return "FPS %d   %.1f ms   slowest %.1f ms\ngame %.1f   physics %.1f   draw %.1f   GPU %.1f ms\nenemies %d (%d awake)   nodes %d   draw calls %d" % [
		roundi(fps), 1000.0 / maxf(fps, 0.1), worst,
		game, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, draw,
		RenderingServer.viewport_get_measured_render_time_gpu(view),
		enemies.size(), awake, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))]
