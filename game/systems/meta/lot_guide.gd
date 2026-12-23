class_name LotGuide
extends RefCounted
## Who does what in The Lot (playtest 2026-12-23: "vendors are unclear"). One row per vendor: its plain
## name, what you go there for in a few words, its emblem (LotIconMeta) and where it stands. The signs over
## the buildings, the signposts, the map, the menus' headings and the Studio Tour's directory all read this
## table, so a vendor is described the same way everywhere. Pure; unit tested.

## id -> {name, purpose (a few words, over the building), about (a sentence, in the directory), icon, district}.
const VENDORS := {
	&"stage_door": {"name": "Stage Door", "purpose": "Start or resume a season", "icon": &"stage", "district": "Soundstages",
		"about": "Pick a show, a species and a season, check your starting kit, then go on air."},
	&"accounts_payable": {"name": "Accounts Payable", "purpose": "Buy permanent unlocks", "icon": &"unlocks", "district": "Front Office",
		"about": "Classes, species, shows and perks. Bought once with Residuals, yours for every season after."},
	&"wall_of_fame": {"name": "Wall of Fame", "purpose": "Your record and retirees", "icon": &"fame", "district": "Front Office",
		"about": "Your Fame and title, how each show has gone, and everyone who has retired."},
	&"merch_store": {"name": "Merch Store", "purpose": "Gear for your next season", "icon": &"merch", "district": "Commissary",
		"about": "Start the next season holding a copy of a retiree's best item, and flaming arrows."},
	&"craft_services": {"name": "Craft Services", "purpose": "Potions for your next season", "icon": &"craft", "district": "Commissary",
		"about": "Start the next season with extra health and mana potions."},
	&"tavern": {"name": "Tavern", "purpose": "A season-long buff, and gossip", "icon": &"tavern", "district": "Commissary",
		"about": "One dish a season: a buff that lasts the whole of the next one. The barman hears things, too."},
	&"prop_master": {"name": "Prop Master", "purpose": "Sells a Network Door key", "icon": &"props", "district": "Backlot",
		"about": "Sells one of the two keys to the Network Door. Sets up once a Gravemark season goes far enough."},
	&"network_door": {"name": "Network Door", "purpose": "Locked: needs two keys", "icon": &"network", "district": "Backlot",
		"about": "The studio's big secret. Bring both keys to open it for Residuals and Fame."},
	&"studio_tour": {"name": "Studio Tour", "purpose": "Who does what, and how it works", "icon": &"tour", "district": "Plaza",
		"about": "This directory, and how seasons, pay and retirement work."},
	&"vat": {"name": "The Vat", "purpose": "Play the campaign", "icon": &"vat", "district": "Staff only",
		"about": "Dr. Vask's Continuity Engine. Grows a contestant who gets back up: the campaign."},
}
## Directory order: where you spend first, then the rest.
const DIRECTORY: Array[StringName] = [&"stage_door", &"accounts_payable", &"merch_store", &"craft_services", &"tavern",
	&"wall_of_fame", &"prop_master", &"network_door"]
## What each district is for (its signpost's second line).
const DISTRICTS := {
	"SOUNDSTAGES": {"purpose": "Go on air", "vendors": [&"stage_door"]},
	"FRONT OFFICE": {"purpose": "Unlocks and records", "vendors": [&"accounts_payable", &"wall_of_fame"]},
	"COMMISSARY": {"purpose": "Gear, potions and meals", "vendors": [&"merch_store", &"craft_services", &"tavern"]},
	"BACKLOT": {"purpose": "The Network's secrets", "vendors": [&"prop_master", &"network_door"]},
}


static func vendor(id: StringName) -> Dictionary:
	return VENDORS.get(id, {})


static func purpose(id: StringName) -> String:
	return str(vendor(id).get("purpose", ""))


static func icon(id: StringName) -> StringName:
	return StringName(vendor(id).get("icon", &""))


