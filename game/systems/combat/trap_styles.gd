class_name TrapStyles
extends RefCounted
## The floor trap each set uses (BiomeDefinition.trap_style; drawn and run by SpikeTrap). Playtest
## 2026-12-16: one office spike plate on every set read wrong, so each set gets a trap that belongs
## there. Every trap is a plate you trigger by standing on it and that telegraphs before it goes off;
## the heavy ones take longer to warn you (AGENTS rule 9). Pure data, so the validator can check it.
##
## Fields: name (what the System AI calls it), damage (x SpikeTrap.DAMAGE), radius (x the hit radius),
## telegraph (seconds), knockback (x SpikeTrap.KNOCKBACK), status (Actor.apply_status keys) and the
## damage type.

const DEFAULT := &"waiver"

const STYLES := {
	&"waiver": {"name": "Liability Waiver Plate", "damage": 1.0, "radius": 1.0, "telegraph": 0.6, "knockback": 1.0,
		"status": {}, "type": &"physical"},
	&"steam_vent": {"name": "Pressure Relief Grate", "damage": 0.5, "radius": 1.15, "telegraph": 0.7, "knockback": 0.6,
		"status": {"burn_dps": 3.0, "burn_time": 1.5}, "type": &"fire"},
	&"strap_snare": {"name": "Ratchet Strap Snare", "damage": 0.5, "radius": 1.0, "telegraph": 0.5, "knockback": 0.0,
		"status": {"root_time": 1.2}, "type": &"physical"},
	&"turntable": {"name": "Display Turntable", "damage": 0.7, "radius": 1.2, "telegraph": 0.6, "knockback": 3.0,
		"status": {}, "type": &"physical"},
	&"bone_spikes": {"name": "Ossuary Floor Spikes", "damage": 0.9, "radius": 1.0, "telegraph": 0.6, "knockback": 1.0,
		"status": {"bleed_dps": 3.0, "bleed_time": 2.0}, "type": &"physical"},
	&"floorboard": {"name": "Loose Floorboard", "damage": 0.8, "radius": 0.9, "telegraph": 0.5, "knockback": 1.2,
		"status": {"slow": 0.5, "slow_time": 1.5}, "type": &"physical"},
	&"mantrap": {"name": "Gamekeeper's Mantrap", "damage": 1.0, "radius": 0.9, "telegraph": 0.45, "knockback": 0.0,
		"status": {"root_time": 1.0, "bleed_dps": 2.0, "bleed_time": 2.0}, "type": &"physical"},
	&"chip_pan": {"name": "Chip Pan Flare", "damage": 0.5, "radius": 1.3, "telegraph": 0.75, "knockback": 0.5,
		"status": {"burn_dps": 5.0, "burn_time": 2.5}, "type": &"fire"},
	&"guillotine": {"name": "Paper Guillotine", "damage": 1.5, "radius": 0.85, "telegraph": 0.85, "knockback": 0.8,
		"status": {"bleed_dps": 2.0, "bleed_time": 2.0}, "type": &"physical"},
	&"deadfall": {"name": "Poacher's Deadfall", "damage": 1.3, "radius": 1.1, "telegraph": 0.8, "knockback": 1.4,
		"status": {"slow": 0.4, "slow_time": 1.2}, "type": &"blunt"},
	&"garden_rake": {"name": "Upturned Rake", "damage": 0.7, "radius": 0.9, "telegraph": 0.4, "knockback": 1.6,
		"status": {"stun_time": 0.4}, "type": &"blunt"},
	&"falling_hod": {"name": "Unsecured Hod", "damage": 1.6, "radius": 1.2, "telegraph": 0.9, "knockback": 1.5,
		"status": {"slow": 0.3, "slow_time": 1.0}, "type": &"physical"},
	&"coal_hole": {"name": "Coal Hole Cover", "damage": 1.1, "radius": 1.05, "telegraph": 0.7, "knockback": 1.8,
		"status": {"slow": 0.4, "slow_time": 1.5}, "type": &"blunt"},
}

const STATUS_KEYS := ["burn_dps", "burn_time", "bleed_dps", "bleed_time", "slow", "slow_time", "root_time", "stun_time"]


static func get_style(id: StringName) -> Dictionary:
	return STYLES.get(id, STYLES[DEFAULT])


static func display_name(id: StringName) -> String:
	return str(get_style(id).name)


## Problems with the table (empty = fine). Heavy hits must warn: damage x1.2 or more needs a 0.75 s+ telegraph.
static func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	for id: StringName in STYLES:
		var s: Dictionary = STYLES[id]
		for key in ["name", "damage", "radius", "telegraph", "knockback", "status", "type"]:
			if not s.has(key):
				errors.append("%s: missing %s" % [id, key])
		if errors.size() > 0:
			continue
		if float(s.damage) <= 0.0 or float(s.radius) <= 0.0 or float(s.telegraph) <= 0.0:
			errors.append("%s: damage, radius and telegraph must be positive" % id)
		if float(s.damage) >= 1.2 and float(s.telegraph) < 0.75:
			errors.append("%s: a heavy trap (x%.1f) needs a telegraph of 0.75 s or more" % [id, float(s.damage)])
		for key: String in (s.status as Dictionary):
			if not STATUS_KEYS.has(key):
				errors.append("%s: unknown status key %s" % [id, key])
	return errors
