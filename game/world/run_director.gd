class_name RunDirector
extends Node
## Runs the season's rules on a floor (M2 run loop): strike timer and overtime, floor-clear and
## achievement XP bonuses, autosaves (floor start, first Green Room visit), the Green Room shop,
## run stats and the per-floor benchmark log, and the end of the run (victory or everyone out of
## Sponsor Bailouts). The scene (main.gd) builds the floor; this node only applies rules to it.

const ACHIEVEMENT_XP := 3
## Finding a hidden room is worth a little XP on top of the loot.
const SECRET_XP := 10
const RUN_OVER_DELAY := 2.0
## Overtime: a rig drops near every living contestant this often (seconds), ramping up.
const OVERTIME_INTERVAL := Vector2(2.2, 0.9)
const OVERTIME_RAMP := 60.0
const OVERTIME_SPREAD := 40.0
const GREEN_SPAWN_OFFSETS: Array[Vector2] = [Vector2(0, 14), Vector2(16, 8), Vector2(-16, 8), Vector2(0, 24)]
const STRIKE_LINES := {
	120: "You have two minutes left. The crew has started looking at the set and flexing its fingers.",
	60: "One minute until the crew strikes the set. I won't be stopping them.",
	30: "You have thirty seconds. Find the stairs, or find religion.",
	10: "You have ten seconds. There are hard hats, but they're only for employees.",
	0: "Your time is up. The crew is taking the set down now, and they aren't going to wait for you to get off it.",
}
const CLEAR_LINES := [
	"You've cleared the floor, so there's some extra XP for you. The stairs are still wherever you didn't look.",
	"Everybody on this floor is dead except for you. HR would like a word.",
]

## main.gd: provides next_floor() and on_run_ended(victory).
var game: Node
var run: RunState
var org: OrgDefinition
var plan: FloorPlan
var map: ArenaMap
var world: Node2D
var effects_root: Node2D
var fog: FogOfWar
var clock: StrikeClock
## The campaign being played (CampaignState.current), or null in a roguelike season: no strike clock, no
## season bonuses, Pods checkpoint and the exit travels to the next map.
var campaign: CampaignState
var boss: Boss
var green_room: GreenRoom
var ended := false
## The contestant signed the deed (EventBus.story_choice "sign"): the run ends after the dialogue.
var _signed := false
var _overtime := 0.0
var _rig_timer := 0.0
var _run_over_timer := 0.0
var _floor_time := 0.0
var _floor_damage := 0
var _floor_kills := 0
## Enemies that noticed a contestant this floor (shown with the Gravemark quest rows).
var floor_alerts := 0
## Ambush hits landed by contestants this floor (StealthRules.critics_ambushes).
var floor_ambushes := 0
var _last_hit_by := {}
var _casting_done := false
var _casting_opened := false
var _promotion_queue: Array = []
## This floor's gear stock (rolled on first visit; bought items leave the shelf).
var _stock: Array[Item] = []
var _stock_rolled := false
## The pieces in _stock sold at the showcase price, and (campaign hubs) each item's place on the shelf.
var _showcase: Array[Item] = []
## Seasons: paid restocks on this floor, and how often each contestant ordered a service whose price doubles.
var _restocks := 0
var _orders := {}
var _shelf_places := {}
## Campaign: the contestants (player index) whose saved body has been laid down on this map, if they had one here.
## Until then the record in CampaignState.corpses is all there is of it.
var _bodies_laid := {}
## Seconds into a floor before the Casting Call opens (let the floor title land first).
const CASTING_DELAY := 0.0


func setup(p_game: Node, p_run: RunState, p_org: OrgDefinition, p_plan: FloorPlan, p_map: ArenaMap, p_world: Node2D,
		p_effects: Node2D, p_fog: FogOfWar, built: Dictionary) -> void:
	game = p_game
	run = p_run
	org = p_org
	plan = p_plan
	map = p_map
	world = p_world
	effects_root = p_effects
	fog = p_fog
	boss = built.get("boss") as Boss
	green_room = built.get("green_room") as GreenRoom
	var terminal := built.get("terminal") as ShopTerminal
	if terminal:
		terminal.open_shop = open_shop
	var guild := built.get("guild") as GuildHall
	if guild:
		if not run.checkpoint.get("guild", null) is Dictionary:
			run.checkpoint["guild"] = {}
		guild.ledger = run.checkpoint["guild"]
	campaign = CampaignState.current
	var left := float(run.checkpoint.get("timer_left", -1.0))
	clock = StrikeClock.new(StoryBook.for_run(run).strike_time(org, plan.depth), left)
	Contracts.start_floor(org, plan.floor_seed, plan.depth)


