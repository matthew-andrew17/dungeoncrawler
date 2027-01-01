extends Node2D
## Game scene: builds a procedurally generated floor of the current season (default) or the M0
## wave arena (--arena), then wires players, fog, camera, feedback, the run director and UI
## together (all built in code). Without a run and without command-line run options it hands over
## to the title screen (new season / continue).
##
## Command-line options (after "--"):
##   --seed=N          run seed (each floor is generated from the run seed plus its depth); skips the title
##   --depth=N         start on floor N (default 1); skips the title
##   --arena           the M0 wave arena instead of a generated floor (no run: unlimited respawns)
##   --bot             player 1 is controlled by the bot
##   --players=N       spawn N bot players (co-op)
##   --human[=SKILL]   bots play like a person (HumanBrain: casual, regular or expert): limited sight, reactions and aim,
##                     shopping and exploring; each floor prints a [play] line (PlaytestLog) for dev.gd -- playtest
##   --lazy-bot        bots ignore telegraphs (difficulty probe)
##   --org=ID          show-runner for a new season (velocorp, gravemark, bureau; default: the title-screen pick)
##   --race=ID         species for new contestants (human, hill_dwarf, goblin; default: the title-screen pick)
##   --body=male|female body type for new contestants (default: the title-screen pick)
##   --class=A,B,..    give contestant i class i (cycling) from the start instead of at the Casting Call
##   --promote=ID      promote the (classed) contestant into subclass ID at once (berserker, sniper, ...)
##   --unique=ID       wear a Celebrity unique (data/items/uniques)
##   --items=N         each new contestant starts with N random items (inventory testing)
##   --ranks=N         each new contestant learns its class's whole skill pool, every skill at rank N
##                     (skills past the four slots go to the skill book)
##   --bailouts=N      every contestant starts the season with N Sponsor Bailouts (default: the org's, 0)
##   --weapon=A,B,..   each new contestant wields a plain copy of weapon base A; the rest go in the bag (art checks)
##   --ammo=N          each new contestant gets N rounds of every special ammo, the first one loaded
##   --prompts=STYLE   on-screen prompts for this run only: auto, keyboard or controller
##   --dev-tools       Dev tools on for this session (title Options > Game launcher, pause-menu Dev Tools page)
##   --god             god mode: contestants take no damage (also on the Dev Tools page)
##   --debug           start with the F3 debug overlay and hitboxes on
##   --genview         start with the F6 generation visualizer on
##   --fog=MODE        fog of war: hybrid (default on floors: line of sight + a short see-around-corners
##                     radius), los, radius (default in the arena), off. F4 cycles.
##   --vision=PX       fog vision radius in pixels (default 280). PageUp/PageDown adjust in game.
##   --smoke-test      bots play. Floors: exit 0 after taking the stairs --floors=N times (default 1),
##                     or on winning the season; exit 1 if the run is lost. Arena: exit 0 when every
##                     wave is cleared. Exit 1 on timeout.
##   --overview[=ZOOM] the whole floor in one picture: still camera, no HUD (use with --fog=off --screenshot)
##   --clean           with --screenshot: no HUD or floating words, for looking at the place itself (only the last frames are drawn:
##                     use it with --fixed-fps 60); --look=X,Y points the camera at a cell instead of at player 1
##   --screenshot=PATH save a screenshot after --screenshot-frames=N frames, then quit (works while paused)
##   --screenshot-burst=N  save N shots (PATH_000.png ...) every --screenshot-step=S frames (default 2), for animation captures
##   --lot             go to The Lot, the walkable hub between seasons (M5)
##   --demo-profile    automated runs use a sample career (Residuals, retirees, keys) instead of an empty one
##   --title           go to the title screen (with --screenshot=PATH: shoots it after 60 frames)
##   --cold-open       play the title's opening scene (ColdOpen) even where it's normally skipped
##   --open=WHAT       with --screenshot: 30 frames before the shot open "inventory", "skills", "stats", "character",
##                     "controls", "guide", "guide_tree" (unlocked for the shot), "guide_armory" or "guide_bestiary" (pause menu pages), "exit" (teleports P1 next to the floor exit), "shop" / "shop_gear" / "shop_workshop" (with --campaign) / "shop_sell" / "shop_boxes" / "shop_sponsors" / "shop_unbox" (opens a Gold box) (the Concierge, +$400, +3 boxes, +60 hype), "level_up" (grants XP, opens the picker), "promotion" (opens the subclass picker for P1: pair with --class=fighter|hunter|pyromancer), "summary_death" / "summary_win" (ends the run: the Broadcast run summary), "finisher" (top-tier patron, full hype: fires the finisher; --finisher=KIND swaps in any Finisher.KINDS style for art checks; --open-lead=N sets how many frames before the shot an --open fires, default 30),
##                     "guild" (teleports P1 to the floor's Guild Hall coach and opens it; needs depth >= 2),
##                     "green_room" / "guild_room" (teleports P1 into the Green Room / Guild Hall, no menu),
##                     "boss_gate" (P1 by the boss arena's first gate, on a boss floor),
##                     "stand" (P1 at --stand-at=X,Y, a cell of the map)
##                     or, in The Lot, "lot_stage" / "lot_tour" / "lot_accounts" / "lot_fame" / "lot_merch" / "lot_craft" / "lot_tavern" /
##                     "lot_help_merch" / "lot_help_craft" / "lot_help_tavern" / "lot_prop" (or its construction plot) / "lot_network" / "lot_vat" (the Vat: found the first time) / "tavern_room" (stand in the Tavern) / "back_room" (by the Vat) /
##                     "lot_at" (stand at a vendor: --lot-at=<LotGuide id>) / "lot_map" or "map" (the big map, on any floor); --lot-tab=ID turns a vendor's window to a page
##   --scenario=NAME   scripted in-game checks (ScenarioRunner: menus, show, title, lot, dev); exit 0 on pass
##   --story-season=N  play season N of the show's storyline (default: automated runs 1, players their career's next)
##   --rerun=N         air that season as rerun N (harder, pays more; default: automated runs 0, players their career's)
##   --premiere        show the season premiere splash even in an automated run (it's skipped for bots and screenshots)
##   --tips            show Orientation tips even in an automated run (they're off for bots and screenshots)
##   --crowd=N         spawn N of the set's mobs, hunting, around player 1 (stress test; pair with --perf and --god)
##                     Every run with bots also prints a [frames] line per floor (FrameLog): frame times and the slowest second
##                     and a [met] line (ContentLog): the enemies, attacks, weapons and quest steps it met
##   --gown            start as after a campaign death: no gear, only the paper gown's plain weapon (use after --items)
##   --perf=N          print FPS / frame time / node counts every second, quit after N seconds

const MAX_PLAYERS := 4
const SMOKE_TIMEOUT := 1800.0
## People look around: a season played by HumanBrain takes longer.
const HUMAN_TIMEOUT := 4500.0
const TITLE_SCENE := "res://ui/title_screen.tscn"
const CONTESTANT: CharacterDefinition = preload("res://data/characters/contestant.tres")
const GRUNT: EnemyDefinition = preload("res://data/enemies/unpaid_intern.tres")
const SPITTER: EnemyDefinition = preload("res://data/enemies/sewer_spitter.tres")

