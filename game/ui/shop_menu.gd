class_name ShopMenu
extends CanvasLayer
## Green Room shop for one contestant, in tabs: Services (consumables, services and skill
## licenses; one click buys), Gear (this floor's rolled stock; pick, compare with what you wear,
## then Buy; a showcase of better pieces and a paid restock), Workshop (refit what you wear, upgrades), Sell (the inventory panel; the Concierge pays full value), Loot Boxes (open the boxes
## you've banked, with a little ceremony) and Sponsors (sign one patron; GAME_DESIGN §4; shelved behind
## Features.SPONSORS). Pauses the game (co-op
## shopping without a pause comes with M7). Mouse throughout; keyboard: Q/E tabs, W/S or arrows to
## pick, Enter / Space to press, Esc / Tab to leave. Gamepad: LB/RB tabs, D-pad, A presses (on a Gear
## row it jumps to Buy), B steps back (Buy -> row) or leaves. Lists and details scroll inside fixed
## boxes, so the window never changes size while you browse.

const WIDTH := 584.0
## List tabs are two panes: rows on the left, the Buy button and the full text on the right.
const LIST_WIDTH := 300.0
const PANE_GAP := 8.0
const DETAIL_PANE := WIDTH - LIST_WIDTH - PANE_GAP
const BODY_HEIGHT := 196.0
const LIST_HEIGHT := 112.0
const DETAIL_HEIGHT := 82.0
const STATUS_HEIGHT := 22.0
const ROW_WIDTH := LIST_WIDTH - 12.0
## Detail text width: inside the detail box's reserved scrollbar, so text never widens the window.
const DETAIL_WIDTH := DETAIL_PANE - 12.0
const GOLD := Term.AMBER
const DIM := Term.DIM
const ACCENT := Color(0.5, 1.0, 0.65)
const TABS := ["services", "gear", "workshop", "sell", "boxes", "sponsors"]
const TAB_LABELS := {"services": "Services", "gear": "Gear", "workshop": "Workshop", "sell": "Sell", "boxes": "Loot Boxes", "sponsors": "Sponsors"}
const BOX_LIST_HEIGHT := 62.0
## Few sponsors: a short list leaves room for the contract (likes, hates, every tier).
const SPONSOR_LIST_HEIGHT := 48.0
const GREETINGS := [
	"Welcome to the Green Room. Buy something or leave; loitering is billed by the minute.",
	"Concierge online. Prices are final. So, statistically, are you.",
	"Ah, a customer. My condolences on your finances.",
	"I also buy. At a price I find fair. You will not.",
]

var player: PlayerCharacter
## More than one contestant up when it opened: the game isn't paused (see _ready).
var _coop := false
var director: RunDirector
var _tab := "services"
var _tab_buttons := {}
var _body: VBoxContainer
## The current tab's rows (inside a scroll box that follows focus).
var _rows: VBoxContainer
var _detail: VBoxContainer
var _buy_row: HBoxContainer
var _buy_button: Button
var _status: Label
var _gold: HBoxContainer
var _gear_pick: Item
var _reveal: LootBoxReveal
## A patron the contestant pressed once while signed with someone else (press again to switch).
var _switch_pending: StringName = &""


## The tabs on show (Sponsors only while Features.SPONSORS is on).
static func tabs() -> Array:
	return TABS.filter(func(t: String) -> bool:
		return t != "sponsors" or Features.SPONSORS)


