class_name Item
extends RefCounted
## One rolled item. Self-contained (the rolled modifier strings are stored, not re-derived), so a
## saved item keeps its stats even if the data is retuned later. Pure; unit tested.

const SLOTS: Array[StringName] = [&"weapon", &"head", &"body", &"hands", &"feet", &"ring", &"amulet"]
const SLOT_LABELS := {&"weapon": "Weapon", &"head": "Head", &"body": "Body", &"hands": "Hands",
	&"feet": "Feet", &"ring": "Ring", &"amulet": "Amulet"}
enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY, UNIQUE }
const RARITY_NAMES := ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Celebrity"]
const RARITY_COLORS: Array[Color] = [Color("c8c8c8"), Color("6fdc6f"), Color("5fa8ff"), Color("c77dff"), Color("ffb347"), Color("ff6fc8")]
## Random affixes per rarity.
const AFFIX_COUNT := [0, 1, 2, 3, 5, 2]
## The System AI's appraisal, by rarity.
const APPRAISALS := [
	["Appraised value: sentimental, and only to you.", "Mass-produced in a facility I won't name. Rhymes with 'your fault'.",
		"It's an item. Technically. Legally. Barely.", "Previous owner: deceased. Cause: this, probably.",
		"Smells faintly of the last contestant's optimism."],
	["Slightly better than nothing, which is your usual benchmark.", "Someone enchanted this, lost interest, and left.",
		"A modest upgrade. Like you, but with ambition.", "It glows a little. Don't lick it."],
	["Rare! The viewers will assume you bought it.", "Genuinely useful. I've flagged it for review.",
		"Rare enough to be stolen from you in a later floor. Probably by me.", "This was meant for a better contestant. They died. Enjoy."],
	["Epic. My legal team has questions about how you got this.", "The sponsors want it back. I told them to wait; you won't be using it long.",
		"It hums. That's either magic or a recall notice."],
	["Legendary. I'm required by contract to sound impressed. Wow.", "One of a kind. I checked. I tried to delete the others; it didn't take.",
		"Do not die holding this. The paperwork is unbearable."],
	["Celebrity property. Someone signed for this and it wasn't you.", "Authenticated. Provenance: a studio vault, a lawsuit and a body.",
		"Props department wants it back. Props department can try."],
]
## Gold, the signature line's colour.
const SIGNATURE_COLOR := Color("ffd24a")
## A biome weapon's trick line.
const TRICK_COLOR := Color("ffb98a")
## Who signed the appraisal: the System AI, from whichever department lost the coin toss.
const APPRAISAL_AUTHORS := [
	"The System AI, Appraisals Desk", "The System AI, Loss Prevention", "The System AI, Legal Department",
	"The System AI, Customer Disservice", "The System AI, Quality Assurance (pending)", "The System AI, Office of Mild Regret",
	"The System AI, Inventory Shrinkage Unit",
]

var base: StringName = &""
var slot: StringName = &"weapon"
var family: StringName = &""
var rarity: int = Rarity.COMMON
var name: String = ""
## ModifierText strings: implicits first, then affixes.
var mods: PackedStringArray = []
## Depth it dropped at (sell price, comparisons).
var item_level: int = 1
## Weapons: basic attack speed multiplier from the base (1.0 = normal).
var attack_speed: float = 1.0
## Times a campaign workshop has refitted it: each adds REFIT_GAIN to everything good about it.
const REFIT_MAX := 5
const REFIT_GAIN := 0.1
## A refitted weapon also hits harder, whatever is written on it (increased damage per refit).
const REFIT_WEAPON_DAMAGE := 0.04
var refit: int = 0
## The UniqueDefinition id of a Celebrity unique ("" for ordinary items).
var unique: StringName = &""


func modifiers(source: StringName) -> Array[Modifier]:
	var out := ModifierText.parse_all(mods, source)
	if refit > 0:
		for m in out:
			if m.value > 0.0:
				m.value *= 1.0 + REFIT_GAIN * refit
		if slot == &"weapon":
			out.append(Modifier.new(StatBlock.DAMAGE, Modifier.Kind.INCREASED, REFIT_WEAPON_DAMAGE * refit, source))
	return out