var map: ArenaMap
var world: Node2D
var decals: Node2D
var effects_root: Node2D
var camera: GameCamera
var spawner: WaveSpawner
var fog: FogOfWar
var _playtest: PlaytestLog
var _frames: FrameLog
## The generated floor (null in arena mode).
var plan: FloorPlan
## The season in progress (RunState.current; null in arena mode).
var run: RunState
var director: RunDirector
## The season's show-runner (from the run; Velocorp in the arena).
var org: OrgDefinition
## The set this floor is shot on (org.biome_for(depth)); null in the arena.
var biome: BiomeDefinition
var _crowd_spawned := false
var run_seed := 0
var depth := 1
var _options: Dictionary = {}
## Arena-only stats (floors keep theirs in the RunState).
var _stats := {"elapsed": 0.0, "kills": 0, "deaths": 0, "damage_taken": 0}
var _shot_frames := 0
## Skill casts this scene (smoke-test output).
var _casts := 0
## Smoke-test show counters (static: they survive floor reloads).
static var _show := {"ghouls": 0, "allies": 0, "boxes": 0, "finishers": 0}
## The _show lambdas don't capture self, so they outlive the scene: connect them only once.
static var _show_connected := false
var _leaving := false
## The hand-built map being played (campaign or --campaign-map), else null.
var _cmap: CampaignMap = null
var _perf := {"t": 0.0, "frames": 0, "worst": 0.0, "total": 0.0}


