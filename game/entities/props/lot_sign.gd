class_name LotSign
extends Node2D
## The sign over a Lot building: its emblem from across the deck, its name as you come near, and what it's
## for (and whether it's open) once you're at it, with the button to press at its front step. Drawn above
## walls and actors, like WorldPrompt; every line comes from LotGuide, so signs, map and menus agree.

const Z := 20
const ICON := 16.0
const INK := Color(0.012, 0.031, 0.047, 0.93)

enum Reach { FAR, NAME, PURPOSE, USE }

var icon: StringName = &""
var title := ""
var purpose := ""
## A word on its state ("Closed: hire staff"), drawn in state_color; "" when there's nothing to say.
var state := ""
var state_color := Color.WHITE
## What Interact does here ("Enter", "Hire").
var verb := "Enter"
var color := Color.WHITE
var reach := Reach.FAR


func _ready() -> void:
	z_as_relative = false
	z_index = Z


func show_at(p_reach: Reach) -> void:
	if reach != p_reach:
		reach = p_reach
		# The one you're at draws over its neighbours'.
		z_index = Z + int(reach)
		queue_redraw()


func _draw() -> void:
	var font := Term.font()
	var big := Term.size(8)
	var small := Term.MIN_SIZE
	if reach == Reach.FAR:
		var badge := Rect2(-ICON * 0.5 - 2.0, -ICON - 4.0, ICON + 4.0, ICON + 4.0)
		_plate(badge, 0.75)
		LotIcon.paint(self, badge.grow(-2.0), icon)
		return
	# [text, size, colour] under the name.
	var lines: Array = []
	if reach >= Reach.PURPOSE:
		lines.append([purpose, small, Term.TEXT])
		if state != "":
			lines.append([state, small, state_color])
	if reach == Reach.USE:
		lines.append(["[%s] %s" % [Keybinds.short_label(&"interact"), verb], small, Term.CYAN])
	var name_width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var width := name_width + ICON + 4.0
	for line: Array in lines:
		width = maxf(width, font.get_string_size(str(line[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(line[1])).x)
	var height := ICON + 4.0 + lines.size() * 9.0 + (2.0 if not lines.is_empty() else 0.0)
	var rect := Rect2(-width * 0.5 - 5.0, -height, width + 10.0, height).abs()
	rect.position = rect.position.round()
	_plate(rect, 1.0)
	var left := rect.position.x + (rect.size.x - name_width - ICON - 4.0) * 0.5
	LotIcon.paint(self, Rect2(Vector2(left, rect.position.y + 2.0).round(), Vector2(ICON, ICON)), icon)
	draw_string(font, Vector2(left + ICON + 4.0, rect.position.y + 14.0).round(), title, HORIZONTAL_ALIGNMENT_LEFT, -1, big, color)
	var y := rect.position.y + ICON + 11.0
	for line: Array in lines:
		var w := font.get_string_size(str(line[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(line[1])).x
		draw_string(font, Vector2(-w * 0.5, y).round(), str(line[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(line[1]), line[2])
		y += 9.0


func _plate(rect: Rect2, strength: float) -> void:
	draw_rect(rect, Color(INK, INK.a * strength))
	draw_rect(rect, Color(color, 0.8 * strength), false, 1.0)