func setup(p_player: PlayerCharacter, p_director: RunDirector) -> ShopMenu:
	player = p_player
	director = p_director
	return self


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_prompt")
	add_to_group("fullscreen_menu")
	# Co-op (M7): the floor keeps running while one contestant shops (the Green Room is safe); only the
	# shopper's controls are held. Solo, the shop pauses as before.
	_coop = PlayerRegistry.get_alive_players().size() > 1
	if _coop and player:
		player.input.menu_lock = true
	else:
		get_tree().paused = true
	var box := ShopChrome.window(self, "Green Room Concierge", ACCENT, WIDTH)
	box.add_child(_wrapped(GREETINGS[Rng.stream(&"announcer").randi() % GREETINGS.size()], 8, Color(0.8, 0.9, 0.85)))
	var made: Dictionary = ShopChrome.tab_bar(TAB_LABELS, tabs(), "", ACCENT, WIDTH)
	var bar: HBoxContainer = made.bar
	bar.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.add_child(bar)
	for id: String in tabs():
		var b: Button = made.buttons[id]
		b.pressed.connect(_show_tab.bind(id))
		_tab_buttons[id] = b
	_gold = ShopChrome.wallet_tiles([])
	_gold.visible = false
	box.add_child(_gold)
	# Every tab draws into the same fixed-height box; anything taller (the Sell tab's inventory)
	# scrolls inside it, following focus, so the window keeps one size. The whole window is clamped
	# to the viewport: the shop lives in a 640x360 pixel-art viewport and a tall minimum would push
	# its top off-screen.
	var body_scroll := ScrollContainer.new()
	body_scroll.custom_minimum_size = Vector2(WIDTH, _body_h())
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	body_scroll.follow_focus = true
	box.add_child(body_scroll)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 2)
	_body.custom_minimum_size = Vector2(WIDTH, body_scroll.custom_minimum_size.y)
	body_scroll.add_child(_body)
	_status = ShopChrome.status_line(WIDTH)
	box.add_child(_status)
	_refresh_gold()
	box.add_child(ShopChrome.hint("Click, or Q/E: tabs   W/S: pick   Enter: buy   Esc: leave   (pad: LB/RB tabs, D-pad, A, B back, START leave)"))
	_show_tab("services")


func show_tab(id: String) -> void:
	_show_tab(id)


func _show_tab(id: String, focus_first := true) -> void:
	_tab = id
	for t: String in _tab_buttons:
		var on := t == id
		var old_b := _tab_buttons[t] as Button
		var fresh := ShopChrome.make_tab_button(str(TAB_LABELS[t]).to_upper(), on, ACCENT)
		fresh.pressed.connect(_show_tab.bind(t))
		old_b.replace_by(fresh)
		old_b.queue_free()  # replace_by only detaches it
		_tab_buttons[t] = fresh
	UiUtil.clear(_body)
	_detail = null
	_rows = null
	_buy_row = null
	_buy_button = null
	_reveal = null
	if id != "sell" and id != "boxes":
		_build_frame(id == "gear", SPONSOR_LIST_HEIGHT if id == "sponsors" else -1.0)
	match id:
		"services": _build_services()
		"gear": _build_gear()
		"workshop": _build_workshop()
		"sell": _build_sell()
		"boxes": _build_boxes()
		"sponsors": _build_sponsors()
	_refresh_gold()
	if focus_first:
		_focus_first.call_deferred()


func _refresh_gold() -> void:
	if not is_instance_valid(player):
		return
	var tiles: HBoxContainer = ShopChrome.wallet_tiles([
		["$%d" % player.gold, "gold"],
		["%d" % player.belt.count(Potions.HEAL), "healing"],
		["%d" % player.belt.count(Potions.MANA), "mana"],
		["%d" % maxi(0, player.bailouts), "bailouts"],
		["%d" % player.build.rerolls_left, "rerolls"],
		["%d" % player.build.banishes_left, "banishes"],
		["%d/%d" % [player.build.bag.size(), player.build.bag_size()], "bag"],
		["%d" % player.boxes.size(), "boxes"],
	])
	UiUtil.clear(_gold)
	for tile in tiles.get_children():
		tiles.remove_child(tile)
		_gold.add_child(tile)
	tiles.queue_free()
	_gold.visible = _gold.get_child_count() > 0


## Fixed layout for the list tabs: scrolling rows, then (Gear) a Buy row, then scrolling detail.
## The room the list can use: the viewport height minus the chrome (title band, greeting, tabs,
## wallet, status, hint). The shop lives in a 640x360 pixel-art viewport.
func _body_h() -> float:
	return maxf(60.0, get_viewport().get_visible_rect().size.y - 190.0)


func _build_frame(with_buy: bool, _list_height: float = -1.0) -> void:
	var height := _body_h()
	var panes := HBoxContainer.new()
	panes.add_theme_constant_override("separation", int(PANE_GAP))
	_body.add_child(panes)
	var list := ScrollContainer.new()
	list.custom_minimum_size = Vector2(LIST_WIDTH, height)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	list.follow_focus = true
	panes.add_child(list)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	list.add_child(_rows)
	var side := PanelContainer.new()
	var side_style := Term.inset(4.0)
	side_style.border_color = Color(ACCENT, 0.35)
	side_style.border_width_left = 1
	side.add_theme_stylebox_override("panel", side_style)
	panes.add_child(side)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	side.add_child(column)
	if with_buy:
		_buy_row = HBoxContainer.new()
		_buy_row.custom_minimum_size.y = 20
		_buy_row.add_theme_constant_override("separation", 6)
		column.add_child(_buy_row)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.custom_minimum_size = Vector2(DETAIL_PANE - 8.0, height - 8.0 - (23.0 if with_buy else 0.0))
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	detail_scroll.add_to_group(UiUtil.STICK_SCROLL_GROUP)
	column.add_child(detail_scroll)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 1)
	detail_scroll.add_child(_detail)


