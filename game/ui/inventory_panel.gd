class_name InventoryPanel
extends LoadoutPanel
## The Gear tab, and the Green Room shop's Sell tab: the contestant wearing their gear (PaperDoll, a tile
## per slot), the bag as a grid of item pictures, and a card for the item under the cursor: what it does,
## what would change if you wore it, and what you can do with it. In the pause menu the figure has your
## main numbers beside it, which show the change before you wear anything.
##
## A / Enter wears a bag item or takes off a worn one, X sells (press twice: a sale is final). With a mouse:
## click picks, double-click or right-click wears / takes off, or drag between the bag and the figure.

const CELL := Vector2(36, 36)
const GAP := 2
const BELT_CELL := Vector2(17, 30)
## Columns of the bag under the figure (pause menu) and beside it (the shop).
const BAG_COLUMNS := 6
const SIDE_COLUMNS := 4
## Rows the shop's body has room for (with a quiver below): a bag with satchels gets wider instead of taller.
const SIDE_ROWS := 3
const PANEL_WIDTH := 420.0
const PANEL_HEIGHT := 236.0
const READOUT_WIDTH := 72.0
const GAIN := Color(0.5, 1.0, 0.55)
const LOSS := Color(1.0, 0.45, 0.4)
const DIM := Term.DIM

## Share of an item's value paid when selling here (the Concierge pays in full; the pause menu's
## remote buyback takes a cut).
var sell_rate := 1.0
var allow_equip := true
## Above zero: the shop's layout, for a body this size: figure, bag and card side by side.
var side_size := Vector2.ZERO
## {"kind": "bag" / "equip" / "ammo" / "belt", "key": bag index, slot, ammo id or belt column}: the tile focused or clicked last.
var _selected := {}
## The belt column picked up to swap with another; -1 = none.
var _moving := -1
## The tile under the mouse; its details show while it's there.
var _preview := {}
## The sale waiting for its second press.
var _selling: Item = null
var _detail: VBoxContainer
var _detail_scroll: ScrollContainer
var _action_row: HBoxContainer
## Your main numbers beside the figure (pause menu only).
var _readout: VBoxContainer


func setup(p_player: PlayerCharacter, p_sell_rate: float = 1.0, p_allow_equip: bool = true) -> InventoryPanel:
	player = p_player
	sell_rate = p_sell_rate
	allow_equip = p_allow_equip
	return self


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	var had_focus := _has_focus_inside()
	UiUtil.clear(self)
	_readout = null
	if not is_instance_valid(player):
		return
	if not _exists(_selected):
		_selected = _first()
	if side_size.x > 0.0:
		_moving = -1  # the shop buys no potions, so the belt stays off its Sell tab
	_preview = {}
	_selling = null
	var shop := side_size.x > 0.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var doll := _build_doll()
	if shop:
		row.add_child(doll)
		var side := _build_bag(_side_columns())
		if _has_quiver():
			side.add_child(_quiver(_side_columns() * (CELL.x + GAP) - GAP))
		row.add_child(side)
	else:
		var left := VBoxContainer.new()
		left.add_theme_constant_override("separation", 4)
		row.add_child(left)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 4)
		left.add_child(top)
		top.add_child(doll)
		var beside := VBoxContainer.new()
		beside.add_theme_constant_override("separation", 4)
		beside.custom_minimum_size.x = READOUT_WIDTH
		top.add_child(beside)
		_readout = VBoxContainer.new()
		_readout.add_theme_constant_override("separation", 0)
		beside.add_child(_readout)
		# With larger text the numbers alone are as tall as the figure: the belt and the quiver go under the bag, so the bag
		# and the figure still share the screen (at 150% you couldn't drag from one to the other).
		var under: BoxContainer = beside
		if Settings.text_scale() > 1.2:
			under = HBoxContainer.new()
			under.add_theme_constant_override("separation", 12)
		under.add_child(_build_belt())
		if _has_quiver():
			under.add_child(_quiver(READOUT_WIDTH))
		left.add_child(_build_bag(BAG_COLUMNS))
		if under != beside:
			left.add_child(under)
	var card := _detail_card(Vector2(_card_width(), side_size.y if shop else PANEL_HEIGHT), true)
	_detail = card.body
	_detail_scroll = card.scroll
	_action_row = card.actions
	row.add_child(card.card)
	_refresh()
	if had_focus:
		UiUtil.focus_later(_tile_for(_selected))


