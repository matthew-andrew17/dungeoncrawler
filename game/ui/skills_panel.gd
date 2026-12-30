class_name SkillsPanel
extends LoadoutPanel
## The Skills tab: what each of your buttons does, and every skill you know. The top row is the action
## bar as it is in your hands (four slots you can change, then the weapon attack, dodge and finisher,
## which come from your weapon, class and sponsor). Below it, the skill book on the left and the skill
## under the cursor on the right.
##
## Equipping: pick a skill up (A / Enter / click), then say where it goes: move to a slot and press again,
## or just press the button you want it on. Dropping it on a full slot swaps. Dragging does the same with a
## mouse. Starting from an empty slot works too: pick the slot, then the skill for it.

const SLOT_TILE := Vector2(56, 62)
const BOOK_TILE := Vector2(56, 50)
const BOOK_COLUMNS := 4
const GAP := 3
## Between the slots you can change and the ones you can't.
const GROUP_GAP := 10
const WIDTH := 417.0
const BODY_HEIGHT := 158.0
const ICON := 20.0
const FIXED: Array[StringName] = [&"attack", &"dodge", &"finisher"]

## What the details show: {"kind": "slot" / "book" / "fixed", "key": index / skill id / action}.
var _focused := {}
var _hovered := {}
## The skill picked up and waiting for a slot.
var _held: StringName = &""
## The empty slot waiting for a skill (-1: none).
var _filling := -1
## Where focus lands after a rebuild.
var _refocus := {}
var _hint: Label
var _detail: VBoxContainer
var _detail_scroll: ScrollContainer


func setup(p_player: PlayerCharacter) -> SkillsPanel:
	player = p_player
	return self


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	rebuild()