func _ready() -> void:
	name = "RunDirector"
	EventBus.pod_used.connect(_on_pod_used)
	EventBus.campaign_gate_used.connect(_on_gate_used)
	EventBus.side_door_used.connect(_on_side_door_used)
	EventBus.quest_step.connect(func(_depth: int, _id: String, _label: String) -> void: autosave.call_deferred())
	EventBus.player_respawned.connect(_on_player_respawned)
	EventBus.campaign_quest_turned_in.connect(_on_quest_turned_in)
	add_to_group("run_director")
	EventBus.entity_died.connect(_on_entity_died)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.player_died.connect(func(_p: Node) -> void: run.add_stat("deaths"))
	EventBus.bailout_used.connect(func(_p: Node) -> void: run.add_stat("bailouts_used"))
	EventBus.potion_used.connect(func(_p: Node) -> void:
		run.add_stat("potions_used")
		_count("potions"))
	EventBus.finisher_used.connect(func(_p: Node, _k: int) -> void: run.add_stat("finishers"))
	EventBus.item_found.connect(func(_p: Node, _item: Item, result: String) -> void:
		if result != "full":
			run.add_stat("items_found"))
	EventBus.pickup_collected.connect(func(_p: Node, kind: StringName, amount: int) -> void:
		if kind == Pickup.GOLD:
			run.add_stat("gold", amount))
	EventBus.prop_broken.connect(func(_kind: StringName, pos: Vector2) -> void:
		_count("props")
		(run.checkpoint.broken as Array).append(FloorBuilder.prop_key(map.world_to_cell(pos))))
	EventBus.secret_found.connect(func(key: String, _pos: Vector2) -> void:
		(run.checkpoint.broken as Array).append(key)
		run.add_stat("secrets")
		_grant_party_xp(SECRET_XP))
	EventBus.story_found.connect(func(_p: Node, _org: StringName, depth: int) -> void:
		(run.checkpoint.broken as Array).append(FloorBuilder.STORY_KEY)
		if not run.story_found.has(depth):
			run.story_found.append(depth)
			if org.story_box >= 0:
				for p in PlayerRegistry.get_players():
					ShowTracker.award_box(p as PlayerCharacter, org.story_box, "finding the story lead")
		run.add_stat("story_props"))
	EventBus.story_choice.connect(func(key: String) -> void:
		var lines := StoryBook.for_run(run).sign_lines(run.depth) if key == "sign" else []
		if key == "sign":
			_signed = true
			if not lines.is_empty():
				EventBus.story_dialogue.emit(lines, "", ""))
	EventBus.stairs_used.connect(_on_stairs_used)
	EventBus.enemy_alerted.connect(func(_e: Node, _t: Node) -> void: floor_alerts += 1)
	EventBus.green_room_entered.connect(_on_green_room_entered)
	EventBus.achievement_unlocked.connect(func(title: String, _d: String) -> void:
		_grant_party_xp(ACHIEVEMENT_XP)
		if not Achievements.earns_box(title):
			return
		for p in PlayerRegistry.get_players():
			ShowTracker.award_box(p as PlayerCharacter, LootBox.Tier.BRONZE, "Achievement: %s" % title))
	if campaign:
		_restore_corpses.call_deferred()
		# Someone who joins later may have a body here too.
		EventBus.player_spawned.connect(func(_p: Node) -> void: _restore_corpses.call_deferred())
		EventBus.player_corpse_recovered.connect(func(_p: Node) -> void:
			write_players()
			autosave())
		_file_tickets.call_deferred()
	if run.checkpoint.spawn == "start":
		_save("stairs")


func _physics_process(delta: float) -> void:
	if ended:
		return
	# Signed the deed (a story choice): once the last word is said, the season is over, and not well.
	if _signed and get_tree().get_first_node_in_group("story_dialogue") == null:
		end_run(false, "a fountain pen (signed for the house)")
		return
	run.elapsed += delta
	_floor_time += delta
	if not Contracts.current.is_empty():
		Contracts.counters["clock_left"] = int(clock.left)
	if campaign == null:
		for w in clock.tick(delta):
			EventBus.strike_warning.emit(w)
			EventBus.announcer_line.emit(STRIKE_LINES.get(w, ""))
		if clock.is_overtime():
			_tick_overtime(delta)
	if not bool(run.checkpoint.get("cleared", false)) and _floor_time > 0.5 and _had_enemies() and get_tree().get_nodes_in_group("enemies").is_empty():
		_on_floor_cleared()
	if not _casting_done and _floor_time > CASTING_DELAY:
		_casting_call()
	_check_run_over(delta)


# --- Casting Call ---

## From the org's casting floor on, unclassed contestants pick a class (one picker at a time; bots
## pick their preferred class instantly). Saves once everyone has one.
func _casting_call() -> void:
	if plan.depth < org.casting_call_floor:
		_casting_done = true
		return
	if get_tree().get_first_node_in_group("modal_prompt") != null:
		return
	var picked := false
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc.build.has_class():
			continue
		if pc.input.source == PlayerInput.Source.BOT:
			var want := pc.input.bot.preferred_class if pc.input.bot else &""
			pick_class(pc, want if want != &"" else (GameContent.selectable_classes()[0] as ClassDefinition).id)
			picked = true
			continue
		_open_casting_call(pc)
		return
	_casting_done = true
	if picked or _casting_opened:
		_save("casting_call")


func _open_casting_call(pc: PlayerCharacter) -> void:
	_casting_opened = true
	# Only classes the career has unlocked (Fighter always; the rest from Accounts Payable or challenges).
	var classes := Profile.active.available_classes() if Profile.active else GameContent.selectable_classes()
	var cards := Casting.cards(classes)
	if FieldNotes.active:
		for card: Dictionary in cards:
			for row: Dictionary in card.kit:
				FieldNotes.active.record_skill(row.skill)
	var choose := func(i: int) -> bool:
		pick_class(pc, (classes[i] as ClassDefinition).id)
		return true
	var subtitle := "Pick a class. This is permanent, like most decisions made down here. Your folding chair will be recycled."
	var stage := CastingStage.new()
	stage.locked = GameContent.selectable_classes().filter(func(c: ClassDefinition) -> bool: return not classes.has(c))
	game.add_child(stage.setup(pc, "CASTING CALL", subtitle, cards, choose, false))
	EventBus.tip_moment.emit("casting_call")


func pick_class(pc: PlayerCharacter, id: StringName) -> bool:
	if not pc.build.set_class(id):
		return false
	pc.refresh_build()
	EventBus.announcer_line.emit("Contestant %d is now a %s. I've filed the paperwork, so please don't change your mind." % [
		pc.player_index + 1, pc.build.class_def().display_name])
	return true


# --- Strike timer ---

func is_overtime() -> bool:
	return clock.is_overtime()


func _tick_overtime(delta: float) -> void:
	_overtime += delta
	_rig_timer -= delta
	if _rig_timer > 0.0:
		return
	_rig_timer = lerpf(OVERTIME_INTERVAL.x, OVERTIME_INTERVAL.y, clampf(_overtime / OVERTIME_RAMP, 0.0, 1.0))
	var rng := Rng.stream(&"hazards")
	var damage := FallingRig.DAMAGE * org.enemy_damage_scale(plan.depth)
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc == null or pc.safe:
			continue
		var spot := pc.global_position + pc.velocity * 0.4 + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, OVERTIME_SPREAD)
		if map.layout.is_walkable(map.world_to_cell(spot)):
			effects_root.add_child(FallingRig.new().setup(spot, damage))


# --- XP and floor flow ---

func _grant_party_xp(amount: int, band: Vector2i = CampaignPace.band) -> void:
	for p in PlayerRegistry.get_alive_players():
		(p as PlayerCharacter).gain_xp(amount, band)