## A vendor's state in a word or two, and whether it needs something from you:
## {text, kind: &"open" | &"hire" | &"closed" | &"done"}. A facility nobody staffs is "hire" when a retiree could
## take the job today, "closed" when nobody is free.
static func state(p: Profile, id: StringName) -> Dictionary:
	if MetaRules.STAFFED.has(id):
		if p.facility_tier(id) > 0:
			return {"text": "Open", "kind": &"open"}
		var free := not p.looking_for_work().is_empty()
		if MetaRules.TEMP_DESK.has(id):
			return {"text": "Temp desk", "kind": &"hire" if free else &"open"}
		return {"text": "Closed: hire staff", "kind": &"hire"} if free else {"text": "Closed: no staff", "kind": &"closed"}
	match id:
		&"prop_master":
			if not p.prop_master_open():
				return {"text": "Not built yet", "kind": &"closed"}
			return {"text": "Sold out", "kind": &"done"} if p.has_key(MetaRules.PROP_MASTER_KEY) else {"text": "Open", "kind": &"open"}
		&"network_door":
			if p.has_key(MetaRules.NETWORK_OPENED):
				return {"text": "Opened", "kind": &"done"}
			var held := MetaRules.NETWORK_KEYS.filter(func(k: StringName) -> bool: return p.has_key(k)).size()
			return {"text": "%d of %d keys" % [held, MetaRules.NETWORK_KEYS.size()], "kind": &"open" if p.network_ready() else &"closed"}
	return {"text": "Open", "kind": &"open"}


## How many things you could buy at a vendor right now with what you hold.
static func affordable(p: Profile, id: StringName) -> int:
	var n := 0
	match id:
		&"accounts_payable":
			for def: UnlockDefinition in GameContent.unlock_list():
				if p.unlock_blocker(def) == "":
					n += 1
		&"merch_store":
			for i in p.retirees.size():
				if p.preorder_blocker(i) == "":
					n += 1
			n += _loadout_affordable(p, id)
		&"craft_services":
			n = _loadout_affordable(p, id)
		&"tavern":
			for dish: StringName in MetaRules.TAVERN_MENU:
				if p.tavern_blocker(dish) == "":
					n += 1
		&"prop_master":
			if p.prop_master_open() and not p.has_key(MetaRules.PROP_MASTER_KEY) and p.residuals >= MetaRules.PROP_MASTER_COST:
				n = 1
	return n


static func _loadout_affordable(p: Profile, facility: StringName) -> int:
	var n := 0
	for id: StringName in MetaRules.LOADOUT:
		if StringName(MetaRules.LOADOUT[id].get("facility", &"")) == facility and p.loadout_blocker(id) == "":
			n += 1
	return n


## What a staffed facility sells at each tier, for its Staff page: one line per tier, from the same tables
## the shops use. A tier that adds nothing says so.
static func tier_lines(facility: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	for tier in range(1, MetaRules.MAX_TIER + 1):
		var adds := PackedStringArray()
		match facility:
			&"accounts_payable":
				for def: UnlockDefinition in GameContent.unlock_list():
					if def.staff_tier == tier and not def.is_earned():
						adds.append(short_name(def))
			&"merch_store":
				adds.append("%s copies" % Item.RARITY_NAMES[MetaRules.replica_rarity_cap(tier)])
			&"tavern":
				for id: StringName in MetaRules.TAVERN_MENU:
					if int(MetaRules.TAVERN_MENU[id].tier) == tier:
						adds.append(str(MetaRules.TAVERN_MENU[id].name))
		for id: StringName in MetaRules.LOADOUT:
			var entry: Dictionary = MetaRules.LOADOUT[id]
			if StringName(entry.get("facility", &"")) == facility and int(entry.tier) == tier:
				adds.append(str(entry.name))
		out.append(", ".join(adds) if not adds.is_empty() else "nothing new")
	return out


## An unlock's name without its "Class: " / "Species: " / "Show: " prefix (the menu's tab already says it).
static func short_name(def: UnlockDefinition) -> String:
	return def.display_name.get_slice(": ", 1) if def.display_name.contains(": ") else def.display_name


## Problems with the table (unit test): text that fits its sign, icons that exist, districts that add up.
static func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	for id: StringName in VENDORS:
		var v: Dictionary = VENDORS[id]
		for field: String in ["name", "purpose", "about", "district"]:
			if str(v.get(field, "")) == "":
				errors.append("%s: needs a %s" % [id, field])
		if str(v.get("purpose", "")).length() > 34:
			errors.append("%s: the purpose is too long for its sign" % id)
		if not LotIconMeta.ORDER.has(StringName(v.get("icon", &""))):
			errors.append("%s: no icon '%s'" % [id, v.get("icon", "")])
	for name: String in DISTRICTS:
		for id: StringName in DISTRICTS[name].vendors:
			if str(vendor(id).get("district", "")).to_upper() != name:
				errors.append("%s: listed in %s but stands elsewhere" % [id, name])
	for facility in MetaRules.STAFFED:
		if not DIRECTORY.has(facility):
			errors.append("%s: missing from the directory" % facility)
	return errors