## The name with its refits, "Rusty Sword +2".
func title() -> String:
	return "%s +%d" % [name, refit] if refit > 0 else name


func sell_value() -> int:
	return 3 + 2 * item_level + [0, 4, 10, 22, 45, 90][clampi(rarity, 0, Rarity.UNIQUE)]


func rarity_name() -> String:
	return RARITY_NAMES[clampi(rarity, 0, Rarity.UNIQUE)]


func color() -> Color:
	return RARITY_COLORS[clampi(rarity, 0, Rarity.UNIQUE)]


## The unique's definition (null for ordinary items or one gone from the data).
func unique_def() -> UniqueDefinition:
	return GameContent.uniques().get(unique) as UniqueDefinition if unique != &"" else null


## The signature power id ("" for ordinary items).
func power() -> StringName:
	var def := unique_def()
	return def.signature_id if def else &""


## The gold signature line ("" for ordinary items).
func signature_text() -> String:
	var def := unique_def()
	return def.signature_text if def else ""


## Rough worth for auto-equip and comparisons: rarity first, then depth.
func score() -> float:
	return rarity * 10.0 + item_level * 2.0 + mods.size() + refit * 3.0


## "Speed x0.85 (Slow)" for weapons, "" for everything else.
func speed_text() -> String:
	if slot != &"weapon":
		return ""
	var word := "Normal"
	if attack_speed <= 0.8:
		word = "Sluggish"
	elif attack_speed < 0.95:
		word = "Slow"
	elif attack_speed >= 1.25:
		word = "Frantic"
	elif attack_speed > 1.05:
		word = "Fast"
	return "Speed x%.2f (%s)" % [attack_speed, word]


## The base's System AI description ("" if the base is gone from the data).
func description() -> String:
	var u := unique_def()
	if u:
		return u.description
	var def := GameContent.item_bases().get(base) as ItemBaseDefinition
	return def.description if def else ""


## "Light armour." for armour pieces; "" for everything else.
func weight_text() -> String:
	var def := GameContent.item_bases().get(base) as ItemBaseDefinition
	if def == null or not ItemBaseDefinition.ARMOUR_SLOTS.has(slot):
		return ""
	return "%s armour." % String(def.weight).capitalize()


## A System AI one-liner on this particular copy: picked by rarity, stable for the same item.
func appraisal() -> String:
	var lines: Array = APPRAISALS[clampi(rarity, 0, Rarity.UNIQUE)]
	return lines[absi(hash(name + "|".join(mods))) % lines.size()]


## The appraisal's signature, stable for the same item.
func appraisal_author() -> String:
	return APPRAISAL_AUTHORS[absi(hash("by|" + name + "|".join(mods))) % APPRAISAL_AUTHORS.size()]


## What a weapon's attack button does: "Attack: Sword (melee combo).", plus the class's signature
## version when klass has one for this family. "" for non-weapons.
func attack_text(klass: ClassDefinition = null) -> String:
	if slot != &"weapon":
		return ""
	var def := GameContent.item_bases().get(base) as ItemBaseDefinition
	var text := "Attack: %s." % Item.attack_label(GameContent.skill(def.basic_attack if def else &""))
	var sig := klass.signature_for(family) if klass else &""
	if sig != &"":
		text = "Attack: %s (%s signature)." % [Item.attack_label(GameContent.skill(sig)), klass.display_name]
	return text


## "Sword (melee combo)", "Shortbow (ranged shot, hold to draw)".
static func attack_label(skill: SkillDefinition) -> String:
	if skill == null:
		return "Fists (melee combo)"
	var kind: String = {&"melee_combo": "melee combo", &"projectile": "ranged shot"}.get(skill.delivery, String(skill.delivery))
	if skill.params.has("charge_time"):
		kind += ", hold to draw"
	return "%s (%s)" % [skill.display_name, kind]