## False on a map with nothing to kill (the camp, the Vat room): being let in isn't clearing it.
func _had_enemies() -> bool:
	return not plan.packs.is_empty() or not plan.boss.is_empty()


func floor_clear_xp() -> int:
	return roundi((10 + 4 * plan.depth) * org.xp_mult * StoryBook.for_run(run).reward_mult())


func _on_floor_cleared() -> void:
	run.checkpoint.cleared = true
	_grant_party_xp(floor_clear_xp())
	EventBus.floor_cleared.emit(plan.depth)
	EventBus.announcer_line.emit(CLEAR_LINES[Rng.stream(&"announcer").randi() % CLEAR_LINES.size()])


func _on_entity_died(entity: Node, killer: Node) -> void:
	var enemy := entity as EnemyBase
	if enemy == null:
		return
	var killer_pc := killer as PlayerCharacter
	if killer_pc and killer_pc.is_alive():
		var refund := killer_pc.stats.get_value(StatBlock.MANA_ON_KILL)
		if refund > 0.0:
			killer_pc.mana.restore(refund)
	run.add_stat("kills")
	_floor_kills += 1
	_count("kills")
	if enemy.spawn_key != "":
		(run.checkpoint.dead as Array).append(enemy.spawn_key)
	if campaign and enemy.definition:
		for id in CampaignQuests.record_kill(campaign, campaign.map_id, enemy.definition.id):
			EventBus.campaign_quest_turned_in.emit(id, CampaignQuests.reward_of(id))
		EventBus.campaign_quest_changed.emit("")
	if enemy is Boss:
		var quest := QuestTracker.of(get_tree())
		if quest:
			quest.boss_fell(killer)
		run.add_stat("bosses")
		EventBus.announcer_line.emit("%s has been let go, and the exit's open again." % enemy.definition.display_name)


func _on_damage_dealt(target: Node, result: DamageResult, source: Node) -> void:
	if result.is_ambush and source is PlayerCharacter and target is EnemyBase:
		floor_ambushes += 1
		_count("ambushes")
	if not (target is PlayerCharacter):
		return
	run.add_stat("damage_taken", result.amount)
	_floor_damage += result.amount
	_count("damage", result.amount)
	_last_hit_by[target] = _describe(source)


## Living enemies that never noticed anyone this floor (bosses and ghouls don't count).
func unalerted_enemies() -> Array[EnemyBase]:
	var out: Array[EnemyBase] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e and e.is_alive() and not e.ever_alerted and not e.is_ghoul and not e.is_brood and e.definition and e.definition.behavior != &"boss":
			out.append(e)
	return out


## Clean Exit XP the party would get for taking the stairs now (StealthRules.clean_exit_xp).
func clean_exit_xp() -> int:
	if StealthRules.clean_exit_xp <= 0.0:
		return 0
	var left: Array = []
	for e in unalerted_enemies():
		left.append([e.definition.xp_value, e.level_gap])
	return StealthRules.clean_exit_reward(left)


func _describe(source: Node) -> String:
	if source is EnemyBase:
		return (source as EnemyBase).definition.display_name
	if source is SpikeTrap:
		return "the set (a %s)" % (source as SpikeTrap).display_name()
	if source is MovingHazard:
		return "the set (a %s)" % (source as MovingHazard).display_name()
	if source is BarrelBurst:
		return "the set (a %s)" % (source as BarrelBurst).display_name()
	return "the set (a falling rig)"


func _count(counter: String, amount: int = 1) -> void:
	Contracts.counters[counter] = int(Contracts.counters.get(counter, 0)) + amount


## Form 7B at the stairs: each contract met pays every contestant; the whole form adds a Silver box.
func _file_contracts() -> void:
	if Contracts.current.is_empty():
		return
	Contracts.counters["clock_left"] = int(clock.left)
	var done := Contracts.filed(Contracts.counters)
	run.add_stat("contracts_filed", done)
	if done > 0:
		for p in PlayerRegistry.get_players():
			(p as PlayerCharacter).gold += Contracts.pay * done
		run.add_stat("gold", Contracts.pay * done * PlayerRegistry.count())
	var total := Contracts.current.size()
	if done == total and not run.is_final_floor():
		for p in PlayerRegistry.get_alive_players():
			ShowTracker.award_box(p as PlayerCharacter, LootBox.Tier.SILVER, "Form 7B filed in full")
		EventBus.announcer_line.emit("That's %d of %d contracts filed on your Form 7B. They've approved a payment of %d gold for each of you. They've also approved a box." % [done, total, Contracts.pay * done])
	elif done > 0:
		EventBus.announcer_line.emit("That's %d of %d contracts filed on your Form 7B, which comes to %d gold for each of you. The rest has been sent back." % [done, total, Contracts.pay * done])
	else:
		EventBus.announcer_line.emit("You haven't filed anything on your Form 7B. They've stamped it INCOMPLETE and put it in a drawer.")


func max_level() -> int:
	var best := 1
	for p in PlayerRegistry.get_players():
		best = maxi(best, (p as PlayerCharacter).experience.level)
	return best


