class_name Promotion
extends RefCounted
## Earned subclass promotions (pure; unit tested; docs/CLASS_CONCEPTS.md). Once per contestant, at the
## stairs of the floor `offer_floor(season_floors)` (the first one past the season's halfway point), the
## show offers each of the base class's subclasses plus "stay as you are". A subclass is a ClassDefinition
## with `promotes_from`; CharacterBuild.promote swaps the class and keeps everything else.


## The campaign has no season to be halfway through: from maps of this depth on (the Edge of Wychwood),
## the exit makes the offer.
const CAMPAIGN_DEPTH := 3


## The floor whose stairs open the offer: ceil(season_floors / 2) (5 floors: after floor 3; 8: after floor 4).
static func offer_floor(season_floors: int) -> int:
	return ceili(maxi(1, season_floors) / 2.0)


## Subclasses of a base class, in order.
static func subclasses_of(base_id: StringName) -> Array[ClassDefinition]:
	return SkillTree.subclasses_of(base_id)


## True when this contestant is offered a promotion at the stairs of `depth`: classed, not promoted, not
## declined, their class has subclasses, the offer floor has been reached and it isn't the finale's floor.
static func due(build: CharacterBuild, depth: int, season_floors: int) -> bool:
	if not build.has_class() or build.is_promoted() or build.promotion_declined:
		return false
	if depth < offer_floor(season_floors) or depth >= season_floors:
		return false
	return not subclasses_of(build.klass).is_empty()


## The same for a campaign map's exit (`depth`: CampaignMap.depth).
static func due_in_campaign(build: CharacterBuild, depth: int) -> bool:
	if not build.has_class() or build.is_promoted() or build.promotion_declined or depth < CAMPAIGN_DEPTH:
		return false
	return not subclasses_of(build.klass).is_empty()


## The modifiers split into the bonus (positive) and the downside (negative), as player text.
static func bonus_lines(def: ClassDefinition) -> PackedStringArray:
	return _lines(def, true)


static func downside_lines(def: ClassDefinition) -> PackedStringArray:
	return _lines(def, false)


static func _lines(def: ClassDefinition, good: bool) -> PackedStringArray:
	var out := PackedStringArray()
	for m in ModifierText.parse_all(def.modifiers):
		if (m.value >= 0.0) == good:
			out.append(ModifierText.describe(m))
	return out


## Picker cards for a build: one per subclass, then "Stay <base>". Card i < subclasses.size() promotes.
static func cards(build: CharacterBuild) -> Array:
	var out: Array = []
	var subs := subclasses_of(build.klass)
	for def in subs:
		var skill_names := PackedStringArray()
		for id in def.skill_pool:
			var s := GameContent.skill(id)
			skill_names.append(s.display_name if s else String(id))
		out.append({"title": def.display_name, "color": def.accent, "icon": String(def.promotes_from),
			"text": "%s\nBonus: %s\nNew: %s" % [def.fantasy_text, ", ".join(bonus_lines(def)), ", ".join(skill_names)],
			"warn": "Fine print: %s. %s" % [", ".join(downside_lines(def)), def.downside_text]})
	var base := build.class_def()
	out.append({"title": "Stay %s" % base.display_name, "color": base.accent.darkened(0.3), "icon": String(base.id),
		"text": "Decline the paperwork.\nNo bonus, no downside, no second chances."})
	return out


## Applies card `index` of `cards(build)`: a subclass promotes, the last card declines for good.
static func choose(build: CharacterBuild, index: int) -> bool:
	var subs := subclasses_of(build.klass)
	if index < 0 or index > subs.size():
		return false
	if index == subs.size():
		build.promotion_declined = true
		return true
	return build.promote(subs[index].id)


## What a bot signs: the first subclass (deterministic).
static func bot_choice(build: CharacterBuild) -> int:
	return 0 if not subclasses_of(build.klass).is_empty() else -1
