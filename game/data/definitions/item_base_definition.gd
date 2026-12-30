class_name ItemBaseDefinition
extends Resource
## An item base ("Rusty Longsword", "Hi-Vis Vest"): the slot, family and implicit modifiers every
## copy has. Rarity adds random affixes on top (LootRoller). Text is the System AI's.

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var slot: StringName = &"weapon"
## Weapon family (sword, staff, bow, blunt...) or armor family; smart loot and class affinity use it.
@export var family: StringName = &""
## The class kits this item belongs to (by class id): smart loot and the shop's gear stock lean
## toward them for a contestant playing that class. Empty = generic.
@export var class_affinity: Array[StringName] = []
## ModifierText strings every copy has.
@export var implicits: PackedStringArray = []
## Weapons: how fast the basic attack swings or shoots (x1.0 normal; the ATTACK_SPEED stat multiplies it).
@export_range(0.5, 1.6, 0.05) var attack_speed: float = 1.0
## Weapons: the basic attack (a SkillDefinition marked basic) this weapon performs for anyone who
## wields it. Classes can swap in a signature attack for a family (ClassDefinition.signature_attacks).
@export var basic_attack: StringName = &""
## Doesn't drop above shallower depths than this.
@export var min_depth: int = 1
## False for kit-only bases (class starting weapons nobody should find twice).
@export var drops: bool = true
@export var color: Color = Color.WHITE
## Armour weight (head/body/hands/feet): light trades armour for speed, heavy trades speed for armour.
## The implicits carry the numbers; this labels the tooltip ("Light armour").
@export var weight: StringName = &"medium"
## Biomes this base belongs to (LootRoller.pick_base). Armour drops there twice as often as elsewhere; a weapon
## drops, and is stocked, nowhere else. Empty = no home set.
@export var home_biomes: Array[StringName] = []
## Biome weapons: what this one adds to every attack made with it (WeaponTrick: a HitRiders extra, a burn, a pull...).
@export var trick: Dictionary = {}

const WEIGHTS: Array[StringName] = [&"light", &"medium", &"heavy"]
const ARMOUR_SLOTS: Array[StringName] = [&"head", &"body", &"hands", &"feet"]


## True when this base may turn up on `biome` ("" = a place with no set).
func found_on(biome: StringName) -> bool:
	return not is_local() or home_biomes.has(biome)


## A biome weapon: only its home sets have it.
func is_local() -> bool:
	return slot == &"weapon" and not home_biomes.is_empty()


## skills (id -> SkillDefinition) also checks basic_attack when given.
func validate(skills: Dictionary = {}) -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"" or display_name.strip_edges() == "" or description.strip_edges() == "":
		errors.append("%s: id, display_name and description are required" % who)
	if not Item.SLOTS.has(slot):
		errors.append("%s: unknown slot '%s' (known: %s)" % [who, slot, Item.SLOTS])
	if family == &"":
		errors.append("%s: family is required" % who)
	if implicits.is_empty():
		errors.append("%s: needs at least one implicit modifier" % who)
	for bad in ModifierText.invalid(implicits):
		errors.append("%s: bad implicit '%s'" % [who, bad])
	if slot == &"weapon" and (attack_speed < 0.5 or attack_speed > 1.6):
		errors.append("%s: attack_speed must be 0.5-1.6" % who)
	if slot != &"weapon" and not is_equal_approx(attack_speed, 1.0):
		errors.append("%s: only weapons have an attack_speed" % who)
	if slot == &"weapon" and not skills.is_empty():
		var basic := skills.get(basic_attack) as SkillDefinition
		if basic == null or not basic.basic:
			errors.append("%s: basic_attack '%s' is not a basic attack skill" % [who, basic_attack])
		elif basic.params.has("charge_time") or not basic.breakpoints.is_empty() or basic.mana_cost > 0.0:
			# Anything past a plain swing or shot (charging, rank breakpoints) is a class signature or an earned skill.
			errors.append("%s: basic_attack '%s' must be plain (no charge_time, breakpoints or mana_cost)" % [who, basic_attack])
	if slot != &"weapon" and basic_attack != &"":
		errors.append("%s: only weapons have a basic_attack" % who)
	if not WEIGHTS.has(weight):
		errors.append("%s: weight must be light, medium or heavy" % who)
	if weight != &"medium" and not ARMOUR_SLOTS.has(slot):
		errors.append("%s: only armour slots have a weight" % who)
	if not home_biomes.is_empty() and slot != &"weapon" and not ARMOUR_SLOTS.has(slot):
		errors.append("%s: home_biomes is for weapon and armour bases" % who)
	for b in home_biomes:
		if not ResourceLoader.exists("res://data/biomes/%s.tres" % b):
			errors.append("%s: unknown home biome '%s'" % [who, b])
	if trick.is_empty() == is_local():
		errors.append("%s: a biome weapon needs a trick, and only a biome weapon has one" % who)
	if not trick.is_empty() and not skills.is_empty():
		var attack := skills.get(basic_attack) as SkillDefinition
		for bad in WeaponTrick.validate(trick, attack != null and attack.delivery == &"projectile"):
			errors.append("%s: %s" % [who, bad])
	if min_depth < 1:
		errors.append("%s: min_depth must be at least 1" % who)
	return errors
