class_name LootBox
extends RefCounted
## Loot boxes (GAME_DESIGN §5): awarded for achievements, boss kills, patron favour tiers and viral
## finishers; banked unopened on the contestant and opened at the Green Room terminal (Loot Boxes
## tab) with a little ceremony. Five tiers; being at Must-See hype or better when one is awarded
## upgrades it a tier. Rolls are pure (unit tested); the director hands out the contents.

enum Tier { BRONZE, SILVER, GOLD, PLATINUM, LEGENDARY }

const NAMES: Array[String] = ["Bronze Participation Box", "Silver Mediocrity Box", "Gold Sponsor Crate",
	"Platinum Prestige Chest", "Legendary Lootbox"]
const SHORT: Array[String] = ["Bronze", "Silver", "Gold", "Platinum", "Legendary"]
const COLORS: Array[Color] = [Color(0.8, 0.5, 0.3), Color(0.78, 0.8, 0.86), Color(1.0, 0.82, 0.3),
	Color(0.6, 0.95, 1.0), Color(1.0, 0.45, 0.9)]
const BLURBS: Array[String] = [
	"Contains: something. Probably. The odds are printed inside.",
	"Statistically better than bronze. Emotionally identical.",
	"Sponsored by a brand you will be legally required to thank.",
	"Prestige! Glamour! A non-zero chance of an Epic! (Odds: classified.)",
	"Regulated as gambling in fourteen countries. This dungeon is not a country.",
]
## Per tier: gold range, healing potions (guaranteed, then a chance of one more), mana potion chance, rejuvenation potion,
## special ammo bundles, item rarity minimums (one item per entry; -1 = a coin flip for a Common+).
const TABLE := [
	{"gold": Vector2i(15, 35), "potions": 0, "potion_chance": 0.4, "mana_chance": 0.2, "ammo": 0, "items": [-1]},
	{"gold": Vector2i(30, 60), "potions": 0, "potion_chance": 0.7, "mana_chance": 0.35, "ammo": 1, "items": [1]},
	{"gold": Vector2i(50, 100), "potions": 1, "potion_chance": 0.5, "mana_chance": 0.5, "ammo": 1, "items": [2]},
	{"gold": Vector2i(80, 160), "potions": 1, "potion_chance": 0.8, "mana_chance": 0.7, "rejuv": &"rejuv_1", "ammo": 2, "items": [2, 1]},
	{"gold": Vector2i(150, 250), "potions": 2, "potion_chance": 1.0, "mana_chance": 1.0, "rejuv": &"rejuv_2", "ammo": 2, "items": [3, 2]},
]
## Hype at or above this when a box is awarded upgrades it one tier.
## Extra chance that a Legendary from a Platinum or better box is a Celebrity unique.
const UNIQUE_BONUS := 0.3
const HYPE_UPGRADE_AT := 75.0


static func name_of(tier: int) -> String:
	return NAMES[clampi(tier, 0, NAMES.size() - 1)]


static func color_of(tier: int) -> Color:
	return COLORS[clampi(tier, 0, COLORS.size() - 1)]


## The tier actually awarded, given the contestant's hype at the time.
static func award_tier(tier: int, hype: float) -> int:
	return clampi(tier + (1 if hype >= HYPE_UPGRADE_AT else 0), Tier.BRONZE, Tier.LEGENDARY)


## Rolls a box: {gold, potions: Array[StringName] (Potions ids), ammo (bundles), items: Array[Item]}. Gold before the
## org's loot multiplier.
static func open(tier: int, rng: RandomNumberGenerator, depth: int, bases: Array, affixes: Array,
	families: Array = [], bonus: float = 0.0, classes: Array = [], biome: StringName = &"", uniques: Array = []) -> Dictionary:
	var row: Dictionary = TABLE[clampi(tier, 0, TABLE.size() - 1)]
	var range_: Vector2i = row.gold
	var out := {"gold": rng.randi_range(range_.x, range_.y), "potions": [] as Array[StringName],
		"ammo": int(row.ammo), "items": []}
	var heals := int(row.potions)
	if rng.randf() < float(row.potion_chance):
		heals += 1
	for i in heals:
		out.potions.append(Potions.at_depth(Potions.HEAL, depth))
	if rng.randf() < float(row.mana_chance):
		out.potions.append(Potions.at_depth(Potions.MANA, depth))
	if row.has("rejuv"):
		out.potions.append(row.rejuv)
	for min_rarity: int in row.items:
		if min_rarity < 0 and rng.randf() >= 0.5:
			continue
		var item := LootRoller.roll(rng, depth, bases, affixes, families, bonus, maxi(0, min_rarity), classes, biome, uniques,
			UNIQUE_BONUS if tier >= Tier.PLATINUM else 0.0)
		if item:
			(out.items as Array).append(item)
	return out


## One line per thing inside ("$42", "2x Healing Potion", item names).
static func describe(contents: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	if int(contents.get("gold", 0)) > 0:
		lines.append("$%d" % int(contents.gold))
	lines.append_array(Potions.describe(contents.get("potions", [])))
	for ammo_line: String in contents.get("ammo_lines", []):
		lines.append(ammo_line)
	for item: Item in contents.get("items", []):
		lines.append(item.name)
	return lines