func _ready() -> void:
	Keybinds.install_ui_actions()
	_parse_args()
	# Orientation tips are for people: automated runs skip them unless --tips asks (screenshots, demos).
	TipTracker.enabled = not _is_automated() or _options.has("tips")
	TipTracker.include_bots = _options.has("tips") and _bots_requested() > 0
	TipTracker.persist = not _is_automated()
	GameFeel.reset()
	PixelBrush.warm_up()
	EventBus.skill_cast.connect(func(_p: Node, _id: StringName) -> void: _casts += 1)
	if not _show_connected:
		_show_connected = true
		EventBus.ghoul_raised.connect(func(_g: Node, _t: StringName) -> void: _show.ghouls += 1)
		EventBus.ally_summoned.connect(func(_o: Node, _a: Node) -> void: _show.allies += 1)
		EventBus.loot_box_awarded.connect(func(_p: Node, _t: int, _r: String) -> void: _show.boxes += 1)
		EventBus.finisher_used.connect(func(_p: Node, _k: int) -> void: _show.finishers += 1)
	if str(_options.get("scenario", "")) == "lot" and not ScenarioRunner.title_started:
		# Like title: the runner lives on the root so it survives The Lot -> season -> The Lot.
		ScenarioRunner.title_started = true
		LotHub.arg_consumed = true
		LotHub.pending = true
		get_tree().root.add_child.call_deferred(ScenarioRunner.new().setup(self, "lot"))
	if str(_options.get("scenario", "")) in ["title", "dev"] and not ScenarioRunner.title_started:
		# The runner lives on the root so it survives title -> New Season -> game.
		ScenarioRunner.title_started = true
		get_tree().root.add_child.call_deferred(ScenarioRunner.new().setup(null, str(_options.scenario)))
		get_tree().change_scene_to_file.call_deferred(TITLE_SCENE)
		return
	if _options.has("title"):
		get_tree().change_scene_to_file.call_deferred(TITLE_SCENE)
		return
	if _options.has("lot") and not LotHub.arg_consumed:
		LotHub.arg_consumed = true
		LotHub.pending = true
		RunState.current = null
	if _options.has("screenshot"):
		get_tree().process_frame.connect(_on_frame)
	# The campaign (CampaignState) is its own mode beside the seasons: its own save, its own run.
	if _options.has("campaign") and CampaignState.current == null and not _is_lot():
		_begin_campaign()
	if CampaignState.current:
		RunState.current = CampaignState.current.run
	if not _is_arena() and not _is_lot() and RunState.current == null and not _is_automated() \
			and not _options.has("seed") and not _options.has("depth"):
		get_tree().change_scene_to_file.call_deferred(TITLE_SCENE)
		return
	if _options.has("debug"):
		DebugFlags.show_overlay = true
		DebugFlags.show_hitboxes = true
	if _options.has("race"):
		RunState.chosen_race = StringName(str(_options.race))
	if _options.has("body"):
		RunState.chosen_body = ContestantLook.body_or_default(_options.body)
	if _options.has("org"):
		RunState.chosen_org = StringName(str(_options.org))
	if _options.has("genview"):
		DebugFlags.show_generation = true
	if Profile.active == null and _options.has("demo-profile") and _is_automated():
		Profile.active = Profile.demo()
		FieldNotes.active = Profile.active.notes
	# Automated runs (bots, smoke tests, screenshots) never touch the player's saved profile or notes.
	Profile.ensure(_is_automated())
	# The System AI's arc for screenshots and checks: --arc=N forces the stage, --secrets=all files every
	# Continuity secret (automated runs only; the player's profile is never touched).
	if _options.has("arc"):
		Profile.arc_override = clampi(int(_options.arc), 0, SystemArc.STAGE_COUNT - 1)
	if _options.has("secrets") and _is_automated():
		for s in ContinuitySecrets.ALL:
			Profile.active.secrets[str(s.id)] = true
	if _is_lot():
		run_seed = 0
	elif _is_arena():
		run_seed = int(_options.get("seed", Time.get_ticks_usec() % 1000000))
		ProgressTracker.start_run()
	else:
		if RunState.current == null:
			_new_run(int(_options.get("seed", Time.get_ticks_usec() % 1000000)), int(_options.get("depth", 1)))
		run = RunState.current
		run_seed = run.run_seed
		depth = run.depth
	org = GameContent.org(run.org_id if run else &"")
	LootDropper.gold_mult = org.loot_mult if run else 1.0
	LootDropper.xp_mult = org.xp_mult * StoryBook.for_run(run).reward_mult() if run else 1.0
	LootDropper.xp_share = StoryBook.for_run(run).xp_share() if run else 1.0
	LootDropper.rarity_bonus = org.rarity_bonus if run else 0.0
	LootDropper.org_id = org.id
	LootDropper.item_mult = org.item_drop_mult if run else 1.0
	LootDropper.depth = depth
	CampaignPace.band = CampaignPace.NO_BAND
	StealthRules.configure(org if run else null)
	ShowObjectives.configure(org if run else null)
	Contracts.current = []
	Rng.seed_run(hash("%d:%d" % [run_seed, depth]))

	map = ArenaMap.new()
	map.name = "Map"
	add_child(map)
	decals = Node2D.new()
	decals.name = "FloorDecals"
	add_child(decals)
	world = Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	add_child(world)
	if _is_lot():
		map.build(world, LotHub.ROWS, LotHub.biome())
	elif _is_arena():
		map.build(world)
	elif _campaign_map_id() != "":
		# The campaign, or --campaign-map: a hand-built map (CampaignMap) instead of a generated floor.
		_cmap = load("res://data/campaign/%s.tres" % _campaign_map_id()) as CampaignMap
		biome = _cmap.set_for(load("res://data/biomes/%s.tres" % _cmap.biome) as BiomeDefinition)
		var wake_at := CampaignState.current.wake_cell(_cmap.id) if CampaignState.current else Vector2i(-1, -1)
		plan = _cmap.to_plan(run_seed, wake_at)
		map.calm_floor = _cmap.ground_file != ""
		CampaignPace.band = CampaignPace.band_of(_cmap)
		for b: Dictionary in plan.buildings:
			for c: Vector2i in b.walls:
				map.building_walls[c] = true
		if _cmap.landmark == &"clock_tower":
			for c in _cmap.cells_of("o"):
				for i in 9:
					map.building_walls[c + Vector2i(i % 3 - 1, i / 3 - 1)] = true
		for t in _cmap.terraces:
			for y in range(t.position.y, t.end.y):
				for x in range(t.position.x, t.end.x):
					map.building_walls[Vector2i(x, y)] = true
		map.build(world, Array(plan.rows), biome)
	else:
		var story := StoryBook.for_run(run)
		biome = story.biome_for(org, depth)
		if _options.has("biome"):
			# --biome=ID: shoot this floor on any set (a look at a set no season uses yet, e.g. Wychwood).
			biome = load("res://data/biomes/%s.tres" % str(_options["biome"])) as BiomeDefinition
		var gen := FloorGenerator.new(biome, org)
		# Every set's last floor has its boss at the exit; the season's final floor is the finale.
		gen.boss_floor = run.is_final_floor() or story.is_boss_floor(org, depth)
		gen.finale = run.is_final_floor()
		gen.with_guild = story.has_guild(org, depth)
		gen.with_green_room = story.has_green_room(org, depth) or str(_options.get("open", "")) == "green_room"
		gen.quest_steps = story.steps(depth)
		gen.size_mult = story.floor_size
		plan = gen.generate(depth, run_seed)
		for b: Dictionary in plan.buildings:
			for c: Vector2i in b.walls:
				map.building_walls[c] = true
		map.build(world, Array(plan.rows), biome)
	LootDropper.biome = biome.id if biome else &""
	# Every set has its own music, and so may a campaign map; The Lot has the hub track.
	if _is_lot():
		AudioDirector.play_music(SoundBank.LOT)
	elif biome:
		var own := _cmap.music if _cmap else &""
		AudioDirector.play_floor(own if own != &"" else biome.music, org.boss_music if org else &"")
	else:
		AudioDirector.play_floor(&"sewers", org.boss_music if org else &"")
	effects_root = Node2D.new()
	effects_root.name = "Effects"
	add_child(effects_root)

	var fx := CombatEffects.new()
	fx.effects_root = effects_root
	add_child(fx)
	var loot := LootDropper.new()
	loot.world = world
	add_child(loot)
	StoryDialogue.enabled = not _is_automated() or _options.has("premiere") or _options.has("dialogue")
	add_child(Announcer.new())
	EventBus.story_dialogue.connect(_on_story_dialogue)
	add_child(ProgressTracker.new())
	add_child(ShowTracker.new())
	add_child(TipTracker.new())
	add_child(TipCard.new())
	var hud := Hud.new()
	var roster: Array[EnemyDefinition] = [GRUNT, SPITTER]
	if _is_lot():
		roster.clear()
	if not _is_arena() and not _is_lot():
		roster.clear()
		for def: EnemyDefinition in biome.enemies.values():
			if not roster.has(def):
				roster.append(def)
			if def.spawns and not roster.has(def.spawns):
				roster.append(def.spawns)
			elif def.behavior == &"generator" and def.spawns == null:
				for raised in Generator.raised_defs():
					if not roster.has(raised):
						roster.append(raised)
		roster.append(biome.boss)
	hud.roster = roster
	hud.lot_mode = _is_lot()
	add_child(hud)

	_spawn_party()
	DevTools.launch = {}

	var next := CampaignState.map(_cmap.next_map) if _cmap and _cmap.next_map != &"" else null
	if next and CampaignState.is_hub(next.id) and biome.layout_style == "wilds":
		plan.exit_style = "road"
	elif _cmap and _cmap.is_side():
		plan.exit_style = "door"

	LightMap.current = null
	var darkness := biome.darkness_for(org) if biome else org.darkness
	if _options.has("overview"):
		darkness = 0.0
	if plan and darkness > 0.0:
		var lights := LightMap.from_plan(plan, darkness)
		lights.map = map
		LightMap.current = lights
		for lamp: Dictionary in lights.lamps:
			var light := Lamp.new().setup(map.cell_to_world(lamp.cell), float(lamp.radius) * ArenaTiles.TILE_SIZE.x * 0.5, biome.lamp_style)
			decals.add_child(light)
			world.add_child(light.make_stand(_lamp_stand_position(lamp.cell)))
	var terraces: Array[Terrace] = []
	for t in _cmap.terraces if _cmap else ([] as Array[Rect2i]):
		terraces.append(Terrace.new().setup(t, map))
		world.add_child(terraces[-1])
	if plan and biome and biome.gaslight:
		add_child(NightLight.new().setup(map, LightMap.current if LightMap.current else LightMap.from_plan(plan, biome.darkness_for(org)), plan, terraces,
			_cmap.cells_of("o") if _cmap else ([] as Array[Vector2i])))
	fog = FogOfWar.new()
	add_child(fog)
	var outdoors := biome != null and biome.layout_style == "wilds"
	fog.build(map, _fog_mode(), float(_options.get("vision", FogOfWar.default_radius(outdoors))), outdoors, biome == null or not biome.gaslight)
	var built := {}
	if plan:
		fog.seal_hidden_rooms(plan)
		if _cmap and CampaignState.current:
			# A boss whose step is done stays dead when the party comes back for something else.
			for s: Dictionary in _cmap.steps:
				if str(s.kind) == "boss" and (CampaignState.current.map_quest(_cmap.id).get("quest", []) as Array).has(str(s.id)):
					(run.checkpoint.dead as Array).append("boss")
		if _cmap and _cmap.ground_file != "":
			decals.add_child(GroundCover.new().setup(_cmap.ground_rows(), map))
		FloorBuilder.party_size = maxi(1, maxi(run.players.size(), _bots_requested()))
		built = FloorBuilder.populate(plan, biome, map, world, decals, org, run.checkpoint, _floor_story())
		for c: Vector2i in plan.pods:
			var lit := CampaignState.current != null and CampaignState.current.pod_cell(_cmap.id) == c
			world.add_child(ContinuityPod.new().setup(map.cell_to_world(c), c, lit))
		# A campaign town: its vendor (the Green Room's shop, out in the open) and its quest-giver.
		if _cmap and plan.green_room < 0 and plan.terminal_cell.x >= 0:
			var terminal := ShopTerminal.new().setup(map.cell_to_world(plan.terminal_cell))
			world.add_child(terminal)
			built.terminal = terminal
		if next and is_instance_valid(built.stairs):
			(built.stairs as Stairs).leads_to = next.display_name
			(built.stairs as Stairs).homeward = CampaignState.current != null and CampaignState.current.flags.has("seen:%s" % next.id)
			if plan.exit_style == "road":
				_place_exit_gate(built.stairs as Stairs)
		if _cmap and not _cmap.gates.is_empty():
			_place_gates(built)
		if _cmap:
			_place_side_doors()
		if _cmap and not _cmap.steps.is_empty():
			var done: Dictionary = CampaignState.current.map_quest(_cmap.id) if CampaignState.current else {}
			var quest := QuestTracker.new().setup_steps(_cmap.steps, _cmap.display_name, done)
			quest.depth = depth
			quest.ticket_map = _cmap.id
			quest.optional = _cmap.is_side()
			world.add_child(quest)
			built.quest = quest
			FloorBuilder.add_steps(plan, _cmap.steps, quest, map, world, decals, null, GateWings.kind_for(_cmap.biome, _cmap.tile_art))
		if _cmap and plan.npc_cell.x >= 0 and not _cmap.npc.is_empty():
			world.add_child(CampaignNpc.new().setup_giver(map.cell_to_world(plan.npc_cell), _cmap.npc))
		if _cmap:
			var places := _cmap.cells_of("f")
			for i in mini(places.size(), _cmap.folk.size()):
				var story := CampaignState.current if CampaignState.current else CampaignState.new()
				if not story.is_about(_cmap.folk[i]):
					continue
				world.add_child(CampaignNpc.new().setup_giver(map.cell_to_world(places[i]), _cmap.folk[i]))
			var sailed: Dictionary = CampaignState.current.map_quest(_cmap.id) if CampaignState.current else {}
			for boat in _cmap.boats:
				if not sailed.has(str(boat.after)):
					world.add_child(MooredBoat.new().setup(boat, map))
			if not _cmap.unlit_lamps.is_empty():
				world.add_child(LampRow.new().setup(_cmap.unlit_lamps, plan.quest_cells, map, sailed))
			for c in _cmap.cells_of("o"):
				world.add_child(Landmark.new().setup(_cmap.landmark, map.cell_to_world(c)))
		if _cmap:
			var spots := _cmap.recording_cells()
			for i in spots.size():
				world.add_child(CampaignRecording.new().setup(map.cell_to_world(spots[i]), _cmap.recordings[i]))
		_place_vask_part(plan, run)
		_place_secret(plan, run)
		if run.checkpoint.spawn == "green_room":
			fog.restore_explored(RunState.unpack_bytes(run.checkpoint.fog))
		elif _cmap and CampaignState.current:
			fog.restore_explored(CampaignState.current.explored_on(_cmap))
	camera = GameCamera.new()
	add_child(camera)
	camera.snap_to_players()
	if _options.has("overview") and plan:
		camera.frame_map(map, Vector2i(plan.width, plan.height), float(_options.overview) if str(_options.overview).is_valid_float() else 0.0)
		hud.visible = false

	add_child(PerfOverlay.new())
	var overlay := DebugOverlay.new()
	if _is_lot():
		add_child(LotHub.new().setup(self, map, world))
	elif _is_arena():
		spawner = WaveSpawner.new()
		spawner.world = world
		spawner.map = map
		spawner.enemy_defs = {&"grunt": GRUNT, &"spitter": SPITTER}
		add_child(spawner)
		overlay.spawner = spawner
		spawner.start()
	else:
		var minimap := Minimap.new()
		minimap.setup(map, fog, plan, _cmap)
		add_child(minimap)
		minimap.visible = not _options.has("overview")
		var tools := FloorDebugTools.new()
		tools.setup(self, map, plan)
		add_child(tools)
		director = RunDirector.new()
		director.setup(self, run, org, plan, map, world, effects_root, fog, built)
		add_child(director)
		if _options.has("human") and _bots_requested() > 0:
			_playtest = PlaytestLog.new().setup(self, _human_skill())
			add_child(_playtest)
		elif not _is_automated() and Settings.get_value("record_runs"):
			add_child(PlaytestLog.new().setup(self, PlaytestLog.PERSON))
		if CampaignState.current and not _is_automated():
			add_child(CampaignClock.new().setup(CampaignState.current))
	# Every bot run says how long its frames took; filming and screenshots would only time themselves.
	if _bots_requested() > 0 and not _options.has("screenshot") and Engine.get_write_movie_path() == "":
		_frames = FrameLog.new().setup(PlaytestLog.place_of(director) if director else ("lot" if _is_lot() else "arena"), String(biome.id) if biome else "")
		add_child(_frames)
	if _bots_requested() > 0 or _options.has("scenario"):
		add_child(ContentLog.new().setup(PlaytestLog.place_of(director) if director else "", _options.has("scenario")))
	if _cmap:
		add_child(PlaceTitle.new().setup(_cmap, map))
	overlay.plan = plan
	add_child(overlay)

	EventBus.player_died.connect(_on_player_died)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.entity_died.connect(_on_entity_died)
	EventBus.arena_cleared.connect(_on_arena_cleared)
	if plan:
		EventBus.floor_started.emit(depth, _cmap.display_name if _cmap else biome.display_name, run_seed)
		var story := _floor_story()
		if not run.premiered and not story.is_empty() and (not _is_automated() or _options.has("premiere")):
			run.premiered = true
			add_child(SeasonPremiere.new().setup(org, story))
		if _cmap == null and biome.blurb != "" and (depth == 1 or StoryBook.for_run(run).biome_for(org, depth - 1) != biome) and str(run.checkpoint.get("spawn", "")) != "green_room":
			get_tree().create_timer(2.0).timeout.connect(func() -> void: EventBus.announcer_line.emit(biome.blurb))
		_play_campaign_intro()
		print("[floor] seed=%d depth=%d/%d size=%dx%d rooms=%d enemies=%d budget=%d boss=%s attempts=%d players=%d level=%d" % [
			run_seed, depth, run.season_floors, plan.width, plan.height, plan.rooms.size(), plan.enemy_count(), plan.budget,
			not plan.boss.is_empty(), plan.attempts, PlayerRegistry.count(), director.max_level()])
	elif _is_lot():
		print("[lot] residuals=%d fame=%d retirees=%d players=%d" % [Profile.active.residuals, Profile.active.fame(),
			Profile.active.retirees.size(), PlayerRegistry.count()])
	else:
		print("[arena] seed=%d players=%d" % [run_seed, PlayerRegistry.count()])
	if _options.has("scenario") and director and str(_options.scenario) == "campaign" and not ScenarioRunner.title_started:
		# The runner lives on the root so it survives the campaign's map-to-map travel.
		ScenarioRunner.title_started = true
		get_tree().root.add_child.call_deferred(ScenarioRunner.new().setup(self, "campaign"))
	elif _options.has("scenario") and director and not str(_options.scenario) in ["title", "lot", "dev", "campaign"]:
		add_child(ScenarioRunner.new().setup(self, str(_options.scenario)))