## Item details: attack (weapons), speed and the base description, then the appraisal quote on its
## own line and its author on the next.
func flavor_text(klass: ClassDefinition = null) -> String:
	var bits := PackedStringArray()
	if weight_text() != "":
		bits.append(weight_text())
	if attack_text(klass) != "":
		bits.append(attack_text(klass))
	if speed_text() != "":
		bits.append(speed_text() + ".")
	if home_text() != "":
		bits.append(home_text())
	if description() != "":
		bits.append(description())
	bits = PackedStringArray([" ".join(bits)]) if not bits.is_empty() else PackedStringArray()
	bits.append("\"%s\"" % appraisal())
	bits.append("- %s" % appraisal_author())
	var note := margin_note()
	if note != "":
		bits.append("\"%s\" - margin note, the System AI" % note)
	return "\n".join(bits)


## The System AI's scribble on a rare item once its arc has started (SystemArc.margin_note): "" for most.
func margin_note(stage: int = -1) -> String:
	if stage < 0:
		stage = Profile.active.arc_stage() if Profile.active else maxi(0, Profile.arc_override)
	return SystemArc.margin_note(name + "|".join(mods), rarity, stage)


## What a biome weapon does that others don't ("" for everything else).
func trick_text() -> String:
	var def := GameContent.item_bases().get(base) as ItemBaseDefinition
	return WeaponTrick.describe(def.trick) if def else ""


## "Only found in the Sewers." for biome weapons, "" for the rest.
func home_text() -> String:
	var def := GameContent.item_bases().get(base) as ItemBaseDefinition
	if def == null or not def.is_local():
		return ""
	var names := PackedStringArray()
	for b in def.home_biomes:
		names.append(GameContent.biome_name(b))
	return "Only found in %s." % " and ".join(names)


func describe_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if refit <= 0:
		for t in mods:
			out.append(ModifierText.describe_text(t))
		return out
	for m in modifiers(&""):
		out.append(ModifierText.describe(m))
	return out


## What changes if this item replaces `other` (null = an empty slot): one Modifier per stat and kind
## whose total differs, gains and losses alike, in this item's mod order then the other's.
func compare_to(other: Item) -> Array[Modifier]:
	var totals := {}
	var order: Array[String] = []
	for pair: Array in [[modifiers(&""), 1.0], [other.modifiers(&"") if other else ([] as Array[Modifier]), -1.0]]:
		for m: Modifier in pair[0]:
			var key := "%s|%d" % [m.stat, m.kind]
			if not totals.has(key):
				totals[key] = Modifier.new(m.stat, m.kind, 0.0)
				order.append(key)
			(totals[key] as Modifier).value += m.value * float(pair[1])
	var out: Array[Modifier] = []
	for key in order:
		var m: Modifier = totals[key]
		if not is_zero_approx(m.value):
			out.append(m)
	return out


func to_dict() -> Dictionary:
	return {"base": String(base), "slot": String(slot), "family": String(family), "rarity": rarity,
		"name": name, "mods": Array(mods), "level": item_level, "speed": attack_speed, "unique": String(unique), "refit": refit}


static func from_dict(d: Dictionary) -> Item:
	var item := Item.new()
	item.base = StringName(str(d.get("base", "")))
	item.slot = StringName(str(d.get("slot", "weapon")))
	item.family = StringName(str(d.get("family", "")))
	item.rarity = clampi(int(d.get("rarity", 0)), 0, Rarity.UNIQUE)
	item.name = str(d.get("name", "Unlabelled Thing"))
	item.mods = PackedStringArray(d.get("mods", []))
	item.item_level = maxi(1, int(d.get("level", 1)))
	item.unique = StringName(str(d.get("unique", "")))
	item.refit = clampi(int(d.get("refit", 0)), 0, REFIT_MAX)
	var def := GameContent.item_bases().get(item.base) as ItemBaseDefinition
	item.attack_speed = float(d.get("speed", def.attack_speed if def else 1.0))
	return item
