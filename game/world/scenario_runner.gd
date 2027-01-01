class_name ScenarioRunner
extends Node
## Scripted in-game checks (`--scenario=NAME`, run by `dev.gd -- scenario`). Unit tests cover pure
## logic and bots cover play, but neither presses menu buttons or forces rare runtime paths. These
## drive the real scene: every reachable menu button is pressed (the way a click would emit it), and
## the show systems (hype, finisher, patrons, boxes, ghouls) are pushed through their paths. Any
## script error fails the run (checked_run.gd); a failed expectation prints an ERROR and exits 1.
##
## Scenarios:
##   menus   Concierge (every tab and button, incl. opening every box tier), every pause page, level-up cards
##   show    hype to VIRAL + finisher, every patron to their top tier, every box opened, ghouls raised
##           by an HR rep up to its cap, then one fired and replaced (the prune drops a dead ghoul)
##   title   title screen: race / org pickers, every Options tab and button, then New Season ->
##           the Casting Call class pick -> in play
##   dev     Options > Game: Dev tools on, Reset career (in memory), the launcher -> a season on floor 3
##           with class, level, gold and god mode -> every Dev Tools pause button -> Go to floor 4
##   bosses  every boss's signature attack in a locked arena: a contestant who stands still is caught,
##           one who follows the way out (BossSignature.escape) isn't, a stun breaks it off, nothing is left behind
##   attacks every class and subclass uses every attack it has on stand-ins, then each attack's own trick (AttackChecks)
##   film    not a check: film strips of attacks as they play, for looking at animation (AttackFilm; windowed)
##   lot     The Lot (M5): every booth's rows, buying an unlock / perk / drill / loadout, Stage Door ->
##           a season with the outfit applied -> a won season pays Residuals -> Retire -> back in The
##           Lot with the retiree standing there

## Buttons whose text contains one of these are never pressed (they leave the scene or quit).
const SKIP := ["Quit", "Exit", "New Season", "Continue", "Resume", "Leave", "Title", "The Lot", "Reset career",
	"Really wipe", "Launch season", "Go to floor", "Campaign"]
const MAX_PRESSES_PER_MENU := 160

## The title and lot scenarios start from main once, on the root; main reloads after New Season and
## must not restart them.
static var title_started := false
## show: the run the death screen's restart replaced. The runner is main's child and dies with the
## reload, so the next scene's runner checks the fresh run instead of replaying the scenario.
static var restart_from: RunState = null

var scenario := ""
var game: Node
var _failures: PackedStringArray = []
var _presses := 0
var _windows: WindowWatch
## Set when this runner hands off to the next scene's (the death restart); it neither passes nor quits.
var _handed_off := false


func setup(p_game: Node, p_scenario: String) -> ScenarioRunner:
	game = p_game
	scenario = p_scenario
	process_mode = Node.PROCESS_MODE_ALWAYS
	return self


func _ready() -> void:
	# Never touch the player's real controls or settings files.
	Keybinds.path = "user://scenario_keybinds.cfg"
	Settings.path = "user://scenario_settings.cfg"
	# ...nor the saved season (New Season deletes it) or the field notes.
	RunState.save_path = "user://scenario_run_save.json"
	RunState.delete_save()
	# ...nor the career profile (automated runs already get an in-memory one; keep it, it may be a demo).
	if Profile.active == null or Profile.active.persist:
		Profile.active = Profile.automated()
	FieldNotes.active = Profile.active.notes
	_windows = WindowWatch.new()
	add_child(_windows)
	_run.call_deferred()


func _run() -> void:
	await _frames(30)
	var note := ""
	if restart_from != null:
		await _after_restart()
		note = " (after restart)"
	else:
		await _scenario()
	for off in _windows.found:
		_fail(off)
	if _handed_off:
		return
	print("[windows] watched: %s" % ", ".join(_windows.windows.keys()))
	if _failures.is_empty():
		print("[scenario] %s result=pass presses=%d%s" % [scenario, _presses, note])
		get_tree().quit(0)
	else:
		print("[scenario] %s result=fail%s" % [scenario, note])
		get_tree().quit(1)


func _scenario() -> void:
	match scenario:
		"menus":
			await _menus()
		"show":
			await _show()
		"title":
			await _title()
		"lot":
			await _lot()
		"dev":
			await _dev()
		"bosses":
			await _bosses()
		"attacks":
			await _attacks()
		"props":
			await _props()
		"campaign":
			await _campaign()
		"film":
			await _attacks(true)
		_:
			_fail("unknown scenario '%s'" % scenario)


# --- menus ---

## A person's floor is written down on their own computer, once, and can be read back (`dev.gd -- playtest --from`).
func _my_runs(pc: PlayerCharacter) -> void:
	PlaytestLog.path = "user://scenario_my_runs.jsonl"
	DirAccess.remove_absolute(PlaytestLog.path)
	for quick: bool in [true, false]:
		var log := PlaytestLog.new().setup(game, PlaytestLog.PERSON)
		add_child(log)
		await _frames(3)
		if not quick:
			(log.get("_row") as Dictionary).time = 90.0
		log.queue_free()
		await _frames(2)
	var rows := PlaytestReport.person_rows(FileAccess.get_file_as_string(PlaytestLog.path))
	_expect(rows.size() == 1, "a floor walked away from is noted once, a glance at one isn't (%d)" % rows.size())
	if not rows.is_empty():
		_expect(rows[0].result == "left" and rows[0]["class"] == String(pc.build.klass) and "--depth=1" in rows[0].again, "with what it takes to play it again: %s" % [rows[0]])
	PlaytestLog.path = PlaytestLog.MY_RUNS


func _menus() -> void:
	var pc := _player()
	var director := game.get("director") as RunDirector
	if pc == null or director == null:
		_fail("no player or director")
		return
	await _my_runs(pc)
	pc.gold = 99999
	for tier in LootBox.Tier.size():
		pc.boxes.append_array([tier, tier])
	director.open_shop(pc)
	await _frames(2)
	var shop := get_tree().get_first_node_in_group("fullscreen_menu") as ShopMenu
	_expect(shop != null, "the Concierge opens")
	if shop:
		var sizes := {}
		var panel := shop.get_child(1) as Control
		for tab: String in ShopMenu.tabs():
			shop.show_tab(tab)
			await _frames(2)
			sizes[panel.size] = tab
			await _press_all(shop.get("_body") as Node, "shop " + tab)
		_expect(sizes.size() == 1, "the Concierge window keeps one size on every tab (%s)" % [sizes])
		# Buying keeps focus on the row you bought from (a second bundle is one more press).
		shop.show_tab("services")
		await _frames(2)
		var rows := (shop.get("_rows") as Node).get_children().filter(func(n: Node) -> bool: return n is Button)
		if rows.size() > 2:
			var row_index := (rows[2] as Button).get_index()
			(rows[2] as Button).grab_focus()
			(rows[2] as Button).pressed.emit()
			await _frames(3)
			var focus := get_viewport().gui_get_focus_owner()
			_expect(focus != null and focus.get_index() == row_index, "after a purchase focus stays on that row")
		# Selling selects the next item in the bag, so you can keep going.
		shop.show_tab("sell")
		await _frames(2)
		var inv := (shop.get("_body") as Node).find_children("*", "InventoryPanel", true, false)
		if not inv.is_empty() and pc.build.bag.size() >= 2:
			var dolls := (inv[0] as Node).find_children("*", "PaperDoll", true, false)
			var boxes := _buttons(inv[0]).filter(func(b: Button) -> bool: return b.has_meta(&"sel") and b.get_meta(&"sel").kind == "equip")
			_expect(dolls.size() == 1 and boxes.size() == Item.SLOTS.size(), "the paper doll has a box per slot")
			for box: Button in boxes:
				_expect(box.get_parent() == dolls[0] and (box as LoadoutTile).picture.is_valid(), "slot boxes sit on the doll with a picture")
			var cells := _buttons(inv[0]).filter(func(b: Button) -> bool: return b.has_meta(&"sel") and b.get_meta(&"sel").kind == "bag")
			(cells[0] as Button).grab_focus()
			await _frames(1)
			var before := pc.build.bag.size()
			_pad_press(JOY_BUTTON_X)
			await _frames(2)
			_expect(pc.build.bag.size() == before, "the first X only asks whether to sell")
			_pad_press(JOY_BUTTON_X)
			await _frames(3)
			var focus := get_viewport().gui_get_focus_owner()
			_expect(pc.build.bag.size() == before - 1, "the second X sells")
			_expect(focus != null and focus.has_meta(&"sel") and focus.get_meta(&"sel").kind == "bag", "after a sale focus moves to the next bag item")
			# The shop body scrolls to follow focus with no visible bar: if the Sell panel overflows it, the
			# d-pad makes the doll and bag jump up and down (Steam Deck playtest).
			var sell_inv: Control = null
			for c in panel.find_children("*", "VBoxContainer", true, false):
				if c is InventoryPanel:
					sell_inv = c
			var body_scroll: ScrollContainer = null
			var up: Node = sell_inv.get_parent() if sell_inv else null
			while up and body_scroll == null:
				body_scroll = up as ScrollContainer
				up = up.get_parent()
			_expect(body_scroll != null and sell_inv.get_combined_minimum_size().y <= body_scroll.size.y,
				"the Sell panel fits the shop body (%s in %s)" % [sell_inv.get_combined_minimum_size().y if sell_inv else -1.0, body_scroll.size.y if body_scroll else -1.0])
			for btn in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP]:
				_pad_press(btn)
				await _frames(3)
				_expect(body_scroll == null or body_scroll.scroll_vertical == 0, "the d-pad doesn't scroll the Sell panel (pressed %d)" % btn)
			# Moving the mouse off an item onto its description swaps in the empty-state text; that
			# mustn't widen the window (playtest 2026-12-10).
			if sell_inv:
				var cell_btn: Button = null
				for c in sell_inv.find_children("*", "Button", true, false):
					if c.has_meta(&"sel") and c.get_meta(&"sel").kind == "bag":
						cell_btn = c
				if cell_btn:
					cell_btn.mouse_entered.emit()
					await _frames(2)
					var wide := sell_inv.get_combined_minimum_size().x
					cell_btn.mouse_exited.emit()
					sell_inv.call("_refresh")
					await _frames(2)
					_expect(sell_inv.get_combined_minimum_size().x <= wide + 0.5,
						"the Sell panel keeps its width off an item (%.0f -> %.0f)" % [wide, sell_inv.get_combined_minimum_size().x])
		else:
			_expect(false, "the Sell tab has an inventory with at least two bag items (bag %d)" % pc.build.bag.size())
		# A box press either opens the next box or skips the running reveal: keep pressing the real
		# Open buttons until the pile is gone (the original crash: the row freed itself mid-press).
		shop.show_tab("boxes")
		await _frames(2)
		var guard_boxes := 0
		while not pc.boxes.is_empty() and guard_boxes < 200:
			var open := _buttons(shop.get("_body") as Node).filter(func(b: Button) -> bool: return b.text.begins_with("Open:"))
			if open.is_empty():
				break
			var reveal := shop.get("_reveal") as LootBoxReveal
			if reveal and not reveal.is_done():
				_expect(not reveal.can_skip(), "the press that opens a box can't skip its ceremony at once")
				reveal.skip()
			(open[0] as Button).pressed.emit()
			_presses += 1
			guard_boxes += 1
			await _frames(2)
		_expect(pc.boxes.is_empty(), "every box opened from the Loot Boxes tab (left: %s)" % [pc.boxes])
		shop.close()
		await _frames(2)
	var hud := get_tree().get_first_node_in_group("hud") as Hud
	var pause := hud.get("_pause_menu") as PauseMenu if hud else null
	_expect(pause != null, "the pause menu exists")
	if pause:
		await _loadout(pause, pc)
		for page: String in ["inventory", "skills", "stats", "show", "guide", "notebook", "controls", "settings"]:
			hud.open_pause_page(page)
			await _frames(2)
			if page == "inventory":
				await _left_to_sidebar(pause)
			if page == "show":
				var texts := (pause.get("_page_box") as Node).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
				_expect(texts.has("Express Delivery") and texts.has("THE SETS"), "the Show page lists Velocorp's quest and its sets")
				hud.open_pause_page("show_quests")
				await _frames(2)
				var quest_texts := (pause.get("_page_box") as Node).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
				_expect(quest_texts.has("STORY ITEMS"), "the Show page's Quests tab lists the story items")
				hud.open_pause_page("show_cast")
				await _frames(2)
				var cast_box := pause.get("_page_box") as Node
				var cast_texts := cast_box.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
				_expect(cast_texts.has("THE CAST") and cast_texts.has("CHAD"), "the Show page's Cast tab lists the cast")
				_expect(cast_box.find_children("*", "CastPortrait", true, false).size() == StoryBook.for_run(RunState.current).cast.size(),
					"every cast member on the Cast tab has a portrait")
				_expect(pause.step_tab(1) and pause.get("_show_tab") == "overview", "RB wraps the Show page back to Overview")
				await _frames(2)
			if page == "guide" or page == "notebook":
				var tabs: Array = PauseMenu.GUIDE_TABS if page == "guide" else PauseMenu.NOTEBOOK_TABS
				for tab: Array in tabs:
					hud.open_pause_page("%s_%s" % [page, tab[0]])
					await _frames(2)
					var title := (pause.get("_page_head") as Node).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
					_expect(title.has(">   " + str(tab[1])), "the %s header names the %s tab" % [page, tab[1]])
					await _press_all(pause.get("_page_head") as Node, "pause %s %s tabs" % [page, tab[0]])
					await _press_all(pause.get("_page_box") as Node, "pause %s %s" % [page, tab[0]])
			if page == "guide" or page == "notebook":
				# LB / RB: the last tab steps right onto the first (wraps) and back.
				var tabs: Array = PauseMenu.GUIDE_TABS if page == "guide" else PauseMenu.NOTEBOOK_TABS
				hud.open_pause_page("%s_%s" % [page, tabs[-1][0]])
				await _frames(2)
				_expect(pause.step_tab(1) and pause.get("_%s_tab" % page) == tabs[0][0], "RB wraps the %s to its first tab" % page)
				await _frames(2)
				_expect(pause.step_tab(-1) and pause.get("_%s_tab" % page) == tabs[-1][0], "LB steps the %s back" % page)
				await _frames(2)
			await _press_all(pause.get("_page_box") as Node, "pause " + page)
			if pause.is_capturing():
				(pause.get("_controls") as ControlsPanel).cancel_capture()
		pause.resume()
		await _frames(2)
		await _large_text(hud)
	while pc.build.picks == 0:
		pc.gain_xp(50)
	# Steam Deck playtest: War Cry shows on the panel with its time left, like a status.
	var cry := GameContent.skill(&"war_cry")
	if cry != null:
		pc.apply_buff(cry, cry.params)
		var fx: Array[Dictionary] = pc.timed_effects()
		_expect(not fx.is_empty() and str(fx[0].name) == "WAR CRY" and float(fx[0].time) > 5.0,
			"War Cry is listed as a timed effect with its time left")
	pc.apply_status({"burn_dps": 0.1, "burn_time": 2.0})
	_expect(pc.timed_effects().any(func(e: Dictionary) -> bool: return e.name == "BURN"), "burning shows on the player too")
	# Steam Deck playtest: P1 is an ANY-device player, so a pad in use must give pad prompts.
	pc.build.rerolls_left = 1
	var was_pad: bool = pc.input.get("_using_gamepad")
	pc.input.set("_using_gamepad", true)
	var was_size: Variant = Settings.get_value("text_size")
	Settings.set_value("text_size", 1.5)
	EventBus.level_up_requested.emit(pc)
	await _frames(3)
	Settings.set_value("text_size", was_size)
	var first := get_tree().get_first_node_in_group("card_pickers") as CardPicker
	if first != null:
		_expect(str(first._extra_labels().get("reroll", "")).begins_with("[Y]"), "on a pad the reroll prompt names Y")
		_expect((first.get("_hint_label") as Label).text.contains("[A]"), "on a pad the picker hint names pad buttons")
		var cards_box := ((first.get("_row") as Control).get_parent() as Control).get_global_rect()
		_expect(get_viewport().get_visible_rect().encloses(cards_box), "at 150%% text the level-up cards stay on the screen (%s)" % cards_box)
	pc.input.set("_using_gamepad", was_pad)
	var guard := 0
	while get_tree().get_first_node_in_group("card_pickers") != null and guard < 20:
		var picker := get_tree().get_first_node_in_group("card_pickers") as CardPicker
		_expect(not picker.cards.is_empty(), "the level-up picker has cards")
		if picker.cards.is_empty():
			break
		picker._choose(0)  # what a click / A / Enter on the first card does
		_presses += 1
		guard += 1
		await _frames(2)
	_expect(get_tree().get_first_node_in_group("card_pickers") == null, "the level-up picker closes after its picks")
	get_tree().paused = false
	await _orientation()


## Every pause page stays on the screen, at normal and at the largest text size
## (playtest 2026-12-04; the Bestiary's thirteen families had pushed the menu off both sides again).
func _large_text(hud: Hud) -> void:
	var screen := get_viewport().get_visible_rect()
	var was: Variant = Settings.get_value("text_size")
	var pages: Array[String] = ["inventory", "skills", "stats", "show_overview", "show_quests", "show_cast", "controls", "settings"]
	for tab: Array in PauseMenu.GUIDE_TABS:
		pages.append("guide_" + str(tab[0]))
	for tab: Array in PauseMenu.NOTEBOOK_TABS:
		pages.append("notebook_" + str(tab[0]))
	if FieldNotes.active:
		FieldNotes.active.record_discovery("skill_tree")
	for text_size: float in [1.0, 1.5]:
		Settings.set_value("text_size", text_size)
		# A menu of its own: the sidebar and title take their text size when they are built.
		var menu := PauseMenu.new()
		menu.visible = false
		menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
		menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
		menu.grow_vertical = Control.GROW_DIRECTION_BOTH
		(hud.get("_root") as Control).add_child(menu)
		menu.visible = true
		for page in pages:
			menu.open_page(page)
			await _frames(3)
			_expect(screen.encloses(menu.get_global_rect()), "at %d%% text the %s page stays on the screen (%s)" % [
				roundi(text_size * 100.0), page, menu.get_global_rect()])
		menu.queue_free()
		await _frames(1)
	Settings.set_value("text_size", was)


## Contestant Orientation (off in automated runs): switched on, a fresh career's tip shows on the card
## once, is remembered, and the Rulebook lists it.
func _orientation() -> void:
	TipTracker.enabled = true
	TipTracker.persist = true  # the scenario's career is in memory anyway
	Settings.override("tips", true)
	Profile.active.reset_tips()
	EventBus.tip_moment.emit("casting_call")
	await _frames(2)
	var card := get_tree().get_first_node_in_group("tip_cards") as TipCard
	_expect(card != null and str(card.showing().get("id", "")) == "casting_call", "a new career's Casting Call tip shows on the card")
	_expect(Profile.active.tips_seen.has("casting_call"), "the profile remembers the tip")
	EventBus.tip_moment.emit("casting_call")
	await _frames(2)
	_expect(card != null and card.queued() == 0, "a tip already seen doesn't show again")
	var hud := get_tree().get_first_node_in_group("hud") as Hud
	hud.open_pause_page("notebook_rules")
	await _frames(2)
	var pause := hud.get("_pause_menu") as PauseMenu
	var texts := (pause.get("_page_box") as Node).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	_expect(texts.has("Rule 3.3: The Casting Call"), "the Rulebook lists the tip once seen")
	pause.resume()
	TipTracker.enabled = false
	TipTracker.persist = false
	await _frames(2)