## First floor of a run: players from the command line. Later floors and resumes: the run's records.
func _spawn_party() -> void:
	if run and not run.players.is_empty():
		for record in run.players:
			var source := int(record.get("source", -1))
			if source < 0:
				source = PlayerInput.Source.BOT if _bots_requested() > 0 else PlayerInput.Source.ANY
			spawn_player(source as PlayerInput.Source, int(record.get("device", 0)))
		return
	var bots := _bots_requested()
	if bots > 0:
		for i in bots:
			spawn_player(PlayerInput.Source.BOT)
	else:
		spawn_player(PlayerInput.Source.ANY)


## The smoke tests' BotBrain, or with --human one held to what a person can do (HumanBrain).
func _new_brain(index: int) -> BotBrain:
	if not _options.has("human"):
		return BotBrain.new()
	return HumanBrain.new().setup(_human_skill(), hash([run.run_seed if run else 0, depth, index, "human"]))


func _human_skill() -> StringName:
	var want := StringName(str(_options.human))
	return want if HumanBrain.SKILLS.has(want) else HumanBrain.DEFAULT_SKILL


func _bots_requested() -> int:
	var bots := int(_options.get("players", 0))
	if _options.has("bot") or _options.has("lazy-bot") or _options.has("smoke-test"):
		bots = maxi(bots, 1)
	return bots


func spawn_player(source: PlayerInput.Source, device: int = 0) -> PlayerCharacter:
	var index := PlayerRegistry.count()
	if index >= MAX_PLAYERS:
		return null
	var input := PlayerInput.new()
	input.source = source
	input.device = device
	if source == PlayerInput.Source.BOT:
		input.bot = _new_brain(index)
		input.bot.avoids_danger = not _options.has("lazy-bot")
	var player := PlayerCharacter.new()
	player.setup(index, input, CONTESTANT, _spawn_point(index), world)
	world.add_child(player)
	if run:
		var record := run.player(index)
		player.load_record(record)
		if (record.get("build", {}) as Dictionary).is_empty() and int(run.stats.floors) == 0:
			_outfit(player, index == 0)
			DevTools.outfit(player)
	var classes := str(_options.get("class", "")).split(",", false)
	if not classes.is_empty():
		var want := StringName(classes[index % classes.size()])
		if input.bot:
			input.bot.preferred_class = want
		if not player.build.has_class() and player.build.set_class(want):
			player.refresh_build()
	if _options.has("promote"):
		if player.build.promote(StringName(str(_options.promote))):
			player.refresh_build()
	if _options.has("level"):
		player.gain_xp(player.experience.curve.total_for(int(_options.level)) - player.experience.total, CampaignPace.NO_BAND)
	if _options.has("ranks"):
		DevTools.grant_ranks(player, int(_options.ranks))
	if _options.has("unique"):
		DevTools.grant_unique(player, StringName(String(_options["unique"])))
	if _options.has("items"):
		DevTools.grant_items(player, int(_options["items"]), depth)
	if _options.has("gown"):
		# As after a death whose body hasn't been found: everything worn and carried is gone.
		CorpseRules.strip(player.build)
		player.refresh_build()
	if _options.has("ammo"):
		DevTools.grant_ammo(player, int(_options.ammo))
	for potion in str(_options.get("belt", "")).split(",", false):
		if Potions.has(StringName(potion)):
			player.belt.add(StringName(potion))
	if _options.has("weapon"):
		var bases := str(_options.weapon).split(",", false)
		for i in range(bases.size() - 1, -1, -1):
			DevTools.wield(player, StringName(bases[i]))
	return player


