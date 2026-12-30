class_name SkillGate
extends RefCounted
## When a campaign character may learn what (pure; unit tested). A season is over in five or six floors, so it
## hands skills out fast and has no gates. The campaign is one long life: each class skill opens at its own
## level and asks for points in the attribute it scales with (before gear), ranks open two levels apart, and a
## subclass waits for PROMOTION_LEVEL. Playtest 2026-12-28 (Matt): "I unlock skills far too soon in campaign…
## maybe need higher levels, stat requirements, or both?" Both. A skill already known is never taken away.

## Levels a class's skills open at, by how many its pool holds, in pool order (a tree's parent comes first).
const LADDERS := {5: [3, 6, 10, 11, 14], 7: [3, 5, 7, 9, 11, 13, 14]}
## The same for a subclass's own skills; the first comes with the promotion, the last is its top skill.
const SUBCLASS_LADDERS := {3: [8, 12, 13], 6: [8, 10, 11, 13, 14, 15]}
const PROMOTION_LEVEL := 8
## General skills need only a level (cards and licenses alike).
const GENERIC := {&"throw_rock": 2, &"hydration_break": 4, &"grenade": 5, &"remote_viewing": 7, &"remote_charge": 9}
## Attribute a class skill asks for: ATTRIBUTE_BASE plus this much per level past the first skill's. The class's
## main attribute costs about half your points by the top of the tree; a side attribute asks for less.
const ATTRIBUTE_BASE := 10
const MAIN_PER_LEVEL := 2.0
const SIDE_PER_LEVEL := 1.25
## Levels between one rank and the next, counted from the level the skill opened at (weapon training and the
## dodge count from level 1).
const RANK_STEP := 2


## Gates only stand in the campaign.
static func active() -> bool:
	return CampaignState.current != null


## The level `skill` opens at for this build.
static func level_for(build: CharacterBuild, skill: StringName) -> int:
	var def := GameContent.skill(skill)
	if def == null or def.basic or def.is_movement():
		return 1
	var base := build.base_def().skill_pool
	if base.has(skill):
		return _rung(LADDERS, base.size(), base.find(skill), 3)
	if build.is_promoted():
		var own := build.class_def().skill_pool
		if own.has(skill):
			return _rung(SUBCLASS_LADDERS, own.size(), own.find(skill), PROMOTION_LEVEL)
	return int(GENERIC.get(skill, 1))


static func _rung(ladders: Dictionary, size: int, index: int, first: int) -> int:
	var ladder: Array = ladders.get(size, [])
	return int(ladder[index]) if index < ladder.size() else first + 2 * index


## Points of its scaling attribute `skill` asks for (0 = none: general skills and a class's first skill).
static func attribute_for(build: CharacterBuild, skill: StringName) -> int:
	var def := GameContent.skill(skill)
	if def == null or def.scaling == &"" or def.basic or def.is_movement() or not build.skill_pool().has(skill):
		return 0
	var first := int(LADDERS[5][0])
	var level := level_for(build, skill)
	if level <= first:
		return 0
	var rate := MAIN_PER_LEVEL if def.scaling == build.class_def().main_attribute() else SIDE_PER_LEVEL
	return ATTRIBUTE_BASE + roundi((level - first) * rate)


## Whether the build may learn `skill` now (its place in the tree is CharacterBuild.requirement_met's job).
static func allows(build: CharacterBuild, skill: StringName) -> bool:
	return not active() or missing(build, skill).is_empty()


static func rank_level(build: CharacterBuild, skill: StringName, rank: int) -> int:
	return level_for(build, skill) + RANK_STEP * (rank - 1)


static func allows_rank(build: CharacterBuild, skill: StringName, rank: int) -> bool:
	return not active() or build.levels_banked >= rank_level(build, skill, rank)


## What still stands between the build and `skill`: ["level 6", "Might 14 (you have 11)"]; empty when nothing.
static func missing(build: CharacterBuild, skill: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	var level := level_for(build, skill)
	if build.levels_banked < level:
		out.append("level %d" % level)
	var points := attribute_for(build, skill)
	if points > 0:
		var stat := GameContent.skill(skill).scaling
		var have := build.base_attribute(stat)
		if have < points:
			out.append("%s %d (you have %d before gear)" % [ModifierText.LABELS.get(stat, String(stat)), points, have])
	return out


## The class skill that opens next, for the level-up screen: "Next: Dramatic Entrance at level 6, Might 14
## (you have 11 before gear)." "" when none is left or gates are off.
static func next_text(build: CharacterBuild) -> String:
	if not active():
		return ""
	var best: StringName = &""
	for id in build.skill_pool():
		if build.knows(id) or missing(build, id).is_empty():
			continue
		if best == &"" or level_for(build, id) < level_for(build, best):
			best = id
	if best == &"":
		return ""
	return "Next class skill: %s, needs %s." % [GameContent.skill(best).display_name, " and ".join(missing(build, best))]
