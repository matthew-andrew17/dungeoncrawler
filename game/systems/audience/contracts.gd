class_name Contracts
extends RefCounted
## Form 7B (The Bureau's show quest, OrgDefinition.contracts): each floor comes with a checklist of
## contract objectives, rolled from the floor seed, paid in gold to every contestant at the stairs, and
## a Silver box when the whole form is filed. Pure: RunDirector feeds the floor's counters in
## (`counters`: kills, potions, damage, props, ambushes, clock_left) and reads the result here.

## id -> title, text ("{n}" is the target), counter, at_most (a limit you must stay under, judged at
## the stairs) or at least, and the target as base + per_depth * (depth - 1).
const KINDS := {
	"pest_control": {"title": "Pest Control", "text": "Remove {n} hostiles from the premises.", "counter": "kills", "at_most": false, "base": 8, "per_depth": 2},
	"dry_shift": {"title": "No Refreshments On Duty", "text": "Reach the exit without drinking a potion.", "counter": "potions", "at_most": true, "base": 0, "per_depth": 0},
	"injury_report": {"title": "Workplace Injury Report", "text": "Take no more than {n} damage on this floor.", "counter": "damage", "at_most": true, "base": 90, "per_depth": 20},
	"asset_audit": {"title": "Asset Audit", "text": "Break {n} crates, chests or furniture for inspection.", "counter": "props", "at_most": false, "base": 3, "per_depth": 0},
	"punctuality": {"title": "Punctuality", "text": "Reach the exit with {n} seconds left on the strike timer.", "counter": "clock_left", "at_most": false, "base": 90, "per_depth": 0},
	"discretion": {"title": "Discretion", "text": "Land {n} hits on residents who never saw you coming.", "counter": "ambushes", "at_most": false, "base": 3, "per_depth": 1},
}
const COUNTERS: Array[String] = ["kills", "potions", "damage", "props", "ambushes", "clock_left"]

## This floor's form (set by RunDirector at floor start; read by the HUD and the pause menu).
static var current: Array[Dictionary] = []
## This floor's counters, kept up to date by RunDirector.
static var counters := {}
## Gold per contract filed, per contestant (OrgDefinition.contract_pay, grows with depth).
static var pay := 0


## The floor's contracts: `count` different kinds, picked by a hash of the floor seed (no shared RNG).
static func roll(floor_seed: int, depth: int, count: int) -> Array[Dictionary]:
	var ids: Array = KINDS.keys()
	ids.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:form7b" % floor_seed)
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: String = ids[i]
		ids[i] = ids[j]
		ids[j] = t
	var out: Array[Dictionary] = []
	for i in mini(count, ids.size()):
		var kind: Dictionary = KINDS[ids[i]]
		var target := int(kind.base) + int(kind.per_depth) * maxi(0, depth - 1)
		out.append({"id": ids[i], "title": kind.title, "text": String(kind.text).replace("{n}", str(target)),
			"counter": kind.counter, "at_most": kind.at_most, "target": target})
	return out


## True if the contract is met by these counters (an at-most limit counts as met until it's broken).
## A stamped one (expedite) is met whatever happened.
static func met(contract: Dictionary, values: Dictionary) -> bool:
	if contract.get("stamped", false):
		return true
	var v := float(values.get(contract.counter, 0))
	return v <= float(contract.target) if contract.at_most else v >= float(contract.target)


## "3 / 10", "0 potions", ... for the checklist.
static func progress(contract: Dictionary, values: Dictionary) -> String:
	if contract.get("stamped", false):
		return "Stamped"
	var v := int(values.get(contract.counter, 0))
	match String(contract.counter):
		"potions":
			return "%d drunk" % v
		"clock_left":
			return "%d s left" % v
		"damage":
			return "%d / %d taken" % [v, int(contract.target)]
	return "%d / %d" % [mini(v, int(contract.target)), int(contract.target)]


static func start_floor(org: OrgDefinition, floor_seed: int, depth: int) -> void:
	counters = {}
	for c in COUNTERS:
		counters[c] = 0
	if org == null or org.contracts <= 0:
		current = []
		pay = 0
		return
	current = roll(floor_seed, depth, org.contracts)
	pay = org.contract_pay + org.contract_pay_per_depth * maxi(0, depth - 1)


## Expedited Filing: stamps one contract as met, first one that isn't, else a limit that could still be broken.
## Returns its title, or "" when there's nothing worth stamping.
static func expedite() -> String:
	var open := current.filter(func(c: Dictionary) -> bool: return not met(c, counters))
	if open.is_empty():
		open = current.filter(func(c: Dictionary) -> bool:
			return not c.get("stamped", false) and (c.at_most or c.counter == "clock_left"))
	if open.is_empty():
		return ""
	open[0]["stamped"] = true
	return str(open[0].title)


static func filed(values: Dictionary) -> int:
	var n := 0
	for c in current:
		if met(c, values):
			n += 1
	return n