func _on_stairs_used(used_depth: int) -> void:
	if ended:
		return
	run.add_stat("floors")
	if campaign and CampaignState.is_side(campaign.map_id):
		var quest := QuestTracker.of(get_tree())
		campaign.leave_side(campaign.map_id, quest == null or quest.exit_open())
		_promotions_then_next_floor()
		return
	if campaign:
		campaign.clear_map(campaign.map_id)
		_promotions_then_next_floor()
		return
	var entry := {"depth": used_depth, "time": snappedf(_floor_time, 0.1), "damage_taken": _floor_damage,
		"kills": _floor_kills, "level": max_level(), "alerts": floor_alerts, "ambushes": floor_ambushes}
	if StealthRules.earns_critics_choice(floor_ambushes) and not run.is_final_floor():
		for p in PlayerRegistry.get_alive_players():
			ShowTracker.award_box(p as PlayerCharacter, LootBox.Tier.SILVER, "Critics' Choice (%d ambushes)" % floor_ambushes)
		run.add_stat("critics_boxes")
		EventBus.announcer_line.emit("You managed %d ambushes on one floor, and the critics loved it. They've called you 'patient, sinister and unwatchable', and they've sent a box." % floor_ambushes)
	var clean := clean_exit_xp()
	if clean > 0:
		_grant_party_xp(clean)
		run.add_stat("clean_exit_xp", clean)
		EventBus.announcer_line.emit("You got out without waking %d of the residents. They'll never know, but I do, and I've turned it into %d XP for you." % [unalerted_enemies().size(), clean])
	if ShowObjectives.earns_express(clock.left, clock.duration) and not run.is_final_floor():
		for p in PlayerRegistry.get_alive_players():
			ShowTracker.award_box(p as PlayerCharacter, LootBox.Tier.BRONZE, "Express Delivery (%s to spare)" % StrikeClock.format(clock.left))
		run.add_stat("express_boxes")
		EventBus.announcer_line.emit("You finished that floor with %s left on the clock. Chad likes it when people are quick, so he's sent you a box." % StrikeClock.format(clock.left))
	_file_contracts()
	run.floor_log.append(entry)
	print("[bench] depth=%d time=%.1fs damage_taken=%d kills=%d level=%d potions_used=%d gold_earned=%d" % [used_depth,
		_floor_time, _floor_damage, _floor_kills, entry.level, int(run.stats.potions_used), int(run.stats.get("gold", 0))])
	write_players()
	if run.is_final_floor():
		end_run(true)
	else:
		_promotions_then_next_floor()


# --- Subclass promotion ---

## At the stairs of the offer floor (Promotion.offer_floor; in the campaign, Promotion.due_in_campaign)
## every living contestant who is due is offered a subclass, one at a time; bots sign the first one. The
## next floor (or campaign map) loads once all have answered.
func _promotions_then_next_floor() -> void:
	_promotion_queue.clear()
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc and _promotion_due(pc):
			_promotion_queue.append(pc)
	_promotion_step()


func _promotion_step() -> void:
	if ended or not is_inside_tree():
		return
	while not _promotion_queue.is_empty():
		var pc: PlayerCharacter = _promotion_queue[0]
		if not is_instance_valid(pc) or not _promotion_due(pc):
			_promotion_queue.pop_front()
			continue
		if pc.input.source == PlayerInput.Source.BOT:
			_promotion_queue.pop_front()
			promote(pc, Promotion.bot_choice(pc.build))
			continue
		if get_tree().get_first_node_in_group("modal_prompt") != null:
			get_tree().create_timer(0.3, true).timeout.connect(_promotion_step)
			return
		_promotion_queue.pop_front()
		open_promotion_picker(pc).tree_exited.connect(_promotion_step, CONNECT_DEFERRED)
		return
	write_players()
	if campaign:
		game.campaign_travel()
	else:
		game.next_floor()


func _promotion_due(pc: PlayerCharacter) -> bool:
	if campaign:
		return Promotion.due_in_campaign(pc.build, run.depth)
	return Promotion.due(pc.build, run.depth, run.season_floors)


## The promotion picker for one contestant (the subclass cards plus "Stay"); also what `--open=promotion` shows.
func open_promotion_picker(pc: PlayerCharacter) -> CardPicker:
	var choose := func(i: int) -> bool:
		return promote(pc, i)
	var subtitle := "Floor %d of %d: HR has found a form for you. Pick a subclass (a bonus, a downside, new skills) or stay as you are. Either way it is final for this season." % [
		run.depth, run.season_floors]
	if campaign:
		subtitle = "You have outlived your job description. Pick a subclass (a bonus, a downside, new skills) or stay as you are. Either way it is final, and so are you."
	var stage := CastingStage.new()
	stage.weapon = pc.weapon_look()
	var picker := stage.setup(pc, "PROMOTION", subtitle, Promotion.cards(pc.build), choose, false)
	game.add_child(picker)
	return picker


## Applies promotion card `index` (see Promotion.cards): a subclass, or the last card to decline.
func promote(pc: PlayerCharacter, index: int) -> bool:
	if not Promotion.choose(pc.build, index):
		return false
	pc.refresh_build()
	if pc.build.is_promoted():
		run.add_stat("promotions")
		EventBus.announcer_line.emit("Contestant %d is now a %s, promoted from %s. You do get the bonus, but I'd read the small print." % [
			pc.player_index + 1, pc.build.class_def().display_name, pc.build.base_def().display_name])
	return true


# --- Saves ---

## Campaign, on arrival: this map's tickets are raised whether or not anyone stopped to ask, and any an older save
## left open on a map already finished are closed and paid.
func _file_tickets() -> void:
	for id in CampaignQuests.settle(campaign):
		EventBus.campaign_quest_turned_in.emit(id, CampaignQuests.reward_of(id))
	var raised := CampaignQuests.raise_for(campaign, campaign.map_id)
	if not raised.is_empty():
		EventBus.campaign_quest_changed.emit(raised[0])


## Campaign: a closed ticket pays every living contestant its gold and the party its XP, then saves.
func _on_quest_turned_in(id: String, reward: Dictionary) -> void:
	if campaign == null:
		return
	for node in PlayerRegistry.get_alive_players():
		(node as PlayerCharacter).gold += int(reward.get("gold", 0))
	# Wherever it's paid, it was earned on the ticket's map: that map's band decides what the XP counts for.
	var goal_map := CampaignState.map(StringName(str((CampaignQuests.def(id).get("goal", {}) as Dictionary).get("map", ""))))
	_grant_party_xp(int(reward.get("xp", 0)), CampaignPace.band_of(goal_map))
	EventBus.campaign_quest_changed.emit(id)
	EventBus.announcer_line.emit("%s is closed. That's $%d and %d XP each. I've written 'competent, apparently' on your file." % [str(CampaignQuests.def(id).get("title", id)), int(reward.get("gold", 0)), int(reward.get("xp", 0))])
	write_players()
	var quest := QuestTracker.of(get_tree())
	if quest:
		quest.announce_exit()
	if campaign.persist:
		campaign.save()


## Campaign hub: through an open gate to its map (CampaignGate refuses a locked one).
func _on_gate_used(_player: Node, to_map: StringName) -> void:
	if campaign == null or ended or not campaign.is_gate_open(to_map):
		return
	write_players()
	game.campaign_travel(to_map)


