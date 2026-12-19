class_name MenuOwner
extends RefCounted
## M7 local co-op: a menu opened for one contestant (their shop, level-up cards, Lot booth, pause menu,
## retirement paperwork) answers only to that contestant's controls. Another player's pad or keyboard
## can't move its focus or press its buttons. The mouse is a shared pointer and always gets through.
## Player 1 on any device (Source.ANY) takes everything except the pads other contestants play on, and
## bots' menus accept everything, so single player is unchanged.


## True when this event comes from the controls of a contestant with this input source and pad device.
## other_pads: pad devices other contestants play on (an ANY owner leaves those alone).
static func accepts(source: int, device: int, event: InputEvent, other_pads: Array[int] = []) -> bool:
	if event is InputEventMouse:
		return true
	var pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	match source:
		PlayerInput.Source.KEYBOARD_MOUSE:
			return event is InputEventKey
		PlayerInput.Source.GAMEPAD:
			return pad and event.device == device
		PlayerInput.Source.ANY:
			return not (pad and other_pads.has(event.device))
	return true


## Pad devices other contestants (players group) play on, besides this input's.
static func other_pads(tree: SceneTree, input: PlayerInput) -> Array[int]:
	var out: Array[int] = []
	for node in tree.get_nodes_in_group("players"):
		var other: PlayerInput = node.get("input") as PlayerInput
		if other != null and other != input and other.source == PlayerInput.Source.GAMEPAD:
			out.append(other.device)
	return out


## The contestant (a node in the players group) whose controls sent this key or pad event, or null.
static func player_for(tree: SceneTree, event: InputEvent) -> Node:
	if event is InputEventMouse:
		return null
	for node in tree.get_nodes_in_group("players"):
		var input: PlayerInput = node.get("input") as PlayerInput
		if input != null and input.source != PlayerInput.Source.BOT and accepts_input(tree, input, event):
			return node
	return null


static func accepts_input(tree: SceneTree, input: PlayerInput, event: InputEvent) -> bool:
	return input == null or accepts(int(input.source), input.device, event, other_pads(tree, input))


## For a menu's _input: swallows another contestant's key or pad event before the GUI sees it (gamepad
## and key events go straight to the focused control). Returns true when it did.
static func swallow_foreign(node: Node, source: int, device: int, event: InputEvent, others: Array[int] = []) -> bool:
	if accepts(source, device, event, others):
		return false
	node.get_viewport().set_input_as_handled()
	# A level-up picker open at the same time (co-op: it slows time instead of pausing) reads its own
	# player's buttons in _unhandled_input, which this just cut off: hand it the event.
	for picker in node.get_tree().get_nodes_in_group("card_pickers"):
		if picker != node and picker.has_method("take_forwarded"):
			picker.take_forwarded(event)
	return true


static func swallow_foreign_input(node: Node, input: PlayerInput, event: InputEvent) -> bool:
	return input != null and swallow_foreign(node, int(input.source), input.device, event, other_pads(node.get_tree(), input))
