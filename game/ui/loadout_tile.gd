class_name LoadoutTile
extends Button
## One square on the Gear and Skills tabs (LoadoutPanel): a picture on a plate, framed in its colour
## (rarity for gear, the skill's own colour for skills), with optional extras: the button it answers to,
## a caption, rank pips and a "better than worn" arrow. It draws its own states, so every tile on both
## tabs shows them the same way: cyan brackets under the cursor, amber when it's a place to put what
## you're carrying, faint when it's empty.

## Draws the picture: func(canvas: CanvasItem, rect: Rect2). Unset on an empty tile.
var picture := Callable()
var accent := Term.MID
## The picture's side in pixels (32 shows item art pixel for pixel).
var picture_size := 32.0
## The button this tile answers to ("RB", "RMB"), on a band along the top. "" hides the band.
var key_text := ""
## A small tag in the top right corner (the slot a skill in the book already sits in).
var badge := ""
var caption := ""
## Rank pips under the caption; 0 hides them.
var rank := 0
var max_rank := 0
## A green arrow: likely better than what you wear.
var upgrade := false
var is_empty := false
## Can be looked at, not changed (weapon attack, dodge, finisher).
var fixed := false
## The tile whose details are showing while the cursor is elsewhere.
var current := false
## Somewhere the carried thing can go.
var target := false
## The thing being carried came from here.
var carried := false


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	var clear := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, clear)


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	var lit := has_focus() or (is_hovered() and not disabled)
	var line := Term.tint(accent)
	var fill := Color(0.02, 0.075, 0.095, 0.95)
	if is_empty:
		fill = Color(0.01, 0.04, 0.05, 0.8)
	elif not fixed:
		fill = fill.lerp(Color(line, 0.95), 0.1)
	if target:
		fill = fill.lerp(Term.AMBER, 0.12)
	if lit:
		fill = fill.lerp(Term.CYAN, 0.16)
	draw_rect(box, fill)
	var frame := Color(line, 0.6)
	if is_empty:
		frame = Color(Term.CYAN, 0.16)
	elif fixed:
		frame = Color(line, 0.3)
	if target:
		frame = Term.AMBER
	_frame(box, frame)
	var top := 0.0
	if key_text != "":
		top = _text_size() + 1.0
		draw_rect(Rect2(1, 1, size.x - 2, top - 1), Color(frame, 0.22))
		_line(key_text, top - 2.0, Term.AMBER if not fixed else Term.MID)
	var lines := _caption_lines()
	var foot := (2.0 + (_text_size() - 1.0) * lines.size() if caption != "" else 0.0) + (5.0 if max_rank > 0 else 0.0)
	if picture.is_valid():
		var room := Rect2(0, top, size.x, size.y - top - foot)
		var at := (room.position + (room.size - Vector2.ONE * picture_size) * 0.5).round()
		if carried:
			at.y -= 2.0
		picture.call(self, Rect2(at, Vector2.ONE * picture_size))
	if caption != "":
		var color := Term.DIM if is_empty else Term.CYAN if lit else Term.TEXT
		for i in lines.size():
			_line(lines[i], size.y - (8.0 if max_rank > 0 else 3.0) - (_text_size() - 1.0) * (lines.size() - 1 - i), color)
	if max_rank > 0:
		var step := 6.0
		var x := roundf((size.x - (max_rank * step - 2.0)) * 0.5)
		for i in max_rank:
			draw_rect(Rect2(x + i * step, size.y - 5.0, 4, 2), line if i < rank else Color(line, 0.22))
	if badge != "":
		var font := Term.font()
		var w := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, _text_size()).x + 4.0
		draw_rect(Rect2(size.x - w - 1, 1, w, _text_size()), Term.AMBER)
		draw_string(font, Vector2(size.x - w + 1, _text_size() - 1.0), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, _text_size(), Term.BG)
	if upgrade:
		var o := Vector2(size.x - 9, 3)
		draw_rect(Rect2(o - Vector2(1, 1), Vector2(9, 8)), Term.BG)
		draw_colored_polygon(PackedVector2Array([o + Vector2(3.5, 0), o + Vector2(7, 4), o + Vector2(0, 4)]), Term.GREEN)
		draw_rect(Rect2(o + Vector2(2, 4), Vector2(3, 2)), Term.GREEN)
	if carried:
		draw_rect(box, Color(Term.BG, 0.45))
	if lit:
		_brackets(box, Term.CYAN)
	elif current:
		_brackets(box, Color(Term.CYAN, 0.55))


## The smallest menu size, scaled by the player's text size setting.
static func _text_size() -> int:
	return Term.size(7)


## The caption on one line, or on two if it's too long and has a space to break at.
func _caption_lines() -> PackedStringArray:
	var font := Term.font()
	var fits := func(text: String) -> bool:
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _text_size()).x <= size.x - 4.0
	if fits.call(caption) or not caption.contains(" "):
		return PackedStringArray([caption])
	var first := caption.get_slice(" ", 0)
	for word in caption.split(" ").slice(1):
		if not fits.call(first + " " + word):
			break
		first += " " + word
	return PackedStringArray([first, caption.substr(first.length() + 1)])


func _line(text: String, baseline: float, color: Color) -> void:
	var fit := UiUtil.fit_text(Term.font(), text, size.x - 4.0, _text_size(), _text_size())
	draw_string(Term.font(), Vector2(2, baseline), fit.text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 4.0, _text_size(), color)


func _frame(box: Rect2, color: Color) -> void:
	draw_rect(Rect2(box.position, Vector2(box.size.x, 1)), color)
	draw_rect(Rect2(0, box.size.y - 1, box.size.x, 1), color)
	draw_rect(Rect2(0, 1, 1, box.size.y - 2), color)
	draw_rect(Rect2(box.size.x - 1, 1, 1, box.size.y - 2), color)


## The terminal's corner brackets, on all four corners: the cursor.
func _brackets(box: Rect2, color: Color) -> void:
	var l := 7.0
	var w := 2.0
	for right: bool in [false, true]:
		for bottom: bool in [false, true]:
			var x := box.size.x if right else 0.0
			var y := box.size.y if bottom else 0.0
			draw_rect(Rect2(x - l if right else x, y - w if bottom else y, l, w), color)
			draw_rect(Rect2(x - w if right else x, y - l if bottom else y, w, l), color)
