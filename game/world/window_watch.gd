class_name WindowWatch
extends Node
## Watches every menu a scenario opens: whatever window it is, its panels, things and text have to be on the screen
## (Matt, 2026-12-04, again on 2026-12-30: text ran off the screen at 150% size). A menu needs no check of its own as long
## as it joins one of GROUPS, which it does anyway to stop the controls behind it. Suites `menus_large` and `lot_large`
## open the same windows with the largest text.

const GROUPS: Array[StringName] = [&"modal_prompt", &"card_pickers", &"tip_cards"]
const EVERY := 6
## Half-pixels from centring, and a border's own width.
const SLACK := 2.0

## What was off the screen, once per place.
var found: Array[String] = []
var windows := {}
var _frame := 0
var _last := {}


func _ready() -> void:
	name = "WindowWatch"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	_frame += 1
	if _frame % EVERY != 0:
		return
	var now := {}
	for group in GROUPS:
		for menu in get_tree().get_nodes_in_group(group):
			_look(menu, now)
	# Twice running: a window slides in, and a new one is laid out a frame late.
	for said: String in now:
		if _last.has(said) and not said in found:
			found.append(said)
	_last = now


func _look(menu: Node, now: Dictionary) -> void:
	var kind := String((menu.get_script() as Script).get_global_name()) if menu.get_script() else menu.get_class()
	windows[kind] = true
	var screen := get_viewport().get_visible_rect().grow(SLACK)
	var todo: Array[Node] = [menu]
	var things: Array[Control] = []
	var panels: Array[Control] = []
	while not todo.is_empty():
		var node: Node = todo.pop_back()
		var c := node as Control
		if (c and not c.visible) or (node is CanvasLayer and not (node as CanvasLayer).visible):
			continue
		if c and (c is PanelContainer or c is BaseButton or c is Label) and c.size.x > 0.0 and c.modulate.a > 0.0:
			if not screen.encloses(c.get_global_rect()) and not (c is Label and (c as Label).text.strip_edges() == ""):
				var words := str(c.get("text")).substr(0, 40).replace("\n", " ") if c.get("text") != null else ""
				now["at %d%% text, %s: %s '%s' is off the screen %s" % [roundi(Settings.text_scale() * 100.0), kind,
					c.get_class(), words, c.get_global_rect()]] = true
				continue
			if c is BaseButton or (c is Label and (c as Label).text.strip_edges() != ""):
				things.append(c)
			elif c is PanelContainer:
				panels.append(c)
		# What a scroll box or a clipping frame holds is meant to be longer than it is.
		if node is ScrollContainer or (c and c.clip_contents):
			continue
		todo.append_array(node.get_children())
	for thing in things:
		for panel in panels:
			# Words on top of a panel are a design; words under one are lost. Later in the tree is on top.
			if thing is Label and not panel.is_greater_than(thing):
				continue
			if not panel.is_ancestor_of(thing) and not thing.is_ancestor_of(panel) \
					and panel.get_global_rect().grow(-SLACK).intersects(thing.get_global_rect()):
				now["at %d%% text, %s: %s '%s' runs into a panel %s" % [roundi(Settings.text_scale() * 100.0), kind,
					thing.get_class(), str(thing.get("text")).substr(0, 40), panel.get_global_rect()]] = true
