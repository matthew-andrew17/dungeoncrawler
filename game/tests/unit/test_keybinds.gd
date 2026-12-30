extends TestCase


## Works on in-memory defaults (path cleared) so the player's saved bindings are never touched.
func _fresh() -> void:
	Keybinds.path = ""
	Keybinds.reset_defaults()


func test_rebinding_steals_the_input_from_other_actions() -> void:
	_fresh()
	var e := "key:%d" % KEY_E
	assert_true(Keybinds.bindings(&"interact").has(e))
	assert_true(Keybinds.set_binding(&"belt_3", 1, e))
	assert_eq(Keybinds.bindings(&"belt_3")[1], e)
	assert_false(Keybinds.bindings(&"interact").has(e), "one key never triggers two actions")


func test_reserved_keys_cannot_be_bound() -> void:
	_fresh()
	var before := Keybinds.bindings(&"dodge")
	assert_false(Keybinds.set_binding(&"dodge", 0, "key:%d" % KEY_ESCAPE))
	assert_eq(Keybinds.bindings(&"dodge"), before)


func test_events_map_to_codes_and_matches() -> void:
	_fresh()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_TAB
	key.pressed = true
	assert_eq(Keybinds.code_for_event(key), "key:%d" % KEY_TAB)
	assert_true(Keybinds.matches(&"map", key))
	key.echo = true
	assert_false(Keybinds.matches(&"map", key), "echoes don't retrigger")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT
	mouse.pressed = true
	assert_true(Keybinds.matches(&"skill_1", mouse))
	assert_eq(Keybinds.code_label("mouse:%d" % MOUSE_BUTTON_RIGHT), "RMB")


func test_clearing_a_slot_and_reset() -> void:
	_fresh()
	Keybinds.set_binding(&"attack", 0, "")
	assert_eq(Keybinds.bindings(&"attack")[0], "")
	assert_eq(Keybinds.short_label(&"attack"), "J")
	Keybinds.reset_defaults()
	assert_eq(Keybinds.bindings(&"attack"), Keybinds.defaults(&"attack"))


func test_pad_bindings_rebind_and_steal_within_the_pad_table() -> void:
	_fresh()
	var x := "pad:%d" % JOY_BUTTON_X
	assert_true(Keybinds.pad_bindings(&"attack").has(x))
	assert_true(Keybinds.set_binding(&"dodge", 1, x))
	assert_eq(Keybinds.pad_bindings(&"dodge")[1], x)
	assert_false(Keybinds.pad_bindings(&"attack").has(x), "one button never triggers two actions")
	assert_eq(Keybinds.bindings(&"attack"), Keybinds.defaults(&"attack"), "keyboard slots untouched")
	assert_false(Keybinds.set_binding(&"dodge", 0, "pad:%d" % JOY_BUTTON_START), "START is reserved for pause / join")


func test_pad_events_match_buttons_and_triggers() -> void:
	_fresh()
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_BACK
	b.pressed = true
	assert_true(Keybinds.matches(&"character", b))
	assert_false(Keybinds.matches(&"attack", b))
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 0.9
	assert_eq(Keybinds.pad_code_for_event(trigger), "axis:%d" % JOY_AXIS_TRIGGER_RIGHT)
	assert_eq(Keybinds.code_label("axis:%d" % JOY_AXIS_TRIGGER_RIGHT), "RT")
	trigger.axis_value = 0.2
	assert_eq(Keybinds.pad_code_for_event(trigger), "", "a light touch isn't a bind")


func test_every_belt_column_has_a_button_on_both_devices() -> void:
	_fresh()
	assert_eq(Keybinds.BELT.size(), PotionBelt.COLUMNS)
	for action in Keybinds.BELT:
		assert_true(Keybinds.prompt_label(action, false) != "unbound" and Keybinds.prompt_label(action, true) != "unbound", String(action))
	assert_eq(Keybinds.pad_hold_button(&"level_up"), JOY_BUTTON_DPAD_RIGHT, "a held d-pad direction levels up")
	assert_eq(Keybinds.pad_hold_button(&"belt_4"), -1)
	assert_eq(Keybinds.prompt_label(&"level_up", true), "Hold D-Right")


