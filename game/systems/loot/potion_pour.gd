class_name PotionPour
extends RefCounted
## Health or mana still pouring in from a potion. A second bottle adds to what's left without slowing it down:
## the fastest pour wins, so drinking two lasts longer rather than healing twice as fast. Pure; unit tested.

var left := 0.0
var rate := 0.0


func add(amount: float, seconds: float) -> void:
	rate = maxf(rate, amount / maxf(0.01, seconds))
	left += maxf(0.0, amount)


## What comes in this step.
func tick(delta: float) -> float:
	var now := minf(left, rate * delta)
	left -= now
	if left <= 0.001:
		stop()
	return now


func stop() -> void:
	left = 0.0
	rate = 0.0


func active() -> bool:
	return left > 0.0


func seconds_left() -> float:
	return left / rate if rate > 0.0 else 0.0
