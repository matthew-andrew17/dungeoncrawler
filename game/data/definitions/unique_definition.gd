class_name UniqueDefinition
extends Resource
## A Celebrity unique (rarity 5, pink): a named item on an existing base with fixed modifiers and one
## signature power (ItemPowers). LootRoller can upgrade a Legendary into one; each drops at most once a
## season. The description is the System AI's; the signature line may mention the show, lightly.

@export var id: StringName = &""
@export var display_name: String = ""
## An existing ItemBaseDefinition id: it sets the slot, family, implicits and basic attack.
@export var base: StringName = &""
## One hook per signature in ItemPowers.
@export var signature_id: StringName = &""
## The gold line in the tooltip.
@export_multiline var signature_text: String = ""
## ModifierText strings on top of the base's implicits (two random affixes are rolled as well).
@export var fixed_mods: PackedStringArray = []
@export var min_depth: int = 2
## Given by somebody in the campaign (a quest step's `reward`), and never found lying about.
@export var reward_only := false
## Show-runner ids this item turns up on; empty = any show.
@export var orgs: Array[StringName] = []
@export_multiline var description: String = ""
@export var color: Color = Color(1.0, 0.45, 0.78)


func validate(bases: Dictionary = {}) -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"" or display_name.strip_edges() == "" or description.strip_edges() == "" or signature_text.strip_edges() == "":
		errors.append("%s: id, display_name, description and signature_text are required" % who)
	if not ItemPowers.IDS.has(signature_id):
		errors.append("%s: unknown signature_id '%s'" % [who, signature_id])
	if not bases.is_empty() and not bases.has(base):
		errors.append("%s: unknown base '%s'" % [who, base])
	if fixed_mods.is_empty():
		errors.append("%s: needs at least one fixed mod" % who)
	for bad in ModifierText.invalid(fixed_mods):
		errors.append("%s: bad fixed mod '%s'" % [who, bad])
	if min_depth < 1:
		errors.append("%s: min_depth must be at least 1" % who)
	return errors


## The uniques that can still drop: deep enough, on this show, and not found yet this season.
static func available(all: Array, depth: int, org_id: StringName, taken: Array) -> Array:
	var out: Array = []
	for u: UniqueDefinition in all:
		if not u.reward_only and u.min_depth <= depth and (u.orgs.is_empty() or u.orgs.has(org_id)) and not taken.has(String(u.id)):
			out.append(u)
	out.sort_custom(func(a: UniqueDefinition, b: UniqueDefinition) -> bool: return String(a.id) < String(b.id))
	return out
