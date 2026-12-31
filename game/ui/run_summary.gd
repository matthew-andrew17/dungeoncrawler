class_name RunSummary
extends CanvasLayer
## End-of-run screen. The notice and the stats are the System AI's (it administers the game); the
## stamp is the show-runners' (the season's org: "CANCELLED" on death, "RENEWED" on victory), the
## first small show-runner component (GAME_DESIGN §6 "Voices"). M5: the Residuals the season paid,
## Fame and any new key. A win retires every contestant (bots only when nobody else played) into an
## NPC for The Lot automatically; each one only picks a stage name, one after another, on their own
## controls (M7 co-op retirement).
## Enter / A: The Lot. Esc / B: title screen. After a death R / Y (or the RESTART RUN button) starts a
## new season on the same show straight away (Steam Deck playtest). After a win the RETIRE TO THE LOT button opens a
## naming dialog: type a stage name, Enter signs it, Tab moves between the buttons, Esc cancels.

const WIDTH := 380.0
const SYSTEM_COLOR := Color(0.85, 0.9, 1.0)
const SHOWRUNNER_COLOR := Color(1.0, 0.55, 0.85)

var run: RunState
var org: OrgDefinition
var victory := false
var cause := ""
var level := 1
## Profile.record_season's result ({} when nothing was booked).
var payout: Dictionary = {}
var _age := 0.0
var _retire_label: Label
var _hint: Label
## "": offer -> "naming" (the dialog is open) -> "done".
var _retire_state := ""
var _name_seed := 0
## The last contestant signed, and everyone signed this season.
var retired: Dictionary = {}
var retired_all: Array[Dictionary] = []
## run.players indices still to sign, in order (the first is on the paperwork now).
var _queue: Array[int] = []
## The naming dialog and its stage-name field (built in _ready; freed in _exit_tree).
var _name_dialog: PanelContainer
var _quote: PanelContainer
var _farewell: Label
var _name_field: LineEdit
var _sign_button: Button
var _roll_button: Button
var _dialog_head: Label
var _dialog_body: Label


func setup(p_run: RunState, p_org: OrgDefinition, p_victory: bool, p_cause: String, p_level: int, p_payout: Dictionary = {}) -> RunSummary:
	run = p_run
	org = p_org
	victory = p_victory
	cause = p_cause
	level = p_level
	payout = p_payout
	_name_seed = p_run.run_seed if p_run else 0
	return self


func can_retire() -> bool:
	return victory and Profile.active != null and _retire_state != "done" and run != null and not run.players.is_empty()


## Who retires: every contestant a person played (records with a build), else player 1 (automated runs).
static func retiring(p_run: RunState) -> Array[int]:
	var out: Array[int] = []
	for i in p_run.players.size():
		var record: Dictionary = p_run.players[i]
		if int(record.get("source", -1)) != PlayerInput.Source.BOT and not (record.get("build", {}) as Dictionary).is_empty():
			out.append(i)
	if out.is_empty() and not p_run.players.is_empty():
		out.append(0)
	return out


