class_name CampaignRecording
extends StoryNpc
## A recording left on a campaign map (CampaignMap.recordings): a dictation machine on a stand. Press
## Interact beside it to play it, like talking to a StoryNpc; its lamp blinks until someone has listened.

const CASE := Color("6b5a3e")
const CASE_DARK := Color("43372a")
const REEL := Color("d8d2c0")
const STAND := Color("3a3f47")


func _ready() -> void:
	add_to_group("campaign_recordings")
	name = "CampaignRecording"
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -34)
	_prompt.color = TAG
	add_child(_prompt)


func _prompt_text(in_range: bool) -> String:
	if _near and _line < 0:
		return "[%s] PLAY: %s" % [Keybinds.short_label(&"interact"), label.to_upper()]
	return super(in_range)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 8.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	# Stand, case, two reels, a speaker slot and the lamp.
	draw_rect(Rect2(-2, -12, 4, 12), STAND)
	draw_rect(Rect2(-6, -2, 12, 2), STAND)
	draw_rect(Rect2(-9, -24, 18, 12), CASE)
	draw_rect(Rect2(-9, -14, 18, 2), CASE_DARK)
	draw_rect(Rect2(-9, -24, 18, 12), Color(0.08, 0.08, 0.13), false, 1.0)
	for x: float in [-4.0, 4.0]:
		FastDraw.disc(self, Vector2(x, -19), 3.0, REEL)
		FastDraw.disc(self, Vector2(x, -19), 1.0, CASE_DARK)
	var lit := not talked and fmod(_t, 1.0) < 0.6
	draw_rect(Rect2(6, -14, 2, 2), Color(1.0, 0.35, 0.25) if lit else Color(0.3, 0.12, 0.1))