## Campaign level: through a door to a side place. The level waits as it is (CampaignState.away).
func _on_side_door_used(_player: Node, to_map: StringName, cell: Vector2i) -> void:
	if campaign == null or ended:
		return
	write_players()
	game.campaign_travel(to_map, cell)


## Campaign: a death sends the party home to that map's hub (the corpse stays on the map for a corpse run). In
## co-op a downed teammate can still be revived on the spot; getting up by respawning means going home.
func _on_player_respawned(_player: Node) -> void:
	if campaign == null or ended or not campaign.home_on_death(campaign.map_id):
		return
	write_players()
	var home := campaign.home_of(campaign.map_id)
	var hub := CampaignState.map(home)
	EventBus.announcer_line.emit("You've been put back together at %s. Your gear is still on the old you, back through the gate." % (hub.display_name if hub else "home"))
	game.campaign_travel(home)


## Campaign: a Pod becomes the checkpoint. The party is patched up, wakes here after a death, and the
## campaign is saved (the season save is never touched).
func _on_pod_used(_player: Node, pod: Node) -> void:
	if campaign == null:
		return
	var p := pod as ContinuityPod
	campaign.activate_pod(campaign.map_id, p.cell)
	for node in PlayerRegistry.get_alive_players():
		var pc := node as PlayerCharacter
		pc.spawn_position = p.global_position + Vector2(0, 18)
		pc.health.heal(pc.health.max_health)
		pc.mana.fill()
	_claim_secrets()
	write_players()
	if campaign.persist and campaign.save():
		EventBus.run_saved.emit("pod")
	EventBus.announcer_line.emit("The Continuity Pod knows who you are now. When you die, and you will, this is where you'll wake up.")


## Campaign: the Pod reads the Continuity secrets found in seasons (Profile.secrets) and pays each one
## out once: gold to every contestant, party XP, a keepsake for player 1, and the flag later acts read.
func _claim_secrets() -> void:
	if Profile.active == null:
		return
	var got := campaign.claim_secrets(Profile.active.secrets)
	if got.is_empty():
		return
	var p1 := PlayerRegistry.get_players()[0] as PlayerCharacter if PlayerRegistry.count() > 0 else null
	for s in got:
		var reward: Dictionary = s.get("reward", {})
		for node in PlayerRegistry.get_alive_players():
			(node as PlayerCharacter).gold += int(reward.get("gold", 0))
		_grant_party_xp(int(reward.get("xp", 0)))
		var keepsake := ""
		if p1 and int(reward.get("rarity", -1)) >= 0:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([run.run_seed, str(s.id), "keepsake"])
			var item := LootRoller.roll(rng, maxi(2, run.depth), GameContent.item_bases().values(), GameContent.affixes().values(),
				[], 0.0, int(reward.rarity))
			if item and p1.build.take(item) != "full":
				p1.refresh_build()
				keepsake = " Keepsake: %s." % item.name
		EventBus.announcer_line.emit("Continuity secret on file: %s. %s" % [s.title, s.campaign])
		EventBus.announcer_line.emit("%s: $%d, %d XP.%s" % [s.title, int(reward.get("gold", 0)), int(reward.get("xp", 0)), keepsake])


func write_players() -> void:
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		var record := run.player(pc.player_index)
		pc.save_record(record)
		record.source = int(pc.input.source)
		record.device = pc.input.device
	run.achievements = ProgressTracker.run_book.to_dict()
	if campaign:
		campaign.corpses = _corpse_records()
		var here := CampaignState.map(campaign.map_id)
		if here and fog and fog.grid.mode != VisionGrid.Mode.OFF:
			campaign.remember_explored(here, fog.grid.explored_mask())


## Campaign: saves the character, the quest steps, the corpses and the map as they stand (each quest step done, and on
## the way out). Loading it starts at the map's beginning. Not while anyone is down: that death isn't settled yet.
func autosave() -> void:
	if campaign == null or not campaign.persist or ended or not is_inside_tree():
		return
	var up := PlayerRegistry.get_alive_players().size()
	if up == 0 or up < PlayerRegistry.count():
		return
	write_players()
	if campaign.save():
		EventBus.run_saved.emit("campaign")


## Closing the window is a way out too.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		autosave()


## Campaign: every unrecovered corpse, so a quit after a death doesn't lose the gear on it. Corpses left on
## other maps (a death on a gate map sends you home) keep their records until that map lays them down, and so do this
## map's own until then: the party is saved on arrival, before anything is laid (which used to throw the gear away).
func _corpse_records() -> Dictionary:
	var out := {}
	for key: String in campaign.corpses:
		var rec: Variant = campaign.corpses[key]
		if rec is Dictionary and (str(rec.get("map", "")) != String(campaign.map_id) or not _bodies_laid.has(key)):
			out[key] = rec
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if is_instance_valid(pc.corpse) and not pc.corpse.is_queued_for_deletion():
			var corpse := pc.corpse as PlayerCorpse
			out[str(pc.player_index)] = {"map": String(campaign.map_id), "x": corpse.position.x, "y": corpse.position.y,
				"held": CorpseRules.held_to_dict(corpse.held)}
	return out


## Campaign: lays the saved corpses of this map back where they fell.
func _restore_corpses() -> void:
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		var key := str(pc.player_index)
		if _bodies_laid.has(key):
			continue
		_bodies_laid[key] = true
		var rec: Variant = campaign.corpses.get(key)
		if not rec is Dictionary or str(rec.get("map", "")) != String(campaign.map_id) or is_instance_valid(pc.corpse):
			continue
		var held := CorpseRules.held_from_dict(rec.get("held", {}) if rec.get("held", {}) is Dictionary else {})
		if CorpseRules.is_empty(held):
			continue
		# A corpse from before the map was rebuilt may lie inside a wall now: it's laid out by the way in instead.
		var at := Vector2(float(rec.get("x", 0.0)), float(rec.get("y", 0.0)))
		if not map.layout.is_walkable(map.world_to_cell(at)):
			at = map.spawn_position(1)
		pc.corpse = PlayerCorpse.new().setup(pc, held, at, pc.look())
		world.add_child(pc.corpse)


