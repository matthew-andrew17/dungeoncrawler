class_name SkillBeat
extends Node
## Something a contestant's attack does a moment later (an echo, an aftershock, the next note), on game time.
## Dropped if whoever started it is gone or dead by then.

var _who: PlayerCharacter
var _left := 0.0
var _act: Callable


static func after(who: PlayerCharacter, delay: float, act: Callable) -> void:
	if delay <= 0.0:
		act.call()
		return
	var beat := SkillBeat.new()
	beat._who = who
	beat._left = delay
	beat._act = act
	who.world.add_child(beat)


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	if is_instance_valid(_who) and _who.is_alive():
		_act.call()
	queue_free()