## A brand-new contestant's career bonuses (Training Guild drills and starting skill, Accounts Payable
## perks, and for player 1 the Merch Store pre-order and starting kit).
func _outfit(player: PlayerCharacter, first: bool) -> void:
	if Profile.active == null:
		return
	var extras := Profile.active.outfit(player.build, first)
	player.gold += int(extras.gold)
	player.bailouts += int(extras.bailouts)
	for potion: StringName in extras.potions:
		player.belt.add(potion)
	for item: Item in extras.items:
		player.take_item(item)
	if first:
		Profile.active.save()  # the pre-order and starting kit are used up
	player.refresh_build()


func _spawn_point(index: int) -> Vector2:
	if plan and run and run.checkpoint.spawn == "green_room" and plan.green_room >= 0:
		return RunDirector.green_spawn_point(map, plan, index)
	return map.spawn_position(index)


func _new_run(p_seed: int, p_depth: int) -> void:
	var org_def := GameContent.org(RunState.chosen_org)
	# Automated runs play season 1 (deterministic) unless --story-season=N / --rerun=N; players continue
	# their career.
	var season := 1
	var rerun := 0
	if Profile.active and not _is_automated():
		season = Profile.active.story_season(org_def.id)
		rerun = Profile.active.default_rerun(org_def.id)
	if _options.has("story-season"):
		season = maxi(1, int(_options["story-season"]))
	if _options.has("rerun"):
		rerun = maxi(0, int(_options["rerun"]))
	RunState.current = RunState.create(p_seed, org_def, season, rerun)
	RunState.current.persist = not _is_automated()
	if _options.has("bailouts"):
		RunState.current.default_bailouts = maxi(0, int(_options.bailouts))
	RunState.current.begin_floor(p_depth)
	ProgressTracker.start_run()


## Rebuilds the scene with a new floor. Stairs and F8 keep the run; the F5/F7 debug regenerate keys
## start a fresh run on that seed and depth.
func load_floor(p_seed: int, p_depth: int, keep_progress: bool = true) -> void:
	if _leaving or run == null:
		return
	_leaving = true
	if keep_progress:
		director.write_players()
		run.run_seed = p_seed
		run.begin_floor(p_depth)
	else:
		_new_run(p_seed, p_depth)
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()


## Called by the run director after the stairs on a non-final floor.
func next_floor() -> void:
	print("[floor] depth %d done at %.1fs (enemies left %d)" % [depth, run.elapsed, get_tree().get_nodes_in_group("enemies").size()])
	if _options.has("smoke-test") and int(run.stats.floors) >= int(_options.get("floors", 1)):
		_finish(0, "descended")
		return
	load_floor(run_seed, depth + 1)


## Called by the run director when the season ends (the summary screen is already up).
func on_run_ended(victory: bool) -> void:
	if _options.has("smoke-test"):
		_finish(0 if victory else 1, "victory" if victory else "run_over")


## A new season with a fresh seed (HUD R key, pause menu). In The Lot: starts the chosen show.
func restart_run() -> void:
	if CampaignState.current:
		return  # the campaign has no restart: it's one life's work (quit to the title instead)
	if _is_lot():
		TitleScreen.begin_season()
	elif run:
		if run.persist:
			RunState.delete_save()
		_new_run(Time.get_ticks_usec() % 1000000, 1)
	get_tree().paused = false
	GameFeel.reset()
	get_tree().reload_current_scene.call_deferred()


## Back to the title screen. The save from the last checkpoint (if any) stays.
func quit_to_title() -> void:
	_leave_campaign()
	CampaignState.current = null
	RunState.current = null
	LotHub.pending = false
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(TITLE_SCENE)


## Walking out of the campaign saves it: levels have no Pods, so nothing else would keep the last ten minutes.
func _leave_campaign() -> void:
	if director and is_instance_valid(director):
		director.autosave()


## The summary screen's way out: to The Lot (the season is already booked and its save deleted).
## From the campaign too (the modes swap freely, STORY_ARC_PLAN Part 3): the campaign is saved as it stands, and the Vat or the title screen takes you back.
func go_to_lot() -> void:
	_leave_campaign()
	CampaignState.current = null
	RunState.current = null
	LotHub.pending = true
	get_tree().paused = false
	GameFeel.reset()
	get_tree().reload_current_scene.call_deferred()


func _process(delta: float) -> void:
	if _options.has("crowd") and not _crowd_spawned and biome and map and PlayerRegistry.count() > 0:
		_spawn_crowd(int(_options.crowd))
	if _options.has("perf"):
		_tick_perf(delta)


## --crowd=N: N of the set's mobs (every kind but bosses and generators) around player 1, hunting (a performance stress scene).
func _spawn_crowd(count: int) -> void:
	_crowd_spawned = true
	var pc := PlayerRegistry.get_players()[0] as Node2D
	var defs: Array[EnemyDefinition] = []
	for kind: StringName in biome.enemies:
		var def: EnemyDefinition = biome.enemies.get(kind)
		if def and def.behavior != &"boss" and def.behavior != &"generator":
			defs.append(def)
	if defs.is_empty():
		return
	var placed := 0
	for i in count * 8:
		if placed >= count:
			break
		var ring := 40.0 + 14.0 * float(i / 16)
		var spot := pc.global_position + Vector2.from_angle(TAU * float(i % 16) / 16.0 + float(i / 16) * 0.37) * ring
		if not map.layout.is_walkable(map.world_to_cell(spot)):
			continue
		var enemy := EnemyFactory.create(defs[placed % defs.size()], world, map, spot)
		enemy.always_aggro = true
		world.add_child(enemy)
		enemy.alert()
		placed += 1
	print("[game] crowd=%d" % placed)


