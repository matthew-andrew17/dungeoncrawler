extends TestCase
## Form 7B (Contracts): rolled from the floor seed, distinct, scaled by depth, judged at the stairs.


func test_roll_is_deterministic_distinct_and_scaled() -> void:
	var a := Contracts.roll(77, 3, 3)
	assert_eq(a, Contracts.roll(77, 3, 3), "same seed, same form")
	assert_eq(a.size(), 3)
	var ids := {}
	for c in a:
		assert_false(ids.has(c.id), "no contract twice on one form")
		ids[c.id] = true
		assert_false(String(c.text).contains("{n}"), "target filled in")
		var kind: Dictionary = Contracts.KINDS[c.id]
		assert_eq(int(c.target), int(kind.base) + int(kind.per_depth) * 2)
	var kinds := {}
	for s in 40:
		for c in Contracts.roll(s, 1, 2):
			kinds[c.id] = true
	assert_eq(kinds.size(), Contracts.KINDS.size(), "every contract kind turns up")


func test_met_and_limits() -> void:
	var cull := {"counter": "kills", "at_most": false, "target": 5}
	var dry := {"counter": "potions", "at_most": true, "target": 0}
	assert_false(Contracts.met(cull, {"kills": 4}))
	assert_true(Contracts.met(cull, {"kills": 5}))
	assert_true(Contracts.met(dry, {"potions": 0}), "a limit holds until it's broken")
	assert_false(Contracts.met(dry, {"potions": 1}))


func test_bureau_runs_contracts_and_others_do_not() -> void:
	var bureau := load("res://data/orgs/bureau.tres") as OrgDefinition
	Contracts.start_floor(bureau, 5, 2)
	assert_eq(Contracts.current.size(), bureau.contracts)
	assert_eq(Contracts.pay, bureau.contract_pay + bureau.contract_pay_per_depth)
	Contracts.start_floor(load("res://data/orgs/velocorp.tres") as OrgDefinition, 5, 2)
	assert_true(Contracts.current.is_empty(), "Velocorp has no Form 7B")
	for k in Contracts.KINDS:
		assert_true(Contracts.COUNTERS.has(String(Contracts.KINDS[k].counter)), "%s counts something RunDirector tracks" % k)
