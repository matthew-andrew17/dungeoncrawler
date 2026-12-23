class_name PushPlate
extends Node2D
## The floor plate a push puzzle's crate belongs on (CratePuzzle): a sunken square with the crate's number of
## pips, lit once the right crate stands on it. Lies on the floor-decal layer; nothing to press.

const COLORS: Array[Color] = [Color("e0a83a"), Color("4fb3d9"), Color("d96a8a")]

var index := 0
var puzzle: CratePuzzle
var _lit := false


func setup(p_position: Vector2, p_index: int, p_puzzle: CratePuzzle) -> PushPlate:
	position = p_position
	index = p_index
	puzzle = p_puzzle
	name = "PushPlate_%d" % index
	return self


func _process(_delta: float) -> void:
	if puzzle.is_home(index) != _lit:
		_lit = not _lit
		queue_redraw()


func _draw() -> void:
	var tone := COLORS[index % COLORS.size()]
	var diamond := func(s: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(0, -8 * s), Vector2(16 * s, 0), Vector2(0, 8 * s), Vector2(-16 * s, 0)])
	draw_colored_polygon(diamond.call(0.92), Color(0.07, 0.06, 0.09, 0.9))
	draw_colored_polygon(diamond.call(0.8), tone.darkened(0.15) if _lit else tone.darkened(0.62))
	draw_colored_polygon(diamond.call(0.6), tone.lightened(0.25) if _lit else Color(0.16, 0.15, 0.18))
	draw_pips(self, Vector2.ZERO, index, Color.WHITE if _lit else tone)


## One pip for the first crate, two for the second, three for the third: colour is never the only clue.
static func draw_pips(on: CanvasItem, at: Vector2, i: int, color: Color) -> void:
	for k in i + 1:
		var p := at + Vector2((k - i * 0.5) * 4.0 - 1.0, -1.0)
		on.draw_rect(Rect2(p - Vector2.ONE, Vector2(4, 4)), Color(0.05, 0.04, 0.07))
		on.draw_rect(Rect2(p, Vector2(2, 2)), color)