## The Character page the way it's played: gear and skills with a pad, then the keyboard, then the mouse.
func _loadout(pause: PauseMenu, pc: PlayerCharacter) -> void:
	var b := pc.build
	for id in GameContent.generic_skills():
		if b.skills.size() < 6:
			b.learn(id)
	_expect(b.free_slot() < 0 and b.unslotted_skills().size() >= 2, "six skills: four on buttons, two in the book")
	b.bag.clear()
	for base: StringName in [&"hard_hat", &"mood_ring"]:
		if GameContent.item_bases().has(base):
			b.bag.append(LootRoller.make_basic(GameContent.item_bases()[base]))
	for def: ItemBaseDefinition in GameContent.item_bases().values():
		if b.bag.size() < 3:
			b.bag.append(LootRoller.make_basic(def))
	pc.refresh_build()

	# Gear on a pad: the character button lands on the bag, A wears, A takes off, X twice sells.
	_pad_press(JOY_BUTTON_BACK)
	await _frames(4)
	_expect(pause.visible and pause.get("_page") == "character", "the character button opens the Character page")
	_expect(_sel() == {"kind": "bag", "key": 0}, "the cursor starts on the bag (got %s)" % _sel())
	var item: Item = b.bag[0]
	_pad_press(JOY_BUTTON_A)
	await _frames(3)
	_expect(b.equipped(item.slot) == item, "A wears the item under the cursor")
	pause.open_page("inventory")
	await _frames(2)
	var gear := pause.get("_loadout") as LoadoutPanel
	(gear.call("_tile_for", {"kind": "equip", "key": item.slot}) as Button).grab_focus()
	_pad_press(JOY_BUTTON_A)
	await _frames(3)
	_expect(b.equipped(item.slot) == null and b.bag.has(item), "A on a worn item takes it off")
	pause.call("_focus_page_start")
	await _frames(2)

	# Skills on a pad: RB changes tab; A lifts a skill; the button you want it on places it.
	_pad_press(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(4)
	var panel := pause.get("_loadout") as SkillsPanel
	_expect(panel != null, "RB goes from Gear to Skills")
	if panel == null:
		pause.resume()
		return
	var spare: StringName = b.unslotted_skills()[0]
	_expect(_sel().get("kind") == "book" and not b.slots.has(_sel().get("key")), "the cursor starts on a skill that isn't on a button (got %s)" % _sel())
	panel.focus_sel({"kind": "book", "key": spare})
	_pad_press(JOY_BUTTON_A)
	await _frames(2)
	_expect(panel.held() == spare and _sel().get("kind") == "slot", "A lifts the skill and the cursor goes to the bar")
	_pad_press(JOY_BUTTON_B)
	await _frames(2)
	_expect(panel.held() == &"" and pause.visible and _sel() == {"kind": "book", "key": spare}, "B lets go and stays on the page")
	_pad_press(JOY_BUTTON_A)
	await _frames(2)
	var bumped: StringName = b.slots[2]
	_pad_press(JOY_BUTTON_LEFT_SHOULDER)
	await _frames(3)
	_expect(b.slots[2] == spare and not b.slots.has(bumped), "carrying a skill, LB puts it on LB; the old one goes to the book")
	_expect(pause.get("_character_tab") == "skills" and _sel() == {"kind": "slot", "key": 2}, "and the tab stays put, cursor on the slot")
	_pad_press(JOY_BUTTON_A)
	await _frames(2)
	var fourth: StringName = b.slots[3]
	_pad_trigger(JOY_AXIS_TRIGGER_RIGHT)
	await _frames(3)
	_expect(b.slots[3] == spare and b.slots[2] == fourth, "RT moves it there and the two swap")
	_pad_press(JOY_BUTTON_X)
	await _frames(3)
	_expect(b.slots[3] == &"" and b.knows(spare), "X takes a skill off its button")
	_pad_press(JOY_BUTTON_A)
	await _frames(2)
	_expect(_sel().get("kind") == "book", "A on an empty slot goes to the book")
	panel.focus_sel({"kind": "book", "key": spare})
	_pad_press(JOY_BUTTON_A)
	await _frames(3)
	_expect(b.slots[3] == spare, "and A there fills the slot")
	# Placing from the bar with the d-pad.
	panel.focus_sel({"kind": "book", "key": bumped})
	_pad_press(JOY_BUTTON_A)
	await _frames(2)
	_pad_press(JOY_BUTTON_DPAD_RIGHT)
	await _frames(2)
	_expect(_sel() == {"kind": "slot", "key": 1}, "the d-pad walks the bar while carrying (got %s)" % _sel())
	_pad_press(JOY_BUTTON_A)
	await _frames(3)
	_expect(b.slots[1] == bumped, "A places it on the slot under the cursor")

	# Keyboard: Enter lifts, R (skill 2) places.
	panel.focus_sel({"kind": "slot", "key": 0})
	var first: StringName = b.slots[0]
	_key_press(KEY_ENTER)
	await _frames(2)
	_key_press(KEY_R)
	await _frames(3)
	_expect(b.slots[1] == first and b.slots[0] == bumped, "Enter then R swaps skill 1 onto R")

	# Mouse: click then click, right-click off, drag on.
	var loose: StringName = b.unslotted_skills()[0]
	await _click(_tile_at(panel, {"kind": "book", "key": loose}))
	_expect(panel.held() == loose, "a click lifts a skill")
	await _click(_tile_at(panel, {"kind": "slot", "key": 0}))
	_expect(b.slots[0] == loose, "a click on a slot places it")
	await _click(_tile_at(panel, {"kind": "slot", "key": 0}), MOUSE_BUTTON_RIGHT)
	_expect(b.slots[0] == &"", "right-click takes a skill off")
	await _drag(_tile_at(panel, {"kind": "book", "key": loose}), _tile_at(panel, {"kind": "slot", "key": 0}))
	_expect(b.slots[0] == loose, "dragging a skill onto a slot places it")
	_expect(panel.held() == &"", "nothing is left in hand after a drag")
	pause.open_page("inventory")
	await _frames(3)
	gear = pause.get("_loadout") as LoadoutPanel
	item = b.bag[0]
	await _click(_tile_at(gear, {"kind": "bag", "key": 0}))
	_expect(b.bag[0] == item, "a click only picks an item")
	await _drag(_tile_at(gear, {"kind": "bag", "key": 0}), _tile_at(gear, {"kind": "equip", "key": item.slot}))
	_expect(b.equipped(item.slot) == item, "dragging an item onto the figure wears it")
	_pad_press(JOY_BUTTON_BACK)
	await _frames(3)
	_expect(not pause.visible, "the character button closes the page again")


## What the cursor is on, on a Gear or Skills tab.
func _sel() -> Dictionary:
	var focus := get_viewport().gui_get_focus_owner()
	return focus.get_meta(&"sel") if focus != null and focus.has_meta(&"sel") else {}


func _tile_at(panel: LoadoutPanel, sel: Dictionary) -> Control:
	return panel.call("_tile_for", sel) as Control


func _key_press(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		get_viewport().push_input(ev)


func _pad_trigger(axis: JoyAxis) -> void:
	for value: float in [1.0, 0.0]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = axis
		ev.axis_value = value
		get_viewport().push_input(ev)


func _mouse_button(at: Vector2, down: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = at
	ev.global_position = at
	ev.button_index = button
	ev.button_mask = (1 << (button - 1)) if down else 0
	ev.pressed = down
	get_viewport().push_input(ev, true)


func _mouse_move(at: Vector2, by: Vector2 = Vector2.ZERO, held: bool = false) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	ev.relative = by
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	get_viewport().push_input(ev, true)


func _click(control: Control, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var at := control.get_global_rect().get_center()
	_mouse_move(at)
	_mouse_button(at, true, button)
	_mouse_button(at, false, button)
	await _frames(3)


func _drag(from: Control, to: Control) -> void:
	var a := from.get_global_rect().get_center()
	var z := to.get_global_rect().get_center()
	_mouse_move(a)
	_mouse_button(a, true)
	for i in 5:
		_mouse_move(a.lerp(z, (i + 1) / 5.0), (z - a) / 5.0, true)
		await _frames(1)
	_mouse_button(z, false)
	await _frames(3)


## Presses every enabled button under root once, re-scanning after each press (presses rebuild lists).
## `after` runs after each press (e.g. to cancel a key capture the press started).
func _press_all(root: Node, label: String, after: Callable = Callable()) -> void:
	if root == null:
		_fail("%s: no root" % label)
		return
	var i := 0
	var count := 0
	while count < MAX_PRESSES_PER_MENU and is_instance_valid(root):
		var buttons := _buttons(root)
		if i >= buttons.size():
			break
		var b := buttons[i]
		i += 1
		count += 1
		_presses += 1
		b.pressed.emit()
		await _frames(2)
		if after.is_valid():
			after.call()


func _buttons(root: Node) -> Array[Button]:
	var out: Array[Button] = []
	if root == null:
		return out
	for node in root.find_children("*", "Button", true, false):
		var b := node as Button
		if b.disabled or not b.is_visible_in_tree() or b.is_queued_for_deletion():
			continue
		var skip := false
		for s: String in SKIP:
			if b.text.contains(s):
				skip = true
		if not skip:
			out.append(b)
	return out


## Left from a control low on a page goes up to the open page's sidebar entry, not the sidebar row
## level with it.
func _left_to_sidebar(pause: PauseMenu) -> void:
	var side := pause.get("_side") as Control
	var own := (pause.get("_buttons") as Dictionary)[pause.get("_page")] as Button
	var low: Control = null
	var controls := (pause.get("_page_box") as Node).find_children("*", "Control", true, false)
	controls.reverse()
	for c: Control in controls:
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree():
			var left := c.find_valid_focus_neighbor(SIDE_LEFT)
			if left and side.is_ancestor_of(left) and left != own:
				low = c
				break
	_expect(low != null, "a control low on the page sits level with another sidebar row")
	if low == null:
		return
	low.grab_focus()
	await _frames(1)
	var ev := InputEventAction.new()
	ev.action = &"ui_left"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	var release := InputEventAction.new()
	release.action = &"ui_left"
	Input.parse_input_event(release)
	await _frames(1)
	_expect(get_viewport().gui_get_focus_owner() == own, "left out of the page lands on its own sidebar entry (got %s)" % get_viewport().gui_get_focus_owner())


# --- show ---

## The boss track follows the fight: it starts when the arena seals, leaves when the party falls or the
## boss does, keeps its phase-2 layer on a second attempt, and never follows you out to another scene.
func _boss_music() -> void:
	var set_track := AudioDirector.current_track()
	var boss := Boss.new()
	EventBus.boss_arena_sealed.emit(boss)
	_expect(AudioDirector.current_track() != set_track, "a sealed arena plays the boss track")
	EventBus.boss_phase_changed.emit(boss, 2)
	boss.phase = 2
	EventBus.boss_arena_reset.emit(boss)
	_expect(AudioDirector.current_track() == set_track, "the set's music returns when the party falls")
	_expect(not AudioDirector.get("_boss_phase2"), "the phase-2 layer ends with the attempt")
	EventBus.boss_arena_sealed.emit(boss)
	_expect(AudioDirector.get("_boss_phase2"), "a boss already in phase 2 keeps its layer on the next attempt")
	AudioDirector.play_music(SoundBank.LOT)
	_expect(not AudioDirector.get("_boss_phase2"), "the boss fight's layer doesn't follow you to The Lot")
	# Three track changes inside one fade: the last one must still be playing after every fade is done.
	AudioDirector.play_music(set_track)
	await get_tree().create_timer(AudioDirector.FADE_TIME + 0.3, true, false, true).timeout
	var players: Array = AudioDirector.get("_players")
	var on := players[int(AudioDirector.get("_active"))] as AudioStreamPlayer
	_expect(on.playing and on.volume_db > -1.0, "quick track changes leave the last one playing (%.1f dB)" % on.volume_db)
	boss.free()


func _show() -> void:
	var pc := _player()
	var director := game.get("director") as RunDirector
	if pc == null or director == null:
		_fail("no player or director")
		return
	await _story(pc, director)
	await _show_shop(pc, director)
	await _boss_music()
	var boxes_before := pc.boxes.size()
	while not pc.hype.is_full():
		pc.add_hype(&"boss_kill")
	# Floor 1 is the pilot: a full meter holds, but no finisher until floor 2.
	_expect(director.run.depth == 1 and pc.finisher_locked(), "finishers are locked on a season's first floor")
	_expect(not pc.try_finisher() and pc.hype.is_full(), "a locked finisher keeps the full meter")
	director.run.depth = HypeMeter.FINISHER_FLOOR
	_expect(not pc.finisher_locked(), "finishers air from floor %d" % HypeMeter.FINISHER_FLOOR)
	_expect(not pc.try_finisher() and pc.hype.is_full(), "without a sponsor contract there is no finisher, and the meter stays full")
	_expect(game.find_children("*", "Finisher", true, false).is_empty(), "nothing plays without a sponsor")
	var first: PatronDefinition = GameContent.patron_list()[0]
	_expect(director.sign_patron(pc, first.id) == "", "signing %s" % first.id)
	var tries := 0
	while first.tier_for(pc.favour) < first.finisher_tier and tries < 500:
		ShowTracker.apply_tag(pc, first.likes.keys()[0])
		tries += 1
	# Playtest 2026-12-08: the finisher stuns what's near and the contestant can't be hurt during it.
	var bystander: EnemyBase = null
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e and e.is_alive() and e.definition.behavior != &"boss":
			bystander = e
			break
	if bystander:
		bystander.global_position = pc.global_position + Vector2(40, 0)
	_expect(pc.try_finisher(), "the finisher fires at full hype under a contract")
	if bystander:
		_expect(bystander.is_slowed() and not bystander.is_stunned()
			and bystander.status_time(&"slow") >= first.finisher_stun - 0.01,
			"the finisher slows (not freezes) an enemy within reach")
	_expect(not pc.hype.is_full() or first.finisher_refund > 0.0, "the finisher spends the hype")
	var moves := game.find_children("*", "Finisher", true, false)
	_expect(moves.size() == 1 and (moves[0] as Finisher).kind == first.finisher_kind, "%s's own finisher plays" % first.id)
	await _frames(2)
	_expect(pc.health.shielded, "the contestant is shielded while performing")
	# A one-line bot holds "right" for a few frames.
	var walker := GDScript.new()
	walker.source_code = "extends BotBrain\nfunc think(_me: Node2D, _delta: float, out: Dictionary) -> void:\n\tout.move = Vector2.RIGHT\n"
	walker.reload()
	var was_source := pc.input.source
	var was_bot := pc.input.bot
	pc.input.source = PlayerInput.Source.BOT
	pc.input.bot = walker.new()
	var start := pc.global_position
	await _frames(12)
	pc.input.source = was_source
	pc.input.bot = was_bot
	_expect(pc._finisher_lock > 0.0 and pc.global_position.distance_to(start) > 4.0,
		"the contestant can move while performing")
	for i in 600:
		if pc._finisher_lock <= 0.0:
			break
		await _frames(1)
	_expect(pc.health.shielded and not game.find_children("*", "Finisher", true, false).is_empty(),
		"still shielded after the lock, while the move plays")
	for kind: StringName in Finisher.KINDS:
		var spec := DamageSpec.new(30.0, 100.0)
		var counts: Array[int] = []
		for tier in Finisher.MAX_TIER + 1:
			var plan := Finisher.new().setup(kind, Vector2.ZERO, 120.0, spec, [Vector2(30, 0)] as Array[Vector2], 1, tier)
			var total := 0.0
			for h: Dictionary in plan.hits():
				total += float(h.mult)
				_expect(float(h.t) < Finisher.duration_of(kind) and Vector2(h.pos).length() <= 120.0, "%s tier %d hits land in time and reach" % [kind, tier])
			_expect(total >= 0.9, "%s tier %d deals about a full finisher (%.2f)" % [kind, tier, total])
			counts.append(plan.hits().size())
			plan.free()
		_expect(counts[Finisher.MAX_TIER] > counts[0], "%s grows with the sponsorship tier %s" % [kind, counts])
	# Hit-stop runs on the wall clock, and uncapped headless frames can outrun it: wait on the
	# finisher itself (up to ten seconds of frames) rather than a fixed frame count.
	for i in 600:
		await _frames(1)
		if i >= 90 and game.find_children("*", "Finisher", true, false).is_empty() and not pc.health.shielded:
			break
	_expect(game.find_children("*", "Finisher", true, false).is_empty() and not pc.health.shielded, "the finisher ends and the shield drops")
	_expect(is_equal_approx(GameFeel.slow_motion, 1.0), "the finisher's slow-motion intro ends")
	for def: PatronDefinition in GameContent.patron_list():
		_expect(pc.patron == def.id or director.sign_patron(pc, def.id) == "", "signing %s" % def.id)
		var liked: StringName = def.likes.keys()[0]
		var guard := 0
		while def.tier_for(pc.favour) < def.tier_thresholds.size() and guard < 500:
			ShowTracker.apply_tag(pc, liked)
			guard += 1
		_expect(def.tier_for(pc.favour) == def.tier_thresholds.size(), "%s reaches the top tier" % def.id)
		_expect(pc.finisher_contract() == def, "%s's finisher contract is live" % def.id)
	# With a live contract the last sponsor's own finisher plays, billed by them, in their damage type.
	var wait := 0
	while pc.finisher_window > 0.0 and wait < 60:
		await _frames(10)
		wait += 1
	while not pc.hype.is_full():
		pc.add_hype(&"boss_kill")
	var contract := pc.finisher_contract()
	_expect(pc.try_finisher(), "the contracted finisher fires")
	var signed_moves := game.find_children("*", "Finisher", true, false)
	_expect(signed_moves.size() == 1 and (signed_moves[0] as Finisher).kind == contract.finisher_kind
		and (signed_moves[0] as Finisher).billing == contract.finisher_billing, "the sponsor's own finisher plays under contract")
	if contract.finisher_refund > 0.0:
		_expect(pc.hype.value >= HypeMeter.MAX * contract.finisher_refund - 0.01, "the contract hands back hype")
	await _frames(90)
	_expect(pc.boxes.size() >= boxes_before + 6, "each patron tier pays a box (have %d)" % pc.boxes.size())
	for tier in LootBox.Tier.size():
		pc.boxes.append(tier)
	while not pc.boxes.is_empty():
		var tier := pc.boxes[0]
		var contents := director.open_box(pc, tier)
		_expect(not contents.is_empty(), "box tier %d opens" % tier)
		if contents.is_empty():
			break
	_sponsor_moments(pc, director)
	await _story_npc()
	await _stealth(pc, director)
	await _ghouls(pc)
	# Every mob in the game has a go at them, and some shove or drag: put them back for the checks that follow.
	var stood := pc.global_position
	await _attack_styles(pc)
	await _frames(30)  # The last shove wears off.
	pc.global_position = stood
	await _coop_revive(pc)
	await _coop_shop(pc, director)
	await _death_restart(director)


## The moments the second batch of sponsors pays for reach their favour from the game's own events.
func _sponsor_moments(pc: PlayerCharacter, director: RunDirector) -> void:
	var enemy: EnemyBase = null
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e and e.is_alive() and e.definition.behavior != &"boss" and not e.is_leader:
			enemy = e
			break
	_expect(enemy != null, "somebody is left to fight for the sponsors")
	if enemy == null:
		return
	enemy.global_position = pc.global_position + Vector2(20, 0)
	var kill := func(ally: bool, effectiveness: float) -> void:
		var result := DamageResult.new()
		result.killed = true
		result.by_ally = ally
		result.effectiveness = effectiveness
		EventBus.damage_dealt.emit(enemy, result, pc)
	var moments := {
		&"madame_pawlova": [&"ally_kill", func() -> void: kill.call(true, 1.0)],
		&"doctor_ampersand": [&"weak_kill", func() -> void: kill.call(false, 1.5)],
		&"lady_decibel": [&"multi_kill", func() -> void:
			kill.call(false, 1.0)
			kill.call(false, 1.0)],
		&"contessa_volante": [&"close_dodge", func() -> void:
			enemy.target = pc
			EventBus.player_dodged.emit(pc)],
		&"thud_and_daughters": [&"smash", func() -> void: EventBus.prop_broken.emit(&"crate", pc.global_position)],
		&"miss_margin": [&"story", func() -> void: EventBus.quest_step.emit(director.run.depth, "scenario", "")],
	}
	for id: StringName in moments:
		_expect(director.sign_patron(pc, id) == "", "signing %s" % id)
		var tag: StringName = moments[id][0]
		(moments[id][1] as Callable).call()
		_expect(pc.favour >= pc.patron_def().points_for(tag) and pc.favour > 0, "%s pays for %s (favour %d)" % [id, tag, pc.favour])


## Steam Deck playtest: the death screen restarts the run on the same show (pad Y, R or its button).
## Co-op (M7): with a teammate up, falling leaves you downed, and a teammate (a bot here) who walks over
## and stands close stands you back up where you fell, without spending a Bailout.
func _coop_revive(pc: PlayerCharacter) -> void:
	var mate := game.call("spawn_player", PlayerInput.Source.BOT) as PlayerCharacter
	await _frames(3)
	_expect(mate != null, "a second contestant joins")
	if mate == null:
		return
	mate.global_position = pc.global_position + Vector2(90, 0)
	mate.health.set_max(100000, true)
	var bailouts := pc.bailouts
	var spot := pc.global_position
	pc.health.invulnerable = false
	pc.health._grace_left = 0.0
	var hit := DamageResult.new()
	hit.amount = pc.health.current + 10
	pc.health.apply_damage(hit)
	await _frames(2)
	_expect(not pc.is_alive() and pc.downed_left > 0.0, "falling with a teammate up leaves you downed")
	var wait := 0
	while not pc.is_alive() and wait < 600:
		await _frames(1)
		wait += 1
	_expect(pc.is_alive(), "the teammate walks over and revives the downed contestant (downed %.1f s left)" % pc.downed_left)
	_expect(pc.bailouts == bailouts and pc.global_position.distance_to(spot) < 4.0, "a revive spends no Bailout and keeps you where you fell")
	_expect(pc.health.current < pc.health.max_health, "a revive stands you up hurt")
	mate.queue_free()
	await _frames(2)


## Co-op (M7): a contestant's shop answers only to their own pad. Another pad can't move its focus.
func _coop_shop(pc: PlayerCharacter, director: RunDirector) -> void:
	var mate := game.call("spawn_player", PlayerInput.Source.GAMEPAD, 1) as PlayerCharacter
	await _frames(3)
	if mate == null:
		_expect(false, "a pad contestant joins")
		return
	mate.global_position = pc.global_position + Vector2(40, 0)
	var shop := ShopMenu.new().setup(mate, director)
	game.add_child(shop)
	await _frames(4)
	_expect(not get_tree().paused and mate.input.menu_lock, "the co-op shop holds only the shopper")
	var start := get_viewport().gui_get_focus_owner()
	_pad_press(JOY_BUTTON_DPAD_DOWN, 0)
	await _frames(2)
	_expect(start != null and get_viewport().gui_get_focus_owner() == start, "another contestant's pad can't steer the shop")
	_pad_press(JOY_BUTTON_DPAD_DOWN, 1)
	await _frames(2)
	_expect(get_viewport().gui_get_focus_owner() != start, "the shopper's own pad moves the selection")
	_pad_press(JOY_BUTTON_START, 0)
	await _frames(2)
	_expect(is_instance_valid(shop) and shop.is_inside_tree(), "another pad's START doesn't close it")
	_pad_press(JOY_BUTTON_START, 1)
	await _frames(3)
	_expect(not is_instance_valid(shop) or not shop.is_inside_tree(), "the shopper's START closes it")
	_expect(not mate.input.menu_lock, "closing frees the shopper's controls")
	mate.queue_free()
	await _frames(2)


func _death_restart(director: RunDirector) -> void:
	var old_run := director.run
	var org := old_run.org_id
	director.end_run(false)
	await _frames(5)
	var summary := get_tree().get_first_node_in_group("run_summary") as RunSummary
	_expect(summary != null and not summary.victory, "dying opens the summary")
	if summary == null:
		return
	_expect(summary.find_child("Action_restart", true, false) is Button, "the death screen has a RESTART RUN button")
	# Every show says goodbye in its own words, some of them at length: the buttons stay in reach of all of them.
	for show: OrgDefinition in GameContent.org_list():
		for won: bool in [false, true]:
			var other := RunSummary.new().setup(summary.run, show, won, "the longest-named enemy in this dungeon", 9, {})
			game.add_child(other)
			await _frames(WindowWatch.EVERY * 3)
			other.queue_free()
	await _frames(2)
	var wait := 0
	while summary._age < 0.7 and wait < 600:
		await _frames(1)
		wait += 1
	if not _failures.is_empty():
		return
	restart_from = old_run
	_handed_off = true
	_pad_press(JOY_BUTTON_Y)


func _after_restart() -> void:
	var fresh := RunState.current
	var old := restart_from
	restart_from = null
	_expect(fresh != null and fresh != old and fresh.depth == 1 and fresh.org_id == old.org_id, "pad Y on the death screen starts a new season on the same show")
	_expect(not get_tree().paused and _player() != null and get_tree().get_first_node_in_group("run_summary") == null, "the restarted run is live")


## The season storyline: the floor has its story prop; picking it up pays hype, files the chapter in the
## Notebook, remembers it in the checkpoint and puts the show-runner's beat on air.
func _story(pc: PlayerCharacter, director: RunDirector) -> void:
	var story_book := StoryBook.for_run(director.run)
	var premiere := SeasonPremiere.new().setup(director.org, story_book)
	game.add_child(premiere)
	await _frames(45)
	_expect(get_tree().paused, "the season premiere pauses the show")
	premiere.close()
	await _frames(2)
	_expect(not get_tree().paused and not is_instance_valid(premiere), "rolling camera closes the premiere and unpauses")
	var props := get_tree().get_nodes_in_group("story_props")
	_expect(props.size() == 1, "the floor has one story prop (got %d)" % props.size())
	if props.is_empty():
		return
	var prop := props[0] as StoryProp
	var depth := prop.depth
	var story := StoryBook.for_run(director.run)
	await _quest_steps(pc, prop)
	var beats: Array[String] = []
	var on_beat := func(text: String, _title: String, _s: float) -> void: beats.append(text)
	EventBus.story_line.connect(on_beat)
	var hype_before := pc.hype.value
	var boxes_before := pc.boxes.size()
	var home := pc.global_position
	pc.global_position = prop.global_position
	await _frames(10)
	pc.global_position = home
	_expect(not is_instance_valid(prop) or prop.is_queued_for_deletion() or prop.modulate.a < 1.0, "walking over the story prop picks it up")
	_expect(pc.hype.value > hype_before, "the story prop pays hype")
	_expect(FieldNotes.active == null or FieldNotes.active.discoveries.has(story.entry_id(depth)), "the chapter is filed in the Notebook")
	_expect((director.run.checkpoint.broken as Array).has(FloorBuilder.STORY_KEY), "the checkpoint remembers the prop is taken")
	_expect(director.run.story_found.has(depth), "the run logs the story item for the Quests tab")
	_expect(not QuestTracker.blocks_exit(get_tree()), "reading the letter finishes the quest and opens the exit")
	_expect(director.org.story_box < 0 or pc.boxes.size() == boxes_before + 1, "the story lead pays a loot box")
	_expect(not get_tree().get_nodes_in_group("story_documents").is_empty(), "the story item's document is held up on screen")
	var tips := get_tree().get_first_node_in_group("tip_cards") as TipCard
	if tips:
		tips.show_tip({"id": "scenario_story_tip", "event": "first_kill", "voice": "system", "title": "Rule 0", "text": "Read the document."})
		await _frames(3)
		_expect(not tips.on_screen() and str(tips.showing().get("id", "")) == "scenario_story_tip",
			"a rules update waits, hidden, while the story document is up")
	await _frames(90)
	EventBus.story_line.disconnect(on_beat)
	_expect(beats.has(story.found_beat(depth)), "the show-runner reacts on air (got %s)" % [beats])
	# With a person playing, the beat stops the action as a dialogue box instead.
	EventBus.story_dialogue.emit(story.floor_dialogue(depth), "Episode", story.objective(depth))
	await _frames(2)
	var box := get_tree().get_first_node_in_group("story_dialogue") as StoryDialogue
	_expect(box != null and get_tree().paused, "a story dialogue pops up and pauses the action")
	if box == null:
		return
	_expect(box.lines.size() == story.floor_dialogue(depth).size() and not box.current_speaker().is_empty(),
		"the dialogue box shows who is speaking")
	_expect(not box.find_children("*", "CastPortrait", true, false).is_empty(), "the speaker's portrait pops up")
	EventBus.story_dialogue.emit(story.found_dialogue(depth), "", "")
	await _frames(30)
	_expect(get_tree().get_nodes_in_group("story_dialogue").size() == 1, "a second beat queues on the open box")
	var total := box.lines.size()
	box.advance()
	await _frames(1)
	_expect(not box.is_typing() and box.index == 0, "the first press finishes typing the line")
	var held := false
	var item_title := str(story.found_item(depth).get("title", ""))
	for i in total * 2 + 2:
		await _frames(15)
		if is_instance_valid(box) and not box.is_queued_for_deletion():
			held = held or (item_title != "" and box.item_title() == item_title)
			box.advance()
	await _frames(3)
	_expect(item_title == "" or held, "the found item is held up inside the dialogue while it's discussed")
	_expect(not is_instance_valid(box) and not get_tree().paused, "after the last line the dialogue closes and play resumes")



## A story-led floor's quest (Hollowmere floor 1, docs/QUEST_PLAN.md): the letter is hidden and the exit
## shut until you ask the Intern, find the study key and unlock the study, each through the real thing on
## the floor. The prop pickup that follows (in _story) does the last step and opens the exit.
func _quest_steps(pc: PlayerCharacter, prop: StoryProp) -> void:
	var quest := QuestTracker.of(get_tree())
	_expect(quest != null and not quest.log.is_empty(), "Hollowmere floor 1 is a quest")
	if quest == null:
		return
	_expect(QuestTracker.blocks_exit(get_tree()), "the exit is shut while the quest's main steps aren't done")
	var stairs := get_tree().get_first_node_in_group("stairs") as Stairs
	stairs._try_use(PlayerRegistry.get_alive_players())
	_expect(not stairs.used, "the stairs refuse until the quest is done")
	_expect(prop.read_step != "" and not prop.visible, "the letter is out of sight until the study is open")
	var was := StoryDialogue.enabled
	StoryDialogue.enabled = false
	var npc := get_tree().get_first_node_in_group("story_npcs") as StoryNpc
	npc.talk()
	await _frames(2)
	_expect(quest.log.is_done("intern"), "talking to the Intern does the first step")
	var item: QuestItem = null
	var lock: QuestLock = null
	for o in get_tree().get_nodes_in_group("quest_objects"):
		if o is QuestItem:
			item = o
		elif o is QuestLock:
			lock = o
	_expect(item != null and lock != null, "the key and the locked study are on the floor")
	if item == null or lock == null:
		StoryDialogue.enabled = was
		return
	_expect(not lock.use(pc), "the study won't open without the key")
	var home := pc.global_position
	pc.global_position = lock.approach_position
	await _frames(3)
	_expect(lock._prompt.icon == &"study_key" and lock._prompt.icon_missing, "the locked study shows the key it wants")
	_expect((get_tree().get_first_node_in_group("fog_of_war") as FogOfWar).is_world_position_visible(lock._prompt.seen_at),
		"and the prompt isn't lost in the fog behind the door")
	pc.global_position = item.global_position
	await _frames(6)
	pc.global_position = home
	_expect(quest.log.is_done("key"), "walking over the key picks it up")
	_expect(not get_tree().get_nodes_in_group("quest_item_cards").is_empty(), "the key's card is held up")
	_expect(quest.log.carried().size() == 1, "the key is carried")
	var cell: Vector2i = lock.all_cells()[0]
	_expect(lock.use(pc) and quest.log.is_done("study"), "the key unlocks the study")
	_expect(quest.log.carried().is_empty(), "and is spent")
	var map := game.get("map") as ArenaMap
	_expect(map.layout.is_walkable(cell), "the study's doorway opens")
	await _frames(3)
	_expect(prop.visible, "the letter shows once the study is open")
	_expect(QuestTracker.blocks_exit(get_tree()), "the exit waits on the letter")
	StoryDialogue.enabled = was


## Hollowmere floor 1: the intern stands near the start; Interact reads his lines over his head in an
## automated run, and plays them in the dialogue box with a person watching.
func _story_npc() -> void:
	var npcs := get_tree().get_nodes_in_group("story_npcs")
	_expect(npcs.size() == 1, "Hollowmere floor 1 has one story character (got %d)" % npcs.size())
	if npcs.is_empty():
		return
	var npc := npcs[0] as StoryNpc
	_expect(npc.label == "The Intern", "the story character is the intern (got %s)" % npc.label)
	var was := StoryDialogue.enabled
	StoryDialogue.enabled = false
	npc.talk()
	await _frames(2)
	_expect(npc.talked and npc._prompt.text.contains(str(npc.current_lines()[0].text)), "unwatched, his first line goes over his head")
	StoryDialogue.enabled = true
	npc.talk()
	await _frames(2)
	var box := get_tree().get_first_node_in_group("story_dialogue") as StoryDialogue
	_expect(box != null and box.lines.size() == npc.current_lines().size() and box.current_speaker().get("name", "") == "The Intern",
		"watched, talking to him opens the dialogue box with the Intern speaking")
	if box:
		box.close()
	StoryDialogue.enabled = was
	await _frames(2)

## Gravemark: the floor is on its own set, an enemy that spots you raises the alarm, alarmed enemies
## don't shout on; ambush hits count toward the Critics' Choice and unalerted residents toward Clean Exit.
func _stealth(pc: PlayerCharacter, director: RunDirector) -> void:
	var world := game.get("world") as Node2D
	var map := game.get("map") as ArenaMap
	var biome := game.get("biome") as BiomeDefinition
	_expect(biome != null and biome.id == &"hollowmere_manor", "Gravemark opens in Hollowmere Manor (got %s)" % (biome.id if biome else &"none"))
	_expect(StealthRules.alarm_radius > 0.0 and StealthRules.unseen_bonus > 0.0, "Gravemark's stealth rules are live")
	var def := biome.enemies[&"grunt"] as EnemyDefinition
	pc.health.set_max(100000, true)
	var here := pc.global_position
	var mate_spot := here + Vector2(-30, 0)
	for i in 16:
		var spot := here + Vector2.from_angle(TAU * i / 16.0) * 40.0
		if map.has_line_of_sight(spot + EnemyBase.EYE_HEIGHT, here + EnemyBase.EYE_HEIGHT, 0.0, EnemyBase.SIGHT_MASK):
			mate_spot = spot
			break
	# Throw Rock: the clack sends a resident to look, without it noticing anyone.
	var rock_spot := here + Vector2(24, 0)
	var curious := EnemyFactory.create(def, world, map, mate_spot)
	world.add_child(curious)
	_expect(LobbedProjectile.lure_enemies(get_tree(), rock_spot, 120.0) >= 1, "a thrown rock lures someone")
	_expect(curious.target == null and curious.get("_last_seen") == rock_spot, "the lured resident searches the spot, unalerted")
	curious.queue_free()
	await _frames(1)
	var spotter := EnemyFactory.create(def, world, map, here)
	var mate := EnemyFactory.create(def, world, map, mate_spot)
	var far := EnemyFactory.create(def, world, map, here + Vector2(StealthRules.alarm_radius + 60.0, 0))
	for e: EnemyBase in [spotter, mate, far]:
		world.add_child(e)
	var alerts := director.floor_alerts
	spotter.alert()
	spotter.raise_alarm()
	_expect(spotter.target != null, "the spotter has a contestant to shout about")
	# Inside AMBUSH_GRACE of the "!" the enemy still reads unaware, so the wake-up blow ambushes.
	_expect(not mate.is_aware(), "a neighbour fresh from the alarm reads unaware: hits inside AMBUSH_GRACE ambush")
	_expect(not far.is_aware(), "the alarm has a radius and doesn't chain")
	_expect(director.floor_alerts >= alerts + 2, "detections are counted")
	var unalerted := director.unalerted_enemies()
	_expect(far in unalerted and not (spotter in unalerted) and not (mate in unalerted), "Clean Exit counts only residents that never noticed anyone")
	_expect(director.clean_exit_xp() > 0, "and pays XP for leaving them be")
	var ambushes := director.floor_ambushes
	var hit := DamageResult.new()
	hit.is_ambush = true
	EventBus.damage_dealt.emit(far, hit, pc)
	_expect(director.floor_ambushes == ambushes + 1, "ambush hits are counted for the Critics' Choice")
	for e: EnemyBase in [spotter, mate, far]:
		e.queue_free()


func _ghouls(pc: PlayerCharacter) -> void:
	var world := game.get("world") as Node2D
	var map := game.get("map") as ArenaMap
	var rep_def := load("res://data/enemies/hr_rep.tres") as EnemyDefinition
	var spot := pc.global_position + Vector2(40, 0)
	var rep := EnemyFactory.create(rep_def, world, map, spot) as Generator
	world.add_child(rep)
	var raised := [0]
	var ghouls: Array = []
	var count := func(g: Node, _t: StringName) -> void:
		raised[0] += 1
		ghouls.append(g)
	EventBus.ghoul_raised.connect(count)
	for i in Generator.MAX_GHOULS + 2:
		var corpse := Corpse.new()
		corpse.enemy_id = &"grunt"
		corpse.damage_type = [&"fire", &"physical"][i % 2]
		corpse.position = spot + Vector2.from_angle(TAU * i / 6.0) * 24.0
		SkillZone.ground_layer(world).add_child(corpse)
	rep.alert()
	# Keep the contestant standing so the ghouls stay alive and the cap check has a full list to prune.
	# Once the rep is at its cap, one ghoul is fired (dead, then freed): the prune must drop it and
	# the rep rehires a replacement (M4 crash: pruning a list holding a dead / freed ghoul).
	var fired := false
	for frame in 60 * 50:
		pc.health.set_max(100000, true)
		if is_instance_valid(rep):
			rep.health.set_max(100000, true)
		await get_tree().physics_frame
		if not fired and raised[0] >= Generator.MAX_GHOULS:
			fired = true
			var victim := ghouls[0] as EnemyBase
			victim.health.set_current(0)
			await get_tree().physics_frame
			victim.queue_free()
		if raised[0] > Generator.MAX_GHOULS:
			break
	EventBus.ghoul_raised.disconnect(count)
	_expect(fired, "the HR rep raises ghouls up to its cap (raised %d)" % raised[0])
	_expect(raised[0] > Generator.MAX_GHOULS, "a fired ghoul is pruned and replaced (raised %d)" % raised[0])


## The nearest spot with room all round it: no furniture, wall or pit for a knockback or a wide body to meet.
func _open_ground(map: ArenaMap, from: Vector2) -> Vector2:
	var best := from
	var best_d := INF
	for y in map.layout.height:
		for x in map.layout.width:
			var at := map.cell_to_world(Vector2i(x, y))
			if not map.layout.is_walkable(Vector2i(x, y)) or at.distance_to(from) >= best_d:
				continue
			var clear := true
			for i in 12:
				clear = clear and map.has_line_of_sight(at, at + Vector2.from_angle(TAU * i / 12.0) * 44.0, 10.0,
					Layers.WORLD | Layers.PITS | Layers.PROPS | Layers.DOORS)
			if clear:
				best = at
				best_d = at.distance_to(from)
	return best


## Fourth M4 playtest: every mob's attack style and every boss move runs live (telegraph, attack,
## recover) and the styles that aim down a lane or at an area tell the bots where. Mob attack review
## 2026-12-22: standing still through any of them gets you hit, alt styles included.
func _attack_styles(pc: PlayerCharacter) -> void:
	var world := game.get("world") as Node2D
	var map := game.get("map") as ArenaMap
	var home := _open_ground(map, pc.global_position)
	for file in DirAccess.get_files_at("res://data/enemies"):
		# Every one starts from the same spot, not wherever the last one's knockback left you.
		pc.global_position = home
		var def := load("res://data/enemies/" + file) as EnemyDefinition
		# Ghouls (the rehired) only exist as somebody's hires; their lunge is the grunt's.
		if def == null or not def.behavior in [&"grunt", &"spitter", &"boss"] or def.family == &"rehired":
			continue
		var stand := pc.global_position
		var spot := Vector2.ZERO
		for gap: float in ([24.0] if def.behavior == &"grunt" else [70.0, 50.0, 36.0]):
			for i in 16:
				var c := pc.global_position + Vector2.from_angle(TAU * i / 16.0) * gap
				if spot == Vector2.ZERO and map.layout.is_walkable(map.world_to_cell(c)) and map.has_line_of_sight(c, pc.global_position, 0.0):
					spot = c
		if spot == Vector2.ZERO:
			_fail("no room to test %s" % def.id)
			continue
		# Leftovers from earlier steps crowd the player and body-block melee styles.
		for other in get_tree().get_nodes_in_group("enemies"):
			other.queue_free()
		await get_tree().physics_frame
		var enemy := EnemyFactory.create(def, world, map, spot)
		enemy.always_aggro = true
		world.add_child(enemy)
		enemy.alert()
		var moves: Array = [null]
		if enemy is Boss:
			moves = Array(def.boss_moves)
			moves.append(Boss.SWIPE)
		elif def.alt_style != &"" and def.alt_style != &"whistle":
			moves.append(&"alt")
		for move: Variant in moves:
			if enemy is Boss:
				var boss := enemy as Boss
				pc.global_position = stand
				boss.global_position = spot
				boss.facing = (pc.global_position - spot).normalized()
				boss.begin_move(move)
			var grunt := enemy as Grunt
			if grunt:
				pc.global_position = home
				grunt.global_position = spot
				grunt.set("_attacks", def.alt_every - 1 if move != null else 0)
				if move != null:
					grunt.get("attack_hitbox").deactivate()
					grunt.call("_set_ai", EnemyBase.AI.CHASE)
			var style := grunt.style() if grunt else def.style()
			var attacked := false
			var zone := false
			var hits := [0]
			var count := func(victim: Node, _result: DamageResult, source: Node) -> void:
				if victim == pc and source == enemy:
					hits[0] += 1
			EventBus.damage_dealt.connect(count)
			for frame in 60 * 6:
				pc.health.set_max(100000, true)
				await get_tree().physics_frame
				if not is_instance_valid(enemy):
					break
				if enemy.ai == EnemyBase.AI.TELEGRAPH and not enemy.danger_zone().is_empty():
					zone = true
				if enemy.ai == EnemyBase.AI.ATTACK:
					attacked = true
				if attacked and enemy.ai == EnemyBase.AI.RECOVER:
					break
			if not enemy is Boss:
				# Shots and lobs still in the air get to land, on someone who hasn't moved.
				for frame in 60 * 5:
					if hits[0] > 0 or not is_instance_valid(enemy):
						break
					pc.health.set_max(100000, true)
					await get_tree().physics_frame
				_expect(hits[0] > 0, "%s: standing still through its %s gets you hit" % [def.id, style])
			EventBus.damage_dealt.disconnect(count)
			var label := "%s %s" % [def.id, move if enemy is Boss else style]
			var state := "gone" if not is_instance_valid(enemy) else "ai=%s hp=%d dist=%.0f" % [EnemyBase.AI.find_key(enemy.ai), enemy.health.current, enemy.global_position.distance_to(pc.global_position)]
			_expect(attacked, "%s attacks (%s)" % [label, state])
			# Lobs mark their own landing spots.
			# (A boss's shots and walk-throughs are read by eye; the `bosses` scenario checks they can be dodged.)
			if BossMoves.mode(BossMoves.of(move)) == &"beats" if enemy is Boss else not style in [&"lob", &"puddle", &"cluster", &"volley"]:
				_expect(zone, "%s marks its danger zone for the bots" % label)
		if enemy is Boss:
			pc.global_position = stand  # Its blows shove you about.
		if is_instance_valid(enemy):
			enemy.queue_free()
		await get_tree().physics_frame
	await _pack_whistle(pc, world, map)
	await _stagger(pc, world, map)
	await _hook_and_charge(pc, world, map)


## A solid hit breaks a wind-up off and leaves the mob reeling for a moment, the next one doesn't hold it there, and
## neither a brute nor a boss minds a light blow.
func _stagger(pc: PlayerCharacter, world: Node2D, map: ArenaMap) -> void:
	for row: Array in [[&"unpaid_intern", true], [&"ogre_cook", false], [&"regional_manager", false]]:
		var mob := EnemyFactory.create(load("res://data/enemies/%s.tres" % row[0]) as EnemyDefinition, world, map, pc.global_position + Vector2(24, 0))
		mob.always_aggro = true
		world.add_child(mob)
		mob.health.set_max(1000, true)
		mob.alert()
		var boss := mob as Boss
		if boss:
			boss.begin_move(Boss.SWIPE)
		else:
			mob.call("_set_ai", EnemyBase.AI.TELEGRAPH)
		_shove(pc, mob, 150.0)
		_expect(mob.is_staggered() == row[1], "%s: a solid hit %s it" % [row[0], "staggers" if row[1] else "doesn't stagger"])
		_expect(mob.is_telegraphing() != row[1], "%s: and its wind-up is %s" % [row[0], "off" if row[1] else "still on"])
		if row[1]:
			var reeled := 0
			while mob.is_staggered() and reeled < 60:
				reeled += 1
				_expect(mob.ai != EnemyBase.AI.TELEGRAPH and mob.ai != EnemyBase.AI.ATTACK, "nothing attacks while it reels")
				await get_tree().physics_frame
			_expect(reeled > 5 and reeled < 40, "it reels for a moment (%d frames)" % reeled)
			_shove(pc, mob, 150.0)
			_expect(not mob.is_staggered(), "the same hit again doesn't hold it there")
			_shove(pc, mob, 320.0)
			_expect(mob.is_staggered(), "a much harder one does")
			mob.set("_stagger_left", 0.0)
			mob.apply_status({"stun_time": 0.3})
			_shove(pc, mob, 320.0)
			_expect(mob.is_staggered() and not mob.is_stunned(), "and it throws one that was being held")
		mob.queue_free()
		await get_tree().physics_frame


func _shove(pc: PlayerCharacter, mob: EnemyBase, knockback: float) -> void:
	var blow := Hitbox.new()
	mob.get_parent().add_child(blow)
	blow.setup(Faction.PLAYER, 4.0)
	blow.global_position = mob.global_position - Vector2(10, 0)
	blow.spec = DamageSpec.new(5.0, knockback)
	blow.spec.source = pc
	Combat.apply_hit(blow, mob.hurtbox)
	blow.queue_free()


## The Huntsman's hook brings you to his feet, and a wall at the end of a charge dazes the boar.
func _hook_and_charge(pc: PlayerCharacter, world: Node2D, map: ArenaMap) -> void:
	var spot := Vector2.ZERO
	for i in 32:
		var c := pc.global_position + Vector2.from_angle(TAU * i / 32.0) * 75.0
		if map.layout.is_walkable(map.world_to_cell(c)) and map.has_line_of_sight(c, pc.global_position, 7.0, Layers.WORLD | Layers.PITS | Layers.PROPS):
			spot = c
			break
	if spot == Vector2.ZERO:
		_fail("no room to test the hook")
		return
	var home := pc.global_position
	var man := EnemyFactory.create(load("res://data/enemies/huntsman.tres") as EnemyDefinition, world, map, spot)
	man.always_aggro = true
	world.add_child(man)
	var close := INF
	for frame in 60 * 4:
		pc.health.set_max(100000, true)
		await get_tree().physics_frame
		close = minf(close, man.global_position.distance_to(pc.global_position))
		if close < 34.0:
			break
	_expect(close < 34.0 and pc.global_position.distance_to(home) > 20.0, "the hook drags you in (to %.0f px)" % close)
	man.queue_free()
	pc.global_position = home
	await _frames(2)
	# Straight at a wall: walk out from the contestant until there's one, and stand the boar before it. It has
	# to be met head on: a charge slides along a wall it only glances off.
	var space := pc.get_world_2d().direct_space_state
	for i in 32 * 24:
		# From where we stand, then from further and further off: the last check may have left us in the open.
		var ring := i / 32
		var from := home + Vector2.from_angle(TAU * ring / 8.0) * 40.0 * ceilf(ring / 8.0)
		if not map.layout.is_walkable(map.world_to_cell(from)):
			continue
		var dir := Vector2.from_angle(TAU * i / 32.0)
		var wall := space.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + dir * 90.0, Layers.WORLD))
		if wall.is_empty() or (wall.normal as Vector2).dot(dir) > -0.7:
			continue
		if map.has_line_of_sight(from, from + dir * 40.0, 8.0, Layers.WORLD | Layers.PITS | Layers.PROPS) \
				and not map.has_line_of_sight(from, from + dir * 90.0, 0.0, Layers.WORLD):
			var boar := EnemyFactory.create(load("res://data/enemies/tusked_boar.tres") as EnemyDefinition, world, map, from + dir * 24.0) as Grunt
			world.add_child(boar)
			boar.set("target", pc)
			boar.set("_lunge_dir", dir)
			boar.set("ai", EnemyBase.AI.ATTACK)
			boar.set("_state_time", 0.0)
			var dazed := false
			for frame in 60:
				await get_tree().physics_frame
				dazed = dazed or boar.is_stunned()
			_expect(dazed, "running into a wall dazes the boar")
			boar.queue_free()
			await _frames(1)
			return
	_fail("no wall to run the boar into")


## A foreman with a pack hurries it; on his own he doesn't stand there blowing.
func _pack_whistle(pc: PlayerCharacter, world: Node2D, map: ArenaMap) -> void:
	var crew: Array[Grunt] = []
	var spots: Array[Vector2] = []
	for i in 16:
		var c := pc.global_position + Vector2.from_angle(TAU * i / 16.0) * 30.0
		if map.layout.is_walkable(map.world_to_cell(c)) and map.has_line_of_sight(c, pc.global_position, 9.0) \
				and (spots.is_empty() or spots[0].distance_to(c) > 24.0):
			spots.append(c)
	if spots.size() < 2:
		_fail("no room to test the whistle")
		return
	for id: String in ["hobgoblin_foreman", "kobold_dockhand"]:
		var mob := EnemyFactory.create(load("res://data/enemies/%s.tres" % id) as EnemyDefinition, world, map, spots[crew.size()]) as Grunt
		mob.pack_id = 9001
		mob.always_aggro = true
		world.add_child(mob)
		mob.alert(false)
		crew.append(mob)
	await _frames(2)
	crew[0].call("_set_ai", EnemyBase.AI.CHASE)
	crew[0].set("_attacks", crew[0].definition.alt_every - 1)
	_expect(crew[0].style() == &"whistle", "a foreman with a pack whistles")
	for frame in 60 * 4:
		pc.health.set_max(100000, true)
		await get_tree().physics_frame
		if crew[1].is_hurried():
			break
	_expect(crew[1].is_hurried(), "the whistle hurries the pack")
	crew[1].queue_free()
	await _frames(2)
	crew[0].set("_attacks", crew[0].definition.alt_every - 1)
	crew[0].call("_set_ai", EnemyBase.AI.CHASE)
	_expect(crew[0].style() == &"cleave", "nobody left to whistle at")
	crew[0].queue_free()
	await _frames(1)


# --- attacks ---

func _attacks(film: bool = false) -> void:
	var pc := _player()
	var map := game.get("map") as ArenaMap
	var arena := get_tree().get_first_node_in_group(BossArena.GROUP) as BossArena
	if pc == null or arena == null:
		_fail("no player or boss arena")
		return
	arena.set_physics_process(false)
	var at := map.cell_to_world(map.layout.nearest_walkable(arena.rect.get_center()))
	if film:
		var options: Dictionary = game.get("_options")
		var reel := AttackFilm.new()
		reel.folder = str(options.get("film", "user://film"))
		reel.every = maxi(1, int(options.get("film-every", 3)))
		reel.pictures = maxi(1, int(options.get("film-pictures", 24)))
		reel.rank = maxi(1, int(options.get("film-rank", 1)))
		reel.crowd = options.has("film-crowd")
		reel.only = str(options.get("film-of", "")).split(",", false)
		add_child(reel)
		await reel.shoot(self, pc, map, at)
		return
	(game.get("director") as RunDirector).clock.extend(36000.0)  # No overtime rigs: every skill and weapon takes longer than a floor.
	var checks := AttackChecks.new()
	add_child(checks)
	await checks.run(self, pc, map, at)


## Furniture is solid and tough, barrels go off (PropChecks), in an empty boss arena.
func _props() -> void:
	var pc := _player()
	var map := game.get("map") as ArenaMap
	var arena := get_tree().get_first_node_in_group(BossArena.GROUP) as BossArena
	if pc == null or arena == null:
		_fail("no player or boss arena")
		return
	arena.set_physics_process(false)
	var checks := PropChecks.new()
	add_child(checks)
	await checks.run(self, pc, map, game.get("world") as Node2D, map.layout.nearest_walkable(arena.rect.get_center()))


# --- bosses ---

## The most a contestant who does what the floor says may still be hit by a whole routine.
const BOSS_HITS_DODGING := 1

func _bosses() -> void:
	var pc := _player()
	var map := game.get("map") as ArenaMap
	var arena := get_tree().get_first_node_in_group(BossArena.GROUP) as BossArena
	if pc == null or arena == null:
		_fail("no player or boss arena")
		return
	(game.get("director") as RunDirector).clock.extend(36000.0)  # No overtime rigs in the middle of a check.
	# The arena itself stays open: this swaps bosses in and out of it.
	arena.set_physics_process(false)
	for node in get_tree().get_nodes_in_group("enemies"):
		node.queue_free()
	# Nor does its furniture get a say: this is about reading the boss, not about which floor the exit left room on.
	for node in get_tree().get_nodes_in_group("breakables") + get_tree().get_nodes_in_group("furniture"):
		if arena.rect.has_point(map.world_to_cell((node as Node2D).global_position)):
			node.queue_free()
	await _frames(2)
	var center := map.cell_to_world(map.layout.nearest_walkable(arena.rect.get_center()))
	# `--only=the_gravy,dock_master` checks just those.
	var only: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	for file in DirAccess.get_files_at("res://data/enemies"):
		var def := load("res://data/enemies/" + file) as EnemyDefinition
		if def == null or def.behavior != &"boss" or not (only.is_empty() or String(def.id) in only):
			continue
		var still := await _signature_run(pc, map, arena, def, center, 2, false)
		var short := await _signature_run(pc, map, arena, def, center, 1, true)
		var whole := await _signature_run(pc, map, arena, def, center, 2, true)
		print("[bosses] %s (%s): standing still %d hits, dodging %d short / %d whole" % [def.id, def.signature, still, short, whole])
		_expect(still > 0, "%s: standing still through the %s gets you hit" % [def.id, def.signature])
		_expect(short <= BOSS_HITS_DODGING and whole <= BOSS_HITS_DODGING, "%s: the %s can be read and dodged" % [def.id, def.signature])
		for move in def.boss_moves:
			await _move_check(pc, map, arena, def, center, move)
	await _signature_stun(pc, map, arena, center)


## Every ordinary move, in both phases: it catches someone standing where it starts from, and steers clear of
## someone who does what the bots do (keeps out of the zone it marks, then of whatever is in the air).
func _move_check(pc: PlayerCharacter, map: ArenaMap, arena: BossArena, def: EnemyDefinition, center: Vector2, move: StringName) -> void:
	for phase in [1, 2]:
		var data := BossMoves.of(move, phase)
		var gap := clampf(lerpf(float(data.near), float(data.far), 0.5), 30.0, 72.0)
		var still := await _move_run(pc, map, arena, def, center, move, phase, gap, false)
		var dodged := await _move_run(pc, map, arena, def, center, move, phase, gap, true)
		print("[bosses]   %s %s, phase %d: standing still %d hits, dodging %d" % [def.id, move, phase, still, dodged])
		_expect(still > 0, "%s: standing still through %s gets you hit" % [def.id, move])
		_expect(dodged <= BOSS_HITS_DODGING, "%s: %s can be read and dodged" % [def.id, move])


func _move_run(pc: PlayerCharacter, map: ArenaMap, arena: BossArena, def: EnemyDefinition, center: Vector2, move: StringName,
		phase: int, gap: float, dodging: bool) -> int:
	var hits := [0]
	# Patches only nibble; that isn't the blow catching you.
	var count := func(victim: Node, result: DamageResult, _source: Node) -> void:
		if victim == pc and result.amount > def.damage * 0.2:
			hits[0] += 1
	var boss := await _stage_boss(pc, map, arena, def, center, phase, move, gap)
	EventBus.damage_dealt.connect(count)
	var delta := get_physics_process_delta_time()
	var speed := pc.stats.get_value(StatBlock.MOVE_SPEED)
	var over := 0
	for frame in 60 * 9:
		pc.health.set_max(100000, true)
		await get_tree().physics_frame
		if not is_instance_valid(boss):
			break
		boss.set("_swipe_timer", 999.0)
		var lobs := get_tree().get_nodes_in_group("lobbed_projectiles")
		if boss.ai in [EnemyBase.AI.RECOVER, EnemyBase.AI.CHASE]:
			boss.set("_attack_cooldown", 999.0)
			boss.set("_signature_timer", 999.0)
			boss.set_physics_process(false)
			over += 1
			# Shots still flying get their chance (a returning letter, a bowled skull).
			if over > 60 * 3 and lobs.is_empty():
				break
		if not dodging:
			continue
		var way := Vector2.ZERO
		if boss.reads_itself():
			way = boss.escape(pc.global_position, speed).get("move", Vector2.ZERO)
		# A shot coming this way: out of its line.
		for node in pc.get_parent().get_children():
			var shot := node as SkillProjectile
			if shot == null or way != Vector2.ZERO:
				continue
			var to := pc.global_position - shot.global_position
			var side := shot.direction.orthogonal()
			if to.length() < 110.0 and to.dot(shot.direction) > 0.0 and absf(to.dot(side)) < shot.radius + 11.0:
				way = side * (1.0 if to.dot(side) >= 0.0 else -1.0)
		for node in lobs:
			var lob := node as LobbedProjectile
			if way == Vector2.ZERO and lob and pc.global_position.distance_to(lob.target) < lob.radius + 8.0:
				way = pc.global_position - lob.target
				if way.length() < 1.0:
					way = boss.facing.orthogonal()
		if way != Vector2.ZERO:
			pc.move_and_collide(way.normalized() * speed * delta)
	EventBus.damage_dealt.disconnect(count)
	if is_instance_valid(boss):
		_expect(boss.sprite == null or boss.sprite.position == Vector2.ZERO, "%s is back on the ground after %s" % [def.id, move])
	return hits[0]


func _stage_boss(pc: PlayerCharacter, map: ArenaMap, arena: BossArena, def: EnemyDefinition, center: Vector2, phase: int,
		move: StringName = Boss.SIGNATURE, gap: float = 63.0) -> Boss:
	for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("hazards") + get_tree().get_nodes_in_group("lobbed_projectiles") + pc.get_parent().get_children():
		if node is EnemyBase or node is SkillZone or node is LobbedProjectile or node is SkillProjectile:
			node.queue_free()
	await get_tree().physics_frame
	pc.global_position = map.cell_to_world(map.layout.nearest_walkable(map.world_to_cell(center + Vector2(62, 14).normalized() * gap)))
	var boss := EnemyFactory.create(def, pc.get_parent() as Node2D, map, center) as Boss
	boss.always_aggro = true
	boss.minion_def = null
	pc.get_parent().add_child(boss)
	arena.boss = boss
	await get_tree().physics_frame
	boss.phase = phase
	boss.set("_swipe_timer", 999.0)
	boss.set("_attack_cooldown", 999.0)
	boss.facing = (pc.global_position - boss.global_position).normalized()
	boss.target = pc
	boss.begin_move(move)
	return boss


## Plays one signature against a contestant who stands still or follows BossSignature.escape; returns the hits taken.
func _signature_run(pc: PlayerCharacter, map: ArenaMap, arena: BossArena, def: EnemyDefinition, center: Vector2, phase: int,
		dodging: bool) -> int:
	var hits := [0]
	# The Gravy's leftover pool only nibbles; that isn't the routine catching you.
	var count := func(target: Node, result: DamageResult, _source: Node) -> void:
		if target == pc and result.amount > def.damage * 0.3:
			hits[0] += 1
	EventBus.damage_dealt.connect(count)
	var boss := await _stage_boss(pc, map, arena, def, center, phase)
	var seen := false
	var delta := get_physics_process_delta_time()
	var speed := pc.stats.get_value(StatBlock.MOVE_SPEED)
	for frame in 60 * 25:
		pc.health.set_max(100000, true)
		await get_tree().physics_frame
		boss.set("_swipe_timer", 999.0)
		var live := get_tree().get_first_node_in_group(BossSignature.GROUP) as BossSignature
		if live == null and seen and get_tree().get_nodes_in_group("lobbed_projectiles").is_empty():
			break
		seen = seen or live != null
		if dodging:
			var way := live.escape(pc.global_position, speed) if live else {}
			for node in get_tree().get_nodes_in_group("hazards"):
				var pool := node as SkillZone
				if way.is_empty() and pool and pc.global_position.distance_to(pool.global_position) < pool.radius + 8.0:
					way = {"move": (pc.global_position - pool.global_position).normalized()}
			for node in get_tree().get_nodes_in_group("lobbed_projectiles"):
				var lob := node as LobbedProjectile
				if way.is_empty() and lob and pc.global_position.distance_to(lob.target) < lob.radius + 10.0:
					way = {"move": (pc.global_position - lob.target).normalized()}
			if not way.is_empty():
				pc.move_and_collide((way.move as Vector2) * speed * delta)
	EventBus.damage_dealt.disconnect(count)
	_expect(seen, "%s starts its %s" % [def.id, def.signature])
	await _frames(2)
	_expect(get_tree().get_nodes_in_group(BossSignature.GROUP).is_empty(), "%s: the %s ends" % [def.id, def.signature])
	_expect(game.find_children("*", "BossPiece", true, false).is_empty(), "%s: nothing is left lying about" % def.id)
	_expect(not boss.health.shielded and (boss.sprite == null or boss.sprite.visible), "%s is back on its feet" % def.id)
	return hits[0]


## A finisher's stun breaks the routine off, even with the boss under the floor.
func _signature_stun(pc: PlayerCharacter, map: ArenaMap, arena: BossArena, center: Vector2) -> void:
	var boss := await _stage_boss(pc, map, arena, load("res://data/enemies/the_gravy.tres") as EnemyDefinition, center, 2)
	await _frames(80)
	_expect(boss.health.shielded, "the Gravy is down the sink")
	boss.apply_status({"stun_time": 1.0}, pc)
	await _frames(3)
	_expect(not boss.health.shielded and get_tree().get_nodes_in_group(BossSignature.GROUP).is_empty(), "a stun brings it back up")


# --- title ---

func _title() -> void:
	var title := get_tree().current_scene as TitleScreen
	var guard := 0
	while title == null and guard < 120:
		await _frames(1)
		title = get_tree().current_scene as TitleScreen
		guard += 1
	_expect(title != null, "the title screen loads")
	if title == null:
		return
	await _cold_open(title)
	# Playtest 2026-12-10: hovering a row (which focuses it) hid its text, cyan on the cyan focus box.
	for b: Button in title.get("_buttons"):
		var box := b.get_theme_stylebox("hover") as StyleBoxFlat
		var ink := b.get_theme_color("font_hover_color")
		_expect(box == null or absf(box.bg_color.get_luminance() - ink.get_luminance()) > 0.3 or box.bg_color.a < 0.5,
			"hovered title row '%s' stays readable" % b.text)
	for i in 4:
		title._cycle_org(1)
		title._cycle_race(1)
		await _frames(1)
	# Airing: a won season opens its reruns; the career defaults to the hardest, and the picker steps back.
	var series_before: Dictionary = Profile.active.series.duplicate(true)
	# Two wins: both written seasons are won, so the newest one airs again as Rerun 1.
	Profile.active.series["velocorp"] = {"played": 2, "victories": 2, "best_floor": 5}
	RunState.chosen_org = &"velocorp"
	title._refresh_org()
	var airing := title.get("_season_button") as Button
	_expect(airing.text.contains("Season 2  Rerun 1"), "a won season defaults to Rerun 1 (%s)" % airing.text)
	_expect(TitleScreen.chosen_airing(&"velocorp") == [2, 1], "the next season airs Rerun 1")
	title._cycle_season(1)
	_expect(not airing.text.contains("Rerun") and RunState.chosen_rerun == 0, "the Airing picker steps to the first airing")
	Profile.active.series = series_before
	title._refresh_org()
	var cancel_capture := func() -> void:
		var controls := title.get("_options_panel") as ControlsPanel
		if controls and controls.is_capturing():
			controls.cancel_capture()
	await _press_all(title, "title", cancel_capture)
	var options := title.get("_options") as Control
	_expect(options != null, "Options opens from the title")
	if options:
		for tab: String in (title.get("_options_tabs") as Dictionary).keys():
			title._show_options_tab(tab)
			await _frames(2)
			await _press_all(options, "title options " + tab, cancel_capture)
		title._close_options()
		await _frames(2)
	var new_season := title.get("_new_button") as Button
	new_season.pressed.emit()
	_presses += 1
	if new_season.text.ends_with("sure?"):
		new_season.pressed.emit()
		_presses += 1
	# Scene change: wait for the game with a contestant on floor 1.
	guard = 0
	game = null
	while guard < 600:
		await _frames(1)
		guard += 1
		var scene := get_tree().current_scene
		if scene and scene.get("director") != null and PlayerRegistry.count() > 0:
			game = scene
			break
	_expect(game != null, "New Season starts a floor")
	if game == null:
		return
	var pc := _player()
	_expect(not pc.build.has_class(), "new contestants start unclassed")
	var picker: CardPicker = null
	for i in 240:
		picker = get_tree().get_first_node_in_group("card_pickers") as CardPicker
		if picker != null:
			break
		await _frames(1)
	_expect(picker != null, "the Casting Call opens by itself on floor 1")
	_expect(picker != null and picker.cards.size() == GameContent.selectable_classes().size(), "the Casting Call offers every class")
	if picker:
		# A permanent choice takes two presses: the first only puts the class on the stage.
		await _press_key(KEY_2)
		_expect(not pc.build.has_class() and picker._index == 1, "a number key looks at a class without signing")
		await _press_key(KEY_1)
		await _press_key(KEY_1)
		_expect(pc.build.klass == (GameContent.selectable_classes()[0] as ClassDefinition).id, "the same key again signs")
		await _frames(2)
	_expect(pc.build.has_class(), "the Casting Call pick sets a class")
	_expect(get_tree().get_first_node_in_group("card_pickers") == null, "the Casting Call closes after the pick")
	get_tree().paused = false
	# Subclass promotion: the picker shows the base's subclasses plus "Stay", and a card press promotes.
	var base_id := pc.build.klass
	var director: RunDirector = game.director
	var promo := director.open_promotion_picker(pc)
	await _frames(2)
	_expect(promo.cards.size() == Promotion.subclasses_of(base_id).size() + 1, "the promotion picker lists every subclass plus Stay")
	promo._choose(0)
	await _frames(2)
	_expect(pc.build.is_promoted() and pc.build.promoted_from == base_id, "a promotion card press promotes the contestant")
	_expect(get_tree().get_first_node_in_group("card_pickers") == null, "the promotion picker closes after the pick")
	_expect(pc.build.class_title().contains("promoted from"), "the character sheet names the promotion")
	get_tree().paused = false


## The scene before the menu: it plays to the end by itself, and any press cuts to the menu without
## also pressing what's under it.
func _cold_open(title: TitleScreen) -> void:
	_expect(title.get("_cold_open") == null, "scenarios go straight to the title menu")
	var backdrop := title.find_children("*", "TitleBackdrop", false, false)[0] as TitleBackdrop
	var first := (title.get("_buttons") as Array)[0] as Button
	var pressed := [0]
	first.pressed.connect(func() -> void: pressed[0] += 1)
	for skipped: bool in [true, false]:
		AudioDirector.stop_music(0.0)
		var music := [false]
		title.play_cold_open(backdrop, Vector2(22, 10))
		var scene := title.get("_cold_open") as ColdOpen
		scene.music_due.connect(func() -> void: music[0] = true)
		await _frames(30)
		_expect((title.get("_info_title") as Label).get_parent().get_parent().modulate.a == 0.0, "the menu is hidden during the cold open")
		if skipped:
			var press := InputEventKey.new()
			press.keycode = KEY_ENTER
			press.physical_keycode = KEY_ENTER
			press.pressed = true
			Input.parse_input_event(press)
			var release := press.duplicate() as InputEventKey
			release.pressed = false
			await _frames(2)
			Input.parse_input_event(release)
			await _frames(40)
			_expect(first.modulate.a == 1.0 and (first.get_parent() as Control).modulate.a > 0.9, "a press cuts to the menu")
			_expect(is_instance_valid(title) and title.is_inside_tree() and int(pressed[0]) == 0, "the skipping press doesn't press the menu")
		var guard := 0
		while not music[0] and guard < 1200:
			await _frames(1)
			guard += 1
		_expect(music[0], "the title track starts when the sting lands (%s)" % ("skipped" if skipped else "played out"))
		await _frames(2)
		_expect(not is_instance_valid(scene), "the cold open leaves the title screen")
		_expect((first.get_parent() as Control).modulate.a == 1.0 and backdrop.scale == Vector2.ONE and backdrop.position == Vector2.ZERO,
			"the title screen is back as it was")
		_expect(first.has_focus(), "the menu keeps its focus")


# --- dev ---

func _dev() -> void:
	var title := await _wait_title(0)
	if title == null:
		return
	Settings.set_value("dev_tools", false)
	title._options_tab = "game"
	title._open_options()
	await _frames(2)
	var panel := (title.get("_options_pages") as Dictionary).get("game") as GameOptionsPanel
	_expect(panel != null, "Options has a Game tab")
	if panel == null:
		return
	_press_text(panel, "Off")
	await _frames(2)
	_expect(DevTools.enabled(), "the Dev tools toggle turns them on")
	_expect(_find_button(panel, "Launch season") != null, "Dev tools show the season launcher")
	var show_prev := (panel.get("_buttons") as Dictionary).get("org-1") as Button
	var show_next := (panel.get("_buttons") as Dictionary).get("org1") as Button
	_expect(show_prev != null and show_next != null
		and show_prev.get_node_or_null(show_prev.focus_neighbor_right) == show_next
		and show_next.get_node_or_null(show_next.focus_neighbor_left) == show_prev,
		"right / left on the Show row move between its < and > (not to the row below)")
	Profile.active.residuals = 500
	var title_id := title.get_instance_id()
	_press_text(panel, "Reset career")
	await _frames(2)
	_expect(Profile.active.residuals == 500, "one press only arms the career reset")
	_press_text(panel, "Really wipe")
	await _frames(2)
	_expect(Profile.active.residuals == 0 and not Profile.active.grandfathered, "the second press resets the career")
	title = await _wait_title(title_id)
	if title == null:
		return
	_expect(title._options and title._options.visible and title._options_tab == "game", "the title comes back on Options > Game")
	panel = (title.get("_options_pages") as Dictionary).get("game") as GameOptionsPanel
	var klass: ClassDefinition = GameContent.selectable_classes()[0]
	GameOptionsPanel.cfg = {"org": "gravemark", "race": "goblin", "class": String(klass.id), "depth": 3, "level": 6,
		"gold": 777, "items": 2, "ranks": 2, "ammo": 5, "bailouts": 2, "god": true}
	await _frames(1)
	panel._build()
	_press_text(panel, "Launch season")
	var guard := 0
	game = null
	while guard < 600:
		await _frames(1)
		guard += 1
		var scene := get_tree().current_scene
		if scene and scene.get("director") != null and PlayerRegistry.count() > 0:
			game = scene
			break
	_expect(game != null, "Launch season starts a floor")
	if game == null:
		return
	await _frames(10)
	var pc := _player()
	var run := RunState.current
	_expect(run.depth == 3 and run.org_id == &"gravemark", "the launch starts Gravemark floor 3 (got %s floor %d)" % [run.org_id, run.depth])
	_expect(pc.build.klass == klass.id, "the launch sets the class")
	_expect(pc.experience.level == 6 and pc.build.picks > 0, "the launch reaches level 6 with picks banked (level %d)" % pc.experience.level)
	_expect(pc.gold >= 777 and pc.bailouts >= 2, "the launch adds gold and bailouts")
	_expect(DevTools.launch.is_empty(), "the launch is used up once the party spawns")
	var hit := DamageResult.new()
	hit.amount = 50
	_expect(DevTools.god_mode and not pc.health.apply_damage(hit), "god mode: the contestant ignores damage")
	var hud := get_tree().get_first_node_in_group("hud") as Hud
	var pause := hud.get("_pause_menu") as PauseMenu
	hud.open_pause_page("dev")
	await _frames(2)
	var gold := pc.gold
	var fps_on := PerfOverlay.wanted()
	var fps_button := _find_button(pause.get("_page_box") as Node, "FPS overview")
	_expect(fps_button != null, "the Dev Tools page has the FPS overview")
	if fps_button:
		fps_button.pressed.emit()
		await _frames(2)
		var readout := game.get_node("PerfOverlay").get("_label") as Label
		_expect(PerfOverlay.wanted() != fps_on and readout.visible != fps_on, "FPS overview shows and hides the readout, menu open or not")
		_find_button(pause.get("_page_box") as Node, "FPS overview").pressed.emit()
		await _frames(2)
		_expect(PerfOverlay.wanted() == fps_on and readout.visible == fps_on, "pressing it again puts it back")
	await _press_all(pause.get("_page_box") as Node, "pause dev")
	_expect(pc.experience.level >= 7 and pc.gold >= gold + 500, "+1 level and +$500 work")
	var go := _find_button(pause.get("_page_box") as Node, "Go to floor")
	_expect(go != null, "the Dev Tools page has Go to floor")
	if go:
		var level := pc.experience.level
		go.pressed.emit()
		guard = 0
		while guard < 600:
			await _frames(1)
			guard += 1
			var scene := get_tree().current_scene
			if scene != game and scene and scene.get("director") != null and PlayerRegistry.count() > 0:
				break
		await _frames(10)
		_expect(RunState.current.depth == 4, "Go to floor jumps to floor 4 (on %d)" % RunState.current.depth)
		_expect(_player() != null and _player().experience.level == level, "the jump keeps the contestant")
	await _corpse_run()
	DevTools.god_mode = false
	DevTools.corpse_runs = false
	Settings.set_value("dev_tools", false)
	get_tree().paused = false


## Idle enemies far out of sight cost nothing (EnemyBase.SLEEP_RANGE), and wake when hit or when someone comes near.
func _sleepers(pc: PlayerCharacter) -> void:
	await _frames(20)
	# The Casting Call pauses the game, and comes back, until somebody signs: hold it off for this.
	(game.get("director") as RunDirector).set("_casting_done", true)
	_close_pickers()
	get_tree().paused = false
	await _frames(3)
	var asleep: Array[EnemyBase] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e.is_asleep() and e.definition.behavior != &"boss" and asleep.all(func(o: EnemyBase) -> bool: return o.pack_id != e.pack_id):
			asleep.append(e)
	_expect(asleep.size() >= 2, "packs across the Grounds are asleep (%d)" % asleep.size())
	if asleep.size() < 2:
		return
	var hit := DamageResult.new()
	hit.amount = 1
	asleep[0].health.apply_damage(hit)
	await _frames(3)
	_expect(not asleep[0].is_asleep() and asleep[0].is_hunting(), "a hit wakes a sleeper, however far away")
	asleep[1].global_position = pc.global_position + Vector2(60, 0)
	await _frames(3)
	_expect(not asleep[1].is_asleep(), "a sleeper wakes when a contestant is near")
	(game.get("director") as RunDirector).set("_casting_done", false)


## The campaign (--campaign, automated: fresh and never saved): the Prologue (Vat room, service shaft), then the town (camp): no strike
## clock, a Pod checkpoints and is where you wake after a death (gear on the corpse), the save round-trips,
## the Gatekeeper issues a ticket and pays it out, the vendor is open, and the exit travels map to map keeping
## the character; back in town you start at the Pod.
func _campaign() -> void:
	var c := CampaignState.current
	var director := game.get("director") as RunDirector
	var pc := _player()
	_expect(c != null and director != null and director.campaign == c, "--campaign starts the campaign")
	if c == null or director == null or pc == null:
		return
	# The Prologue: Dr. Vask's Vat, her old department, the service shaft up through the Sewers, the overflow
	# drain, then the camp. Each map's intro plays once.
	_expect(c.map_id == CampaignState.FIRST_MAP and c.map_id == &"vat_room", "a new campaign starts in Dr. Vask's Vat (%s)" % c.map_id)
	_expect(c.flags.has("seen:vat_room"), "the Prologue's intro plays on arrival")
	_expect(get_tree().get_nodes_in_group("enemies").is_empty(), "the Vat room is quiet")
	await _take_exit(director, c)
	_expect(c.map_id == &"old_lab" and c.flags.has("seen:old_lab"), "the Vat room leads into the Continuity Department (%s)" % c.map_id)
	var tapes := get_tree().get_nodes_in_group("campaign_recordings")
	_expect(tapes.size() == CampaignState.map(&"old_lab").recordings.size(), "Vask's recordings are lying about (%d)" % tapes.size())
	if not tapes.is_empty():
		(tapes[0] as CampaignRecording).talk()
		_expect((tapes[0] as CampaignRecording).talked, "a recording plays")
	await _take_exit(game.get("director") as RunDirector, c)
	_expect(c.map_id == &"service_shaft" and c.flags.has("seen:service_shaft"), "her department leads into the service shaft (%s)" % c.map_id)
	await _take_exit(game.get("director") as RunDirector, c)
	_expect(c.map_id == &"overflow_drain" and c.flags.has("seen:overflow_drain"), "the shaft meets the overflow drain (%s)" % c.map_id)
	await _take_exit(game.get("director") as RunDirector, c)
	_expect(c.map_id == &"camp" and c.flags.has("seen:camp"), "the drain comes up at the camp (%s)" % c.map_id)
	director = game.get("director") as RunDirector
	pc = _player()
	if director == null or pc == null:
		return
	_expect(RunState.current == c.run and not c.run.persist and not c.persist, "the campaign's run never writes the season save")
	var left := director.clock.left
	await _frames(30)
	_expect(director.clock.left == left, "no strike clock in the campaign")
	_expect(get_tree().get_first_node_in_group("shop_terminals") != null, "the town has a vendor")
	var pods := get_tree().get_nodes_in_group("continuity_pods")
	_expect(pods.size() >= 1, "the town has a Continuity Pod")
	if pods.is_empty():
		return
	var pod := pods[0] as ContinuityPod
	var pod_at := pod.cell
	# A Continuity secret found in a season pays out at the next Pod, once (STORY_ARC_PLAN Part 3).
	Profile.active.secrets["board_code"] = true
	var gold_before := pc.gold
	pod.use(pc)
	await _frames(2)
	_expect(c.claimed.has("board_code") and c.flags.has("board_lift"), "the Pod claims a season's Continuity secret")
	_expect(pc.gold > gold_before, "and pays it out")
	gold_before = pc.gold
	pod.use(pc)
	await _frames(2)
	_expect(pc.gold == gold_before, "a secret pays once")
	Profile.active.secrets.erase("board_code")
	_expect(c.pod_cell(c.map_id) == pod.cell and pod.active, "using a Pod makes it the checkpoint")
	_expect(pc.spawn_position.distance_to(pod.global_position) < 40.0, "the party will wake at the Pod")
	var path := "user://scenario_campaign.json"
	_expect(c.save(path), "the campaign saves")
	var back := CampaignState.load_from(path)
	_expect(back != null and back.map_id == c.map_id and back.pod_cell(c.map_id) == pod.cell and back.run.players.size() == c.run.players.size(),
		"the campaign save loads back")
	CampaignState.delete_save(path)
	_expect(not RunState.has_save(), "the season save is untouched")
	# The Gatekeeper's first ticket: accepted by talking (or by walking onto its map), closed by the last kill.
	var npc: CampaignNpc = null
	for n in get_tree().current_scene.find_children("*", "", true, false):
		if n is CampaignNpc:
			npc = n
	_expect(npc != null, "the town has its quest-giver")
	if npc:
		npc.talk()
		await _frames(2)
		_expect(CampaignQuests.state(c, "hedge_cull") == "active", "talking to the Gatekeeper takes the first ticket")
		var goal: Dictionary = CampaignQuests.def("hedge_cull").goal
		for i in int(goal.count):
			CampaignQuests.record_kill(c, StringName(str(goal.map)), StringName(str(goal.kill)))
		_expect(CampaignQuests.state(c, "hedge_cull") == "done", "the last kill closes it")
		npc.talk()
		await _frames(2)
		_expect(CampaignQuests.told(c, "hedge_cull") and CampaignQuests.offer_for(c, "warden") == "bell_silence", "hearing about it, the Gatekeeper has the next")
	await _campaign_workshop(director, pc, c)
	# Nothing lives in the camp, so arriving isn't clearing a floor (it used to pay XP on every visit).
	_expect(not bool(c.run.checkpoint.get("cleared", false)), "a map with no enemies is never 'cleared'")
	for look in QuestLog.HAZARD_LOOKS:
		_expect(MovingHazard.NAMES.has(look), "a death by %s has a name for it" % look)
	var worn := pc.build.equipment.size()
	pc.global_position += Vector2(60, 0)
	var fell_at := pc.global_position
	pc.health.invulnerable = false
	pc.health.shielded = false
	pc.health.set_current(0)
	pc.health.died.emit()
	await _frames(2)
	_expect(pc.can_respawn(), "a campaign death is never the end")
	pc.respawn()
	await _frames(2)
	_expect(pc.corpse != null and pc.corpse.global_position.distance_to(fell_at) < 1.0 and pc.build.equipment.size() <= worn,
		"the corpse keeps the gear where the contestant fell")
	_expect(pc.global_position.distance_to(pod.global_position) < 40.0, "the contestant wakes at the Pod")
	director.write_players()
	_expect(c.corpses.has(str(pc.player_index)), "an unrecovered corpse goes into the campaign save")
	(pc.corpse as PlayerCorpse).recover()
	await _frames(2)
	var level := pc.experience.level
	var town := c.map_id
	# The camp is a gate hub: one gate open at the start, the next opened by clearing the map before it.
	var gates := {}
	for n in get_tree().get_nodes_in_group("campaign_gates"):
		gates[(n as CampaignGate).target.id] = n
	_expect(gates.size() == 6 and get_tree().get_first_node_in_group("stairs") == null, "the camp has its gates and no exit (%d)" % gates.size())
	var open_here := gates.keys().filter(func(g: StringName) -> bool: return c.is_gate_open(g))
	_expect(open_here == [&"test_grounds"], "only the first gate starts open (%s)" % [open_here])
	if gates.has(&"wychwood_edge"):
		(gates[&"wychwood_edge"] as CampaignGate).use(pc)
		await _frames(5)
		_expect(c.map_id == town, "a locked gate goes nowhere")
	for id: StringName in gates:
		var at := (gates[id] as CampaignGate).global_position
		for other: StringName in gates:
			_expect(id == other or at.distance_to((gates[other] as CampaignGate).global_position) > 100.0, "%s's gate stands clear of %s's" % [id, other])
	_expect((game.get("fog") as FogOfWar).grid.mode == VisionGrid.Mode.OFF, "no fog at home")
	await _use_gate(&"test_grounds", c)
	var fog := game.get("fog") as FogOfWar
	_expect(fog.outdoors and fog.vision_radius > 367.0, "outdoors you see past the edges of the screen (%d)" % int(fog.vision_radius))
	var seen_before := fog.grid.explored_mask().count(1)
	_expect(get_tree().get_nodes_in_group("continuity_pods").is_empty(), "no Pods out in the levels")
	_expect(c.map_id == &"test_grounds" and CampaignState.current == c and RunState.current == c.run, "the first gate leads to the Grounds (%s)" % c.map_id)
	_expect(_player() != null and _player().experience.level == level, "the character travels with its level")
	await _sleepers(_player())
	await _side_place(c)
	await _campaign_quest_holds(c)
	await _take_exit(game.get("director") as RunDirector, c)
	_expect(c.map_id == town, "the Grounds' exit leads back to the camp (%s)" % c.map_id)
	_expect(c.is_gate_open(&"wychwood_edge"), "clearing the Grounds opens the Wychwood gate")
	var known := c.explored_on(CampaignState.map(&"test_grounds")).count(1)
	_expect(known >= seen_before and seen_before > 100, "the map of the Grounds is kept for next time (%d cells)" % known)
	var lit: ContinuityPod = null
	for n in get_tree().get_nodes_in_group("continuity_pods"):
		if (n as ContinuityPod).cell == pod_at:
			lit = n
	_expect(lit != null and lit.active and _player() != null and _player().global_position.distance_to(lit.global_position) < 40.0,
		"back in town, the party starts at the last Pod, lit")
	await _use_gate(&"wychwood_edge", c)
	_expect(c.map_id == &"wychwood_edge", "the new gate leads into Wychwood (%s)" % c.map_id)
	_expect(c.run.depth == CampaignState.map(c.map_id).depth and _player() != null and not _player().finisher_locked(),
		"the run plays at the map's depth, so finishers are off the leash (%d)" % c.run.depth)
	# The first deep map's exit offers a subclass, like the stairs past a season's midpoint.
	pc = _player()
	_expect(pc != null, "the party is in Wychwood")
	if pc:
		if not pc.build.has_class():
			(game.get("director") as RunDirector).pick_class(pc, &"fighter")
		# Promotions wait for their level (SkillGate).
		pc.gain_xp(pc.experience.curve.total_for(SkillGate.PROMOTION_LEVEL) - pc.experience.total, CampaignPace.NO_BAND)
		_close_pickers()
		await _frames(2)
		var wood := get_tree().current_scene
		(game.get("director") as RunDirector)._on_stairs_used(c.run.depth)
		await _frames(5)
		var picker: CardPicker = null
		for n in get_tree().get_nodes_in_group("modal_prompt"):
			if n is CardPicker:
				picker = n
		_expect(picker != null, "leaving Wychwood offers a promotion")
		if picker:
			(game.get("director") as RunDirector).promote(pc, 0)
			picker.queue_free()
			await _wait_scene(wood)
			_expect(c.map_id == town and _player().build.is_promoted(), "and the road goes on once it's signed (%s)" % c.map_id)
			await _use_gate(&"wychwood_edge", c)
	# A death on a gate map sends the party home; the gear waits on the corpse in Wychwood.
	pc = _player()
	if pc:
		var old := get_tree().current_scene
		var index := str(pc.player_index)
		var gear := _gear_of(pc)
		var body_at := await _die(pc)
		await _wait_scene(old)
		_expect(c.map_id == town, "a death in Wychwood wakes the party at the camp (%s)" % c.map_id)
		_expect(str((c.corpses.get(index, {}) as Dictionary).get("map", "")) == "wychwood_edge",
			"the corpse stays in Wychwood for a corpse run")
		await _frames(2)
		var marked: Array = []
		for n in get_tree().get_nodes_in_group("campaign_gates"):
			if (n as CampaignGate).body_text() != "":
				marked.append((n as CampaignGate).target.id)
		_expect(marked == [&"wychwood_edge"], "and only Wychwood's gate says so (%s)" % [marked])
		c = await _body_refound(c, gear, body_at)
	await _campaign_act_two(c)
	await _campaign_act_three(c)
	CampaignState.current = null


## Kills a contestant where they stand and gets them up again. Returns where they fell.
func _die(pc: PlayerCharacter) -> Vector2:
	var fell_at := pc.global_position
	pc.health.invulnerable = false
	pc.health.shielded = false
	pc.health.set_current(0)
	pc.health.died.emit()
	await _frames(2)
	pc.respawn()
	return fell_at


## The names of everything worn and carried, sorted: what a body has to give back.
func _gear_of(pc: PlayerCharacter) -> Array[String]:
	var out: Array[String] = []
	for item: Item in pc.build.equipment.values() + pc.build.bag:
		out.append(item.name)
	out.sort()
	return out


## Whether everything in `gear` is on the contestant (the gown weapon may have come along too).
func _has_gear(pc: PlayerCharacter, gear: Array[String]) -> bool:
	var has := _gear_of(pc)
	for item_name in gear:
		if not has.has(item_name):
			return false
		has.erase(item_name)
	return true


## One body lies on this map, where the contestant fell, with the gear on it, and the map marks it.
func _expect_body(at: Vector2, gear: Array[String], when: String) -> void:
	var pc := _player()
	var body := pc.corpse as PlayerCorpse if is_instance_valid(pc.corpse) else null
	_expect(body != null and body.global_position.distance_to(at) < 1.0, "%s: the body lies where it fell" % when)
	if body:
		var held: Array[String] = []
		for item: Item in (body.held.equipment as Dictionary).values() + (body.held.bag as Array):
			held.append(item.name)
		held.sort()
		_expect(held == gear, "%s: everything is still on it (%s, was %s)" % [when, held, gear])
	var marks := (get_tree().get_first_node_in_group("minimap") as Minimap).player_bodies()
	_expect(marks.size() == 1 and (marks[0].at as Vector2).distance_to(at) < 1.0 and marks[0].label == "YOUR BODY",
		"%s: the map marks it (%s)" % [when, marks])


## After a death in Wychwood sent the party home: the body waits there through another death elsewhere, the walk
## back and a quit; Interact puts the gear on again; and the camp's Retrieval Service can fetch it instead (Matt, 2026-12-31:
## the body wasn't on the map, because arriving on its map threw it away). Returns the campaign as loaded back.
func _body_refound(c: CampaignState, gear: Array[String], fell_at: Vector2) -> CampaignState:
	var index := str(_player().player_index)
	var gold := _player().gold
	# Another death on another map: the first body stays where it is, and no second one is made.
	var old := get_tree().current_scene
	game.call("campaign_travel", &"hollow_hill")
	await _wait_scene(old)
	old = get_tree().current_scene
	await _die(_player())
	await _wait_scene(old)
	_expect(str((c.corpses.get(index, {}) as Dictionary).get("map", "")) == "wychwood_edge" and _player().gold == gold,
		"a second death elsewhere leaves the first body where it is, and costs nothing")
	await _use_gate(&"wychwood_edge", c)
	_expect_body(fell_at, gear, "back through the gate")
	# A quit on the way to it.
	(game.get("director") as RunDirector).write_players()
	c.save("user://scenario_body.json")
	var back := CampaignState.load_from("user://scenario_body.json")
	CampaignState.delete_save("user://scenario_body.json")
	_expect(back != null, "the campaign loads back")
	if back == null:
		return c
	c = back
	CampaignState.current = c
	old = get_tree().current_scene
	get_tree().reload_current_scene()
	await _wait_scene(old)
	_expect_body(fell_at, gear, "after a quit")
	var pc := _player()
	pc.health.invulnerable = true
	pc.global_position = fell_at + Vector2(6, 0)
	_close_pickers()
	get_tree().paused = false
	await _frames(3)
	await _press_key(KEY_E)
	_expect(_has_gear(pc, gear) and pc.corpse == null, "Interact puts it all back on (%s)" % [_gear_of(pc)])
	_expect((get_tree().get_first_node_in_group("minimap") as Minimap).player_bodies().is_empty(), "and the mark leaves the map")
	(game.get("director") as RunDirector).write_players()
	_expect(c.corpses.is_empty(), "and the save")
	# Once more, and this time the camp fetches it.
	gear = _gear_of(pc)
	old = get_tree().current_scene
	await _die(pc)
	await _wait_scene(old)
	pc = _player()
	pc.gold += 500
	gold = pc.gold
	var director := game.get("director") as RunDirector
	var said := director.buy(pc, "retrieval")
	_expect(said == "" and _has_gear(pc, gear) and c.corpses.is_empty() and pc.gold < gold,
		"the camp's Retrieval Service fetches a body from another map (%s)" % said)
	_expect(director.buy(pc, "retrieval") != "", "and has nothing to fetch after that")
	return c


## The Ice House, off the Grounds: in by its door, out again with nothing done, and in once more to finish it. The
## Grounds are as they were left each time, with the party back at the door.
func _side_place(c: CampaignState) -> void:
	StoryDialogue.enabled = false
	var thinned := -1
	for visit in 2:
		_close_pickers()
		for box in get_tree().get_nodes_in_group("story_dialogue"):
			(box as StoryDialogue).close()
		get_tree().paused = false
		var door: SideDoor = null
		for n in get_tree().get_nodes_in_group("campaign_gates"):
			door = n as SideDoor if n is SideDoor else door
		_expect(door != null, "the Ice House has a door on the Grounds")
		if door == null:
			return
		var here := get_tree().current_scene
		if visit == 0:
			thinned = _foes() - 1
			for n in get_tree().get_nodes_in_group("enemies"):
				if (n as EnemyBase).spawn_key != "":
					(c.run.checkpoint.dead as Array).append((n as EnemyBase).spawn_key)
					break
			_player().global_position = door.global_position + Vector2(600, 0)
			door.use(_player())
			await _frames(4)
			_expect(c.map_id == &"test_grounds", "nobody goes in while somebody is still across the park")
		_player().global_position = door.global_position + Vector2(20, 10)
		door.use(_player())
		await _wait_scene(here)
		_expect(c.map_id == &"ice_house" and _player() != null, "the door leads into the Ice House (%s)" % c.map_id)
		_expect(CampaignState.part_label(c.map_id) == "ACT 1  -  OFF THE HOLLOWMERE GROUNDS", "which is off the Grounds, not a part of the act")
		var quest := QuestTracker.of(get_tree())
		var stairs := get_tree().get_first_node_in_group("stairs") as Stairs
		_expect(quest != null and not quest.exit_open() and stairs != null and not stairs.is_held(), "the way out is open whether or not you help")
		if quest == null:
			return
		if visit == 1:
			for s: Dictionary in quest.log.steps:
				quest.complete(str(s.id))
			var mitts := false
			for item: Item in _player().build.equipment.values() + Array(_player().build.bag):
				mitts = mitts or (item != null and item.unique == &"clems_ice_mitts")
			_expect(mitts, "Clem gives you his mitts")
		await _take_exit(game.get("director") as RunDirector, c)
		_expect(c.map_id == &"test_grounds", "and back to the Grounds (%s)" % c.map_id)
		_expect(c.flags.has("cleared:ice_house") == (visit == 1), "it counts as done once its quest is")
		for n in get_tree().get_nodes_in_group("campaign_gates"):
			if n is SideDoor:
				_expect(_player().global_position.distance_to((n as SideDoor).global_position) < 90.0, "at the door you went in by")
		_expect(_foes() == thinned, "with nobody back on their feet (%d of %d)" % [_foes(), thinned])


func _foes() -> int:
	return get_tree().get_nodes_in_group("enemies").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()


## On the Grounds: the exit waits for the quest and for the tickets that come with the place, and a closed ticket pays.
func _campaign_quest_holds(c: CampaignState) -> void:
	var quest := QuestTracker.of(get_tree())
	_expect(quest != null and not quest.exit_open(), "the Grounds' exit waits for the quest")
	if quest == null:
		return
	_expect(CampaignQuests.state(c, "bell_silence") == "active", "walking onto the Grounds raises its tickets")
	await _lamps_and_winch(quest)
	for s: Dictionary in quest.log.steps:
		quest.log.complete(str(s.id))
	_expect(quest.log.main_done() and not quest.exit_open(), "a ticket still open keeps it shut")
	var gold := _player().gold
	var goal: Dictionary = CampaignQuests.def("bell_silence").goal
	for i in int(goal.count):
		for id in CampaignQuests.record_kill(c, c.map_id, StringName(str(goal.kill))):
			EventBus.campaign_quest_turned_in.emit(id, CampaignQuests.reward_of(id))
	await _frames(2)
	_expect(CampaignQuests.state(c, "bell_silence") == "done" and _player().gold > gold, "the last bell closes the ticket and pays")
	_expect(quest.exit_open(), "and then the way on is open")


## The lawn's lamps and the woods gate: the sundial says the order, the clue stays with the step, the map marks every
## lamp alike, and winding the winch lifts the gate.
func _lamps_and_winch(quest: QuestTracker) -> void:
	var was := StoryDialogue.enabled
	StoryDialogue.enabled = false
	# The Gatekeeper's lines and the Casting Call are waiting, and hold the game.
	for box in get_tree().get_nodes_in_group("story_dialogue"):
		(box as StoryDialogue).close()
	if not _player().build.has_class():
		(game.get("director") as RunDirector).pick_class(_player(), &"fighter")
	await _frames(2)
	_close_pickers()
	get_tree().paused = false
	for id: String in ["perrin", "key", "boathouse", "handle"]:
		quest.log.complete(id)
	var lamps: Array[PuzzlePart] = []
	for n in get_tree().get_nodes_in_group("puzzle_parts"):
		lamps.append(n)
	lamps.sort_custom(func(a: PuzzlePart, b: PuzzlePart) -> bool: return a.index < b.index)
	var stone: ClueStone = null
	var winch: QuestTarget = null
	for n in get_tree().get_nodes_in_group("quest_objects"):
		if n is ClueStone:
			stone = n
		elif n is QuestTarget and (n as QuestTarget).step_id == "winch":
			winch = n
	_expect(lamps.size() == 4 and stone != null and winch != null and winch.gate != null, "four lamps, a sundial, and a winch with its gate")
	if lamps.size() != 4 or stone == null or winch == null or winch.gate == null:
		StoryDialogue.enabled = was
		return
	var pc := _player()
	var home := pc.global_position
	_expect(quest.log.known_clue("lamps") == "", "nobody has read the sundial yet")
	pc.global_position = stone.global_position + Vector2(0, 24)
	await _frames(3)
	_expect(quest.log.known_clue("lamps") != "", "walking up to the sundial reads it, and the clue stays with the step")
	_expect(quest.places("lamps").size() == 4, "the map marks all four lamps, not the next one")
	lamps[0].press(pc)
	lamps[1].press(pc)
	_expect(stone.marks_lit() == 2 and quest.places("lamps").size() == 2, "the sundial lights a sign for each lamp done")
	lamps[3].press(pc)
	_expect(stone.marks_lit() == 0, "the wrong lamp puts them all out")
	for lamp in lamps:
		lamp.press(pc)
	_expect(quest.log.is_done("lamps") and stone.marks_lit() == 4 and quest.log.known_clue("lamps") == "", "in the sundial's order they stay lit")
	_expect(winch.use(pc) and not quest.log.is_done("winch") and winch.gate.lift == 0.0, "the winch starts to turn, the gate still down")
	for i in 240:
		if quest.log.is_done("winch"):
			break
		await get_tree().physics_frame
	_expect(quest.log.is_done("winch") and winch.gate.lift == 1.0, "and the gate is up when it's wound (%.2f)" % winch.wound)
	pc.global_position = home
	StoryDialogue.enabled = was


## The hub's shop: a Workshop tab, a refit and an upgrade that cost gold and stick, and a shelf that refills.
func _campaign_workshop(director: RunDirector, pc: PlayerCharacter, c: CampaignState) -> void:
	pc.gold += 5000
	# Straight to the menu: the ticket's thanks may still be on screen, and open_shop waits for it.
	var shop := ShopMenu.new().setup(pc, director)
	game.add_child(shop)
	await _frames(2)
	_expect(ShopMenu.tabs().has("workshop"), "the camp's shop has a Workshop")
	shop.show_tab("workshop")
	await _frames(3)
	var weapon := pc.build.equipped(&"weapon")
	var row := _button_with(shop, "->  +1")
	_expect(row != null, "the Workshop offers a refit")
	var gold := pc.gold
	if row and weapon:
		row.pressed.emit()
		await _frames(3)
		_expect(weapon.refit == 1 and pc.gold < gold, "a refit costs gold and stays on the item")
	gold = pc.gold
	row = _button_with(shop, "Bandolier")
	if row:
		row.pressed.emit()
		await _frames(3)
	_expect(pc.build.belts == 1 and pc.gold < gold, "the Bandolier is bought for good")
	shop.show_tab("gear")
	await _frames(3)
	var stock := director.shop_stock()
	_expect(stock.any(func(i: Item) -> bool: return director.is_showcase(i)), "the shelf has a showcase")
	var count := stock.size()
	var pick: Item = stock[0]
	pc.build.bag.clear()
	_expect(director.buy_gear(pc, pick) == "" and director.shop_stock().size() == count - 1, "buying takes it off the shelf")
	_expect((c.shelf().sold as Array).size() == 1, "and the campaign remembers")
	_expect(director.restock(pc) == "" and director.shop_stock().size() == count, "a paid restock fills the shelf again")
	shop.close()
	await _frames(2)


## A season's Green Room has the workshop, the showcase and paid restocks too, and each show's own service: Gravemark's
## Location Scout draws the floor (but not what's hidden), Velocorp's crate costs double the second time.
func _show_shop(pc: PlayerCharacter, director: RunDirector) -> void:
	var had := pc.gold
	pc.gold = 5000
	var shop := ShopMenu.new().setup(pc, director)
	game.add_child(shop)
	await _frames(2)
	var scout := _button_with(shop, "Location Scout")
	_expect(scout != null and _button_with(shop, "Sponsor Crate") == null, "Gravemark sells a scout, and not Velocorp's crates")
	if scout:
		scout.pressed.emit()
		await _frames(3)
		var grid := director.fog.grid
		var cells := director.map.layout.walkable_cells()
		_expect(pc.gold < 5000 and cells.all(func(c: Vector2i) -> bool: return grid.is_explored(c) != grid.is_sealed(c)),
			"the scout draws the whole floor, except what's hidden")
		var gold := pc.gold
		_expect(director.buy(pc, "scout") != "" and pc.gold == gold, "a second scout has nothing to draw and costs nothing")
	shop.show_tab("workshop")
	await _frames(3)
	var weapon := pc.build.equipped(&"weapon")
	var row := _button_with(shop, "->  +1")
	_expect(row != null, "a season's workshop refits what you wear")
	if weapon:
		_expect(director.refit(pc, weapon) == "" and weapon.refit == 1, "a refit sticks")
		_expect(director.refit(pc, weapon) != "" and weapon.refit == 1, "and floor 1's workshop stops at one")
	shop.show_tab("gear")
	await _frames(3)
	var stock := director.shop_stock()
	_expect(stock.any(func(i: Item) -> bool: return director.is_showcase(i)), "a season's shelf has a showcase")
	var price := director.restock_price(pc)
	_expect(director.restock(pc) == "" and director.shop_stock()[0] != stock[0] and director.restock_price(pc) > price, "a paid restock brings new things, and the next costs more")
	shop.close()
	await _frames(2)
	var org := director.org
	director.org = GameContent.org(&"velocorp")
	var crate := ShopCatalog.find("crate")
	price = director.price(crate, pc)
	var boxes := pc.boxes.size()
	_expect(director.buy(pc, "crate") == "" and pc.boxes.size() == boxes + 1 and director.price(crate, pc) == price * 2, "Velocorp's crate arrives, and the next one costs double")
	pc.take_box(pc.boxes.size() - 1)
	director.org = org
	if weapon:
		weapon.refit = 0
		pc.refresh_build()
	pc.gold = had


func _button_with(root: Node, text: String) -> Button:
	for n in root.find_children("*", "Button", true, false):
		var b := n as Button
		if b.is_queued_for_deletion():
			continue
		if b.text.contains(text):
			return b
		for l in b.find_children("*", "Label", true, false):
			if (l as Label).text.contains(text):
				return b
	return null


## Act 2: the lab's exit opens the road to Lowfield, a hub of its own; its maps come home to it, and so do the dead.
func _campaign_act_two(c: CampaignState) -> void:
	c.clear_map(&"vask_lab")
	c.corpses.clear()
	var old := get_tree().current_scene
	game.call("campaign_travel", CampaignState.HUB)
	await _wait_scene(old)
	await _use_gate(&"lowfield", c)
	_expect(c.map_id == &"lowfield", "the camp's new gate leads to Lowfield (%s)" % c.map_id)
	var gates := {}
	for n in get_tree().get_nodes_in_group("campaign_gates"):
		gates[(n as CampaignGate).target.id] = n
	_expect(gates.size() == 6 and c.is_gate_open(&"thresh_farm") and c.is_gate_open(&"camp") and not c.is_gate_open(&"mill_hill"),
		"the village has its own gates: the farm, the way back, and four to earn")
	var people := get_tree().get_nodes_in_group("story_npcs")
	_expect(people.size() == 3, "Mabel, Nell and Cobb are in; Duchess isn't back yet (%d)" % people.size())
	for n in people:
		(n as StoryNpc).talk()
	await _frames(2)
	_expect(CampaignQuests.state(c, "mole_control") == "active" and CampaignQuests.state(c, "water_sample") == "", "work for the road that's open, none for the ones that aren't")
	await _use_gate(&"thresh_farm", c)
	var director := game.get("director") as RunDirector
	_expect(c.map_id == &"thresh_farm" and get_tree().get_first_node_in_group("stairs") != null, "through to the farm (%s)" % c.map_id)
	await _take_exit(director, c)
	_expect(c.map_id == &"lowfield" and c.is_gate_open(&"mill_hill"), "which leads home to the village and opens Mill Hill (%s)" % c.map_id)
	await _use_gate(&"mill_hill", c)
	_expect(not get_tree().current_scene.find_children("*", "Landmark", true, false).is_empty(), "the windmill stands on Mill Hill")
	var boss: Boss = null
	for n in get_tree().get_nodes_in_group("enemies"):
		if n is Boss:
			boss = n
	_expect(boss != null and boss.definition.id == &"threshing_engine", "with the Threshing Engine behind it")
	var arena := get_tree().current_scene.find_children("*", "BossArena", true, false)
	_expect(not arena.is_empty() and not QuestTracker.of(get_tree()).boss_open(), "behind gates that wait for Pell's mill")
	var pc := _player()
	old = get_tree().current_scene
	pc.health.invulnerable = false
	pc.health.shielded = false
	pc.health.set_current(0)
	pc.health.died.emit()
	await _frames(2)
	pc.respawn()
	await _wait_scene(old)
	_expect(c.map_id == &"lowfield", "a death in Act 2 wakes the party in the village (%s)" % c.map_id)
	c.flags["cleared:floor_31"] = true
	old = get_tree().current_scene
	game.call("campaign_travel", &"lowfield")
	await _wait_scene(old)
	_expect(get_tree().get_nodes_in_group("story_npcs").size() == 4, "Duchess is home")


## Act 3: the station's exit opens the city road; the Old Quarter fills up as people are found, and the boats cast off.
func _campaign_act_three(c: CampaignState) -> void:
	c.clear_map(&"pumping_station")
	var old := get_tree().current_scene
	game.call("campaign_travel", &"lowfield")
	await _wait_scene(old)
	await _use_gate(&"ashgate", c)
	_expect(c.map_id == &"ashgate" and c.is_gate_open(&"canal_quays") and not c.is_gate_open(&"market_ward"), "the city road leads to Lamp Square, and its first street is open (%s)" % c.map_id)
	var people := get_tree().get_nodes_in_group("story_npcs")
	_expect(people.size() == 3, "Wren, Mrs Abara and Pip are there (%d)" % people.size())
	for n in people:
		(n as StoryNpc).talk()
	await _frames(2)
	await _use_gate(&"canal_quays", c)
	_expect(c.map_id == &"canal_quays", "through to the canal (%s)" % c.map_id)
	var quest := QuestTracker.of(get_tree())
	var boats := get_tree().get_nodes_in_group("moored_boats")
	_expect(boats.size() == CampaignState.map(c.map_id).boats.size() and boats.size() > 10, "the boats are waiting (%d)" % boats.size())
	var row := get_tree().get_first_node_in_group("lamp_rows") as LampRow
	var dark := row.dark()
	var by_lamp := (CampaignState.map(c.map_id).unlit_lamps[0]).cell as Vector2i
	var before := LightMap.current.light_at(by_lamp)
	for id in ["quill", "handle", "paddles", "mantles", "lamp1"]:
		quest.complete(id)
	await _frames(2)
	_expect(boats.filter(func(b: Variant) -> bool: return is_instance_valid(b) and (b as MooredBoat).under_way).size() > 2, "the first lamp sends the first of them off")
	await _frames(120)
	_expect(row.dark() < dark and row.dark() > 0, "its stretch of the quay comes on with it, and only that (%d of %d still dark)" % [row.dark(), dark])
	_expect(LightMap.current.light_at(by_lamp) > before, "and it is lighter there")
	c.clear_map(&"canal_quays")
	c.clear_map(&"market_ward")
	old = get_tree().current_scene
	game.call("campaign_travel", &"ashgate")
	await _wait_scene(old)
	_expect(get_tree().get_nodes_in_group("story_npcs").size() == 5, "Nell has come up, and Pip has her dad back (%d)" % get_tree().get_nodes_in_group("story_npcs").size())


func _press_key(code: Key) -> void:
	var press := InputEventKey.new()
	press.keycode = code
	press.physical_keycode = code
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(2)
	var release := press.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(2)


func _close_pickers() -> void:
	for n in get_tree().get_nodes_in_group("modal_prompt"):
		if n is CardPicker:
			n.queue_free()


func _take_exit(director: RunDirector, c: CampaignState) -> void:
	var old := get_tree().current_scene
	director._on_stairs_used(c.run.depth)
	await _wait_scene(old)


## Campaign hub: through the gate to `to_map` (and on to the map's scene).
func _use_gate(to_map: StringName, _c: CampaignState) -> void:
	var old := get_tree().current_scene
	for n in get_tree().get_nodes_in_group("campaign_gates"):
		if (n as CampaignGate).target.id == to_map:
			(n as CampaignGate).use(_player())
	await _wait_scene(old)


## Waits for the scene after `old` to have its director and party.
func _wait_scene(old: Node) -> void:
	var guard := 0
	while guard < 600:
		await _frames(1)
		guard += 1
		var scene := get_tree().current_scene
		if scene != old and scene and scene.get("director") != null and PlayerRegistry.count() > 0:
			game = scene
			break
	await _frames(10)


## Corpse runs (the Dev Tools page turned them on): a death leaves the gear on a corpse, the gown kit and the
## fee; the stairs wait for it; recovering it puts everything back.
func _corpse_run() -> void:
	var pc := _player()
	_expect(DevTools.corpse_runs, "the Dev Tools page turns corpse runs on")
	if pc == null or not DevTools.corpse_runs:
		return
	DevTools.god_mode = false
	await _frames(2)
	var worn := pc.build.equipment.size()
	var cash := pc.gold
	var fell_at := pc.global_position
	pc.health.invulnerable = false
	pc.health.shielded = false
	pc.health.set_current(0)
	pc.health.died.emit()
	await _frames(2)
	_expect(pc.can_respawn(), "a corpse run always lets you get up")
	pc.respawn()
	await _frames(2)
	var corpse := pc.corpse as PlayerCorpse
	_expect(corpse != null and corpse.global_position.distance_to(fell_at) < 1.0, "the corpse lies where the contestant fell")
	_expect(pc.build.equipment.size() == 1 and pc.build.bag.is_empty(), "the contestant wakes in the gown kit")
	_expect(pc.gold == cash - CorpseRules.reprint_fee(cash), "the reprinting fee is paid (%d -> %d)" % [cash, pc.gold])
	pc.health.set_current(0)
	pc.health.died.emit()
	await _frames(2)
	pc.respawn()
	await _frames(2)
	_expect(get_tree().get_nodes_in_group("player_corpses").size() == 1, "a second death makes no second corpse")
	if corpse:
		corpse.recover()
		await _frames(2)
	_expect(pc.corpse == null and pc.build.equipment.size() == worn, "recovering puts the gear back on (%d of %d)" % [pc.build.equipment.size(), worn])
	_expect(get_tree().get_nodes_in_group("player_corpses").is_empty(), "the recovered corpse is gone")


## The current title screen once it's loaded (and isn't the old one, when the title rebuilds itself).
func _wait_title(old_id: int) -> TitleScreen:
	var guard := 0
	while guard < 120:
		var title := get_tree().current_scene as TitleScreen
		if title and title.get_instance_id() != old_id and title.is_node_ready():
			await _frames(2)
			return title
		await _frames(1)
		guard += 1
	_fail("the title screen loads")
	return null


func _find_button(root: Node, text: String) -> Button:
	for node in root.find_children("*", "Button", true, false):
		var b := node as Button
		if b.text.contains(text) and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			return b
	return null


func _press_text(root: Node, text: String) -> void:
	var b := _find_button(root, text)
	_expect(b != null, "a '%s' button" % text)
	if b:
		_presses += 1
		b.pressed.emit()


# --- lot ---

func _lot() -> void:
	var hub := get_tree().get_first_node_in_group("lot_hub") as LotHub
	_expect(hub != null, "--lot builds The Lot")
	if hub == null:
		return
	_expect(game.get("director") == null and RunState.current == null, "The Lot has no run")
	var p := Profile.active
	p.grandfathered = false
	p.residuals = 2000
	p.series["velocorp"] = {"played": 3, "victories": 0, "best_floor": 4}
	_expect(not p.is_available(&"race", &"goblin"), "goblins start locked on a fresh career")
	# Retirees open their class's Guild Hall (in the dungeon) and look for work in The Lot.
	for klass: StringName in [&"fighter", &"hunter", &"pyromancer"]:
		var build := CharacterBuild.new()
		build.set_class(klass)
		build.take(LootRoller.make_basic(GameContent.item_bases().values()[0], 3))
		p.retire({"build": build.to_dict()}, GameContent.org(&"velocorp"), 0, "Test %s" % klass, 7)
	_expect(p.guild_tier(&"fighter") == 2 and p.guild_tier(&"hunter") == 2 and p.facility_tier(&"merch_store") == 0 \
		and p.looking_for_work().size() == 3, "retirees open their Guild Halls and start out looking for work")
	# Unstaffed, Accounts Payable is a temp desk: species and classes only.
	var temp_desk := hub.open_booth("accounts")
	await _frames(3)
	_expect(temp_desk != null and temp_desk.press_row("Signing Bonus") and not p.has_perk(&"signing_bonus"),
		"the temp desk won't sell perks")
	if temp_desk:
		temp_desk.close()
		await _frames(2)
	# Staffing: each Help Wanted sign hires a retiree, which opens the facility at their stars.
	for hire: Array in [["help_accounts", "Hire Test pyromancer"], ["help_merch", "Hire Test hunter"], ["help_craft", "Hire Test fighter"]]:
		var help := hub.open_booth(hire[0])
		await _frames(3)
		_expect(help != null and help.tab == "staff" and help.press_row(hire[1]) and p.retirees_at(LotGuide.VENDORS.keys().filter(
			func(id: StringName) -> bool: return MetaRules.STAFFED.has(id) and String(id).begins_with(hire[0].trim_prefix("help_")))[0]).is_empty(),
			"the %s sign opens the Staff page and asks before hiring for life" % hire[0])
		await _frames(2)
		_expect(help != null and help.press_row(hire[1]), "the %s sign hires a retiree on the second press" % hire[0])
		await _frames(2)
		if help:
			help.close()
			await _frames(2)
	_expect(p.facility_tier(&"merch_store") == 2 and p.facility_tier(&"craft_services") == 2 and p.facility_tier(&"accounts_payable") == 2 \
		and p.looking_for_work().is_empty(), "hired retirees open Accounts Payable, the Merch Store and Craft Services at their stars")
	# The hires walk over to their posts (round the walls) and stay there.
	var walkers: Array = []
	for node in get_tree().get_nodes_in_group("lot_retirees"):
		walkers.append(node)
	_expect(walkers.size() == 3 and walkers.all(func(r: LotRetiree) -> bool: return r.is_commuting() or r.post != &""), "hired retirees set off for their posts")
	var walk_guard := 0
	while walk_guard < 1500 and walkers.any(func(r: LotRetiree) -> bool: return r.is_commuting()):
		await _frames(1)
		walk_guard += 1
	for r: LotRetiree in walkers:
		var k := p.retirees_at(r.post).find(r.data)
		var post_at := hub.map.cell_to_world(LotLayout.staff_cell(r.post, k))
		_expect(r.post != &"" and r.global_position.distance_to(post_at) < 12.0, "%s reached the %s" % [r.data.get("name", "?"), r.post])
	# The Tavern (CAMPAIGN.md C0): closed until a barman is hired, then one dish a season.
	var bar_build := CharacterBuild.new()
	bar_build.set_class(&"fighter")
	p.retire({"build": bar_build.to_dict()}, GameContent.org(&"velocorp"), 0, "Test barman", 6)
	hub._refresh_banner()
	var closed_bar := hub.open_booth("tavern")
	await _frames(3)
	_expect(closed_bar != null and closed_bar.row_texts().size() > 0 and p.facility_tier(&"tavern") == 0,
		"the Tavern without a barman opens its Help Wanted sign")
	if closed_bar:
		closed_bar.close()
		await _frames(2)
	var bar_help := hub.open_booth("help_tavern")
	await _frames(3)
	_expect(bar_help != null and bar_help.press_row("Hire Test barman") and p.facility_tier(&"tavern") == 0, "hiring a barman asks first")
	await _frames(2)
	_expect(bar_help != null and bar_help.press_row("Hire Test barman") and p.facility_tier(&"tavern") == 2, "the Tavern's sign hires a barman")
	if bar_help:
		bar_help.close()
		await _frames(2)
	var bar := hub.open_booth("tavern")
	await _frames(3)
	_expect(bar != null and bar.press_row("Staff Meal") and p.tavern_order == "staff_meal", "the Tavern serves the dish of the season")
	if bar:
		await _frames(2)
		var before_order := p.residuals
		bar.press_row("The House Red")
		await _frames(2)
		_expect(p.tavern_order == "staff_meal" and p.residuals == before_order, "one Tavern dish per season")
		bar.close()
		await _frames(2)
	# The campaign is found, not offered: Dr. Vask's Vat behind the Tavern (Profile.campaign_found).
	_expect(not p.campaign_found, "a new profile hasn't found the Vat")
	# The back room is locked until the barman (hired above) has told you about it and you've brought
	# him every Vat part (VaskParts: one per season that hasn't given one).
	_expect(not p.vat_door_open() and is_instance_valid(hub._back_door), "the STAFF ONLY door starts locked")
	_expect(is_instance_valid(hub._back_mask) and hub.minimap != null and hub.minimap.hidden_rect == LotLayout.BACK_ROOM,
		"the locked STAFF ONLY wing is masked on the deck and the minimap")
	var rumours := hub.rumour_talk()
	await _frames(3)
	_expect(rumours != null and rumours.lines.size() >= 2 and rumours.lines.any(func(l: Dictionary) -> bool: return l.has("retiree")),
		"the barman's rumours play, spoken by the barman's own look")
	if rumours:
		rumours.close()
		await _frames(2)
	var gossip := hub.gossip_talk()
	await _frames(3)
	_expect(gossip != null and gossip.lines.size() >= 2, "the lounge gossip plays")
	if gossip:
		gossip.close()
		await _frames(2)
	for talk in Profile.VAT_TALKS:
		var chat := hub.barman_talk()
		await _frames(3)
		_expect(chat != null and chat.lines.size() == (LotHub.VAT_TALK_LINES[talk] as Array).size(), "the barman's talk %d plays" % (talk + 1))
		_expect(chat != null and not chat.lines.any(func(l: Dictionary) -> bool: return l.speaker == "The System AI"),
			"the System AI stays out of the barman's talk %d" % (talk + 1))
		if chat:
			chat.close()
			await _frames(2)
		if talk < Profile.VAT_TALKS - 1:
			_expect(hub.barman_talk() == null, "the next talk waits for a Vat part")
			_expect(p.find_part(&"scenario", 1) == talk and p.find_part(&"scenario", 1) == -1, "a season gives one Vat part, once")
			p.part_airings.erase(Profile.airing_key(&"scenario", 1))
	await _frames(2)
	_expect(p.vat_door_open() and not is_instance_valid(hub._back_door), "the barman's last talk unlocks the back door")
	_expect(hub.minimap.hidden_rect.size == Vector2i.ZERO, "the wing shows on the minimap once the door is open")
	_expect(hub.open_booth("vat") == null and p.campaign_found, "finding the Vat opens the campaign")
	await _frames(3)
	var vat_talk := get_tree().get_first_node_in_group("story_dialogue") as StoryDialogue
	_expect(vat_talk != null and vat_talk.lines.size() == LotHub.VAT_LINES.size()
		and vat_talk.lines.all(func(l: Dictionary) -> bool: return l.speaker == "Dr. Vask"),
		"Dr. Vask's recording explains the Continuity Engine")
	if vat_talk:
		vat_talk.close()
		await _frames(3)
	var vat := get_tree().get_first_node_in_group("fullscreen_menu") as LotMenu
	_expect(vat != null and Array(vat.row_texts()).any(func(t: String) -> bool: return t.begins_with("Grow a new contestant")),
		"after the explanation the Vat offers a new campaign contestant")
	if vat:
		vat.close()
		await _frames(2)
	_expect(hub.open_booth("training") == null, "The Lot has no Training Guild booth any more")
	_expect(p.next_step() != "", "The Lot suggests a next step")
	for booth: String in ["tour", "accounts", "fame", "merch", "craft", "prop", "network", "stage"]:
		var menu := hub.open_booth(booth)
		await _frames(3)
		_expect(menu != null and menu.row_texts().size() > 0, "the %s booth lists rows" % booth)
		if menu == null:
			continue
		if booth in ["accounts", "merch", "craft"]:
			# Every page of the window lists something, and the shoulder buttons / Q and E turn them.
			var first := menu.tab
			for i in menu.tabs.size():
				_expect(menu.row_texts().size() > 0, "%s: the %s page lists rows" % [booth, menu.tab])
				_pad_press(JOY_BUTTON_RIGHT_SHOULDER)
				await _frames(2)
			_expect(menu.tab == first, "%s: RB turns through every page and back" % booth)
		match booth:
			"tour":
				_expect(menu.press_row("Craft Services") and hub.beacon.target == hub.booths[&"craft_services"],
					"the Studio Tour's directory points the arrow at the vendor you pick")
				hub._waypoint = &""
				hub._refresh_banner()
			"accounts":
				_expect(menu.press_row("Species: Goblin") and p.is_available(&"race", &"goblin"), "Accounts Payable sells the goblin unlock")
				await _frames(2)
				menu.press_row("Signing Bonus")
				await _frames(2)
				_expect(p.has_perk(&"signing_bonus"), "Accounts Payable sells the signing bonus")
				_expect(p.available_classes().size() == 1, "a fresh career only casts Fighters")
				menu.press_row("Class: Hunter")
				await _frames(2)
				_expect(p.is_available(&"class", &"hunter"), "Accounts Payable sells the Hunter")
			"craft":
				menu.press_row("Healing Potion")
				await _frames(2)
				_expect(int(p.loadout.get("potion", 0)) == 1, "Craft Services sells starting potions")
			"merch":
				menu.press_row("Replica")
				await _frames(2)
				_expect(not p.preorder.is_empty(), "the Merch Store takes a pre-order")
			"network":
				menu.press_row("Open")
				await _frames(2)
				_expect(not p.has_key(MetaRules.NETWORK_OPENED), "the Network Door stays shut without every key")
			"stage":
				# Left / right cycle the Species row (goblins were bought above, so there are two).
				var row := Array(menu.row_texts()).find_custom(func(t: String) -> bool: return t.begins_with("Species"))
				var before := RunState.chosen_race
				_expect(row >= 0 and menu.step_row(row, 1), "the Stage Door's Species row steps right")
				await _frames(2)
				_expect(RunState.chosen_race != before, "stepping the Species row changes the species")
				menu.step_row(row, -1)
				await _frames(2)
				_expect(RunState.chosen_race == before, "stepping back left restores it")
				var body_row := Array(menu.row_texts()).find_custom(func(t: String) -> bool: return t.begins_with("Body"))
				var body_before := RunState.chosen_body
				_expect(body_row >= 0 and menu.step_row(body_row, 1), "the Stage Door's Body row steps")
				await _frames(2)
				_expect(RunState.chosen_body != body_before, "stepping the Body row changes the body type")
				menu.step_row(body_row, -1)
				await _frames(2)
				# Season and Rerun are separate rows: with a win on the show, Rerun steps on its own.
				var series_before: Dictionary = p.series.duplicate(true)
				p.series[String(RunState.chosen_org)] = {"played": 2, "victories": 2, "best_floor": 5}
				var was := TitleScreen.chosen_airing(RunState.chosen_org)
				var rerun_row := Array(menu.row_texts()).find_custom(func(t: String) -> bool: return t.begins_with("Rerun"))
				_expect(rerun_row >= 0 and menu.step_row(rerun_row, 1), "the Stage Door's Rerun row steps")
				await _frames(2)
				var now := TitleScreen.chosen_airing(RunState.chosen_org)
				_expect(now[0] == was[0] and now[1] != was[1], "the Rerun row changes only the rerun (%s -> %s)" % [was, now])
				var season_row := Array(menu.row_texts()).find_custom(func(t: String) -> bool: return t.begins_with("Season"))
				_expect(season_row >= 0, "the Stage Door has a Season row")
				menu.step_row(season_row, 1)
				await _frames(2)
				_expect(TitleScreen.chosen_airing(RunState.chosen_org)[1] == now[1], "the Season row leaves the rerun alone")
				p.series = series_before
				RunState.chosen_season = -1
				RunState.chosen_rerun = -1
		if booth != "stage":
			menu.close()
			await _frames(2)
	var stage := get_tree().get_first_node_in_group("fullscreen_menu") as LotMenu
	var spent := 2000 - p.residuals
	_expect(stage != null and stage.press_row("Start the season"), "the Stage Door starts a season")
	game = null
	var guard := 0
	while guard < 600:
		await _frames(1)
		guard += 1
		var scene := get_tree().current_scene
		if scene and scene.get("director") != null and PlayerRegistry.count() > 0:
			game = scene
			break
	_expect(game != null, "the season loads from The Lot")
	if game == null:
		return
	await _frames(20)
	var pc := _player()
	_expect(pc.gold >= MetaRules.SIGNING_BONUS_GOLD, "the signing bonus is paid")
	# A Guild Hall (normally generated from the Casting Call floor on): the Hunter retiree opened the
	# Hunters' hall at tier 2, so a Hunter can buy two ranks this floor and no more.
	var rect := Rect2i((game.get("map") as ArenaMap).world_to_cell(pc.global_position) - Vector2i(2, 2), Vector2i(5, 5))
	var hall := GuildHall.new()
	hall.setup(rect, game.get("map") as ArenaMap)
	(game.get("world") as Node).add_child(hall)
	var coach := GuildCoach.new().setup_coach(pc.global_position)
	(game.get("world") as Node).add_child(coach)
	hall.coach = coach
	_expect(GreenRoom.is_safe(get_tree(), pc.global_position), "a Guild Hall is a safe room")
	pc.build.set_class(&"hunter")
	pc.build.learn(&"volley")
	pc.refresh_build()
	pc.gold = 1000
	var guild_menu: LotMenu = hall.open_for(pc)
	await _frames(3)
	_expect(guild_menu.row_texts().size() >= 2, "the Hunters' coach lists skills to rank up")
	var volley := pc.build.rank(&"volley")
	_expect(guild_menu.press_row("Volley"), "the coach sells a rank of Volley")
	await _frames(2)
	_expect(pc.build.rank(&"volley") == volley + 1 and pc.gold == 1000 - MetaRules.guild_rank_cost(volley), "a rank costs gold")
	guild_menu.press_row("Volley")
	await _frames(2)
	var spent_gold := pc.gold
	guild_menu.press_row("Volley")
	await _frames(2)
	_expect(hall.bought(pc) == 2 and pc.gold == spent_gold, "tier 2 caps it at two ranks a floor")
	guild_menu.close()
	await _frames(2)
	hall.queue_free()
	coach.queue_free()
	_expect(pc.build.bag.size() + pc.build.equipment.size() >= 2, "the pre-order arrives")
	_expect(p.preorder.is_empty() and p.loadout.is_empty(), "the pre-order and kit are used up")
	var before := p.residuals
	var director := game.get("director") as RunDirector
	# Co-op retirement (M7): a second contestant on pad 1 signs their own paperwork after player 1.
	var mate := game.call("spawn_player", PlayerInput.Source.GAMEPAD, 1) as PlayerCharacter
	await _frames(2)
	director.end_run(true)
	await _frames(5)
	_expect(p.residuals > before and p.seasons == 1, "a won season pays Residuals (spent %d, now %d)" % [spent, p.residuals])
	_expect(p.has_key(&"velocorp_lanyard"), "winning Velocorp grants the lanyard")
	var summary: RunSummary = null
	for child in game.get_children():
		if child is RunSummary:
			summary = child
	_expect(summary != null and summary.can_retire(), "the summary offers Retire after a win")
	if summary == null:
		return
	_expect(summary.retiree_name_text() != "", "a win opens the retirement paperwork by itself")
	# Steam Deck playtest: on a pad the paperwork focuses SIGN (a focused name field opened the Deck's
	# on-screen keyboard and the pad could no longer sign), and A / X still work.
	var was_pad := Keybinds.last_input_pad
	Keybinds.last_input_pad = true
	summary.start_retire()
	var wait := 0
	while summary._age < 0.7 and wait < 600:
		await _frames(1)
		wait += 1
	var focus := get_viewport().gui_get_focus_owner()
	_expect(focus is Button and not summary._name_field.is_editing(), "on a pad the paperwork focuses SIGN, not the name field")
	var suggested: String = summary.retiree_name_text()
	_pad_press(JOY_BUTTON_X)
	await _frames(2)
	var rolled: String = summary.retiree_name_text()
	_expect(rolled != suggested, "pad X rolls a new stage name")
	summary._roll_button.grab_focus()
	_pad_press(JOY_BUTTON_A)
	await _frames(2)
	_expect(summary.retired.is_empty() and summary.retiree_name_text() != rolled,
		"pad A on ROLL NAME rolls a name instead of signing")
	rolled = summary.retiree_name_text()
	summary._sign_button.grab_focus()
	_pad_press(JOY_BUTTON_A)
	await _frames(2)
	var retiree: Dictionary = summary.retired
	Keybinds.last_input_pad = was_pad
	_expect(not retiree.is_empty() and p.retirees.size() == 5, "Retire adds an NPC")
	_expect(rolled != "", "the naming dialog suggests a stage name")
	_expect(mate != null and summary.can_retire() and summary.signing() == 1, "then player 2's paperwork opens")
	Keybinds.last_input_pad = true
	await _frames(2)
	_pad_press(JOY_BUTTON_A, 0)
	await _frames(2)
	_expect(p.retirees.size() == 5, "player 1's pad can't sign for player 2")
	_pad_press(JOY_BUTTON_A, 1)
	await _frames(2)
	Keybinds.last_input_pad = was_pad
	_expect(p.retirees.size() == 6 and summary.retired_all.size() == 2, "player 2 signs on their own pad: both retire")
	_expect(not summary.can_retire(), "a contestant retires once")
	game.go_to_lot()
	hub = null
	guard = 0
	while guard < 600 and hub == null:
		await _frames(1)
		guard += 1
		hub = get_tree().get_first_node_in_group("lot_hub") as LotHub
	_expect(hub != null, "the summary goes back to The Lot")
	await _frames(10)
	_expect(get_tree().get_nodes_in_group("lot_retirees").size() == 6, "every retiree stands in The Lot")
	_expect(get_tree().get_nodes_in_group("lot_kiosks").size() >= 10, "the buildings are up (tour, stage, accounts, fame, two facilities and their Help Wanted signs, the prop plot, the Network Door)")
	_expect(get_tree().get_nodes_in_group("lot_props").size() >= 20, "the deck is furnished")
	_expect(get_tree().get_nodes_in_group("lot_signposts").size() == LotLayout.DISTRICTS.size() + 1, "every district has a signpost (and the back room its STAFF ONLY sign)")
	for vendor in LotGuide.DIRECTORY:
		var kiosk := hub.booths.get(vendor) as LotKiosk
		_expect(kiosk != null and kiosk.sign != null and kiosk.sign.purpose != "", "the %s says what it's for" % vendor)
	var lot_map := get_tree().get_first_node_in_group("minimap") as Minimap
	_expect(lot_map != null and lot_map.markers.size() >= LotGuide.DIRECTORY.size() + 1, "The Lot's minimap marks every building")


# --- helpers ---

func _player() -> PlayerCharacter:
	return PlayerRegistry.get_players()[0] as PlayerCharacter if PlayerRegistry.count() > 0 else null


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fail(what)


func _fail(what: String) -> void:
	_failures.append(what)
	push_error("[scenario] %s: FAILED %s" % [scenario, what])


## A real gamepad button press and release through the viewport (GUI focus sees it like a pad would).
func _pad_press(button: JoyButton, device: int = 0) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.device = device
		ev.button_index = button
		ev.pressed = down
		get_viewport().push_input(ev)