func _side_columns() -> int:
	return maxi(SIDE_COLUMNS, ceili(player.build.bag_size() / float(SIDE_ROWS)))


func _card_width() -> float:
	if side_size.x > 0.0:
		return side_size.x - PaperDoll.DOLL_SIZE.x - _side_columns() * (CELL.x + GAP) + GAP - 16.0
	return PANEL_WIDTH - BAG_COLUMNS * (CELL.x + GAP) + GAP - 8.0


## Detail text width: inside the card's margins and its reserved scrollbar.
func _detail_width() -> float:
	return _card_width() - 26.0


func _build_doll() -> PaperDoll:
	var doll := PaperDoll.new().setup(player.look(), player.weapon_look())
	doll.set_drag_forwarding(Callable(), _can_drop.bind({}), _drop.bind({}))
	for slot: StringName in Item.SLOTS:
		var item := player.build.equipped(slot)
		var tile := _tile({"kind": "equip", "key": slot}, PaperDoll.BOX, item, slot)
		tile.tooltip_text = "%s: %s" % [Item.SLOT_LABELS[slot], item.title() if item else "empty"]
		doll.add_box(slot, tile)
	return doll


func _build_bag(columns: int) -> VBoxContainer:
	var bag := player.build.bag
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	head.add_child(_text("BAG %d/%d" % [bag.size(), player.build.bag_size()], 8, Term.AMBER))
	if side_size.x <= 0.0:
		head.add_child(_text("Green arrow: likely better", 6, Term.DIM))
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	box.add_child(grid)
	for i in player.build.bag_size():
		var item: Item = bag[i] if i < bag.size() else null
		var tile := _tile({"kind": "bag", "key": i}, CELL, item)
		if item:
			tile.tooltip_text = "%s (%s %s)" % [item.title(), item.rarity_name(), Item.SLOT_LABELS[item.slot]]
			tile.upgrade = _is_upgrade(item)
		else:
			tile.disabled = true
			tile.focus_mode = Control.FOCUS_NONE
		grid.add_child(tile)
	return box


## The potion belt: a tile per column, with the button that drinks it.
func _build_belt() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.add_child(_text("BELT %d/%d" % [player.belt.count(), PotionBelt.COLUMNS * player.belt.rows], 6, Term.AMBER))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	box.add_child(row)
	for i in PotionBelt.COLUMNS:
		var id := player.belt.next(i)
		var tile := LoadoutTile.new()
		tile.custom_minimum_size = BELT_CELL
		tile.is_empty = id == &""
		tile.accent = Potions.color(id) if id != &"" else Term.MID
		tile.picture_size = 16.0
		if id != &"":
			tile.picture = _potion_picture.bind(id)
			tile.caption = "x%d" % player.belt.column(i).size()
			tile.tooltip_text = Potions.name_of(id)
		tile.carried = _moving == i
		tile.target = _moving >= 0 and _moving != i
		_wire(tile, {"kind": "belt", "key": i})
		row.add_child(tile)
	return box


static func _potion_picture(canvas: CanvasItem, rect: Rect2, id: StringName) -> void:
	LotIcon.paint(canvas, rect, id)


func _has_quiver() -> bool:
	return player.uses_ammo() or not player.build.ammo.is_empty()


## Arrows: a small tile per kind with its count; the lit one is loaded.
func _quiver(width: float) -> Control:
	var b := player.build
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.add_child(_text("ARROWS", 6, Term.AMBER))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", GAP)
	row.add_theme_constant_override("v_separation", GAP)
	row.custom_minimum_size.x = width
	box.add_child(row)
	var ids: Array[StringName] = [&""]
	for def: AmmoDefinition in GameContent.ammo_list():
		if b.ammo_count(def.id) > 0:
			ids.append(def.id)
	for id in ids:
		var tile := LoadoutTile.new()
		tile.custom_minimum_size = Vector2(22, 13)
		tile.caption = str(b.ammo_count(id)) if id != &"" else "inf"
		tile.accent = _ammo_color(id)
		tile.target = b.ammo_selected == id
		tile.tooltip_text = _ammo_name(id)
		_wire(tile, {"kind": "ammo", "key": id})
		row.add_child(tile)
	return box


