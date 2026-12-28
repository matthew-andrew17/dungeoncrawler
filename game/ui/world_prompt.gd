class_name WorldPrompt
extends Node2D
## Outlined text anchored in the world but drawn above actors, walls and fog (interaction prompts,
## labels). Hidden while its anchor is outside the players' current vision, so it never reveals
## anything through the fog.

const Z := 20

var text := ""
var color := Color.WHITE
var font_size := 7
## The quest item the prompt is about (QuestIcon), over the text; ghosted while nobody has it yet.
var icon: StringName = &""
var icon_missing := false
## Where someone has to be able to see for the prompt to show (global; INF = where it hangs). A prompt over a
## wall or a shut door hangs in the fog behind it, so it asks about the floor in front instead.
var seen_at := Vector2.INF


func _ready() -> void:
	z_as_relative = false
	z_index = Z


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if text == "":
		return
	var fog := get_tree().get_first_node_in_group("fog_of_war") as FogOfWar
	if fog and not fog.is_world_position_visible(global_position if seen_at == Vector2.INF else seen_at):
		return
	if icon != &"":
		var s := float(QuestItemArtMeta.SIZE)
		var plate := Rect2(-s * 0.5 - 2.0, -font_size - s - 6.0, s + 4.0, s + 4.0)
		draw_rect(plate, Color(0.03, 0.03, 0.08, 0.8))
		draw_rect(plate, Color(color, 0.35 if icon_missing else 0.9), false, 1.0)
		QuestIcon.paint(self, plate.grow(-2.0), icon, Color(0.55, 0.55, 0.62, 0.75) if icon_missing else Color.WHITE)
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(-width * 0.5, 0.0)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, color.a))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