# --- Services and licenses ---

func _build_services() -> void:
	for item in ShopCatalog.ITEMS:
		if not director.stocks(item):
			continue
		var price := director.price(item, player)
		var potion := ShopCatalog.potion_sold(item, director.shop_depth())
		var title := Potions.name_of(potion) if potion != &"" else str(item.name)
		var b := _row(title, price, Potions.color(potion) if potion != &"" else Color.WHITE)
		b.pressed.connect(func() -> void:
			var error := director.buy(player, String(item.id))
			_status.text = error if error != "" else "Purchased: %s. No refunds." % title
			_rebuild_keep_focus(b))
		_hover_text(b, "%s  %s" % [Potions.effect_text(potion), Potions.text_of(potion)] if potion != &"" else TipCard.plain_text(String(item.text)))
		_rows.add_child(b)
	var licenses := director.licenses_for(player)
	if not licenses.is_empty():
		_rows.add_child(_heading("SKILL LICENSES  (into a free slot, else your skill book)", 8, GOLD))
	for skill in licenses:
		if FieldNotes.active:
			FieldNotes.active.record_skill(skill.id)
		var needs := PackedStringArray() if SkillGate.allows(player.build, skill.id) else SkillGate.missing(player.build, skill.id)
		var b := _row("License: %s%s" % [skill.display_name, "  (needs %s)" % " and ".join(needs) if not needs.is_empty() else ""], director.license_price(player), skill.color)
		b.pressed.connect(func() -> void:
			var error := director.buy_license(player, skill.id)
			_status.text = error if error != "" else "Licensed: %s. Check your skill bar, or the skill book if the bar's full. Try not to hurt yourself." % skill.display_name
			_rebuild_keep_focus(b))
		_hover_text(b, "%s  %s" % [skill.description, skill.summary(1)])
		_rows.add_child(b)
	if player.uses_ammo():
		_rows.add_child(_heading("SPECIAL AMMO  (%s cycles what's loaded; plain arrows are free)" % Keybinds.short_label(&"ammo"), 8, GOLD))
		for ammo: AmmoDefinition in GameContent.ammo_list():
			var b := _row("%s x%d  (have %d)" % [ammo.display_name, ammo.bundle, player.build.ammo_count(ammo.id)],
				director.ammo_price(ammo, player), ammo.color)
			b.pressed.connect(func() -> void:
				var error := director.buy_ammo(player, ammo.id)
				_status.text = error if error != "" else "Bought %d %s. Point the sharp end away from me." % [ammo.bundle, ammo.display_name]
				_rebuild_keep_focus(b))
			_hover_text(b, "%s  %s" % [ammo.short_effect(), ammo.description])
			_rows.add_child(b)
	_set_detail_text("Hover or pick something to read the small print. One click buys.")


# --- Gear ---

func _build_gear() -> void:
	var stock := director.shop_stock()
	if stock.is_empty():
		_rows.add_child(_heading("Sold out. You bought the lot. I'm almost impressed.", 8, DIM))
	if _gear_pick and not stock.has(_gear_pick):
		_gear_pick = null
	var fresh := _row("Clear the shelf, bring new stock", director.restock_price(player), ACCENT)
	fresh.pressed.connect(func() -> void:
		var error := director.restock(player)
		_status.text = error if error != "" else "New stock. The old stock has been told it was never wanted."
		_gear_pick = null
		_rebuild_keep_focus(fresh))
	fresh.focus_entered.connect(func() -> void:
		_gear_pick = null
		_show_gear_detail())
	_rows.add_child(fresh)
	var showing := false
	for item in stock:
		if director.is_showcase(item) and not showing:
			showing = true
			_rows.add_child(_heading("SHOWCASE  (rare or better, priced to match)", 8, GOLD))
		var b := _row("%s  (%s)" % [item.name, Item.SLOT_LABELS[item.slot]],
			director.gear_price(item, player), item.color())
		b.set_meta(&"item", item)
		b.pressed.connect(func() -> void:
			_gear_pick = item
			_show_gear_detail()
			if _buy_button:
				_buy_button.grab_focus())
		b.focus_entered.connect(func() -> void:
			_gear_pick = item
			_show_gear_detail())
		_rows.add_child(b)
	_show_gear_detail()


