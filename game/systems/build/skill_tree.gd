class_name SkillTree
extends RefCounted
## The Field Guide's Skill Tree page (pure; unit tested): every class's kit and skill tree, then the
## general skills, as indented rows. Which entries are named is up to FieldNotes.skills (discovery);
## this only lays out where everything comes from.

## Row roles: a class's weapon signature, its dodge, its starting skill, a tree skill, a general skill.
const WEAPON := &"weapon"
const DODGE := &"dodge"
const START := &"start"
const TREE := &"tree"
const GENERAL := &"general"


## [{"id": class id or &"general", "title", "source", "color", "rows": [{"id", "depth", "role", "note"}]}]:
## classes in Casting Call order (the unclassed kit first), then the general skills.
static func groups(casting_floor: int = 2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var classes: Array = GameContent.classes().values()
	classes.sort_custom(func(a: ClassDefinition, b: ClassDefinition) -> bool: return a.order < b.order)
	for c: ClassDefinition in classes:
		if not c.is_subclass():  # subclasses hang under their base's tree
			out.append(_class_group(c, casting_floor))
	var general := {"id": &"general", "title": "GENERAL SKILLS", "color": Color(0.85, 0.85, 0.95),
		"source": "Any class: level-up cards, or a license from the Green Room concierge.", "rows": []}
	general.rows = _tree_rows(GameContent.generic_skills(), GENERAL)
	out.append(general)
	return out


static func _class_group(c: ClassDefinition, casting_floor: int) -> Dictionary:
	var rows: Array[Dictionary] = []
	var families: Array = c.signature_attacks.keys()
	families.sort()
	for family: Variant in families:
		rows.append({"id": StringName(c.signature_attacks[family]), "depth": 0, "role": WEAPON,
			"note": "Signature attack with %s weapons" % String(family)})
	if c.signature_attacks.is_empty() and c.starting_weapon != &"":
		var base := GameContent.item_bases().get(c.starting_weapon) as ItemBaseDefinition
		if base and base.basic_attack != &"":
			rows.append({"id": base.basic_attack, "depth": 0, "role": WEAPON, "note": "Your starting weapon's attack"})
	if c.dodge_skill != &"":
		rows.append({"id": c.dodge_skill, "depth": 0, "role": DODGE, "note": "Dodge button"})
	var pool := c.skill_pool.duplicate()
	if c.starting_skill != &"" and not pool.has(c.starting_skill):
		pool.push_front(c.starting_skill)
	# Subclass skills join the pool: their `requires` hangs them under the base's skills.
	var promo := {}
	for sub in subclasses_of(c.id):
		for id in sub.skill_pool:
			if not pool.has(id):
				pool.append(id)
				promo[id] = sub.display_name
	rows.append_array(_tree_rows(pool, TREE, c.starting_skill, promo))
	var source := ("Pick at the Casting Call (floor %d)." % casting_floor) if c.selectable else "Before the Casting Call."
	var subs := subclasses_of(c.id)
	if not subs.is_empty():
		var names := PackedStringArray()
		for sub in subs:
			names.append(sub.display_name)
		source += " Promotion halfway through a season: %s." % ", ".join(names)
	return {"id": c.id, "title": c.display_name.to_upper(), "source": source, "color": c.accent, "rows": rows}


## Depth-first: roots (no requirement inside this set) in order, each followed by what it unlocks.
static func _tree_rows(ids: Array, role: StringName, starting: StringName = &"", promo: Dictionary = {}) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id: StringName in ids:
		var def := GameContent.skill(id)
		if def and (def.requires == &"" or not ids.has(def.requires)):
			_add_branch(rows, ids, def, 0, role, starting, promo)
	return rows


## The subclasses of a base class, in order.
static func subclasses_of(base_id: StringName) -> Array[ClassDefinition]:
	var out: Array[ClassDefinition] = []
	for c: ClassDefinition in GameContent.classes().values():
		if c.promotes_from == base_id:
			out.append(c)
	out.sort_custom(func(a: ClassDefinition, b: ClassDefinition) -> bool: return a.order < b.order)
	return out


static func _add_branch(rows: Array[Dictionary], ids: Array, def: SkillDefinition, depth: int, role: StringName,
		starting: StringName, promo: Dictionary = {}) -> void:
	var is_start := def.id == starting
	var note := "Starting skill" if is_start else ("Level-up cards" if role == TREE else "")
	if promo.has(def.id):
		note = "%s promotion, then level-up cards" % promo[def.id]
	rows.append({"id": def.id, "depth": depth, "role": START if is_start else role, "note": note})
	for id: StringName in ids:
		var child := GameContent.skill(id)
		if child and child.requires == def.id and child.id != def.id:
			_add_branch(rows, ids, child, depth + 1, role, starting, promo)


## Grid positions for the graphical tree: the kit (weapon signatures, dodge) on tier 0, then each skill
## on tier depth + 1 (depth when there is no kit). Leaves take columns left to right, a parent sits
## centred over what it unlocks, and the kit and tree bands are centred on the wider one.
## {"nodes": [{"row", "tier", "col" (float), "parent" (skill id or &"")}], "cols", "tiers"}.
static func layout(rows: Array) -> Dictionary:
	var kit: Array = []
	var tree: Array = []
	for r: Dictionary in rows:
		if r.role == WEAPON or r.role == DODGE:
			kit.append(r)
		else:
			tree.append(r)
	var offset := 0 if kit.is_empty() else 1
	var tree_nodes: Array = []
	var stack: Array = []
	for r: Dictionary in tree:
		var d := mini(int(r.depth), stack.size())
		stack.resize(d)
		var parent: Variant = stack[d - 1] if d > 0 else null
		var node := {"row": r, "tier": d + offset, "col": 0.0, "parent": parent.row.id if parent else &"", "children": []}
		if parent:
			parent.children.append(node)
		stack.append(node)
		tree_nodes.append(node)
	var leaves := 0
	for n: Dictionary in tree_nodes:
		if n.children.is_empty():
			n.col = float(leaves)
			leaves += 1
	for i in range(tree_nodes.size() - 1, -1, -1):
		var n: Dictionary = tree_nodes[i]
		if not n.children.is_empty():
			var sum := 0.0
			for c: Dictionary in n.children:
				sum += float(c.col)
			n.col = sum / n.children.size()
	var cols := maxi(1, maxi(leaves, kit.size()))
	var nodes: Array[Dictionary] = []
	var tiers := 0
	for i in kit.size():
		nodes.append({"row": kit[i], "tier": 0, "col": i + (cols - kit.size()) * 0.5, "parent": &""})
		tiers = 1
	for n: Dictionary in tree_nodes:
		nodes.append({"row": n.row, "tier": n.tier, "col": float(n.col) + (cols - leaves) * 0.5, "parent": n.parent})
		tiers = maxi(tiers, int(n.tier) + 1)
	return {"nodes": nodes, "cols": cols, "tiers": tiers}