## Campaign: the Retrieval Service brings a body in from another map. What doesn't fit stays on it, over there.
## Returns true when that was everything.
func _fetch_body(player: PlayerCharacter) -> bool:
	var key := str(player.player_index)
	var rec: Dictionary = campaign.corpses[key]
	var left := CorpseRules.restore(player.build, CorpseRules.held_from_dict(rec.held))
	player.refresh_build()
	if not CorpseRules.is_empty(left):
		rec["held"] = CorpseRules.held_to_dict(left)
		return false
	campaign.corpses.erase(key)
	EventBus.player_corpse_recovered.emit(player)
	return true


func _save(reason: String) -> void:
	write_players()
	run.checkpoint.timer_left = clock.left
	if fog:
		run.checkpoint.fog = RunState.pack_bytes(fog.grid.explored_mask())
	if run.save():
		EventBus.run_saved.emit(reason)


func _on_green_room_entered(_player: Node) -> void:
	if green_room == null:
		return
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		pc.spawn_position = green_spawn_point(map, plan, pc.player_index)
	if run.checkpoint.spawn == "green_room":
		return
	run.checkpoint.spawn = "green_room"
	_save("green_room")
	EventBus.announcer_line.emit("I've saved your place. If you die now, you'll come back here, and at least I won't have to do the forms again.")


## Where contestant `index` appears when respawning or resuming at the Green Room.
static func green_spawn_point(p_map: ArenaMap, p_plan: FloorPlan, index: int) -> Vector2:
	return p_map.cell_to_world(p_plan.terminal_cell) + GREEN_SPAWN_OFFSETS[index % GREEN_SPAWN_OFFSETS.size()]


# --- Shop ---

func open_shop(player: PlayerCharacter) -> void:
	if ended or get_tree().get_first_node_in_group("modal_prompt") != null:
		return
	game.add_child(ShopMenu.new().setup(player, self))


## The floor's gear, rolled from the run seed so a reload restocks the same shelf.
func shop_stock() -> Array[Item]:
	if not _stock_rolled:
		_stock_rolled = true
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([run.run_seed if run else 0, plan.depth, "shop"] + ([_restocks] if _restocks > 0 else []))
		if campaign:
			var shelf := campaign.shelf()
			rng.seed = hash([run.run_seed, str(shelf.key), int(shelf.restocks), "shop"])
		var families: Array = []
		var klasses: Array = []
		for p in PlayerRegistry.get_players():
			for f in (p as PlayerCharacter).build.class_def().weapon_families:
				if not families.has(f):
					families.append(f)
			var k: StringName = (p as PlayerCharacter).build.base_class_id()
			if not klasses.has(k):
				klasses.append(k)
		_stock = ShopCatalog.roll_stock(rng, shop_depth(), GameContent.item_bases().values(),
			GameContent.affixes().values(), families, klasses, LootDropper.biome)
		_showcase = ShopCatalog.roll_showcase(rng, shop_depth(), GameContent.item_bases().values(),
			GameContent.affixes().values(), families, klasses, LootDropper.biome)
		_stock.append_array(_showcase)
		if campaign:
			_shelf_places.clear()
			for i in _stock.size():
				_shelf_places[_stock[i]] = i
			var sold := (campaign.shelf().sold as Array).map(func(v: Variant) -> int: return int(v))
			_stock.assign(_stock.filter(func(item: Item) -> bool: return not sold.has(_shelf_places[item])))
	return _stock


## The depth the shop stocks, prices and opens boxes at: the floor's; in the campaign, as deep as the party has
## got (the camp stands at depth 2 for good, and used to sell nothing better).
func shop_depth() -> int:
	return maxi(plan.depth, campaign.progress_depth()) if campaign else plan.depth


func is_showcase(item: Item) -> bool:
	return _showcase.has(item)


func restock_price(player: PlayerCharacter = null) -> int:
	return ShopCatalog.restock_price(shop_depth(), int(campaign.shelf().restocks) if campaign else _restocks, _price_mult(player))


## Pays for a fresh shelf now instead of on a later floor (campaign: after the next trip).
func restock(player: PlayerCharacter) -> String:
	var cost := restock_price(player)
	if player.gold < cost:
		return "Insufficient funds. Have you considered being richer?"
	player.gold -= cost
	if campaign:
		var shelf := campaign.shelf()
		shelf.restocks = int(shelf.restocks) + 1
		shelf.sold = []
	else:
		_restocks += 1
	_stock_rolled = false
	_save_purchase()
	return ""


## What the workshop charges this contestant for a ShopCatalog.WORKSHOP row (0 = not for sale).
func workshop_price(id: String, player: PlayerCharacter) -> int:
	return ShopCatalog.workshop_price(id, player.build, _price_mult(player), campaign != null)


func buy_workshop(player: PlayerCharacter, id: String) -> String:
	var cost := workshop_price(id, player)
	if cost <= 0:
		return "Nothing left to do there. You're as upgraded as you get."
	if player.gold < cost:
		return "Insufficient funds. Have you considered being richer?"
	match id:
		"satchel": player.build.satchels += 1
		"belt": player.build.belts += 1
		"retrain": player.build.untrain()
		_: return "Out of stock. Permanently."
	player.gold -= cost
	player.refresh_build()
	run.add_stat("items_bought")
	EventBus.item_bought.emit(player, id)
	_save_purchase()
	return ""


func refit_price(item: Item, player: PlayerCharacter = null) -> int:
	return ShopCatalog.refit_price(item, _price_mult(player))


## The most refits this workshop can put on an item: by hub in the campaign, by floor in a season.
func refit_cap() -> int:
	return ShopCatalog.refit_cap(CampaignState.HUBS.find(campaign.map_id)) if campaign else ShopCatalog.season_refit_cap(plan.depth)


## One refit of a worn item.
func refit(player: PlayerCharacter, item: Item) -> String:
	if item == null or player.build.equipped(item.slot) != item:
		return "Wear it first. I don't do bags."
	if item.refit >= refit_cap():
		return "That's as far as it goes%s." % ("" if item.refit >= Item.REFIT_MAX else " with the tools here. Try further down the road")
	var cost := refit_price(item, player)
	if player.gold < cost:
		return "Insufficient funds. Have you considered being richer?"
	player.gold -= cost
	item.refit += 1
	player.refresh_build()
	run.add_stat("items_bought")
	EventBus.item_bought.emit(player, String(item.base))
	_save_purchase()
	return ""