func rebuild() -> void:
	var had_focus := _has_focus_inside()
	UiUtil.clear(self)
	if not is_instance_valid(player):
		return
	if _focused.is_empty() or not _exists(_focused):
		_focused = _first()
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", GROUP_GAP)
	add_child(bar)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", GAP)
	bar.add_child(slots)
	for i in CharacterBuild.SLOT_COUNT:
		slots.add_child(_slot_tile(i))
	var fixed := HBoxContainer.new()
	fixed.add_theme_constant_override("separation", GAP)
	bar.add_child(fixed)
	for action in FIXED:
		fixed.add_child(_fixed_tile(action))

	_hint = _text("", 7, Term.MID)
	_hint.custom_minimum_size.x = WIDTH
	_hint.clip_text = true
	add_child(_hint)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	var scroll := ScrollContainer.new()
	var book_width := BOOK_TILE.x * BOOK_COLUMNS + GAP * (BOOK_COLUMNS - 1)
	scroll.custom_minimum_size = Vector2(book_width + 8, BODY_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.follow_focus = true
	scroll.set_drag_forwarding(Callable(), _can_drop_on_book, _drop_on_book)
	row.add_child(scroll)
	var known := _known()
	if known.is_empty():
		scroll.add_child(detail_label("The skill book is empty. Your first skill comes on a level-up card. Until then: hit things.",
			8, Term.DIM, book_width))
	else:
		var grid := GridContainer.new()
		grid.columns = BOOK_COLUMNS
		grid.add_theme_constant_override("h_separation", GAP)
		grid.add_theme_constant_override("v_separation", GAP)
		grid.mouse_filter = Control.MOUSE_FILTER_PASS
		scroll.add_child(grid)
		for id in known:
			grid.add_child(_book_tile(id))
	var card := _detail_card(Vector2(WIDTH - book_width - 14, BODY_HEIGHT), false)
	_detail = card.body
	_detail_scroll = card.scroll
	row.add_child(card.card)
	_refresh()
	if had_focus:
		UiUtil.focus_later(_tile_for(_focused if _refocus.is_empty() else _refocus))
	_refocus = {}


func focus_first() -> void:
	var tile := _tile_for(_focused)
	if tile:
		tile.grab_focus()


## The skill being carried (&"" when none).
func held() -> StringName:
	return _held


## Every skill that can go in a slot, those already in one included, so a tile never moves when you
## equip it.
func _known() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in player.build.skills:
		if player.build.is_slottable(id):
			out.append(id)
	return out


## Where the cursor starts: a skill you aren't using, else the first slot.
func _first() -> Dictionary:
	for id in _known():
		if not player.build.slots.has(id):
			return {"kind": "book", "key": id}
	return {"kind": "slot", "key": 0}


func _exists(sel: Dictionary) -> bool:
	return sel.kind != "book" or player.build.knows(sel.key)


# --- Tiles ---

func _slot_tile(i: int) -> LoadoutTile:
	var def := player.slot_def(i)
	var tile := _tile({"kind": "slot", "key": i}, SLOT_TILE, def)
	tile.name = "Slot%d" % (i + 1)
	if def == null:
		tile.is_empty = true
		tile.caption = "empty"
	return tile


func _book_tile(id: StringName) -> LoadoutTile:
	var tile := _tile({"kind": "book", "key": id}, BOOK_TILE, GameContent.skill(id))
	tile.name = "Book_%s" % id
	return tile


func _fixed_tile(action: StringName) -> LoadoutTile:
	var def: SkillDefinition = null
	match action:
		&"attack": def = player.basic_def()
		&"dodge": def = player.dodge_def()
	var tile := _tile({"kind": "fixed", "key": action}, SLOT_TILE, def)
	tile.name = String(action).capitalize()
	tile.fixed = true
	if action == &"finisher":
		var contract := player.finisher_contract()
		tile.is_empty = contract == null
		tile.caption = contract.finisher_name if contract else "no sponsor" if player.patron == &"" else "locked"
		if contract:
			tile.accent = contract.color
			tile.picture = _star.bind(contract.color)
	return tile


func _tile(sel: Dictionary, tile_size: Vector2, def: SkillDefinition) -> LoadoutTile:
	var tile := LoadoutTile.new()
	tile.custom_minimum_size = tile_size
	tile.picture_size = ICON
	tile.set_meta(&"sel", sel)
	if def:
		tile.accent = def.color
		tile.caption = def.display_name
		tile.rank = player.build.rank(def.id)
		tile.max_rank = def.max_rank
		tile.picture = _skill_picture.bind(def)
	tile.focus_entered.connect(func() -> void:
		_focused = sel
		_hovered = {}
		_refresh())
	tile.mouse_entered.connect(func() -> void:
		_hovered = sel
		_refresh())
	tile.mouse_exited.connect(func() -> void:
		if _hovered == sel:
			_hovered = {}
			_refresh())
	tile.pressed.connect(func() -> void: press(sel))
	tile.gui_input.connect(_on_tile_mouse.bind(sel))
	tile.set_drag_forwarding(_drag_from.bind(sel), _can_drop_on.bind(sel), _drop_on.bind(sel))
	return tile


static func _skill_picture(canvas: CanvasItem, rect: Rect2, def: SkillDefinition) -> void:
	SkillTreeView.paint_icon(canvas, def, rect.grow(-1), def.color)


static func _star(canvas: CanvasItem, rect: Rect2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(rect.get_center() + Vector2.from_angle(-PI * 0.5 + i * TAU / 10.0) * rect.size.x * (0.5 if i % 2 == 0 else 0.22))
	canvas.draw_colored_polygon(points, color)


func _tile_for(sel: Dictionary) -> LoadoutTile:
	for t in _tiles():
		if t.get_meta(&"sel") == sel:
			return t
	return null


func _tiles() -> Array[LoadoutTile]:
	var out: Array[LoadoutTile] = []
	for node in find_children("*", "Button", true, false):
		if node is LoadoutTile and node.has_meta(&"sel"):
			out.append(node)
	return out


# --- Doing things ---

## A / Enter / click on a tile.
func press(sel: Dictionary) -> void:
	match sel.kind:
		"book":
			if _filling >= 0:
				place(sel.key, _filling)
			elif _held == sel.key:
				let_go()
			else:
				pick_up(sel.key)
		"slot":
			var i := int(sel.key)
			var here: StringName = player.build.slots[i]
			if _held != &"":
				if _held == here:
					let_go()
				else:
					place(_held, i)
			elif here != &"":
				pick_up(here)
			elif _filling == i:
				let_go()
			else:
				_start_filling(i)
		_:
			status.emit("That one comes with your %s." % {&"attack": "weapon", &"dodge": "class", &"finisher": "sponsor"}.get(sel.key, "job"))


## Lifts a skill; the cursor goes to the bar to choose a slot for it (its own, an empty one, or the first).
func pick_up(id: StringName) -> void:
	_held = id
	_filling = -1
	var b := player.build
	var at := b.slots.find(id)
	if at < 0:
		at = maxi(0, b.free_slot())
	_refresh()
	if not _by_mouse:
		focus_sel({"kind": "slot", "key": at})


func _start_filling(i: int) -> void:
	if _known().is_empty():
		status.emit("Nothing to put there yet. Level up first.")
		return
	_filling = i
	_refresh()
	if not _by_mouse:
		var to := _first()
		focus_sel(to if to.kind == "book" else {"kind": "book", "key": _known()[0]})


func let_go() -> void:
	var id := _held
	var slot := _filling
	_held = &""
	_filling = -1
	_refresh()
	if slot >= 0:
		focus_sel({"kind": "slot", "key": slot})
	elif id != &"" and not _by_mouse:
		focus_sel({"kind": "book", "key": id})


## Puts a skill on a slot; what was there swaps to the skill's old slot, or goes back to the book.
func place(id: StringName, slot: int) -> void:
	var out: StringName = player.build.slots[slot]
	if not player.build.slot_skill(id, slot):
		return
	var line := "%s is on %s." % [GameContent.skill(id).display_name, _slot_key(slot)]
	if out != &"" and out != id:
		var to := player.build.slots.find(out)
		line += " %s %s." % [GameContent.skill(out).display_name, "moves to %s" % _slot_key(to) if to >= 0 else "goes back in the book"]
	_changed(line, {"kind": "slot", "key": slot})


func take_off(slot: int) -> void:
	var id: StringName = player.build.slots[slot]
	if player.build.unslot(slot):
		_changed("%s goes back in the book. You still know it." % GameContent.skill(id).display_name, {"kind": "slot", "key": slot})


func focus_sel(sel: Dictionary) -> void:
	var tile := _tile_for(sel)
	if tile:
		tile.grab_focus()


func _changed(line: String, focus: Dictionary) -> void:
	_held = &""
	_filling = -1
	_hovered = {}
	_focused = focus
	_refocus = focus
	player.refresh_build()
	status.emit(line)
	# Deferred: the pressed tile is freed by the rebuild.
	rebuild.call_deferred()
	changed.emit()


## The skill a tile holds (&"" for none, and for the fixed ones).
func _skill_at(sel: Dictionary) -> StringName:
	match sel.get("kind", ""):
		"book": return sel.key
		"slot": return player.build.slots[int(sel.key)]
	return &""


# --- Keys, pad and mouse ---

func _on_input(event: InputEvent) -> bool:
	if _held != &"" and not event is InputEventMouse and not _is_menu_key(event):
		# Carrying a skill: the button you want it on puts it there.
		for i in CharacterBuild.SLOT_COUNT:
			var action := StringName("skill_%d" % (i + 1))
			var pulled := event is InputEventJoypadMotion and Keybinds.pad_bindings(action).has(Keybinds.pad_code_for_event(event))
			if pulled or Keybinds.matches(action, event):
				place(_held, i)
				return true
	if (_held != &"" or _filling >= 0) and (_is_back(event) or (event is InputEventKey and event.is_action_pressed(&"ui_cancel"))):
		let_go()
		return true
	if _is_second(event) and _has_focus_inside() and _held == &"" and _filling < 0:
		var slot := _slot_of(_focused)
		if slot >= 0:
			take_off(slot)
			return true
	return false


## Keys that keep their menu job while you carry something: a skill bound to one is placed from the bar.
static func _is_menu_key(event: InputEvent) -> bool:
	for action: StringName in [&"ui_accept", &"ui_cancel", &"ui_up", &"ui_down", &"ui_left", &"ui_right"]:
		if event.is_action(action):
			return true
	return false


## The slot a tile stands for: its own, or the one its skill sits in (-1: none).
func _slot_of(sel: Dictionary) -> int:
	var id := _skill_at(sel)
	return player.build.slots.find(id) if id != &"" else -1


func _on_tile_mouse(event: InputEvent, sel: Dictionary) -> void:
	var mouse := event as InputEventMouseButton
	if mouse == null or not mouse.pressed or sel.kind == "fixed":
		return
	var quick := mouse.button_index == MOUSE_BUTTON_RIGHT or (mouse.button_index == MOUSE_BUTTON_LEFT and mouse.double_click)
	if not quick:
		return
	accept_event()
	if mouse.button_index == MOUSE_BUTTON_RIGHT and (_held != &"" or _filling >= 0):
		let_go()
		return
	# Straight on or off: a skill in a slot comes out, one in the book goes in the first free slot.
	var slot := _slot_of(sel)
	var id := _skill_at(sel)
	if slot >= 0:
		take_off(slot)
	elif id != &"" and player.build.free_slot() >= 0:
		place(id, player.build.free_slot())
	elif id != &"":
		pick_up(id)


func _drag_from(_at: Vector2, sel: Dictionary) -> Variant:
	var id := _skill_at(sel)
	if id == &"":
		return null
	var def := GameContent.skill(id)
	_held = id
	_filling = -1
	_refresh()
	set_drag_preview(_drag_picture(_skill_picture.bind(def), def.color))
	return {"skill": id}


func _can_drop_on(_at: Vector2, data: Variant, sel: Dictionary) -> bool:
	return data is Dictionary and data.has("skill") and sel.kind != "fixed"


func _drop_on(at: Vector2, data: Variant, sel: Dictionary) -> void:
	if sel.kind == "slot":
		place(data.skill, int(sel.key))
	else:
		_drop_on_book(at, data)


func _can_drop_on_book(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("skill")


func _drop_on_book(_at: Vector2, data: Variant) -> void:
	var slot := player.build.slots.find(data.skill)
	if slot >= 0:
		take_off(slot)
	else:
		let_go()


## A drag that ends nowhere drops the skill back where it was.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and is_inside_tree() and not is_drag_successful() and _held != &"":
		_held = &""
		_refresh()


func _on_device_changed() -> void:
	_refresh()


# --- What it says ---

func _slot_key(i: int) -> String:
	return Keybinds.prompt_label(StringName("skill_%d" % (i + 1)), _pad)


## Brings every tile's state, the hint line and the detail card up to date (no rebuild: tiles keep focus).
func _refresh() -> void:
	if not is_instance_valid(_hint):
		return
	var shown := _hovered if not _hovered.is_empty() else _focused
	var b := player.build
	for tile in _tiles():
		var sel: Dictionary = tile.get_meta(&"sel")
		tile.current = sel == shown
		match sel.kind:
			"slot":
				tile.key_text = _slot_key(int(sel.key))
				tile.target = _held != &"" or _filling == int(sel.key)
				tile.carried = _held != &"" and b.slots[int(sel.key)] == _held
			"book":
				var slot := b.slots.find(sel.key)
				tile.badge = _slot_key(slot) if slot >= 0 else ""
				tile.target = _filling >= 0
				tile.carried = _held == sel.key
			"fixed":
				tile.key_text = Keybinds.prompt_label(sel.key, _pad)
		tile.queue_redraw()
	_hint.text = _hint_text(shown)
	_hint.add_theme_color_override("font_color", Term.AMBER if _held != &"" or _filling >= 0 else Term.MID)
	_show_detail(shown)


func _hint_text(sel: Dictionary) -> String:
	if _held != &"":
		var keys := PackedStringArray()
		for i in CharacterBuild.SLOT_COUNT:
			keys.append(_slot_key(i))
		var skill_name := GameContent.skill(_held).display_name
		if _by_mouse:
			return "%s: click a slot for it. Right-click cancels." % skill_name
		return "%s: pick a slot, or press %s. %s cancels." % [skill_name, " / ".join(keys), "B" if _pad else "Esc"]
	if _filling >= 0:
		return "Pick a skill for %s. %s cancels." % [_slot_key(_filling), "B" if _pad else "Right-click" if _by_mouse else "Esc"]
	if sel.kind == "fixed":
		return "Comes with your %s." % {&"attack": "weapon and class", &"dodge": "class", &"finisher": "sponsor"}[sel.key]
	if _skill_at(sel) == &"":
		return "[%s] Choose a skill for this slot" % _main_key()
	var text := "[%s] %s" % [_main_key(), "Move" if _slot_of(sel) >= 0 else "Equip"]
	if _slot_of(sel) >= 0:
		text += "   [X] Take off"
	if not _pad:
		text += "   Mouse: drag, or right-click for on / off"
	return text


func _show_detail(sel: Dictionary) -> void:
	UiUtil.clear(_detail)
	_detail_scroll.scroll_vertical = 0
	var width := _detail_scroll.get_parent_control().get_parent_control().custom_minimum_size.x - 26.0
	if sel.kind == "fixed" and sel.key == &"finisher":
		_finisher_detail(width)
		return
	var def: SkillDefinition = null
	if sel.kind == "fixed":
		def = player.basic_def() if sel.key == &"attack" else player.dodge_def()
	else:
		def = GameContent.skill(_skill_at(sel))
	if def == null:
		_detail.add_child(detail_label("Nothing on %s" % _slot_key(int(sel.get("key", 0))), 8, Term.MID, width))
		_detail.add_child(detail_label("A button with no function. Relatable." if not _known().is_empty()
			else "Skills come on level-up cards. New ones go straight onto a free button.", 7, Term.DIM, width))
		return
	var rank := maxi(1, player.build.rank(def.id))
	_detail.add_child(_heading(_skill_picture.bind(def), def.color, def.display_name,
		["%s, rank %d of %d" % [def.category_name(), rank, def.max_rank]] as Array[String], width))
	if sel.kind == "fixed" and sel.key == &"attack":
		var report := player.basic_attack_report()
		var hits := PackedStringArray()
		for h: int in report.hits:
			hits.append(str(h))
		_detail.add_child(_fact("Damage", " / ".join(hits), width))
		_detail.add_child(_fact("Per second", "~%d" % roundi(report.dps), width))
	elif def.damage > 0.0:
		var p := def.params_at(rank)
		_detail.add_child(_fact("Damage", "%s %s" % [HitRiders.damage_text(p, SkillCaster.make_spec(player, def, p, float(p.damage)).amount),
			String(def.damage_type_in(p))], width))
	var full := def.params_at(rank)
	var staggers := Stagger.rating(full, def.damage_type_in(full), player.build.stagger_force())
	if staggers != "":
		_detail.add_child(_fact("Stagger", staggers, width))
	if Stagger.shove_of(full) >= Stagger.KNOCKBACK:
		_detail.add_child(_fact("Knockback", "Yes", width))
	if def.mana_cost > 0.0:
		_detail.add_child(_fact("Mana", str(roundi(def.mana_cost)), width))
	if def.is_movement():
		_detail.add_child(_fact("Cooldown", "%.1fs" % player.dodge_cooldown_total(), width))
	elif def.cooldown > 0.0:
		_detail.add_child(_fact("Cooldown", "%.1fs" % player.cooldown_total(def), width))
	if def.scaling != &"":
		_detail.add_child(_fact("Grows with", String(def.scaling).capitalize(), width))
	_detail.add_child(_rule(width))
	_detail.add_child(detail_label(def.description, 7, Term.TEXT, width))
	var ranks: Array = def.breakpoint_text.keys()
	ranks.sort()
	for r: Variant in ranks:
		_detail.add_child(detail_label("Rank %d: %s" % [int(r), def.breakpoint_text[r]], 6,
			Term.AMBER if rank >= int(r) else Term.DIM, width))


## What full hype plays now, or how to get something to play. Nobody starts with a finisher.
func _finisher_detail(width: float) -> void:
	var contract := player.finisher_contract()
	if contract == null:
		_detail.add_child(detail_label("No finisher", 8, Term.MID, width))
		var signed := player.patron_def()
		if signed:
			_detail.add_child(detail_label("Signed with %s. Reach favour tier %d and a full hype meter plays %s." % [
				signed.display_name, signed.finisher_tier, signed.finisher_name], 7, Term.TEXT, width))
		else:
			_detail.add_child(detail_label("Finishers belong to sponsors. Sign one at the Concierge.", 7, Term.TEXT, width))
			for def: PatronDefinition in GameContent.patron_list():
				_detail.add_child(_fact(def.display_name, def.finisher_name, width, def.color))
		return
	_detail.add_child(_heading(_star.bind(contract.color), contract.color, contract.finisher_name,
		["Billed by %s" % contract.display_name] as Array[String], width))
	_detail.add_child(_fact("Damage", "~%d %s" % [roundi(player.finisher_damage()), String(contract.finisher_type())], width))
	_detail.add_child(_fact("Reach", "%d px" % roundi(PlayerCharacter.FINISHER_RADIUS), width))
	_detail.add_child(_fact("Hype", "READY" if player.hype.is_full() else "%d%%" % roundi(player.hype.ratio() * 100.0), width))
	if player.finisher_locked():
		_detail.add_child(_fact("Airs from", "floor %d" % HypeMeter.FINISHER_FLOOR, width, Term.AMBER))
	_detail.add_child(_rule(width))
	_detail.add_child(detail_label("Spends a full hype meter. Nothing can hurt you while it plays. " + contract.finisher_text, 7, Term.TEXT, width))
