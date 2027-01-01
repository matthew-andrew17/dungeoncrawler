class_name ExitGate
extends Node2D
## The gate at the end of an outdoor campaign level: the same arch you came in by, set in the wall behind the exit
## (Stairs), with the place it leads back to in sight through it. Shut and chained until the quest lets you leave.
## Painted by art/gate_art.py (EXITS).

const SHEET: Texture2D = preload("res://assets/sprites/exit_gates.png")
## The columns of the sheet: the gate styles that have a level behind them, each with its home hub's view.
const STYLES: Array[StringName] = [&"wood", &"deep_wood", &"farm", &"mill", &"drawer", &"quay", &"market"]

var style: StringName
var wings: StringName
var mirrored := false
var open := false:
	set(to):
		if to != open:
			open = to
			for strip in _strips:
				strip.queue_redraw()
var _strips: Array[Node] = []


func setup(spot: Dictionary, p_style: StringName, p_wings: StringName) -> ExitGate:
	position = spot.at
	mirrored = spot.mirrored
	style = p_style
	wings = p_wings
	name = "ExitGate"
	y_sort_enabled = true
	var strips := StandingStrips.new().setup(-GateWings.STRIPS, GateWings.STRIPS, GateWings.ground.bind(mirrored), _paint)
	add_child(strips)
	_strips = strips.get_children()
	return self


func _paint(strip: StandingStrips.Strip) -> void:
	GateWings.paint(strip, wings, mirrored)
	var row := (0 if open else 1) + (2 if mirrored else 0)
	var foot := Vector2(CampaignGate.FRAME.x - CampaignGate.ANCHOR.x, CampaignGate.ANCHOR.y) if mirrored else CampaignGate.ANCHOR
	StandingStrips.draw_slice(strip, SHEET, Rect2(Vector2(STYLES.find(style), row) * CampaignGate.FRAME, CampaignGate.FRAME), -foot)