## --perf=N: every second, log FPS, frame time and node counts; quit after N seconds.
func _tick_perf(_delta: float) -> void:
	# Wall-clock frame time: delta is scaled by slow motion and hit-stop (finishers), which hid real drops.
	var now := Time.get_ticks_usec()
	var real := (now - int(_perf.get("last", now))) / 1000000.0
	_perf.last = now
	_perf.t += real
	_perf.frames += 1
	_perf.worst = maxf(_perf.worst, real)
	if _perf.t < 1.0:
		return
	_perf.total += _perf.t
	print("[perf] t=%.0f fps=%.0f worst_ms=%.1f process_ms=%.1f physics_ms=%.1f nodes=%d enemies=%d effects=%d world=%d draw_calls=%d" % [_perf.total,
		_perf.frames / _perf.t, _perf.worst * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		get_tree().get_nodes_in_group("enemies").size(), effects_root.get_child_count() if effects_root else 0,
		world.get_child_count() if world else 0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	_perf.t = 0.0
	_perf.frames = 0
	_perf.worst = 0.0
	if _perf.total >= float(_options.perf):
		get_tree().quit(0)


func _physics_process(delta: float) -> void:
	_stats.elapsed += delta
	var total: float = run.elapsed if run else _stats.elapsed
	if _options.has("smoke-test") and total > (HUMAN_TIMEOUT if _options.has("human") else SMOKE_TIMEOUT):
		_finish(1, "timeout")


## `--open=quest --quest-step=ID`: the steps ID needs are done and P1 stands by its thing; with `--quest-take` the
## step is done too (its item card, lines and what you carry). Without a step, the next main one. Give a pause
## page as `--open` instead to see it with that step in play.
func _look_at_quest(pc: PlayerCharacter) -> void:
	var quest := QuestTracker.of(get_tree())
	if pc == null or quest == null:
		return
	var id := str(_options.get("quest-step", quest.log.next_main().get("id", "")))
	if not quest.log.has(id):
		return
	for s in quest.log.steps:
		if str(s.id) == id:
			break
		quest.log.complete(str(s.id))
	EventBus.campaign_quest_changed.emit("")
	if quest.positions.has(id):
		pc.global_position = (quest.positions[id] as Vector2) + (Vector2.ZERO if bool(quest.log.step(id).get("lock", false)) else Vector2(-20, 12))
		camera.global_position = pc.global_position
	if _options.has("quest-take"):
		for box in get_tree().get_nodes_in_group("story_dialogue"):
			(box as StoryDialogue).close()
		for o in get_tree().get_nodes_in_group("quest_objects"):
			if o is QuestTarget and (o as QuestTarget).step_id == id and (o as QuestTarget).is_windlass():
				(o as QuestTarget).use(pc)
				return
		quest.complete(id, pc)


## SceneTree.process_frame also fires while paused (menus), so screenshots can capture them.
func _on_frame() -> void:
	_shot_frames += 1
	var at := int(_options.get("screenshot-frames", 240))
	if _options.has("clean"):
		_clean_shot(at)
	if _shot_frames == at - int(_options.get("open-lead", 30)) and _options.has("open"):
		var pc := PlayerRegistry.get_players()[0] as PlayerCharacter if PlayerRegistry.count() > 0 else null
		if _options.has("quest-step") and str(_options.open) != "quest":
			_look_at_quest(pc)
		match str(_options.open):
			"inventory", "skills", "stats", "character", "show", "notebook", "notebook_rules", "notebook_story", "notebook_incidents", "show_quests", "show_cast", "controls", "guide", "guide_skills", "guide_tree", "guide_armory", "guide_bestiary", "dev":
				if str(_options.open) == "guide_tree" and FieldNotes.active:
					FieldNotes.active.record_discovery("skill_tree")
				var hud := get_tree().get_first_node_in_group("hud") as Hud
				if hud:
					hud.open_pause_page(str(_options.open))
			"shop", "shop_gear", "shop_workshop", "shop_sell", "shop_boxes", "shop_sponsors", "shop_unbox":
				if pc and director:
					pc.gold += 400
					pc.boxes.append_array([LootBox.Tier.BRONZE, LootBox.Tier.GOLD, LootBox.Tier.GOLD])
					pc.add_hype(&"boss_kill", 1.5)
					director.open_shop(pc)
					var shop := get_tree().get_first_node_in_group("fullscreen_menu") as ShopMenu
					if shop and str(_options.open) == "shop_unbox":
						shop.show_tab("boxes")
						shop._open_box(LootBox.Tier.GOLD)
						shop._reveal.skip()
					elif shop and str(_options.open) != "shop":
						shop.show_tab.call_deferred(str(_options.open).trim_prefix("shop_"))
			"exit":
				var exit := get_tree().get_first_node_in_group("stairs") as Node2D
				if pc and exit:
					pc.global_position = exit.global_position + Vector2(0, 24)
					camera.global_position = pc.global_position
					print("[game] exit style=%s" % exit.get("style"))
			"quest":
				_look_at_quest(pc)
			"stand":
				var spot := str(_options.get("stand-at", "")).split_floats(",")
				if pc and spot.size() == 2:
					pc.global_position = map.cell_to_world(Vector2i(int(spot[0]), int(spot[1])))
					camera.global_position = pc.global_position
			"boss_gate":
				# A look at the boss arena's way in from just outside it (boss floors only).
				var gate := get_tree().get_first_node_in_group("boss_gates") as Node2D
				if pc and gate:
					pc.global_position = gate.global_position + Vector2(0, 40)
					camera.global_position = gate.global_position
			"green_room", "guild_room":
				# A look at the safe room itself (furniture, signs): P1 stands in it, no menu.
				var group := "safe_zones" if str(_options.open) == "green_room" else "guild_halls"
				for node in get_tree().get_nodes_in_group(group):
					if node is GuildHall and group == "safe_zones":
						continue
					var room := node as GreenRoom
					if pc and room:
						pc.global_position = room.center() + Vector2(0, 20)
						camera.global_position = pc.global_position
						break
			"guild":
				var hall := get_tree().get_first_node_in_group("guild_halls") as GuildHall
				if pc and hall and hall.coach:
					pc.global_position = hall.coach.global_position + Vector2(0, 14)
					camera.global_position = pc.global_position
					hall.open_for(pc)
			"tavern_room":
				# The Lot with player 1 standing inside the Tavern, by its doorway.
				if pc and get_tree().get_first_node_in_group("lot_hub"):
					pc.global_position = map.cell_to_world(Vector2i(46, 19))
					camera.global_position = map.cell_to_world(Vector2i(48, 17))
			"back_room":
				# The Lot with player 1 in the STAFF ONLY room behind the Tavern, by Dr. Vask's Vat.
				if pc and get_tree().get_first_node_in_group("lot_hub"):
					pc.global_position = map.cell_to_world(LotLayout.VAT + Vector2i(1, 3))
					camera.global_position = map.cell_to_world(LotLayout.BACK_LAB.get_center())
			"lot_stage", "lot_tour", "lot_accounts", "lot_fame", "lot_merch", "lot_craft", "lot_tavern", "lot_help_merch", "lot_help_craft", "lot_help_tavern", "lot_prop", "lot_network", "lot_vat":
				# A vendor's window; --lot-tab=ID turns to one of its pages (staff, perk, kit, how...).
				var hub := get_tree().get_first_node_in_group("lot_hub") as LotHub
				var window := hub.open_booth(str(_options.open).trim_prefix("lot_")) if hub else null
				if window and _options.has("lot-tab"):
					window.open_tab(str(_options["lot-tab"]))
			"lot_at":
				# The Lot with player 1 at a vendor's front step (--lot-at=merch_store; LotGuide ids).
				var deck := get_tree().get_first_node_in_group("lot_hub") as LotHub
				var booth := deck.booths.get(StringName(str(_options.get("lot-at", "merch_store")))) as LotKiosk if deck else null
				if pc and booth:
					pc.global_position = booth.global_position + Vector2(6, 22)
					camera.global_position = pc.global_position
			"lot_map", "map":
				var plan_view := get_tree().get_first_node_in_group("minimap") as Minimap
				if plan_view:
					plan_view.big = true
			"finisher":
				# The first sponsor's finisher at their top tier, mid-floor 2 (--open-lead picks the moment).
				if pc and director and RunState.current:
					RunState.current.depth = maxi(RunState.current.depth, HypeMeter.FINISHER_FLOOR)
					var sponsor: PatronDefinition = GameContent.patron_list()[0]
					if _options.has("finisher"):
						# The sponsor who owns that style; a style nobody has signed yet airs unbilled.
						var want := StringName(str(_options.finisher))
						var owner: PatronDefinition = null
						for p: PatronDefinition in GameContent.patron_list():
							if p.finisher_kind == want:
								owner = p
						if owner:
							sponsor = owner
						else:
							sponsor.finisher_kind = want
							sponsor.finisher_name = String(want).capitalize()
							sponsor.finisher_billing = ""
					director.sign_patron(pc, sponsor.id)
					var guard := 0
					while sponsor.tier_for(pc.favour) < sponsor.tier_thresholds.size() and guard < 500:
						ShowTracker.apply_tag(pc, sponsor.likes.keys()[0])
						guard += 1
					while not pc.hype.is_full():
						pc.add_hype(&"boss_kill")
					pc.try_finisher()
			"summary_death", "summary_win":
				if director:
					director.end_run(str(_options.open) == "summary_win")
			"promotion":
				if pc and director and pc.build.has_class():
					director.open_promotion_picker(pc)
			"level_up":
				if pc:
					while pc.build.picks == 0:
						pc.gain_xp(50, CampaignPace.NO_BAND)
					EventBus.level_up_requested.emit(pc)
	var burst := int(_options.get("screenshot-burst", 1))
	var step := maxi(1, int(_options.get("screenshot-step", 2)))
	if _shot_frames >= at and (_shot_frames - at) % step == 0:
		var shot := (_shot_frames - at) / step
		var path := String(_options["screenshot"])
		if burst > 1:
			path = "%s_%03d.%s" % [path.get_basename(), shot, path.get_extension()]
		get_viewport().get_texture().get_image().save_png(path)
		print("[game] screenshot saved: %s" % path)
		if shot >= burst - 1:
			get_tree().quit(0)


## --clean: the HUD and the floating words off, and the camera on --look.
func _clean_shot(at: int) -> void:
	# Frames nobody sees aren't drawn: it needs --fixed-fps, so a step is still 1/60 s.
	RenderingServer.render_loop_enabled = _shot_frames >= at - 5
	for c in get_children():
		if c is CanvasLayer and c != fog:
			(c as CanvasLayer).visible = false
	for n in get_tree().root.find_children("*", "WorldPrompt", true, false):
		(n as Node2D).visible = false
	var spot := str(_options.get("look", "")).split_floats(",")
	if spot.size() == 2 and camera:
		camera.set_process(false)
		camera.set_physics_process(false)
		camera.global_position = map.cell_to_world(Vector2i(int(spot[0]), int(spot[1])))
		camera.reset_smoothing()
		camera.reset_physics_interpolation()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F2:
		spawn_player(PlayerInput.Source.BOT)


## True if a player already reads this gamepad (its START then pauses instead of joining).
func owns_device(device: int) -> bool:
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc.input.device == device and pc.input.source in [PlayerInput.Source.GAMEPAD, PlayerInput.Source.ANY]:
			return true
	return false


## Drop-in local co-op: START on a pad nobody uses yet adds a player beside P1. A P1 who was on the
## pad keeps it; one on keyboard and mouse keeps those.
func join_gamepad(device: int) -> PlayerCharacter:
	if owns_device(device):
		return null
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc.input.source == PlayerInput.Source.ANY:
			pc.input.source = PlayerInput.Source.GAMEPAD if pc.input.is_using_gamepad() else PlayerInput.Source.KEYBOARD_MOUSE
	var anchor := PlayerRegistry.get_alive_players()
	var joined := spawn_player(PlayerInput.Source.GAMEPAD, device)
	if joined and not anchor.is_empty():
		joined.global_position = spawn_near(anchor[0].global_position)
		joined.reset_physics_interpolation()
	return joined


## A free floor spot close to a position (drop-in players appear next to their friend).
func spawn_near(pos: Vector2) -> Vector2:
	var origin := map.world_to_cell(pos)
	for r in range(1, 6):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := origin + Vector2i(dx, dy)
				if map.layout.is_walkable(c):
					return map.cell_to_world(c)
	return pos


func _on_player_died(_p: Node) -> void:
	_stats.deaths += 1


func _on_damage_dealt(target: Node, result: DamageResult, _source: Node) -> void:
	if target is PlayerCharacter:
		_stats.damage_taken += result.amount


func _on_entity_died(entity: Node, _killer: Node) -> void:
	if entity is EnemyBase:
		_stats.kills += 1


func _on_arena_cleared() -> void:
	if _options.has("smoke-test"):
		_finish(0, "cleared")


func _finish(code: int, reason: String) -> void:
	if _playtest:
		_playtest.close(reason)
	if _frames:
		_frames.close()
	if run:
		var levels := PackedStringArray()
		for entry in run.floor_log:
			levels.append(str(entry.level))
		var classes := PackedStringArray()
		for p in PlayerRegistry.get_players():
			classes.append(String((p as PlayerCharacter).build.base_class_id()))
		print("[smoke] result=%s time=%.1fs floors=%d kills=%d deaths=%d damage_taken=%d bailouts_used=%d players=%d levels=%s casts=%d items=%d classes=%s show=%s" % [
			reason, run.elapsed, int(run.stats.floors), int(run.stats.kills), int(run.stats.deaths), int(run.stats.damage_taken),
			int(run.stats.bailouts_used), PlayerRegistry.count(), ",".join(levels), _casts, int(run.stats.items_found), ",".join(classes),
			",".join(_show.keys().map(func(k: String) -> String: return "%s:%d" % [k, _show[k]]))])
	else:
		print("[smoke] result=%s time=%.1fs kills=%d deaths=%d damage_taken=%d players=%d" % [reason,
			_stats.elapsed, _stats.kills, _stats.deaths, _stats.damage_taken, PlayerRegistry.count()])
	get_tree().quit(code)


func _is_arena() -> bool:
	return _options.has("arena")


func _is_lot() -> bool:
	return LotHub.pending and not _is_arena()


## A storyline beat as dialogue: opens the dialogue box, or queues the lines on the one already up.
func _on_story_dialogue(lines: Array, heading: String, goal: String) -> void:
	var open := get_tree().get_first_node_in_group("story_dialogue") as StoryDialogue
	if open:
		open.add_lines(lines)
		return
	var accent := org.accent if org else Broadcast.ORANGE
	add_child(StoryDialogue.new().setup(StoryBook.for_run(RunState.current), lines, heading, goal, accent))


## The barman's side job (VaskParts): a season that still owes a Vat part hides it on one floor.
func _place_vask_part(plan: FloorPlan, run: RunState) -> void:
	var p := Profile.active
	if _cmap or run.campaign or p == null or not p.part_wanted(run.org_id, run.story_season):
		return
	if run.depth != VaskParts.floor_for(run.run_seed, run.season_floors):
		return
	var cell := VaskParts.pick_cell(plan)
	if cell.x < 0:
		return
	world.add_child(VaskPart.new().setup(map.cell_to_world(cell), p.vat_parts, run.org_id, run.story_season))
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		EventBus.announcer_line.emit("There's a side job on this floor, too. The barman wants the %s, so if you see something glowing green, for once it isn't going to hurt you." % VaskParts.title(p.vat_parts)))


## The season's story on a generated floor; none on a hand-built campaign map (its quests come with C4).
func _floor_story() -> StoryBook:
	return StoryBook.new() if _campaign_map_id() != "" else StoryBook.for_run(run)


## Continuity secrets (ContinuitySecrets): the one airing that hides one puts it on one floor, in the vault
## if there is one. Never on the campaign or the arena; quietly, with no announcement.
func _place_secret(plan: FloorPlan, run: RunState) -> void:
	var p := Profile.active
	if _cmap or run.campaign or p == null:
		return
	var s := p.secret_wanted(run.org_id, run.story_season, run.story_rerun)
	if s.is_empty() or run.depth != ContinuitySecrets.floor_for(run.run_seed, run.season_floors):
		return
	var avoid: Array = []
	for part in get_tree().get_nodes_in_group("vask_parts"):
		avoid.append(map.world_to_cell((part as Node2D).position))
	var cell := ContinuitySecrets.pick_cell(plan, avoid)
	if cell.x >= 0:
		world.add_child(ContinuitySecret.new().setup(map.cell_to_world(cell), str(s.id)))


## An outdoor level's way home: its own arch in the wall behind the exit, unless the quest already hung a gate there.
func _place_exit_gate(stairs: Stairs) -> void:
	if _cmap.steps.any(func(s: Dictionary) -> bool: return bool(s.get("gate", false))) or not ExitGate.STYLES.has(_cmap.gate_look()):
		return
	var spot := CampaignGate.stand(map, plan.stairs_cell)
	var wings := GateWings.kind_for(_cmap.biome, _cmap.tile_art)
	GateWings.lay(wings, spot.at, spot.mirrored, world)
	stairs.gate = ExitGate.new().setup(spot, _cmap.gate_look(), wings)
	world.add_child(stairs.gate)


## A hub (the Gatehouse Camp): its gates instead of an exit. Each leads to one map; locked ones say what
## opens them. Gates opened since the last trip home are announced.
func _place_gates(built: Dictionary) -> void:
	var stairs := built.get("stairs") as Node
	if stairs:
		stairs.queue_free()
		built.erase("stairs")
	var c := CampaignState.current
	var cells := _cmap.gate_cells()
	for i in mini(cells.size(), _cmap.gates.size()):
		var to := CampaignState.map(_cmap.gates[i])
		if to == null:
			continue
		var opener := CampaignState.map(CampaignState.opener_of(to.id))
		var open := c != null and c.is_gate_open(to.id)
		var fresh := c != null and c.just_opened.has(String(to.id))
		var gate := CampaignGate.new().setup(CampaignGate.stand(map, cells[i]), to, open, fresh, opener.display_name if opener else "",
			c != null and c.flags.has("cleared:%s" % to.id))
		gate.wings = GateWings.kind_for(_cmap.biome, _cmap.tile_art)
		GateWings.lay(gate.wings, gate.position, gate.mirrored, world)
		world.add_child(gate)
	if c and not c.just_opened.is_empty():
		var names: Array[String] = []
		for g in c.just_opened:
			var m := CampaignState.map(StringName(g))
			names.append(m.display_name if m else g)
		c.just_opened.clear()
		get_tree().create_timer(1.5).timeout.connect(func() -> void:
			EventBus.announcer_line.emit(("There's another gate open now, and it goes to %s. The Gatekeeper has been told, but nobody asked the woods." if _cmap.id == CampaignState.HUB
				else "There's another road open now, and it goes to %s. I told the parish, and they said they already knew.") % ", ".join(names)))


## The doors to a level's side places.
func _place_side_doors() -> void:
	var cells := _cmap.side_cells()
	for i in mini(cells.size(), _cmap.sides.size()):
		var to := CampaignState.map(_cmap.sides[i])
		var c := CampaignState.current
		var door := SideDoor.new().setup_door(CampaignGate.stand(map, cells[i]), to, cells[i], c != null and c.flags.has("cleared:%s" % to.id))
		door.wings = GateWings.kind_for(_cmap.biome, _cmap.tile_art)
		GateWings.lay(door.wings, door.position, door.mirrored, world)
		world.add_child(door)


## The hand-built map this scene plays: the campaign's current map, or --campaign-map; "" = generated.
func _campaign_map_id() -> String:
	if CampaignState.current:
		return String(CampaignState.current.map_id)
	return str(_options.get("campaign-map", ""))


## A campaign map's intro (CampaignMap.intro), the first time this campaign gets there: the dialogue box
## with a person playing, the ON AIR banner's one line otherwise.
func _play_campaign_intro() -> void:
	var c := CampaignState.current
	if _cmap == null or c == null:
		return
	var said := _cmap.intro if c.first_visit(_cmap.id) else c.homecoming(_cmap.id)
	if said.is_empty():
		return
	if c.persist:
		c.save()
	var lines := StoryBook._lines(said)
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		if StoryDialogue.enabled:
			EventBus.story_dialogue.emit(lines, _cmap.display_name, _cmap.goal)
		else:
			EventBus.story_line.emit(str(lines[0].get("text", "")), _cmap.display_name, StoryBook.read_time(str(lines[0].get("text", "")))))