static func _ammo_name(id: StringName) -> String:
	var def := GameContent.ammo_def(id)
	return def.display_name if def else "Plain Arrows"


static func _ammo_color(id: StringName) -> Color:
	var def := GameContent.ammo_def(id)
	return def.color if def else Color(0.85, 0.75, 0.6)


# --- Tiles ---

func _tile(sel: Dictionary, tile_size: Vector2, item: Item, slot: StringName = &"") -> LoadoutTile:
	var tile := LoadoutTile.new()
	tile.custom_minimum_size = tile_size
	tile.is_empty = item == null
	if item:
		tile.accent = item.color()
	if item or slot != &"":
		tile.picture = _item_picture.bind(item, item.slot if item else slot)
		tile.picture_size = 32.0 if item else 22.0
	_wire(tile, sel)
	return tile


static func _item_picture(canvas: CanvasItem, rect: Rect2, item: Item, slot: StringName) -> void:
	ItemIcon.paint(canvas, rect, item, slot)


func _wire(tile: LoadoutTile, sel: Dictionary) -> void:
	tile.set_meta(&"sel", sel)
	tile.focus_entered.connect(func() -> void:
		_selected = sel
		_preview = {}
		_refresh())
	tile.mouse_entered.connect(func() -> void:
		if not tile.disabled:
			_preview = sel
			_refresh())
	tile.mouse_exited.connect(func() -> void:
		if _preview == sel:
			_preview = {}
			_refresh())
	# A click only picks (the tile takes focus); the card's buttons act. A and Enter act at once.
	tile.pressed.connect(func() -> void:
		if not _by_mouse or sel.kind == "ammo" or (sel.kind == "belt" and _moving >= 0):
			act(sel))
	tile.gui_input.connect(func(event: InputEvent) -> void:
		var mouse := event as InputEventMouseButton
		if mouse and mouse.pressed and not tile.disabled and (mouse.button_index == MOUSE_BUTTON_RIGHT
				or (mouse.button_index == MOUSE_BUTTON_LEFT and mouse.double_click)):
			accept_event()
			act(sel))
	tile.set_drag_forwarding(_drag_from.bind(sel), _can_drop.bind(sel), _drop.bind(sel))


func focus_first() -> void:
	var tile := _tile_for(_selected)
	if tile:
		tile.grab_focus()


func selected_item() -> Item:
	return _item_for(_selected)


func _tile_for(sel: Dictionary) -> LoadoutTile:
	for node in find_children("*", "Button", true, false):
		if node.has_meta(&"sel") and node.get_meta(&"sel") == sel:
			return node as LoadoutTile
	return null


func _item_for(sel: Dictionary) -> Item:
	if sel.is_empty() or not is_instance_valid(player):
		return null
	match sel.kind:
		"equip": return player.build.equipped(sel.key)
		"bag": return player.build.bag[int(sel.key)] if int(sel.key) < player.build.bag.size() else null
	return null


func _exists(sel: Dictionary) -> bool:
	match sel.get("kind", ""):
		"equip", "belt": return true
		"bag": return _item_for(sel) != null
		"ammo": return _has_quiver() and (sel.key == &"" or player.build.ammo_count(sel.key) > 0)
	return false


## Where the cursor starts: the top of the bag, else the weapon.
func _first() -> Dictionary:
	return {"kind": "equip", "key": &"weapon"} if player.build.bag.is_empty() else {"kind": "bag", "key": 0}


# --- Doing things ---

## The main thing a tile does: wear, take off, load.
func act(sel: Dictionary) -> void:
	_selected = sel
	match sel.kind:
		"bag": _wear()
		"equip": _take_off()
		"belt": _move_column(int(sel.key))
		"ammo":
			player.build.select_ammo(sel.key)
			EventBus.build_changed.emit(player)
			_after_change()


func _on_input(event: InputEvent) -> bool:
	if _is_second(event) and _has_focus_inside() and _selected.get("kind") == "bag":
		_sell()
		return true
	if _moving >= 0 and _is_back(event):
		_moving = -1
		_after_change()
		return true
	if _selling and _is_back(event):
		_selling = null
		_refresh()
		return true
	return false