func _show_gear_detail() -> void:
	if _detail == null:
		return
	UiUtil.clear(_detail)
	UiUtil.clear(_buy_row)
	_buy_button = null
	var item := _gear_pick
	if item == null:
		_detail.add_child(InventoryPanel.detail_label("Pick an item to compare it with what you wear. Restocked %s; " % ("every time you come back from a trip" if CampaignState.current else "every floor") +
			"everything is final sale.", 7, DIM, DETAIL_WIDTH))
		_detail.add_child(_label("CURRENTLY WORN", 7, GOLD))
		for slot: StringName in Item.SLOTS:
			var worn := player.build.equipped(slot)
			_detail.add_child(InventoryPanel.detail_label("%s: %s" % [Item.SLOT_LABELS[slot], worn.title() if worn else "-"],
				6, worn.color() if worn else DIM, DETAIL_WIDTH))
		return
	_detail.add_child(InventoryPanel.detail_label(", ".join(item.describe_lines()), 7, Color.WHITE, DETAIL_WIDTH))
	if item.trick_text() != "":
		_detail.add_child(InventoryPanel.detail_label(item.trick_text(), 7, Item.TRICK_COLOR, DETAIL_WIDTH))
	if item.slot == &"weapon":
		_detail.add_child(InventoryPanel.weapon_line(player, item, DETAIL_WIDTH))
	var current := player.build.equipped(item.slot)
	if current:
		_detail.add_child(InventoryPanel.detail_label("WORN: %s  (%s)" % [current.name, current.rarity_name()], 7, current.color(), DETAIL_WIDTH))
		_detail.add_child(InventoryPanel.detail_label(", ".join(current.describe_lines()), 6, Color(0.8, 0.8, 0.85), DETAIL_WIDTH))
		if current.trick_text() != "":
			_detail.add_child(InventoryPanel.detail_label(current.trick_text(), 6, Color(0.8, 0.8, 0.85), DETAIL_WIDTH))
	_detail.add_child(InventoryPanel.compare_row(item, current))
	_detail.add_child(InventoryPanel.detail_label(item.flavor_text(player.build.class_def()), 6, Color(0.75, 0.75, 0.8), DETAIL_WIDTH))
	var price := director.gear_price(item, player)
	var buy := _button("Buy $%d" % price, GOLD if player.gold >= price else Color(0.9, 0.5, 0.45), Vector2(70, 14))
	_buy_button = buy
	buy.alignment = HORIZONTAL_ALIGNMENT_CENTER
	buy.pressed.connect(func() -> void:
		var error := director.buy_gear(player, item)
		_status.text = error if error != "" else "Sold: %s. It's yours now. So is the smell." % item.name
		if error == "":
			_gear_pick = null
			_show_tab.call_deferred("gear")
		else:
			_refresh_gold())
	_buy_row.add_child(buy)
	# Expanding and wrapping: a long item name must never widen the window, and must stay readable
	# (playtest 2026-12-16), so it wraps onto a second line at a smaller size instead of being cut.
	var long_name := item.name.length() > 22
	var name_label := _label("%s  (%s)" % [item.name, item.rarity_name()], 8 if long_name else 9, item.color())
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.custom_minimum_size.x = 1
	_buy_row.add_child(name_label)
	if not long_name:
		_buy_row.add_child(_label("(B: back to the list)", 7, DIM))


# --- Workshop ---