## Opens the campaign: the saved one, or a new one (automated runs always start fresh and never save).
func _begin_campaign() -> void:
	# `--campaign --campaign-map=ID` drops a fresh campaign, tickets and all, on that map and never saves it.
	var at := StringName(str(_options.get("campaign-map", "")))
	var test := _is_automated() or at != &""
	var c := CampaignState.begin(int(_options.get("seed", Time.get_ticks_usec() % 1000000)), test, not test)
	if at != &"":
		c.first_visit(CampaignState.HUB)
		c.travel(at)
	ProgressTracker.start_run()


## Campaign: the map's exit was taken (or a hub gate, or a death sent the party home: `to_map`). The party
## (already written into the run) travels to the next map; through a side place's door at `door`, for a while.
func campaign_travel(to_map: StringName = &"", door: Vector2i = Vector2i(-1, -1)) -> void:
	if _leaving:
		return
	if _options.has("smoke-test") and int(run.stats.floors) >= int(_options.get("floors", 1)):
		_finish(0, "descended")
		return
	var c := CampaignState.current
	if to_map == &"":
		to_map = _cmap.next_map if _cmap and _cmap.next_map != &"" else c.map_id
	if door.x >= 0:
		c.enter_side(to_map, door)
	else:
		c.travel(to_map)
	if c.persist:
		c.save()
	_leaving = true
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()