## The first press picks a column up, the second puts it down in another's place.
func _move_column(index: int) -> void:
	if _moving < 0:
		if player.belt.next(index) == &"":
			status.emit("Nothing in that column to move.")
			return
		_moving = index
		status.emit("Now pick the column it should swap with.")
	else:
		player.belt.swap(_moving, index)
		_moving = -1
		status.emit("Belt rearranged.")
	_after_change()


func _on_device_changed() -> void:
	_refresh()


func sale_price(item: Item) -> int:
	return maxi(1, roundi(item.sell_value() * sell_rate))


func _wear() -> void:
	if _selected.get("kind") != "bag" or not allow_equip:
		return
	var item := _item_for(_selected)
	if item and player.build.equip_from_bag(int(_selected.key)):
		player.refresh_build()
		status.emit("Wearing %s." % item.name)
		_after_change()


func _take_off() -> void:
	if _selected.get("kind") != "equip" or not allow_equip:
		return
	var item := _item_for(_selected)
	if item == null:
		return
	if player.build.unequip(_selected.key):
		player.refresh_build()
		status.emit("Took off %s." % item.name)
	else:
		status.emit("Bag full. Sell something; I take a cut.")
	_after_change()


## The first press asks, the second sells.
func _sell() -> void:
	if _selected.get("kind") != "bag":
		return
	var item := _item_for(_selected)
	if item == null:
		return
	if _selling != item:
		_preview = {}
		_refresh()
		_selling = item
		_show_actions(_selected, item)
		if sell_rate < 1.0:
			status.emit("Sell for $%d? The Concierge would pay $%d. Press again to sell." % [sale_price(item), item.sell_value()])
		else:
			status.emit("Sell for $%d? Press again to sell." % sale_price(item))
		return
	var price := sale_price(item)
	var index := int(_selected.key)
	player.build.sell_from_bag(index)
	player.gold += price
	status.emit("Sold %s for $%d. A steal. For me." % [item.name, price])
	# The next item moves into this place, so selling down the bag is X, X, X, X.
	var bag := player.build.bag
	_selected = {"kind": "bag", "key": mini(index, bag.size() - 1)} if not bag.is_empty() else _first()
	_after_change()


func _after_change() -> void:
	# Deferred: the pressed tile is freed by the rebuild.
	rebuild.call_deferred()
	changed.emit()


## Likely better than what you wear, by rarity and depth. Weapons your class doesn't train with never count.
func _is_upgrade(item: Item) -> bool:
	if item.slot == &"weapon" and player.build.has_class() and not player.build.class_def().weapon_families.has(item.family):
		return false
	var worn := player.build.equipped(item.slot)
	return worn == null or item.score() > worn.score()


func _drag_from(_at: Vector2, sel: Dictionary) -> Variant:
	var item := _item_for(sel)
	if item == null or not allow_equip:
		return null
	set_drag_preview(_drag_picture(_item_picture.bind(item, item.slot), item.color()))
	return {"gear": sel}


## Bag items land anywhere on the figure (each knows its slot); worn ones anywhere in the bag.
func _can_drop(_at: Vector2, data: Variant, sel: Dictionary) -> bool:
	if not (data is Dictionary and data.has("gear")):
		return false
	return (data.gear.kind == "bag") != (sel.get("kind", "equip") == "bag") and not sel.get("kind", "equip") in ["ammo", "belt"]


func _drop(_at: Vector2, data: Variant, _sel: Dictionary) -> void:
	act(data.gear)


# --- What it says ---

## Brings the tiles, numbers and card up to date with the cursor (no rebuild: tiles keep focus).
func _refresh() -> void:
	if not is_instance_valid(_detail):
		return
	_selling = null
	var shown := _preview if not _preview.is_empty() else _selected
	for node in find_children("*", "Button", true, false):
		var tile := node as LoadoutTile
		if tile and tile.has_meta(&"sel") and tile.current != (tile.get_meta(&"sel") == shown):
			tile.current = not tile.current
			tile.queue_redraw()
	_show_readout(shown)
	UiUtil.clear(_detail)
	UiUtil.clear(_action_row)
	_detail_scroll.scroll_vertical = 0
	if shown.kind == "ammo":
		_show_ammo(shown.key)
		return
	if shown.kind == "belt":
		_show_column(int(shown.key))
		return
	var item := _item_for(shown)
	if item:
		_show_item(shown, item)
	else:
		_detail.add_child(detail_label("%s: empty" % Item.SLOT_LABELS.get(shown.key, "Slot"), 8, Term.MID, _detail_width()))
		_detail.add_child(detail_label("Nothing here. Not even a sticker.", 7, Term.DIM, _detail_width()))


