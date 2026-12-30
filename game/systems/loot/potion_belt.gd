class_name PotionBelt
extends RefCounted
## A contestant's potion belt: four columns, one button each. A column holds one family (Potions.FAMILIES), as many
## bottles as the belt has rows; the button drinks the bottom one and the rest move down. A potion picked up goes
## on a column of its own family first, then opens an empty one, but never the last one another family still needs:
## a rare purple bottle is never left on the floor because of a third column of red. Pure data; unit tested.

const COLUMNS := 4
const BASE_ROWS := 3
## Each Bandolier (CharacterBuild.belts) adds a row.
const MAX_ROWS := BASE_ROWS + 2
## The empty columns a family opens, in order: red on the first button, blue on the second, purple on the third.
const OPENS := {
	Potions.HEAL: [0, 2, 3, 1],
	Potions.MANA: [1, 3, 2, 0],
	Potions.REJUV: [2, 3, 1, 0],
}

var rows := BASE_ROWS
## Per column the bottles, the next to be drunk first.
var columns: Array[Array] = [[], [], [], []]


func column(index: int) -> Array:
	return columns[index] if index >= 0 and index < COLUMNS else []


## The bottle this column's button drinks, or &"".
func next(index: int) -> StringName:
	var c := column(index)
	return c[0] if not c.is_empty() else &""


func family_of(index: int) -> StringName:
	return Potions.family(next(index))


## How many of a family are on the belt (&"" = all of them).
func count(family: StringName = &"") -> int:
	var n := 0
	for i in COLUMNS:
		if family == &"" or family_of(i) == family:
			n += columns[i].size()
	return n


## The column this potion would go in, or -1.
func room_for(id: StringName) -> int:
	var family := Potions.family(id)
	if family == &"":
		return -1
	var empty := 0
	var present := {family: true}
	for i in COLUMNS:
		if columns[i].is_empty():
			empty += 1
			continue
		present[family_of(i)] = true
		if family_of(i) == family and columns[i].size() < rows:
			return i
	if count(family) > 0 and empty <= Potions.FAMILIES.size() - present.size():
		return -1
	for i: int in OPENS[family]:
		if columns[i].is_empty():
			return i
	return -1


func add(id: StringName) -> bool:
	var at := room_for(id)
	if at < 0:
		return false
	columns[at].append(id)
	return true


## Takes the bottom bottle off a column; the rest move down.
func take(index: int) -> StringName:
	var id := next(index)
	if id != &"":
		columns[index].pop_front()
	return id


func swap(a: int, b: int) -> void:
	if a == b or mini(a, b) < 0 or maxi(a, b) >= COLUMNS:
		return
	var held: Array = columns[a]
	columns[a] = columns[b]
	columns[b] = held


func clear() -> void:
	columns = [[], [], [], []]


func to_array() -> Array:
	return columns.map(func(c: Array) -> Array: return c.map(func(id: StringName) -> String: return String(id)))


## Loads a saved belt. Anything a hand-edited or newer save got wrong is left out.
func load_array(data: Variant) -> void:
	clear()
	if not data is Array:
		return
	for i in mini(COLUMNS, (data as Array).size()):
		var stored: Variant = (data as Array)[i]
		if not stored is Array:
			continue
		for raw: Variant in stored:
			var id := StringName(str(raw))
			if Potions.has(id) and columns[i].size() < MAX_ROWS and (columns[i].is_empty() or Potions.family(id) == family_of(i)):
				columns[i].append(id)


## The belt for a save from before belts, which only counted potions.
static func from_counts(heals: int, manas: int) -> Array:
	var belt := PotionBelt.new()
	belt.rows = MAX_ROWS
	for i in heals:
		belt.add(&"heal_2")
	for i in manas:
		belt.add(&"mana_2")
	return belt.to_array()
