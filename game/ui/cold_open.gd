class_name ColdOpen
extends Control
## The scene before the title menu: a contestant alone under one Sewers lamp, eyes opening in the dark, the
## lamp failing, then the key art slamming on with the logo and the music sting. It directs the title's own
## TitleBackdrop (lamp, zoom, hero pose, eyes), so the last frame is the title screen. Played once per launch
## (TitleScreen decides); any key, click or pad button cuts to the reveal. Purely decorative.
##
## The times match audio/cold_open.py: change both together.

## The menu may show and take input.
signal revealed
## The sting has landed on its last beat: the title track starts here.
signal music_due

const LAMP_ON := 2.4
## [from, to] spans the lamp stutters on before and after its steady light. Few and slow on purpose: well
## under three flashes a second.
const STUTTERS := [[1.5, 1.6], [1.95, 2.1], [5.2, 5.4]]
const LAMP_FAILS := 5.0
const LAST_FLICKER_ENDS := 5.4
const REVEAL := 7.0
## After the reveal: the second logo word (the sting's second hit), then the menu.
const WORD_GAP := 0.5
const MENU_AT := 1.0
const WORD_DROP := 0.1
const SHAKE_TIME := 0.3
const SHAKE_PIXELS := 5.0
## The close shot: twice as near, with the hero right of the centre.
const CLOSE_ZOOM := 2.0
const CLOSE_CENTRE := Vector2(430, 130)
## How lit the set is around the lamp's pool in the close shot, and in the dark.
const SET_LIT := 0.8
const SET_DARK := 0.05
## When each intern's eyes open (TitleArtMeta.INTERNS order). The two inside the lamp's pool only show up
## once it's out. They all shut just before the reveal.
const EYES_OPEN: Array[float] = [3.6, 3.75, 4.3, 4.45, 5.75, 5.95, 5.6]
const EYES_SHUT := 6.75
## Which way the hero looks: [time, facing left].
const GLANCES := [[3.7, true], [4.4, false], [5.8, true]]
## What the System AI has to say: [from, to, text].
const LINES := [
	[0.5, 2.5, "You are in the Sewers. This is the good part."],
	[2.8, 5.2, "You are completely alone down here."],
	[5.8, 6.9, "Correction."],
]
const TYPE_SPEED := 45.0
const TEXT_POS := Vector2(36, 28)

var _backdrop: TitleBackdrop
var _logo_pos := Vector2.ZERO
var _t := 0.0
## Frames to wait before the clock starts, so a slow first frame doesn't eat the opening.
var _hold := 2
var _reveal_t := -1.0
var _skipped := false
var _menu_shown := false
var _music_started := false
var _line: Label
var _skip_hint: Label
var _words: Array[TextureRect] = []
var _flash: ColorRect


## `logo_pos`: where TitleScreen's logo sits; the words land there and the logo takes over.
static func create(backdrop: TitleBackdrop, logo_pos: Vector2) -> ColdOpen:
	var scene := ColdOpen.new()
	scene._backdrop = backdrop
	scene._logo_pos = logo_pos
	return scene


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.stage_close(CLOSE_ZOOM, CLOSE_CENTRE)
	_backdrop.light_stage(0.0, SET_DARK)
	_line = _text(11, Term.AMBER)
	_line.position = TEXT_POS
	_skip_hint = _text(7, Term.DIM)
	_skip_hint.text = "Any button: skip"
	_skip_hint.position = Vector2(TEXT_POS.x, 338)
	for i in 2:
		var part := AtlasTexture.new()
		part.atlas = load(TitleArtMeta.LOGO)
		var split := TitleArtMeta.LOGO_SPLIT
		part.region = Rect2(0, split * i, TitleArtMeta.LOGO_SIZE.x, split if i == 0 else TitleArtMeta.LOGO_SIZE.y - split)
		var word := TextureRect.new()
		word.texture = part
		word.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		word.position = _logo_pos + Vector2(0, split * i)
		word.pivot_offset = part.region.size / 2.0
		word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		word.hide()
		add_child(word)
		_words.append(word)
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.86, 0.6, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)


func _exit_tree() -> void:
	# Leaving for a season mid-sting: don't play over the floor's music.
	AudioDirector.stop_sfx(&"cold_open")
	if not _music_started:
		AudioDirector.stop_sfx(&"title_sting")


## Everything is swallowed until the menu shows; any press cuts to it.
func _input(event: InputEvent) -> void:
	if _menu_shown:
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo() \
			and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		skip()


func skip() -> void:
	if _skipped or _menu_shown:
		return
	_skipped = true
	_hold = 0
	if _reveal_t < 0.0:
		_reveal()
	_show_menu()


func _process(delta: float) -> void:
	if _hold > 0:
		_hold -= 1
		if _hold == 0:
			AudioDirector.sfx(&"cold_open")
		return
	_t += delta
	if _reveal_t < 0.0:
		if _t < REVEAL:
			_play_dark()
			return
		_reveal()
	_play_reveal(_t - _reveal_t)


func _play_dark() -> void:
	var lamp := 1.0 if _t >= LAMP_ON and _t < LAMP_FAILS else 0.0
	for span: Array in STUTTERS:
		if _t >= span[0] and _t < span[1]:
			lamp = 0.7
	_backdrop.light_stage(lamp, lerpf(SET_DARK, SET_LIT, lamp))
	var left := false
	for glance: Array in GLANCES:
		if _t >= glance[0]:
			left = glance[1]
	_backdrop.face_hero(left)
	for i in EYES_OPEN.size():
		var open := _t >= EYES_OPEN[i] and _t < EYES_SHUT
		# each pair blinks now and then, on its own beat
		if fmod(_t + i * 0.61, 1.7) < 0.09:
			open = false
		_backdrop.show_eyes(i, open)
	_line.text = ""
	for line: Array in LINES:
		if _t >= line[0] and _t < line[1]:
			var full := "> SYSTEM: " + str(line[2])
			_line.text = full.left(int((_t - line[0]) * TYPE_SPEED))


func _reveal() -> void:
	_reveal_t = _t
	_line.hide()
	_skip_hint.hide()
	_backdrop.stage_title()
	AudioDirector.stop_sfx(&"cold_open")
	AudioDirector.sfx(&"title_sting")


func _play_reveal(since: float) -> void:
	for i in _words.size():
		var t := since - WORD_GAP * i
		_words[i].visible = t >= 0.0 and not _menu_shown
		_words[i].scale = Vector2.ONE * lerpf(2.5, 1.0, clampf(t / WORD_DROP, 0.0, 1.0))
	_flash.color.a = 0.35 * clampf(1.0 - since / 0.35, 0.0, 1.0)
	# a knock for each word, stilled by the screen shake setting
	var knock := maxf(_knock(since), _knock(since - WORD_GAP) * 0.6)
	var strength := SHAKE_PIXELS * float(Settings.get_value("screen_shake")) * knock
	_backdrop.position = (Vector2(sin(since * 71.0), cos(since * 83.0)) * strength).round()
	if since >= MENU_AT and not _menu_shown:
		_show_menu()
	if since >= SoundBank.TITLE_STING_LENGTH and not _music_started:
		_music_started = true
		music_due.emit()
		queue_free()


static func _knock(since: float) -> float:
	return clampf(1.0 - since / SHAKE_TIME, 0.0, 1.0) if since >= 0.0 else 0.0


## TitleScreen's own logo takes over from the words, and the menu fades in under it.
func _show_menu() -> void:
	_menu_shown = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for word in _words:
		word.hide()
	revealed.emit()


func _text(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", Term.size(font_size))
	label.add_theme_color_override("font_color", Term.tint(color))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label