func _show_item(sel: Dictionary, item: Item) -> void:
	var width := _detail_width()
	var worn := player.build.equipped(item.slot)
	var kind := "%s %s" % [item.rarity_name(), String(Item.SLOT_LABELS[item.slot]).to_lower()]
	_detail.add_child(_heading(_item_picture.bind(item, item.slot), item.color(), item.title(),
		[kind, "Level %d%s" % [item.item_level, ", worn" if sel.kind == "equip" else ""]] as Array[String], width))
	for line in item.describe_lines():
		_detail.add_child(detail_label(line, 7, Color.WHITE, width))
	if item.trick_text() != "":
		_detail.add_child(detail_label(item.trick_text(), 7, Item.TRICK_COLOR, width))
	if item.signature_text() != "":
		_detail.add_child(detail_label(item.signature_text(), 7, Item.SIGNATURE_COLOR, width))
	if item.slot == &"weapon":
		_detail.add_child(weapon_line(player, item, width))
		if player.build.class_def().weapon_families.has(item.family):
			_detail.add_child(detail_label("Class weapon: +10% damage", 7, Term.TEXT, width))
	if sel.kind == "bag":
		_detail.add_child(_rule(width))
		_detail.add_child(detail_label("Instead of %s:" % worn.title() if worn else "In your empty %s slot:" % String(Item.SLOT_LABELS[item.slot]).to_lower(),
			6, Term.DIM, width))
		var diff := item.compare_to(worn)
		if diff.is_empty():
			_detail.add_child(detail_label("no change", 7, Term.DIM, width))
		for m in diff:
			_detail.add_child(detail_label(ModifierText.describe(m), 7, GAIN if m.value > 0.0 else LOSS, width))
	_detail.add_child(_rule(width))
	_detail.add_child(detail_label(item.flavor_text(player.build.class_def()), 6, Term.MID, width))
	_show_actions(sel, item)


func _show_actions(sel: Dictionary, item: Item) -> void:
	UiUtil.clear(_action_row)
	if sel.kind == "equip":
		if allow_equip:
			_action_row.add_child(_card_button("Take off", _main_key(), act.bind(sel)))
		return
	if allow_equip:
		_action_row.add_child(_card_button("Wear", _main_key(), act.bind(sel)))
	var sure := _selling == item
	_action_row.add_child(_card_button("Sure? $%d" % sale_price(item) if sure else "Sell $%d" % sale_price(item), "X", func() -> void:
		_selected = sel
		_sell(), sure))


## Your main numbers, and what the bag item under the cursor would make of them.
func _show_readout(sel: Dictionary) -> void:
	if _readout == null:
		return
	UiUtil.clear(_readout)
	var now := player.gear_numbers()
	var item := _item_for(sel) if sel.kind == "bag" else null
	var then := player.gear_numbers(item) if item else now
	for row: Array in [["DPS", "dps"], ["Armor", "armor"], ["Health", "health"], ["Mana", "mana"]]:
		_readout.add_child(_text(row[0], 6, Term.DIM))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		_readout.add_child(line)
		line.add_child(_text(str(roundi(now[row[1]])), 8, Color.WHITE))
		var delta := roundi(then[row[1]] - now[row[1]])
		if delta != 0:
			line.add_child(_text("%+d" % delta, 8, GAIN if delta > 0 else LOSS))


## What a quiver entry does: name, rounds, effect and the System AI's description.
func _show_ammo(id: StringName) -> void:
	var width := _detail_width()
	var loaded := player.build.ammo_selected == id
	var def := GameContent.ammo_def(id)
	_detail.add_child(detail_label(_ammo_name(id), 8, _ammo_color(id), width))
	if def == null:
		_detail.add_child(detail_label("Free and endless. No effect.", 7, Color.WHITE, width))
		_detail.add_child(detail_label("\"Pointy end goes toward the problem. That's the whole manual.\"\n- The System AI, Training Department",
			6, Term.MID, width))
	else:
		_detail.add_child(detail_label("Special ammo, %d left" % player.build.ammo_count(id), 6, Term.MID, width))
		_detail.add_child(detail_label(def.short_effect(), 7, Color.WHITE, width))
		_detail.add_child(detail_label(def.description, 6, Term.MID, width))
	if loaded:
		_action_row.add_child(_text("Loaded. [%s] cycles in play." % Keybinds.prompt_label(&"ammo", _pad), 7, Term.DIM))
	else:
		_action_row.add_child(_card_button("Load", _main_key(), act.bind({"kind": "ammo", "key": id})))