func _build_workshop() -> void:
	var hub := director.campaign != null
	var cap := director.refit_cap()
	_rows.add_child(_heading("REFIT WHAT YOU WEAR  (up to +%d here)" % cap, 8, GOLD))
	for slot: StringName in Item.SLOTS:
		var item := player.build.equipped(slot)
		if item == null:
			continue
		if item.refit >= cap:
			var done := _button("%s  (as far as it goes%s)" % [item.title(), "" if cap >= Item.REFIT_MAX else " here"], item.color().darkened(0.3), Vector2(ROW_WIDTH, 14))
			done.focus_entered.connect(_show_refit.bind(item, false))
			done.mouse_entered.connect(_show_refit.bind(item, false))
			_rows.add_child(done)
			continue
		var b := _row("%s  ->  +%d" % [item.title(), item.refit + 1], director.refit_price(item, player), item.color())
		b.pressed.connect(func() -> void:
			var error := director.refit(player, item)
			_status.text = error if error != "" else "Refitted: %s. I hit it with a hammer until it apologised." % item.title()
			_rebuild_keep_focus(b))
		b.focus_entered.connect(_show_refit.bind(item, true))
		b.mouse_entered.connect(_show_refit.bind(item, true))
		_rows.add_child(b)
	_rows.add_child(_heading("UPGRADES  (%s)" % ("yours for good" if hub else "for the rest of the season"), 8, GOLD))
	for row in ShopCatalog.workshop_rows(hub):
		var price := director.workshop_price(str(row.id), player)
		if price <= 0:
			var gone := _button("%s  (%s)" % [row.name, "no points spent yet" if row.id == "retrain" else "you have them all"], DIM, Vector2(ROW_WIDTH, 14))
			_hover_text(gone, ShopCatalog.workshop_text(row, hub))
			_rows.add_child(gone)
			continue
		var b := _row(str(row.name), price, Color.WHITE)
		b.pressed.connect(func() -> void:
			var error := director.buy_workshop(player, str(row.id))
			_status.text = error if error != "" else "Done: %s. No refunds." % row.name
			_rebuild_keep_focus(b))
		_hover_text(b, ShopCatalog.workshop_text(row, hub))
		_rows.add_child(b)
	_set_detail_text("Gold in, improvements out. A refit adds a tenth to everything good about an item, makes a weapon hit harder, and stays with it.")


func _show_refit(item: Item, can: bool) -> void:
	if _detail == null:
		return
	UiUtil.clear(_detail)
	_detail.add_child(InventoryPanel.detail_label(item.title(), 8, item.color(), DETAIL_WIDTH))
	_detail.add_child(InventoryPanel.detail_label("NOW: " + ", ".join(item.describe_lines()), 7, Color(0.8, 0.8, 0.85), DETAIL_WIDTH))
	if can:
		var after := Item.from_dict(item.to_dict())
		after.refit += 1
		_detail.add_child(InventoryPanel.detail_label("AFTER: " + ", ".join(after.describe_lines()), 7, Color(0.6, 1.0, 0.6), DETAIL_WIDTH))


# --- Sell ---

func _build_sell() -> void:
	var panel := InventoryPanel.new().setup(player, 1.0, true)
	panel.side_size = Vector2(WIDTH, _body_h())
	panel.owner_input = player.input if player else null
	panel.changed.connect(_refresh_gold)
	panel.status.connect(func(text: String) -> void: _status.text = text)
	_body.add_child(panel)


# --- Loot boxes ---

func _build_boxes() -> void:
	var list := ScrollContainer.new()
	list.custom_minimum_size = Vector2(WIDTH, BOX_LIST_HEIGHT)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	list.follow_focus = true
	_body.add_child(list)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	list.add_child(_rows)
	_reveal = LootBoxReveal.new(Vector2(WIDTH, BODY_HEIGHT - BOX_LIST_HEIGHT - 4.0))
	_body.add_child(_reveal)
	_fill_box_rows()
	_reveal.show_hint("Boxes come from special and career achievements, boss kills, sponsor tiers and finishers that kill %d or more. " % ShowTracker.FINISHER_BOX_KILLS +
		"At Must-See hype or better, a box arrives a tier up. Pressing again skips the ceremony. Odds available on request. Request denied.")