## Campaign: gold spent for good is saved at once, so a quit can't undo half of it.
func _save_purchase() -> void:
	if campaign:
		write_players()
		if campaign.persist:
			campaign.save()


func _price_mult(player: PlayerCharacter) -> float:
	var perk := Profile.active.price_mult() if Profile.active else 1.0
	return org.shop_price_mult * perk * (Attributes.price_multiplier(player.stats) if player else 1.0)


func gear_price(item: Item, player: PlayerCharacter = null) -> int:
	return ShopCatalog.gear_price(item, _price_mult(player) * (ShopCatalog.SHOWCASE_MARKUP if is_showcase(item) else 1.0))


func license_price(player: PlayerCharacter = null) -> int:
	return ShopCatalog.license_price(shop_depth(), _price_mult(player))


## Generic skills the contestant could license here (not yet known).
func licenses_for(player: PlayerCharacter) -> Array[SkillDefinition]:
	var out: Array[SkillDefinition] = []
	for id in GameContent.generic_skills():
		if not player.build.knows(id):
			out.append(GameContent.skill(id))
	return out


func buy_gear(player: PlayerCharacter, item: Item) -> String:
	if not shop_stock().has(item):
		return "Sold out. Someone with more money got there first."
	var cost := gear_price(item, player)
	if player.gold < cost:
		return "Insufficient funds. Have you considered being richer?"
	var result := player.take_item(item)
	if result == "full":
		return "Your bag is full. Sell something first; I'll even pay you. Some."
	player.gold -= cost
	_stock.erase(item)
	if campaign:
		(campaign.shelf().sold as Array).append(int(_shelf_places.get(item, -1)))
		_save_purchase()
	run.add_stat("items_bought")
	EventBus.item_bought.emit(player, String(item.base))
	return ""


func buy_license(player: PlayerCharacter, skill: StringName) -> String:
	if player.build.knows(skill):
		return "You already hold that license. I don't do refunds or duplicates."
	if not SkillGate.allows(player.build, skill):
		return "License denied: needs %s." % " and ".join(SkillGate.missing(player.build, skill))
	var cost := license_price(player)
	if player.gold < cost:
		return "Insufficient funds. Have you considered being richer?"
	if not player.build.learn(skill):
		return "License denied. The paperwork says no."
	player.gold -= cost
	player.refresh_build()
	run.add_stat("items_bought")
	EventBus.item_bought.emit(player, String(skill))
	return ""


func ammo_price(def: AmmoDefinition, player: PlayerCharacter = null) -> int:
	return ShopCatalog.price({"base": def.price, "per_depth": def.per_depth}, shop_depth(), _price_mult(player))


## One bundle of special ammo; it goes in the quiver and is loaded if nothing else is.
func buy_ammo(player: PlayerCharacter, id: StringName) -> String:
	var def := GameContent.ammo_def(id)
	if def == null:
		return "Never heard of it. And I've heard of everything."
	if not player.uses_ammo():
		return "Your basic attack doesn't fire arrows. Buying a quiver won't change that."
	var cost := ammo_price(def, player)
	if player.gold < cost:
		return "Insufficient funds. Have you considered being richer?"
	player.gold -= cost
	player.build.add_ammo(id, def.bundle)
	if FieldNotes.active:
		FieldNotes.active.record_item(id)
	run.add_stat("items_bought")
	EventBus.build_changed.emit(player)
	EventBus.item_bought.emit(player, String(id))
	return ""


# --- Loot boxes and sponsors (M4) ---

## Gold paid instead of a special ammo bundle to a contestant whose weapon doesn't use ammo.
const AMMO_BUNDLE_GOLD := 15


## Opens one of the contestant's banked boxes of this tier and hands out what's inside: gold (org
## loot multiplier), potions onto the belt (what doesn't fit becomes gold), ammo bundles (gold if the
## weapon fires none), items into the bag (dropped at their feet if it's full). Returns the contents
## with "ammo_lines" and "notes" filled in, or {} if there's no such box.
func open_box(player: PlayerCharacter, tier: int) -> Dictionary:
	var at := player.boxes.find(tier)
	if at < 0:
		return {}
	var reason := player.box_reason(at)
	player.take_box(at)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.run_seed if run else 0, shop_depth(), "box", run.stats.get("boxes_opened", 0) if run else 0, tier])
	var families: Array = []
	for f in player.build.class_def().weapon_families:
		families.append(f)
	var contents := LootBox.open(tier, rng, shop_depth(), GameContent.item_bases().values(),
		GameContent.affixes().values(), families, org.rarity_bonus, [player.build.base_class_id()], LootDropper.biome,
		LootDropper.unique_pool())
	for boxed: Item in contents.items:
		LootDropper.note_unique(boxed)
	contents.gold = roundi(int(contents.gold) * org.loot_mult)
	var notes: Array[String] = []
	var spare := 0
	var refund := 0
	for potion: StringName in contents.potions:
		if not player.belt.add(potion):
			spare += 1
			refund += Potions.value(potion)
	if spare > 0:
		contents.gold += refund
		notes.append("%d potion%s didn't fit on your belt, refunded as $%d" % [spare, "" if spare == 1 else "s", refund])
	var ammo_lines: Array[String] = []
	var ammo_defs := GameContent.ammo_list()
	for i in int(contents.ammo):
		if player.uses_ammo() and not ammo_defs.is_empty():
			var def: AmmoDefinition = ammo_defs[rng.randi() % ammo_defs.size()]
			player.collect_ammo(def.id, def.bundle)
			ammo_lines.append("%d %s" % [def.bundle, def.display_name])
		else:
			contents.gold += AMMO_BUNDLE_GOLD
			ammo_lines.append("ammo you can't use, refunded as $%d" % AMMO_BUNDLE_GOLD)
	contents.ammo_lines = ammo_lines
	for item: Item in contents.items:
		if player.take_item(item) == "full":
			world.add_child(Pickup.new().setup_item(item, player.global_position + Vector2(rng.randf_range(-16, 16), 12), rng))
			notes.append("%s didn't fit in your bag; it's on the floor" % item.name)
	player.gold += int(contents.gold)
	contents.notes = notes
	contents.reason = reason
	run.add_stat("boxes_opened")
	run.add_stat("gold", int(contents.gold))
	EventBus.loot_box_opened.emit(player, tier, contents)
	EventBus.build_changed.emit(player)
	return contents