## A belt column: what its button drinks next, and what is behind it.
func _show_column(index: int) -> void:
	var width := _detail_width()
	var id := player.belt.next(index)
	var button := Keybinds.prompt_label(Keybinds.BELT[index], _pad)
	if id == &"":
		_detail.add_child(detail_label("Belt column %d: empty" % (index + 1), 8, Term.MID, width))
		_detail.add_child(detail_label("[%s] drinks from here. Potions you pick up fill a column of their own colour first." % button, 7, Term.DIM, width))
	else:
		_detail.add_child(_heading(_potion_picture.bind(id), Potions.color(id), Potions.name_of(id),
			["Belt column %d: [%s] drinks it" % [index + 1, button]] as Array[String], width))
		_detail.add_child(detail_label(Potions.effect_text(id), 7, Color.WHITE, width))
		var behind := player.belt.column(index).slice(1)
		if not behind.is_empty():
			_detail.add_child(detail_label("Behind it: %s" % ", ".join(Potions.describe(behind)), 7, Term.TEXT, width))
		_detail.add_child(_rule(width))
		_detail.add_child(detail_label(Potions.text_of(id), 6, Term.MID, width))
	if _moving >= 0 or id != &"":
		_action_row.add_child(_card_button("Put here" if _moving >= 0 else "Move", _main_key(), act.bind({"kind": "belt", "key": index})))


## A weapon's numbers in your hands: damage per hit, DPS, and the DPS change against the worn
## weapon ("YOUR HITS 9 / 9 / 14   DPS 21  (+4 vs worn)").
static func weapon_line(who: PlayerCharacter, item: Item, width: float) -> Control:
	var r := who.weapon_report(item)
	var hits := PackedStringArray()
	for h: int in r.hits:
		hits.append(str(h))
	var text := "YOUR HITS %s %s   DPS %.0f" % [" / ".join(hits), String(r.type), float(r.dps)]
	var color := Term.AMBER
	var worn := who.build.equipped(&"weapon")
	if item != worn:
		var delta := float(r.dps) - float(who.basic_attack_report().dps)
		if absf(delta) >= 0.5:
			text += "  (%+.0f vs worn)" % delta
			color = GAIN if delta > 0.0 else LOSS
	return detail_label(text, 7, color, width)


## "vs Hard Hat: +5 armor -2 Agility", gains green and losses red (also used by the shop).
static func compare_row(item: Item, worn: Item) -> Control:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_child(_text("vs %s:" % (worn.title() if worn else "empty slot"), 6, DIM))
	var diff := item.compare_to(worn)
	if diff.is_empty():
		row.add_child(_text("no change", 6, DIM))
	for m in diff:
		row.add_child(_text(ModifierText.describe(m), 6, GAIN if m.value > 0.0 else LOSS))
	return row


static func _slot_button(label: String, color: Color, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = label
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = min_size
	color = Term.tint(color)
	b.add_theme_font_size_override("font_size", Term.size(8))
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", color.lightened(0.3))
	b.add_theme_color_override("font_focus_color", color.lightened(0.3))
	b.add_theme_color_override("font_disabled_color", DIM)
	b.focus_mode = Control.FOCUS_ALL
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.02, 0.08, 0.1, 0.9)
	normal.border_color = Color(color, 0.35)
	normal.set_border_width_all(1)
	normal.set_content_margin_all(2)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(Term.CYAN, 0.12)
	var focus := hover.duplicate() as StyleBoxFlat
	focus.border_color = Term.CYAN
	var empty := normal.duplicate() as StyleBoxFlat
	empty.bg_color = Color(0.01, 0.04, 0.05, 0.8)
	empty.border_color = Color(Term.CYAN, 0.1)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", focus)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("disabled", empty)
	return b