func _fill_box_rows() -> void:
	UiUtil.clear(_rows)
	if player.boxes.is_empty():
		_rows.add_child(_heading("No boxes. Earn some. The audience rewards spectacle, not attendance.", 8, DIM))
		return
	# Worst to best: the Bronze pile first, the Legendary at the bottom.
	for tier in range(LootBox.Tier.BRONZE, LootBox.Tier.LEGENDARY + 1):
		var count := player.boxes.count(tier)
		if count == 0:
			continue
		var next := player.box_reason(player.boxes.find(tier))
		var b := _button("Open: %s  (x%d)%s" % [LootBox.name_of(tier), count, ("  " + next) if next != "" else ""],
			LootBox.color_of(tier), Vector2(WIDTH - 12.0, 16))
		b.icon = LootBoxReveal.icon(tier, false)
		b.expand_icon = true
		b.clip_text = true
		var why := PackedStringArray()
		for i in player.boxes.size():
			if player.boxes[i] == tier and player.box_reason(i) != "":
				why.append("- " + player.box_reason(i))
		_hover_text(b, "%s\n%s%s" % [LootBox.name_of(tier), LootBox.BLURBS[tier],
			("\n\nEarned for:\n" + "\n".join(why)) if not why.is_empty() else ""])
		b.pressed.connect(_open_box.bind(tier))
		_rows.add_child(b)


func _open_box(tier: int) -> void:
	if _reveal and not _reveal.is_done():
		# A second press skips the ceremony, but not the echo of the press that opened the box.
		if _reveal.can_skip():
			_reveal.skip()
		return
	var contents := director.open_box(player, tier)
	if contents.is_empty():
		return
	var lines := LootBox.describe(contents)
	if str(contents.get("reason", "")) != "":
		lines.insert(0, "Earned for: %s" % contents.reason)
	_reveal.play(tier, lines, PackedStringArray(contents.get("notes", [])))
	_status.text = LootBox.BLURBS[tier]
	_refresh_gold()
	_fill_box_rows()
	_focus_first.call_deferred()


# --- Sponsors ---

func _build_sponsors() -> void:
	for def: PatronDefinition in GameContent.patron_list():
		var signed := player.patron == def.id
		var text := "%s: %s" % [def.display_name, def.suits]
		if signed:
			text = "SIGNED: %s, tier %d, favour %d" % [def.display_name, def.tier_for(player.favour), player.favour]
		var b := _button(text, def.color if signed else def.color.darkened(0.15), Vector2(ROW_WIDTH, 13))
		b.pressed.connect(func() -> void:
			if player.patron != &"" and player.patron != def.id and _switch_pending != def.id:
				_switch_pending = def.id
				_status.text = "You're signed with %s. Press again to switch: favour resets to 0 and their perks go with it." % GameContent.patron(player.patron).display_name
				return
			_switch_pending = &""
			var error := director.sign_patron(player, def.id)
			_status.text = error if error != "" else "Signed with %s. Read the contract? Nobody does." % def.display_name
			_rebuild_keep_focus(b))
		b.mouse_entered.connect(_show_patron.bind(def))
		b.focus_entered.connect(_show_patron.bind(def))
		_rows.add_child(b)
	_set_detail_text("One sponsor per contestant. Pick the one who likes how you already fight: every kill they enjoy is favour, and favour tiers grant perks and a loot box each. Signing also gets you their finisher, and there is no other way to have one.")


func _show_patron(def: PatronDefinition) -> void:
	if _detail == null:
		return
	UiUtil.clear(_detail)
	_detail.add_child(InventoryPanel.detail_label(def.title, 8, def.color, DETAIL_WIDTH))
	# In full here: the list's row cuts it short in large text.
	_detail.add_child(InventoryPanel.detail_label("For: %s" % def.suits, 7, Color.WHITE, DETAIL_WIDTH))
	_detail.add_child(InventoryPanel.detail_label(def.description, 7, Color(0.85, 0.85, 0.9), DETAIL_WIDTH))
	_detail.add_child(InventoryPanel.detail_label("Likes: %s" % PatronDefinition.describe_tags(def.likes, "+"), 7, Color(0.6, 1.0, 0.6), DETAIL_WIDTH))
	_detail.add_child(InventoryPanel.detail_label("Hates: %s" % PatronDefinition.describe_tags(def.dislikes, "-"), 7, Color(1.0, 0.55, 0.5), DETAIL_WIDTH))
	var have := def.tier_for(player.favour) if player.patron == def.id else 0
	for i in def.tier_thresholds.size():
		_detail.add_child(InventoryPanel.detail_label("%s Tier %d (%d favour): %s" % ["*" if i < have else "-", i + 1,
			def.tier_thresholds[i], def.tier_power_text[i]], 7, def.color if i < have else DIM, DETAIL_WIDTH))
	var live := player.patron == def.id and player.finisher_contract() != null
	_detail.add_child(InventoryPanel.detail_label(("FINISHER, LIVE: " if live else "FINISHER: ") + def.finisher_text, 7,
		Color(1.0, 0.85, 0.35) if live else Color(0.95, 0.8, 0.55), DETAIL_WIDTH))


