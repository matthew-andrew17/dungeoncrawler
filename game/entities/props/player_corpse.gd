class_name PlayerCorpse
extends Node2D
## Corpse runs (CorpseRules): where a contestant fell, holding everything they wore and carried. Its owner
## walks up and presses Interact to put it all back on; the Green Room's Retrieval Service can fetch it
## instead. An OwnedMarker shows it through the fog, and the minimap marks it. While one lies on the floor
## the stairs stay shut (nothing the contestant owns is left behind).

const RADIUS := 22.0
const LABEL_RADIUS := 90.0
const NAG_COOLDOWN := 3.0

var owner_player: PlayerCharacter
## What it holds (CorpseRules.strip / restore).
var held: Dictionary = {}
var _look: ContestantLook
var _sprite: ActorSprite
var _prompt: WorldPrompt
var _t := 0.0
var _last_nag := -100.0


func setup(p_owner: PlayerCharacter, p_held: Dictionary, at: Vector2, p_look: ContestantLook) -> PlayerCorpse:
	owner_player = p_owner
	held = p_held
	position = at
	_look = p_look
	return self


func _ready() -> void:
	add_to_group("player_corpses")
	_sprite = ActorSprite.create(PlayerCharacter.SPRITE_SHEET)
	add_child(_sprite)
	if _look:
		_sprite.set_look(_look)
	_sprite.set_facing(Vector2(-1, 1))
	_sprite.show_progress(&"death", 1.0)
	_sprite.modulate = Color(0.7, 0.7, 0.75)
	var col := owner_player.color if owner_player else Color.WHITE
	add_child(OwnedMarker.new().setup(12.0, col))
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -22)
	_prompt.color = col
	add_child(_prompt)


func _physics_process(delta: float) -> void:
	_t += delta
	if not is_instance_valid(owner_player):
		return
	var d := owner_player.global_position.distance_to(global_position)
	if owner_player.is_alive() and d <= RADIUS:
		_prompt.text = "[%s] RECOVER YOUR GEAR" % Keybinds.short_label(&"interact")
		if owner_player.input.interact_pressed and get_tree().get_first_node_in_group("modal_prompt") == null:
			recover()
	else:
		_prompt.text = "P%d (FORMERLY)" % (owner_player.player_index + 1) if d <= LABEL_RADIUS else ""


## Puts everything back on the owner (Interact or the Retrieval Service). What doesn't fit stays here.
## Returns true when the corpse is empty and gone.
func recover() -> bool:
	if not is_instance_valid(owner_player):
		return false
	held = CorpseRules.restore(owner_player.build, held)
	owner_player.refresh_build()
	if CorpseRules.is_empty(held):
		EventBus.announcer_line.emit("You've got your things back. I've filed the old you under 'returns'.")
		if owner_player.corpse == self:
			owner_player.corpse = null
		queue_free()
		# Last: the campaign saves on this, and by now the gear is on the contestant and nowhere else.
		EventBus.player_corpse_recovered.emit(owner_player)
		return true
	if _t - _last_nag >= NAG_COOLDOWN:
		_last_nag = _t
		EventBus.announcer_line.emit("Your bag's full, and some of you is still lying there. Sell something, and then come back for the rest.")
	return false