func test_saved_potion_keys_move_to_the_belt() -> void:
	const PATH := "user://test_keybinds.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("bindings", "potion", ["key:%d" % KEY_Z, ""])
	cfg.set_value("bindings", "mana_potion", ["key:%d" % KEY_T, ""])
	cfg.set_value("bindings", "guide", ["key:%d" % KEY_3, ""])
	cfg.set_value("pad", "potion", ["pad:%d" % JOY_BUTTON_DPAD_UP, ""])
	cfg.set_value("pad", "mana_potion", ["pad:%d" % JOY_BUTTON_DPAD_DOWN, ""])
	cfg.set_value("pad", "level_up", ["pad:%d" % JOY_BUTTON_DPAD_RIGHT, ""])
	cfg.set_value("pad", "ammo", ["pad:%d" % JOY_BUTTON_MISC1, ""])
	cfg.save(PATH)
	Keybinds.path = PATH
	Keybinds.load_bindings()
	assert_eq(Keybinds.bindings(&"belt_1"), PackedStringArray(["key:%d" % KEY_1, "key:%d" % KEY_Z]), "the old key still drinks")
	assert_eq(Keybinds.bindings(&"belt_3")[0], "", "a key the player gave to something else stays there")
	assert_eq(Keybinds.pad_bindings(&"belt_4")[0], "pad:%d" % JOY_BUTTON_DPAD_RIGHT)
	assert_eq(Keybinds.pad_hold_button(&"level_up"), JOY_BUTTON_DPAD_RIGHT)
	assert_eq(Keybinds.pad_bindings(&"ammo")[0], "pad:%d" % JOY_BUTTON_MISC1, "a rebound button is left alone")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	_fresh()


func test_a_tap_and_a_hold_are_told_apart() -> void:
	var tap := HoldTap.new()
	assert_eq(tap.update(true, 0.1), HoldTap.Press.NONE)
	assert_eq(tap.update(false, 0.1), HoldTap.Press.TAP, "let go early: a tap")
	assert_eq(tap.update(false, 0.1), HoldTap.Press.NONE, "once")
	tap.update(true, HoldTap.HOLD_TIME)
	assert_eq(tap.update(true, 0.1), HoldTap.Press.HOLD)
	assert_eq(tap.update(false, 0.1), HoldTap.Press.NONE, "a hold never ends in a tap")


func _pad_frame(input: PlayerInput, down: bool, delta: float = 0.1) -> Dictionary:
	var raw := PlayerInput.blank_raw()
	raw.belt_4 = down
	input._resolve_holds(raw, delta, func(button: int) -> bool: return down and button == JOY_BUTTON_DPAD_RIGHT)
	return raw


func test_the_dpad_drinks_on_a_tap_and_levels_up_on_a_hold() -> void:
	_fresh()
	var input := PlayerInput.new()
	input.belt_filled[3] = true
	input.hold_ready = {&"level_up": false}
	assert_true(_pad_frame(input, true).belt_4, "no level to spend: drinks at once")
	_pad_frame(input, false)
	input.hold_ready = {&"level_up": true}
	var raw := _pad_frame(input, true)
	assert_false(raw.belt_4 or raw.level_up, "waits to see which it is")
	assert_true(_pad_frame(input, false).belt_4, "a tap drinks")
	for i in 4:
		raw = _pad_frame(input, true)
	assert_true(raw.level_up and not raw.belt_4, "a hold levels up")
	assert_false(_pad_frame(input, false).belt_4, "and doesn't drink on the way out")
	input.belt_filled[3] = false
	assert_true(_pad_frame(input, true).level_up, "an empty column: the press levels up at once")
