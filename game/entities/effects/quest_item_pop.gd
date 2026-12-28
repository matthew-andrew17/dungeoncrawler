class_name QuestItemPop
extends Node2D
## A quest item changing hands: its picture rises and fades over whoever got it from a puzzle or a person, or
## over the lock it was just used on. Drawn above walls and fog, like a WorldPrompt.

const TIME := 1.1

var icon: StringName = &""


func setup(p_position: Vector2, p_icon: StringName) -> QuestItemPop:
	position = p_position
	icon = p_icon
	return self


func _ready() -> void:
	z_as_relative = false
	z_index = WorldPrompt.Z
	var tween := create_tween()
	tween.tween_property(self, "position:y", position.y - 16.0, TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(self, "modulate:a", 0.0, TIME * 0.4).set_delay(TIME * 0.6)
	tween.tween_callback(queue_free)


func _draw() -> void:
	var s := float(QuestItemArtMeta.SIZE)
	QuestIcon.paint(self, Rect2(-s * 0.5, -s, s, s), icon)
