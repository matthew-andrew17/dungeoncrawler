class_name HoldTap
extends RefCounted
## One button that means two things: a tap (told when it's let go) and a hold (told while it's down, once it has
## been down for HOLD_TIME). A gamepad's d-pad drinks from the belt on a tap and levels up or changes arrows on a
## hold. Pure; unit tested.

enum Press { NONE, TAP, HOLD }

const HOLD_TIME := 0.35

var _time := 0.0


func update(down: bool, delta: float) -> Press:
	if down:
		_time += delta
		return Press.HOLD if _time >= HOLD_TIME else Press.NONE
	var tapped := _time > 0.0 and _time < HOLD_TIME
	_time = 0.0
	return Press.TAP if tapped else Press.NONE