func _is_automated() -> bool:
	return _options.has("bot") or _options.has("lazy-bot") or _options.has("smoke-test") \
		or _options.has("players") or _options.has("screenshot") or _options.has("scenario")


## Lamps light a spot (the start, the stairs, a room's centre) but their stand goes on a free floor cell
## next to it, back from the camera where possible, so a candelabra never stands on the contestant.
func _lamp_stand_position(cell: Vector2i) -> Vector2:
	# By the exit it stands along the wall, clear of the doorway: its own lamp on one side, the room's on the other.
	if Vector2(cell).distance_to(plan.stairs_cell) < 3.5:
		var own := cell == plan.stairs_cell
		cell = plan.stairs_cell
		var back := Stairs.wall_behind(map.layout, cell) - cell
		var along := Vector2i(back.y, back.x) * (1 if own else -1)
		var apart := 4 if plan.exit_style == "road" else 2
		for d: Vector2i in [along * apart, along * -apart, along * (apart + 1), along * -(apart + 1)]:
			if map.layout.is_walkable(cell + d) and (map.layout.is_wall(cell + d + back) or map.layout.is_wall(cell + d + back * 2)):
				return map.cell_to_world(cell + d)
	for d: Vector2i in [Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		var c := cell + d
		if map.layout.is_walkable(c) and c != plan.start_cell and c != plan.stairs_cell:
			return map.cell_to_world(c)
	return map.cell_to_world(cell)


func _fog_mode() -> VisionGrid.Mode:
	# Home is no place for fog: The Lot, and the campaign's hubs, gates and all.
	if _is_lot() or (_cmap and _cmap.is_hub() and not _options.has("fog")):
		return VisionGrid.Mode.OFF
	match String(_options.get("fog", "radius" if _is_arena() else "hybrid")):
		"off":
			return VisionGrid.Mode.OFF
		"radius":
			return VisionGrid.Mode.RADIUS
		"los":
			return VisionGrid.Mode.LINE_OF_SIGHT
	return VisionGrid.Mode.HYBRID


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			continue
		var parts := arg.substr(2).split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else true
	Settings.gameplay_live = not _is_automated()
	if _options.has("prompts"):
		Settings.override("prompts", _options["prompts"])
	if _options.has("dev-tools"):
		Settings.override("dev_tools", true)
	if _options.has("god"):
		DevTools.god_mode = true
	if _options.has("corpse-runs"):
		DevTools.corpse_runs = true
