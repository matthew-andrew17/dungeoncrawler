class_name CoopMoments
extends RefCounted
## M7 co-op show moments, kept pure for the unit tests: who hit an enemy lately, so that when it falls
## everyone else who helped gets an assist (and the killer a tag-team bonus). ShowTracker feeds it.

## A hit this many seconds before the kill still counts as help.
const ASSIST_WINDOW := 4.0
## A kill on an enemy that was after a teammate under this share of health is a rescue.
const RESCUE_HP := 0.5

## Enemy id -> {player id: time of their last hit on it}.
var _hits := {}


func note_hit(enemy: int, player: int, time: float) -> void:
	if not _hits.has(enemy):
		_hits[enemy] = {}
	_hits[enemy][player] = time


## The other players who hit the enemy within ASSIST_WINDOW of the kill, sorted. Forgets the enemy.
func assists(enemy: int, killer: int, time: float) -> Array[int]:
	var out: Array[int] = []
	var by: Dictionary = _hits.get(enemy, {})
	for p: int in by:
		if p != killer and time - float(by[p]) <= ASSIST_WINDOW:
			out.append(p)
	_hits.erase(enemy)
	out.sort()
	return out


## True when the kill saved a teammate: the enemy was after someone else who is low on health.
static func is_rescue(killer: int, victim_target: int, target_health_ratio: float) -> bool:
	return victim_target != 0 and victim_target != killer and target_health_ratio < RESCUE_HP
