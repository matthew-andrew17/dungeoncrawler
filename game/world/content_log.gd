class_name ContentLog
extends Node
## Writes down what an automated run met: enemies seen, attacks and skills used, weapons held, quest steps done. Prints
## one `[met] {json}` line when the scene ends; `dev.gd -- rollcall` holds the lines of many runs against everything
## in `data/` (RollCall). Only listens; it never changes the game.

var _place := ""
var _staged := false
var _met := {"enemies": {}, "skills": {}, "weapons": {}, "steps": {}}


## `staged`: a scenario, where things are put in front of the contestant instead of met on the way.
func setup(place: String, staged: bool) -> ContentLog:
	_place = place
	_staged = staged
	return self


func _ready() -> void:
	name = "ContentLog"
	EventBus.enemy_seen.connect(_on_enemy)
	EventBus.damage_dealt.connect(func(target: Node, _result: DamageResult, source: Node) -> void:
		_on_enemy(target)
		_on_enemy(source))
	EventBus.skill_cast.connect(func(player: Node, id: StringName) -> void: _on_skill(player, id))
	EventBus.basic_attack_used.connect(func(player: Node, _kind: StringName, id: StringName, _last: bool) -> void: _on_skill(player, id))
	EventBus.player_dodged.connect(func(player: Node) -> void:
		var pc := player as PlayerCharacter
		if pc:
			_on_skill(null, pc.build.dodge_skill()))
	EventBus.quest_step.connect(func(_depth: int, id: String, _label: String) -> void: _met.steps[id] = true)


func _exit_tree() -> void:
	var row := {"place": _place, "staged": _staged}
	for kind: String in _met:
		var ids: Array = (_met[kind] as Dictionary).keys()
		ids.sort()
		row[kind] = ids
	print("[met] ", JSON.stringify(row))


func _on_enemy(node: Node) -> void:
	# Untyped until it is known to be alive: the source of a burn may be long gone.
	if is_instance_valid(node) and node is EnemyBase and (node as EnemyBase).definition:
		_met.enemies[String((node as EnemyBase).definition.id)] = true


func _on_skill(player: Node, id: StringName) -> void:
	if id != &"":
		_met.skills[String(id)] = true
	var pc := player as PlayerCharacter
	var weapon := pc.build.equipped(&"weapon") if pc else null
	if weapon:
		_met.weapons[String(weapon.base)] = true