## Signs a patron at the Green Room terminal; "" on success, else why not.
func sign_patron(player: PlayerCharacter, id: StringName) -> String:
	if player.patron == id:
		return "You're already signed with them. They've noticed. They're watching."
	if not ShowTracker.sign_patron(player, id):
		return "That sponsor doesn't exist. Or has been cancelled. Same thing."
	run.add_stat("patrons_signed")
	return ""


## Charisma (and Goblin haggling) shave the price for the buyer.
func price(item: Dictionary, player: PlayerCharacter = null) -> int:
	var list := ShopCatalog.price(item, shop_depth(), _price_mult(player))
	if item.get("doubles", false) and player:
		list *= 1 << mini(10, _ordered(player, str(item.id)))
	if item.get("id") == "retrieval" and player:
		return CorpseRules.retrieval_price(list, player.gold)
	return list


func _ordered(player: PlayerCharacter, id: String) -> int:
	return int(_orders.get("%d:%s" % [player.player_index, id], 0))


## Whether this shop sells a ShopCatalog.ITEMS row: some are only for the campaign, or for one show.
func stocks(item: Dictionary) -> bool:
	return ShopCatalog.stocked(item, CorpseRules.active(), campaign != null, org.id)


## Returns "" on success, else the reason (in the System AI's voice).
func buy(player: PlayerCharacter, id: String) -> String:
	var item := ShopCatalog.find(id)
	if item.is_empty() or not stocks(item):
		return "Out of stock. Permanently."
	var cost := price(item, player)
	if player.gold < cost:
		return "Insufficient funds. Have you considered being richer?"
	match id:
		"potion":
			if not player.belt.add(ShopCatalog.potion_sold(item, shop_depth())):
				return "No room on your belt for more red. You could always drink one."
		"mana_potion":
			if not player.belt.add(ShopCatalog.potion_sold(item, shop_depth())):
				return "No room on your belt for more blue. You could always cast something."
		"bandolier":
			if player.build.belts >= int(item.max):
				return "Your belt won't go any longer, because you aren't any taller."
			player.build.belts += 1
			player.refresh_build()
		"patch_up":
			if player.health.current >= player.health.max_health:
				return "You're already at full health. I checked. Twice."
			player.health.heal(player.health.max_health)
		"extension":
			var was_overtime := clock.is_overtime()
			clock.extend(ShopCatalog.EXTENSION_SECONDS)
			_overtime = 0.0
			if was_overtime:
				EventBus.announcer_line.emit("You've been given overtime. The crew has put down its tools, mostly.")
		"insurance":
			if player.bailouts < 0:
				return "You already have unlimited bailouts. This is the tutorial arena, apparently."
			if player.bailouts >= int(item.max):
				return "Coverage limit reached. Even we have standards."
			player.bailouts += 1
		"retrieval":
			var lies_here := is_instance_valid(player.corpse)
			if not lies_here and not (campaign and campaign.body_waiting(player.player_index)):
				return "No corpse on file for you. Check back after your next tragedy."
			if not ((player.corpse as PlayerCorpse).recover() if lies_here else _fetch_body(player)):
				player.gold -= cost
				_save_purchase()
				return "Partial delivery: your bag is full, so the rest of you is still out there. Fee charged anyway."
		"reroll":
			if player.build.rerolls_left >= int(item.max):
				return "Reroll limit reached (%d). Use one; the focus group is standing by." % int(item.max)
			player.build.rerolls_left += 1
		"banish":
			if player.build.banishes_left >= int(item.max):
				return "Banish limit reached (%d). Legal can only process so much spite." % int(item.max)
			player.build.banishes_left += 1
		"crate":
			ShowTracker.give_box(player, LootBox.Tier.SILVER, "Bought and paid for")
		"scout":
			if fog == null or not fog.reveal_floor():
				return "You've already seen everything there is to see here. I'm sorry it wasn't better."
		"expedite":
			var filed := Contracts.expedite()
			if filed == "":
				return "There's nothing on your form left to stamp. You did it properly, and nobody knows what to do about that."
			EventBus.announcer_line.emit("%s has been stamped as done. Nobody checked, and nobody's going to." % filed)
	if item.get("doubles", false):
		_orders["%d:%s" % [player.player_index, id]] = _ordered(player, id) + 1
	player.gold -= cost
	if id == "retrieval":
		_save_purchase()
	run.add_stat("items_bought")
	if id == "reroll" or id == "banish":
		EventBus.build_changed.emit(player)
	EventBus.item_bought.emit(player, id)
	return ""


# --- End of run ---

func _check_run_over(delta: float) -> void:
	var players := PlayerRegistry.get_players()
	if players.is_empty() or not PlayerRegistry.get_alive_players().is_empty():
		_run_over_timer = 0.0
		return
	for p in players:
		if (p as PlayerCharacter).can_respawn():
			_run_over_timer = 0.0
			return
	_run_over_timer += delta
	if _run_over_timer >= RUN_OVER_DELAY:
		end_run(false)


func end_run(victory: bool, p_cause: String = "") -> void:
	if ended:
		return
	ended = true
	write_players()
	run.outcome = "victory" if victory else "dead"
	var cause := p_cause
	if cause == "" and not victory and not _last_hit_by.is_empty():
		cause = String(_last_hit_by.values()[_last_hit_by.size() - 1])
	if run.persist:
		RunState.delete_save()
	var payout := {}
	if Profile.active:
		var floors := run.season_floors if victory else int(run.stats.floors)
		payout = Profile.active.record_season(org, floors, int(run.stats.kills), ProgressTracker.run_book.unlocked.size(),
			max_level(), victory, run.story_rerun, run.story_season)
		Profile.active.save()
	EventBus.run_ended.emit(victory)
	var summary := RunSummary.new().setup(run, org, victory, cause, max_level(), payout)
	game.add_child(summary)
	game.on_run_ended(victory)