## The run.players index on the paperwork now (0 before it opens).
func signing() -> int:
	return _queue[0] if not _queue.is_empty() else 0


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_prompt")
	add_to_group("run_summary")
	# A level-up or attribute picker left open (they slow time rather than pause) would show through.
	for picker in get_tree().get_nodes_in_group("card_pickers"):
		(picker as CardPicker).close()
	get_tree().paused = true
	# Broadcast Moments: the show-runners own this screen (CANCELLED / RENEWED chyron, ticker), the System AI
	# still writes the notice, the stats and the sign-off.
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.04, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	page.position = Vector2(14, 10)
	page.custom_minimum_size.x = 612
	root.add_child(page)

	var top := HBoxContainer.new()
	page.add_child(top)
	top.add_child(Broadcast.live_bug("SEASON FINALE" if victory else "FINAL EPISODE"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	top.add_child(Broadcast.label(org.display_name.to_upper(), 14, Color(1, 1, 1, 0.45), &"head"))

	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	page.add_child(gap)
	var chyron := Broadcast.chyron("RENEWED" if victory else "CANCELLED",
		"NOTICE OF UNEXPECTED SURVIVAL" if victory else "NOTICE OF CONTESTANT TERMINATION",
		Broadcast.GREEN if victory else Broadcast.RED, _headline(34))
	page.add_child(chyron)
	page.add_child(Broadcast.wrapped(_notice(), 9, Color(0.86, 0.9, 1.0), 600))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	page.add_child(body)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	body.add_child(grid)
	var book := ProgressTracker.run_book
	var rows := [
		["Floors cleared", "%d / %d" % [int(run.stats.floors), run.season_floors]], ["Level", str(level)],
		["Kills", str(run.stats.kills)], ["Gold collected", str(run.stats.gold)],
		["Damage taken", str(run.stats.damage_taken)], ["Bailouts used", str(run.stats.bailouts_used)],
		["Potions drunk", str(run.stats.potions_used)], ["Achievements", str(book.unlocked.size())],
		["Finishers", str(run.stats.get("finishers", 0))], ["Loot boxes opened", str(run.stats.get("boxes_opened", 0))],
	]
	for row: Array in rows:
		grid.add_child(Broadcast.tile(row[1], row[0], Broadcast.ORANGE, 62, _headline(22)))

	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 6)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(side)
	var quote := PanelContainer.new()
	_quote = quote
	var qs := Broadcast.box(Color(Broadcast.RED, 0.2) if not victory else Color(Broadcast.GREEN, 0.18), Vector4(8, 4, 8, 6))
	qs.border_color = SHOWRUNNER_COLOR
	qs.border_width_left = 3
	quote.add_theme_stylebox_override("panel", qs)
	side.add_child(quote)
	var qbox := VBoxContainer.new()
	qbox.add_theme_constant_override("separation", 1)
	quote.add_child(qbox)
	qbox.add_child(Broadcast.label(org.showrunner_name.to_upper(), 12, SHOWRUNNER_COLOR, &"head"))
	qbox.add_child(Broadcast.wrapped("\"%s\"" % (org.renewed_line if victory else org.cancelled_line), 8, Color.WHITE, 262))
	_farewell = Broadcast.wrapped(_sign_off(), 7, SYSTEM_COLOR, 278)
	side.add_child(_farewell)
	_retire_label = Broadcast.wrapped("", 8, Color(1.0, 0.9, 0.6), 278)
	side.add_child(_retire_label)
	if not victory:
		side.add_child(_death_buttons())

	_hint = Broadcast.label("", 9, Broadcast.ORANGE, &"bold", HORIZONTAL_ALIGNMENT_RIGHT)
	root.add_child(_hint)
	var payout_text := _payout_text().trim_prefix("RESIDUALS: ").replace("\n", "   ★   ") if not payout.is_empty() else "No residuals booked. Automated contestants are paid in exposure."
	var bar := Broadcast.ticker("RESIDUALS", payout_text, Broadcast.ORANGE)
	root.add_child(bar)
	Broadcast.lay_ticker(bar, _hint)
	_build_name_dialog()
	_refresh_retire()
	# Steam Deck playtest: winners retire automatically; the only choice is the stage name.
	if can_retire():
		start_retire()

	# The chyron lands like a stamp.
	chyron.modulate.a = 0.0
	var tween := chyron.create_tween()
	tween.tween_interval(0.3)
	tween.tween_property(chyron, "modulate:a", 1.0, 0.08)


## Death: clickable ways out (mouse, touchscreen). Not focusable: A / B / Y are read in _input.
func _death_buttons() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var pad := Keybinds.pad_prompts()
	for b: Array in [["restart", "[%s] RESTART RUN" % ("Y" if pad else "R"), Color(0.5, 1.0, 0.6)],
			["lot", "[%s] THE LOT" % ("A" if pad else "Enter"), Color(1.0, 0.85, 0.5)],
			["cancel", "[%s] TITLE" % ("B" if pad else "Esc"), Color(0.75, 0.8, 0.9)]]:
		var button := _dialog_button(row, b[1], b[2])
		button.custom_minimum_size.x = 0
		button.focus_mode = Control.FOCUS_NONE
		button.name = "Action_" + b[0]
		button.pressed.connect(_act.bind(b[0]))
	return row


## Headlines and the big numbers are large at any text size: they stay as they are, and leave the room to the text.
static func _headline(size: int) -> int:
	return roundi(size / maxf(1.0, Settings.text_scale()))


func _notice() -> String:
	var time := StrikeClock.format(run.elapsed)
	if victory:
		return "Contestant completed all %d floors in %s. This was not in the projections. An audit has been scheduled, and so, regrettably, has your next season." % [run.season_floors, time]
	var by := cause if cause != "" else "causes best described as 'you'"
	return "Contestant terminated on floor %d of %d by %s after %s. Remains have been recycled into floor tiles. Sponsor Bailouts: exhausted." % [run.depth, run.season_floors, by, time]


func _payout_text() -> String:
	var p := Profile.active
	var text := "RESIDUALS: R%d paid (x%.2f %s rate). Balance R%d." % [int(payout.residuals), org.residuals_mult,
		org.display_name.get_slice(" ", 0), p.residuals if p else 0]
	var before := int(payout.get("fame_before", 0))
	var after := int(payout.get("fame_after", 0))
	text += "  Fame %d%s: %s." % [after, " (+%d)" % (after - before) if after > before else "", MetaRules.fame_title(after)]
	if str(payout.get("key_name", "")) != "":
		text += "\nNEW KEY: %s. The Network Door in The Lot has noticed." % payout.key_name
	for def: UnlockDefinition in payout.get("earned", []):
		text += "\nEARNED: %s. Nobody sold it to you, which annoys Accounts Payable." % def.display_name
	return text


func _hint_text() -> String:
	match _retire_state:
		"naming":
			if Keybinds.pad_prompts():
				return "[A] Sign   [X] Roll a name   [B] Suggested name"
			return "[Enter] Sign   [Esc] Suggested name"
	if not victory:
		return ""  # the death buttons carry their own prompts
	if Keybinds.pad_prompts():
		return "[A] The Lot     [B] Title screen"
	return "[Enter] The Lot     [Esc] Title screen"


func _stage_name() -> String:
	var build: Dictionary = run.player(signing()).get("build", {})
	return MetaRules.retiree_name(StringName(str(build.get("race", GameContent.DEFAULT_RACE))), _name_seed)


## The retire panel's side text, refreshed per state.
func _refresh_retire() -> void:
	if _retire_label == null:
		return
	_hint.text = _hint_text()
	match _retire_state:
		"":
			_retire_label.text = ""
		"done":
			var names: Array[String] = []
			for r in retired_all:
				names.append(str(r.get("name", "?")))
			if names.size() > 1:
				_retire_label.text = "%s have retired to The Lot. Hire them at the Help Wanted signs in The Lot to open facilities. Their residuals are a rounding error; yours just went up." % (", ".join(names.slice(0, -1)) + " and " + names[-1])
			else:
				_retire_label.text = "%s has retired to The Lot. Hire them at a Help Wanted sign in The Lot to open a facility. Their residuals are a rounding error; yours just went up." % retired.get("name", "?")
		_:
			_retire_label.text = ""
	_retire_label.visible = _retire_label.text != ""
	# With larger text there isn't room for the show-runner's goodbye and the paperwork too, and the paperwork has the
	# buttons on it (at 150% they were below the edge of the screen).
	var crowded := Settings.text_scale() > 1.0 and _retire_state != ""
	_quote.visible = not crowded
	_farewell.visible = Settings.text_scale() <= 1.0 or (victory and _retire_state != "naming")
	if _name_dialog:
		_name_dialog.visible = _retire_state == "naming"
		if _retire_state == "naming":
			_focus_name()


## The naming dialog: what a retiree is, a stage-name field and its buttons. Built once; hidden
## between states.
func _build_name_dialog() -> void:
	_name_dialog = PanelContainer.new()
	var style := Broadcast.box(Color(0.02, 0.03, 0.09, 0.97), Vector4(8, 6, 8, 8))
	style.border_color = Color(1.0, 0.8, 0.2)
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_width_left = 1
	style.border_width_right = 1
	_name_dialog.add_theme_stylebox_override("panel", style)
	_name_dialog.custom_minimum_size = Vector2(278, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	_name_dialog.add_child(box)
	_dialog_head = Broadcast.label("RETIREMENT PAPERWORK", 9, Color(1.0, 0.8, 0.2), &"head")
	box.add_child(_dialog_head)
	_dialog_body = Broadcast.wrapped("", 7, Color(0.85, 0.9, 1.0), 262)
	box.add_child(_dialog_body)
	_name_field = LineEdit.new()
	_name_field.max_length = MetaRules.NAME_MAX
	_name_field.placeholder_text = "Stage name"
	_name_field.add_theme_font_size_override("font_size", UiUtil.font_size(8))
	_name_field.text_submitted.connect(func(_t: String) -> void: confirm_retire())
	box.add_child(_name_field)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	box.add_child(row)
	_roll_button = _dialog_button(row, "ROLL NAME", Color(0.7, 0.75, 0.85))
	_roll_button.pressed.connect(reroll_name)
	_sign_button = _dialog_button(row, "SIGN", Color(0.5, 1.0, 0.6))
	_sign_button.pressed.connect(func() -> void: confirm_retire())
	_retire_label.get_parent().add_child(_name_dialog)


## The paperwork's heading and terms for the contestant signing now.
func _fill_dialog() -> void:
	if _dialog_body == null:
		return
	var who := signing()
	_dialog_head.text = "RETIREMENT PAPERWORK" if retiring(run).size() <= 1 else "RETIREMENT PAPERWORK: P%d" % (who + 1)
	var build := CharacterBuild.from_dict(run.player(who).get("build", {}))
	var stars := MetaRules.retirement_stars(org, int(run.stats.bailouts_used), build.is_promoted())
	var hall := build.base_def().guild_name if build.base_def() else ""
	_dialog_body.text = "Survivors retire. It is in the contract, clause 9. %d star%s, looking for work in The Lot%s. Sign with a stage name." % [
		stars, "" if stars == 1 else "s", " coaching at the %s" % hall if hall != "" and not hall.begins_with("The ") else (" at %s" % hall if hall != "" else "")]


func _dialog_button(row: HBoxContainer, text: String, color: Color) -> Button:
	var b := Button.new()
	row.add_child(b)
	b.text = text
	b.add_theme_font_size_override("font_size", UiUtil.font_size(7))
	b.add_theme_color_override("font_color", color)
	b.custom_minimum_size = Vector2(84, 0)
	return b


## The stage-name field's text (tests and the scenario read it).
func retiree_name_text() -> String:
	return _name_field.text if _name_field != null else ""


func start_retire() -> void:
	if not can_retire():
		return
	_retire_state = "naming"
	if _queue.is_empty():
		_queue = retiring(run)
	_open_paperwork()


## Fresh paperwork for the contestant at the front of the queue.
func _open_paperwork() -> void:
	_name_seed = 0
	if _name_field != null:
		_name_field.text = _stage_name()
	_fill_dialog()
	_refresh_retire()
	_focus_name()


## Keyboard: the name field, ready to type over. Pad: the SIGN button. A focused field enters
## editing and opens the Steam Deck's on-screen keyboard, which took the pad and left the paperwork
## unsignable (Steam Deck playtest); the field is still there to pick with the d-pad.
func _focus_name() -> void:
	if _name_field == null:
		return
	var pad := Keybinds.pad_prompts() or int(run.player(signing()).get("source", -1)) == PlayerInput.Source.GAMEPAD
	_name_field.virtual_keyboard_enabled = not pad
	if pad and _sign_button != null:
		UiUtil.focus_later(_sign_button)
	else:
		UiUtil.focus_later(_name_field)
		_name_field.select_all.call_deferred()


func reroll_name() -> void:
	_name_seed += 1
	if _name_field != null:
		_name_field.text = _stage_name()


## Esc / B while naming: back to the suggested name (there is no opting out).
func _reset_name() -> void:
	if _name_field != null:
		_name_field.text = _stage_name()
		_focus_name()


func confirm_retire() -> Dictionary:
	if _retire_state != "naming":
		return {}
	var name := _name_field.text.strip_edges() if _name_field != null else ""
	if name == "":
		name = _stage_name()
	var who := signing()
	var record := run.player(who)
	retired = Profile.active.retire(record, org, int(run.stats.bailouts_used), name, int(record.get("level", level)))
	retired_all.append(retired)
	Profile.active.save()
	if not _queue.is_empty():
		_queue.pop_front()
	if _queue.is_empty():
		_retire_state = "done"
		_refresh_retire()
	else:
		_open_paperwork()  # the next contestant's turn
	return retired


func _sign_off() -> String:
	# The System AI's arc: the first season to end at a new stage gets one addendum (SystemArc).
	var arc := str(payout.get("arc_line", ""))
	return _plain_sign_off() + ("\n" + arc if arc != "" else "")


func _plain_sign_off() -> String:
	if victory:
		return "Your gold, levels and potions do not carry over. Nothing does. That's the format."
	return "Your gold, levels and potions have been confiscated. Retirement is for survivors (clause 9); the deceased are not eligible for The Lot. Please collect your dignity at the exit; it wasn't found."


func _exit_tree() -> void:
	# Headless exit tears the render dummy down before the TextServer, and text RIDs still alive
	# at exit log as leaks (checked_run.gd ignores those lines; they are shutdown noise, not a game
	# bug). Free the dialog now so a real session doesn't keep it either.
	# Leaving without signing still retires the winner, under the name in the field.
	var guard := 8
	while _retire_state == "naming" and Profile.active != null and guard > 0:
		confirm_retire()
		guard -= 1
	_name_field = null
	if _name_dialog != null:
		_name_dialog.free()
		_name_dialog = null


func _process(delta: float) -> void:
	_age += delta


## Pad buttons are read before the GUI: the focused stage-name LineEdit takes A (ui_accept) to start
## editing, so on a pad the paperwork could never be signed (Steam Deck playtest).
func _input(event: InputEvent) -> void:
	# Co-op (M7): each contestant signs their own paperwork on their own controls.
	if _retire_state == "naming" and _swallow_foreign(event):
		return
	var pad := event as InputEventJoypadButton
	if pad == null or not pad.pressed:
		return
	var action := ""
	match pad.button_index:
		JOY_BUTTON_A, JOY_BUTTON_START: action = "lot"
		JOY_BUTTON_B: action = "cancel"
		JOY_BUTTON_X: action = "roll"
		JOY_BUTTON_Y: action = "restart"
	if action == "":
		return
	get_viewport().set_input_as_handled()
	if _age >= 0.6:
		_act(action)


## True (and handled) when a key or pad event isn't from the contestant signing now.
func _swallow_foreign(event: InputEvent) -> bool:
	var who := signing()
	var others: Array[int] = []
	for i in run.players.size():
		var r: Dictionary = run.players[i]
		if i != who and int(r.get("source", -1)) == PlayerInput.Source.GAMEPAD:
			others.append(int(r.get("device", 0)))
	var record := run.player(who)
	return MenuOwner.swallow_foreign(self, int(record.get("source", PlayerInput.Source.ANY)), int(record.get("device", 0)), event, others)


func _unhandled_input(event: InputEvent) -> void:
	if _age < 0.6:
		return
	var key := event as InputEventKey
	var action := ""
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: action = "lot"
			KEY_ESCAPE: action = "cancel"
			KEY_R: action = "restart"
	if action == "":
		return
	get_viewport().set_input_as_handled()
	_act(action)


## A / Enter while naming acts on the focused control: _input takes pad A before the GUI, so the
## buttons' own presses never fire on a pad.
func _accept_naming() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and focus == _roll_button:
		reroll_name()
	elif focus != null and focus == _name_field and not _name_field.is_editing():
		_name_field.virtual_keyboard_enabled = true
		_name_field.edit()
	else:
		confirm_retire()


## One summary action ("lot", "cancel", "roll", "restart") from a key, a pad button or a button.
func _act(action: String) -> void:
	if _retire_state == "naming":
		match action:
			"lot": _accept_naming()
			"cancel": _reset_name()
			"roll": reroll_name()
		return
	if action == "roll" or (action == "restart" and victory):
		return
	var scene := get_tree().current_scene
	if action == "restart":
		# Same show, a fresh seed; the dead season is already booked and its save deleted.
		if run and run.org_id != &"":
			RunState.chosen_org = run.org_id
		if scene.has_method("restart_run"):
			scene.restart_run()
		return
	if action == "lot" and scene.has_method("go_to_lot"):
		scene.go_to_lot()
	elif scene.has_method("quit_to_title"):
		scene.quit_to_title()


func _label(text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", UiUtil.font_size(font_size))
	label.add_theme_color_override("font_color", color)
	return label


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var label := _label(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH, 0)
	return label