# --- Input and widgets ---

## Co-op (M7): only the shopper's pad or keyboard steers the Concierge (MenuOwner).
func _input(event: InputEvent) -> void:
	if is_instance_valid(player):
		MenuOwner.swallow_foreign_input(self, player.input, event)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var action := ""
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_Q: action = "prev_tab"
			KEY_E: action = "next_tab"
			KEY_W: action = "up"
			KEY_S: action = "down"
			KEY_ESCAPE, KEY_TAB: action = "close"
	elif pad and pad.pressed:
		match pad.button_index:
			JOY_BUTTON_LEFT_SHOULDER: action = "prev_tab"
			JOY_BUTTON_RIGHT_SHOULDER: action = "next_tab"
			JOY_BUTTON_B: action = "back"
			JOY_BUTTON_START: action = "close"
	if action == "":
		return
	get_viewport().set_input_as_handled()
	var focus := get_viewport().gui_get_focus_owner()
	match action:
		"prev_tab", "next_tab":
			var shown := tabs()
			var i := shown.find(_tab) + (1 if action == "next_tab" else -1)
			_show_tab(shown[wrapi(i, 0, shown.size())])
		"up":
			if focus and focus.find_prev_valid_focus():
				focus.find_prev_valid_focus().grab_focus()
		"down":
			if focus and focus.find_next_valid_focus():
				focus.find_next_valid_focus().grab_focus()
		"back":
			if is_instance_valid(_buy_button) and focus == _buy_button:
				for row in _rows.get_children():
					if row.has_meta(&"item") and row.get_meta(&"item") == _gear_pick:
						(row as Button).grab_focus()
				return
			close()
		"close":
			close()


## Right stick scrolls the selected item's details (gear, sell tab).
func _process(delta: float) -> void:
	UiUtil.stick_scroll(self, null, delta)


func close() -> void:
	PlayerInput.block_mouse_until_release()
	if _coop:
		if is_instance_valid(player):
			player.input.menu_lock = false
	else:
		get_tree().paused = false
	queue_free()


func _focus_first() -> void:
	# The Sell tab starts on the bag, not on what you wear.
	if _tab == "sell" and _body.get_child_count() > 0 and _body.get_child(0) is LoadoutPanel:
		(_body.get_child(0) as LoadoutPanel).focus_first()
		return
	for b in _body.find_children("*", "Button", true, false):
		var button := b as Button
		if button.focus_mode != Control.FOCUS_NONE and not button.disabled:
			button.grab_focus()
			return


## Rebuilds the tab after a purchase, keeping focus on the same row (buy another bundle, or move on).
func _rebuild_keep_focus(pressed: Button) -> void:
	var index := pressed.get_index()
	_refresh_gold()
	(func() -> void:
		_show_tab(_tab, false)
		if _rows and index < _rows.get_child_count() and _rows.get_child(index) is Button:
			(_rows.get_child(index) as Button).grab_focus()
		else:
			_focus_first()).call_deferred()


func _row(text: String, price: int, color: Color) -> Button:
	return ShopChrome.row_button(text, price, color, ROW_WIDTH, player.gold)


func _hover_text(b: Button, text: String) -> void:
	b.mouse_entered.connect(_set_detail_text.bind(text))
	b.focus_entered.connect(_set_detail_text.bind(text))


func _set_detail_text(text: String) -> void:
	if _detail == null:
		return
	UiUtil.clear(_detail)
	_detail.add_child(InventoryPanel.detail_label(text, 7, Color(0.85, 0.85, 0.9), DETAIL_WIDTH))


func _button(text: String, color: Color, min_size: Vector2) -> Button:
	var b := InventoryPanel._slot_button(text, color, min_size)
	b.add_theme_font_size_override("font_size", Term.size(9))
	return b


func _label(text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", Term.size(font_size))
	label.add_theme_color_override("font_color", Term.tint(color))
	return label


## A line between the rows: long ones go on to a second line rather than push the window wider (at 150% text size
## the ammo heading pushed it off the screen).
func _heading(text: String, font_size: int, color: Color) -> Label:
	var label := _label(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = ROW_WIDTH
	return label


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var label := _label(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 12.0, 0)
	return label
