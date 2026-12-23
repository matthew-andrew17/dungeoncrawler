class_name LotRow
extends Button
## One line in a LotMenu list, drawn by hand so every vendor's stock lines up: a picture, the name, and on
## the right the price, a short tag (OWNED, 1/3, TIER 2) or, for a row you cycle, its value between arrows.
## `caption` is the row's full text (what LotMenu.press_row and the scenario read); the button's own text
## stays empty.

const ICON := 16.0
const PAD := 4.0
const ARROW := 9.0

## The LotMenu row dictionary.
var row: Dictionary = {}
var caption := ""
var accent := Color.WHITE
## A click on a stepper's left arrow steps back (-1), anywhere else forward (1).
var click_dir := 1
var _back_zone := Rect2()


func setup(p_row: Dictionary, p_accent: Color, p_width: float) -> LotRow:
	row = p_row
	caption = str(row.get("text", ""))
	accent = Term.tint(row.get("color", p_accent))
	custom_minimum_size = Vector2(p_width, maxf(ICON + 4.0, Term.size(9) + 6.0))
	clip_contents = true
	tooltip_text = ""
	var primary := bool(row.get("primary", false))
	add_theme_stylebox_override("normal", _box(0.16 if primary else 0.0, 0.7 if primary else 0.14))
	add_theme_stylebox_override("hover", get_theme_stylebox("normal"))
	for state: String in ["focus", "pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, _box(0.24, 1.0))
	if row.has("icon"):
		var icon := LotIcon.create(row.icon, Vector2(ICON, ICON), accent)
		icon.position = Vector2(PAD + 2.0, (custom_minimum_size.y - ICON) * 0.5).round()
		if blocked():
			icon.modulate = Color(0.6, 0.65, 0.7)
		add_child(icon)
	return self


## Something to press that can't be pressed right now.
func blocked() -> bool:
	return str(row.get("blocker", "")) != "" and row.has("action") and not bool(row.get("done", false))


func _box(fill: float, edge: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(accent, fill) if fill > 0.0 else Color(0.02, 0.09, 0.11, 0.6)
	s.border_color = Color(accent, edge)
	s.set_border_width_all(1)
	s.border_width_left = 2
	return s


func _gui_input(event: InputEvent) -> void:
	# The mouse picks the row it moves over, so there is only ever one lit row. A parked pointer doesn't
	# count: rows rebuilt underneath it would steal the selection from the keyboard or pad.
	var motion := event as InputEventMouseMotion
	if motion and motion.relative != Vector2.ZERO and not has_focus():
		grab_focus()
	var click := event as InputEventMouseButton
	if click and click.pressed:
		click_dir = -1 if _back_zone.has_point(click.position) else 1
	elif event is InputEventKey or event is InputEventJoypadButton:
		click_dir = 1


func _draw() -> void:
	var font := Term.font()
	var fs := Term.size(9)
	var base := roundf((size.y + font.get_ascent(fs) - font.get_descent(fs)) * 0.5)
	var lit := has_focus()
	var x := PAD + 2.0 + (ICON + PAD + 1.0 if row.has("icon") else 0.0)
	var right := size.x - PAD - 1.0
	if row.has("value"):
		right = _draw_value(font, fs, base, right, lit)
	else:
		right = _draw_tag(font, fs, base, right)
	var name := str(row.get("name", caption))
	var ink := Term.CYAN if lit else Term.TEXT
	if row.has("value"):
		ink = Term.TEXT if lit else Term.MID
	elif blocked():
		ink = Term.MID if lit else Term.DIM
	elif bool(row.get("primary", false)):
		ink = accent.lightened(0.3) if lit else accent
	var fit := UiUtil.fit_text(font, name, maxf(right - x - 6.0, 20.0), fs, fs)
	draw_string(font, Vector2(x, base), str(fit.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


## The price or tag at the right edge. Returns where it starts.
func _draw_tag(font: Font, fs: int, base: float, right: float) -> float:
	var text := str(row.get("tag", ""))
	var ink: Color = row.get("tag_color", Term.MID)
	if text == "" and int(row.get("price", 0)) > 0:
		text = "%s%d" % [row.get("currency", "R"), int(row.price)]
		ink = Term.AMBER if not blocked() else Color(Term.AMBER.darkened(0.45))
		if bool(row.get("short", false)):
			ink = Term.RED
	if text == "":
		return right
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(right - w, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	return right - w


## "< value >": arrows at both ends of a fixed column, so they don't jump as the value changes.
func _draw_value(font: Font, fs: int, base: float, right: float, lit: bool) -> float:
	var column := size.x * 0.64
	var left := right - column
	var mid := size.y * 0.5
	var ink := accent.lightened(0.25) if lit else accent
	var arrows := Color(ink, 1.0 if lit else 0.55)
	draw_colored_polygon(PackedVector2Array([Vector2(left, mid), Vector2(left + 5, mid - 4), Vector2(left + 5, mid + 4)]), arrows)
	draw_colored_polygon(PackedVector2Array([Vector2(right, mid), Vector2(right - 5, mid - 4), Vector2(right - 5, mid + 4)]), arrows)
	_back_zone = Rect2(left - 6.0, 0.0, ARROW + 12.0, size.y)
	var fit := UiUtil.fit_text(font, str(row.value), column - ARROW * 2.0, fs, maxi(Term.MIN_SIZE, fs - 2))
	var w := font.get_string_size(str(fit.text), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fit.size)).x
	draw_string(font, Vector2(left + (column - w) * 0.5, base), str(fit.text), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fit.size), ink)
	return left
