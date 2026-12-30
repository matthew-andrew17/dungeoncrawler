class_name Casting
extends RefCounted
## What the Casting Call and the promotion screen say about a class (pure; unit tested). A card, for CastingStage:
## {title, color, logo: class id, class_id (whose kit the performer shows), tag, pitch, kit: [{label, skill, icon: a CardArt key}],
## traits: [{label, value}] (attributes by TRAIT_LEVEL), good / bad: lines, fine: text, paths: [class id]}.

## The attribute bars show what the class adds by this level (its bonus plus its growth).
const TRAIT_LEVEL := 10


static func cards(classes: Array) -> Array:
	var out: Array = []
	for c: ClassDefinition in classes:
		out.append(base_card(c))
	return out


static func base_card(c: ClassDefinition) -> Dictionary:
	var card := _card(c)
	card.tag = ModifierText.LABELS.get(c.main_attribute(), String(c.main_attribute()))
	card.pitch = (c.role_text + " " + c.stagger_text()).strip_edges()
	card.kit = kit(c, "FIRST SKILL, NEXT LEVEL")
	card.traits = traits(c)
	card.paths = SkillTree.subclasses_of(c.id).map(func(s: ClassDefinition) -> StringName: return s.id)
	return card


static func subclass_card(c: ClassDefinition) -> Dictionary:
	var card := _card(c)
	var base := GameContent.get_class_def(c.promotes_from)
	card.tag = "from %s" % base.display_name if base else ""
	card.pitch = (c.fantasy_text + " " + c.stagger_text()).strip_edges()
	card.kit = kit(c, "NEW SKILL")
	for id in c.skill_pool:
		if id != c.starting_skill:
			(card.kit as Array).append(_kit_row("FROM LEVEL-UPS", id))
	card.good = Promotion.bonus_lines(c)
	card.bad = Promotion.downside_lines(c)
	card.fine = c.downside_text
	return card


## Turning the promotion down: the class you have, unchanged.
static func stay_card(base: ClassDefinition) -> Dictionary:
	var card := _card(base)
	card.title = "Stay %s" % base.display_name
	card.tag = "decline"
	card.pitch = "Decline the paperwork. You keep the kit you walked in with."
	card.kit = kit(base, "FIRST SKILL")
	card.good = PackedStringArray(["No downside"])
	card.bad = PackedStringArray(["No bonus"])
	card.fine = "No second chances, either."
	return card


static func _card(c: ClassDefinition) -> Dictionary:
	return {"title": c.display_name, "color": c.accent, "logo": c.id, "class_id": c.id, "tag": "", "pitch": "",
		"kit": [], "traits": [], "good": PackedStringArray(), "bad": PackedStringArray(), "fine": "", "paths": []}


static func kit(c: ClassDefinition, skill_label: String) -> Array:
	var bases := GameContent.item_bases()
	var attack := _kit_row("ATTACK", c.starting_attack(bases))
	var weapon := bases.get(c.starting_weapon) as ItemBaseDefinition
	if weapon:
		attack.icon = String(weapon.family)
	var rows: Array = [attack]
	if c.dodge_skill != &"":
		rows.append(_kit_row("DODGE", c.dodge_skill))
	if c.starting_skill != &"":
		rows.append(_kit_row(skill_label, c.starting_skill))
	return rows


static func _kit_row(label: String, id: StringName) -> Dictionary:
	var skill := GameContent.skill(id)
	return {"label": label, "skill": id, "icon": String(skill.delivery) if skill else ""}


static func traits(c: ClassDefinition) -> Array:
	var out: Array = []
	for stat in Attributes.ALL:
		out.append({"label": str(ModifierText.LABELS.get(stat, String(stat))),
			"value": c.attribute_bonus(stat) + floori(c.growth(stat) * (TRAIT_LEVEL - 1) + 0.001)})
	return out


## A description's opening sentence: what the thing is, before the small print.
static func first_sentence(text: String) -> String:
	for i in range(1, text.length()):
		if text[i - 1] in [".", "!", "?"] and text[i] == " ":
			return text.left(i)
	return text
