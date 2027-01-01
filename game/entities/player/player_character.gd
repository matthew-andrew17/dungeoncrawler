class_name PlayerCharacter
extends Actor
## A contestant. Consumes intents from its PlayerInput and never reads devices directly.
## Hurt is an overlay (flash + i-frames), not a state, so there is no stun-lock.
## What the attack button and the four skill slots do comes from the CharacterBuild (race, class,
## skills, items): the weapon picks the basic attack, the class its signature version and its dodge.
## Deliveries that move the body (combos, strikes, dashes, dodges, bow draws) are states here,
## everything else goes through SkillCaster.

enum State { IDLE, MOVE, ATTACK, SKILL, DODGE, DEAD, AIM, DRAW, DASH }
enum Phase { WINDUP, ACTIVE, RECOVERY }

const COLORS: Array[Color] = [Color("3fc1c9"), Color("f5a623"), Color("c77dff"), Color("7ed957")]
const CHARACTER: CharacterDefinition = preload("res://data/characters/contestant.tres")
## An attack pressed between shots or mid-cast waits this long instead of being dropped.
const ATTACK_BUFFER := 0.35
## Shortest gamepad aim distance (stick barely tilted) for aimed skills without a min_range.
const STICK_MIN_AIM := 40.0
## Gamepad aiming: the right stick slides the target this fast (px/s at full tilt), so it can be
## parked exactly on a spot; it starts at this fraction of the way from the minimum to the reach.
## Holding the stick ramps up to PAD_CURSOR_FAST over PAD_CURSOR_RAMP seconds, so long throws are
## quick while a small nudge stays precise. (Playtest: 120 px/s felt slow.)
const PAD_CURSOR_SPEED := 200.0
const PAD_CURSOR_FAST := 360.0
const PAD_CURSOR_RAMP := 0.35
const PAD_CURSOR_START := 0.6
## Item base or family -> held-weapon drawing (see weapon_look).
const WEAPON_LOOKS := {&"folding_chair": "chair", &"claw_hammer": "hammer", &"rusty_longsword": "sword",
	&"mop_staff": "staff", &"hobby_bow": "bow", &"bootleg_katana": "katana", &"sledgehammer": "sledgehammer",
	&"tire_iron": "tire_iron", &"selfie_stick": "selfie_stick", &"compound_bow": "compound_bow",
	&"repo_crossbow": "crossbow", &"sword": "sword", &"blunt": "hammer", &"staff": "staff", &"bow": "bow",
	&"rented_lute": "lute", &"battered_banjo": "banjo", &"kazoo_of_war": "kazoo", &"lute": "lute",
	&"prop_dagger": "dagger", &"letter_opener": "opener", &"shiv": "shiv", &"dagger": "dagger",
	&"hand_wraps": "wraps", &"knuckle_tape": "tape", &"oven_mitts_of_violence": "mitts", &"fists": "wraps",
	# The biome weapons are painted (or, the bows, listed in WeaponArt.BOWS) under their own ids.
	&"golden_plunger": "golden_plunger", &"toadstool_staff": "toadstool_staff", &"rat_traps": "rat_traps", &"rubber_band_bow": "rubber_band_bow",
	&"staple_remover": "staple_remover", &"conference_phone": "conference_phone", &"pallet_truck_handle": "pallet_truck_handle", &"barcode_wand": "barcode_wand",
	&"strapping_gun": "strapping_gun", &"hex_key": "hex_key", &"flat_pack_ukulele": "flat_pack_ukulele", &"throw_cushions": "throw_cushions",
	&"fireplace_sabre": "fireplace_sabre", &"candelabra": "candelabra", &"family_silver": "family_silver", &"rib_bow": "rib_bow",
	&"coffin_fiddle": "coffin_fiddle", &"knucklebones": "knucklebones", &"family_cleaver": "family_cleaver", &"toasting_fork": "toasting_fork",
	&"boning_knife": "boning_knife", &"espalier_bow": "espalier_bow", &"chapel_handbell": "chapel_handbell", &"rose_gauntlets": "rose_gauntlets",
	&"requisition_stamp": "requisition_stamp", &"index_spike": "index_spike", &"brass_bookends": "brass_bookends", &"wrecking_bar": "wrecking_bar",
	&"nail_gun": "nail_gun", &"musical_saw": "musical_saw", &"hedgers_billhook": "hedgers_billhook", &"yew_longbow": "yew_longbow",
	&"wasp_staff": "wasp_staff", &"sheep_shears": "sheep_shears", &"cowbell": "cowbell", &"baling_twine": "baling_twine",
	&"drain_bow": "drain_bow", &"sharpened_toothbrush": "sharpened_toothbrush", &"drainpipe_didgeridoo": "drainpipe_didgeridoo", &"full_size_keyboard": "full_size_keyboard",
	&"laser_pointer": "laser_pointer", &"stress_balls": "stress_balls", &"box_cutter": "box_cutter", &"reversing_alarm": "reversing_alarm",
	&"cargo_hooks": "cargo_hooks", &"table_leg": "table_leg", &"standard_lamp": "standard_lamp", &"coat_hanger_bow": "coat_hanger_bow",
	&"antler_bow": "antler_bow", &"dinner_gong": "dinner_gong", &"hall_gauntlets": "hall_gauntlets", &"burial_sword": "burial_sword",
	&"grandmothers_skull": "grandmothers_skull", &"coffin_nail": "coffin_nail", &"croquet_mallet": "croquet_mallet", &"garden_sprayer": "garden_sprayer",
	&"secateurs": "secateurs", &"guillotine_arm": "guillotine_arm", &"red_tape_bow": "red_tape_bow", &"concertina_file": "concertina_file",
	&"live_cable": "live_cable", &"putty_knife": "putty_knife", &"half_bricks": "half_bricks", &"blackthorn_spike": "blackthorn_spike",
	&"fairy_harp": "fairy_harp", &"badger_mitts": "badger_mitts", &"pitchfork": "pitchfork", &"weathervane": "weathervane",
	&"barbed_wire_bow": "barbed_wire_bow", &"roasting_spit": "roasting_spit", &"frying_pan_banjo": "frying_pan_banjo", &"waffle_irons": "waffle_irons",
	&"paviours_rammer": "paviours_rammer", &"lamplighters_pole": "lamplighters_pole", &"door_knockers": "door_knockers",
	&"street_organ": "street_organ", &"umbrella_bow": "umbrella_bow", &"hatpin": "hatpin"}
## Half-arc (radians) each weapon sweeps through a melee swing: heavy things swing wide.
const SWING_ARCS := {"chair": 1.4, "hammer": 1.5, "sledgehammer": 1.7, "tire_iron": 1.3, "sword": 1.1,
	"katana": 1.25, "staff": 0.7, "selfie_stick": 0.7, "bow": 0.5, "compound_bow": 0.5, "crossbow": 0.4, "fists": 0.5,
	"lute": 1.3, "banjo": 1.3, "kazoo": 1.2, "dagger": 0.8, "opener": 0.8, "shiv": 0.8, "wraps": 0.5, "tape": 0.5, "mitts": 0.6,
	"golden_plunger": 1.5, "toadstool_staff": 0.7, "rat_traps": 0.5, "rubber_band_bow": 0.5, "staple_remover": 0.8, "conference_phone": 1.3,
	"pallet_truck_handle": 1.5, "barcode_wand": 0.7, "strapping_gun": 0.5, "hex_key": 0.8, "flat_pack_ukulele": 1.3, "throw_cushions": 0.5,
	"fireplace_sabre": 1.2, "candelabra": 0.7, "family_silver": 0.8, "rib_bow": 0.5, "coffin_fiddle": 1.3, "knucklebones": 0.5,
	"family_cleaver": 1.2, "toasting_fork": 0.7, "boning_knife": 0.8, "espalier_bow": 0.5, "chapel_handbell": 1.3, "rose_gauntlets": 0.5,
	"requisition_stamp": 0.7, "index_spike": 0.8, "brass_bookends": 0.5, "wrecking_bar": 1.5, "nail_gun": 0.5, "musical_saw": 1.3,
	"hedgers_billhook": 1.2, "yew_longbow": 0.5, "wasp_staff": 0.7, "sheep_shears": 0.8, "cowbell": 1.3, "baling_twine": 0.5,
	"drain_bow": 0.5, "sharpened_toothbrush": 0.8, "drainpipe_didgeridoo": 1.3, "full_size_keyboard": 1.5, "laser_pointer": 0.7, "stress_balls": 0.5,
	"box_cutter": 0.8, "reversing_alarm": 1.3, "cargo_hooks": 0.5, "table_leg": 1.5, "standard_lamp": 0.7, "coat_hanger_bow": 0.5,
	"antler_bow": 0.5, "dinner_gong": 1.3, "hall_gauntlets": 0.5, "burial_sword": 1.2, "grandmothers_skull": 0.7, "coffin_nail": 0.8,
	"croquet_mallet": 1.5, "garden_sprayer": 0.7, "secateurs": 0.8, "guillotine_arm": 1.2, "red_tape_bow": 0.5, "concertina_file": 1.3,
	"live_cable": 0.7, "putty_knife": 0.8, "half_bricks": 0.5, "blackthorn_spike": 0.8, "fairy_harp": 1.3, "badger_mitts": 0.5,
	"pitchfork": 1.2, "weathervane": 0.7, "barbed_wire_bow": 0.5, "roasting_spit": 0.5, "frying_pan_banjo": 1.3, "waffle_irons": 0.5,
	"paviours_rammer": 1.6, "lamplighters_pole": 0.7, "door_knockers": 0.5, "street_organ": 1.3, "umbrella_bow": 0.5, "hatpin": 0.8}
## Weapon looks drawn by _draw_bow, and the ones held upright at rest like a walking stick.
const BOW_LOOKS := WeaponArt.BOW_LOOKS
const STAFF_LOOKS: Array[String] = ["staff", "selfie_stick", "toadstool_staff", "barcode_wand", "candelabra", "toasting_fork",
	"requisition_stamp", "wasp_staff", "laser_pointer", "standard_lamp", "grandmothers_skull", "garden_sprayer", "live_cable", "weathervane", "lamplighters_pole"]
## A swing pulls back this much (fraction of its arc) past the wind-up angle before the sweep, and
## overshoots the end by SWING_OVERSHOOT before settling in recovery.
const SWING_PULLBACK := 0.25
const SWING_OVERSHOOT := 0.15
## How fast a weapon that isn't mid-swing turns to where it should be (exponential, per second).
const WEAPON_TURN_SPEED := 18.0
## Seconds a cast pushes the held weapon toward the aim (staff thrust, tip flare).
const CAST_KICK_TIME := 0.18
## The body behind a main attack that shoots (the skill's `pose`): this long standing, shorter on the run so the feet
## get their turn.
const SHOT_POSE_TIME := 0.28
const SHOT_POSE_RUN := 0.17
## Seconds a skill's pose lasts (weapon raised for a shout, pointed for a spell).
const POSE_TIME := 0.35
## Where the body turns about in a somersault, from the feet.
## How long a contestant stays down on one knee after a somersault, unless they walk off.
const LANDING_HOLD := 0.18
const FLIP_Z := 2
const HIPS := Vector2(0, -12)
## Seconds the swing smear lingers after the active window.
const SPRITE_SHEET := &"contestant"
## Sneaking squashes the sprite to this height.
const SNEAK_CROUCH := 0.75
## Seconds the death animation takes to topple.
const DEATH_ANIM_TIME := 0.45
const COMBO_WINDOW := 0.3
const CHAIN_FROM_RECOVERY := 0.4
const ATTACK_MOVE_FACTOR := 0.25
## A dodge pressed while it can't happen yet (mid-swing, mid-cast, on cooldown) waits this long.
const DODGE_BUFFER := 0.4
## Same for a skill press (mid-swing, mid-roll, or a cooldown about to end); only longer waits complain.
const SKILL_BUFFER := 0.4
const SKILL_CAST_TIME := 0.15
const AIM_MOVE_FACTOR := 0.45
const DRAW_MOVE_FACTOR := 0.5
## A bow released this early is a plain shot.
const MIN_DRAW := 0.12
## Sneaking: slower, and enemies only notice you at a fraction of their usual distance.
const SNEAK_SPEED_FACTOR := 0.45
const SNEAK_DETECTION_FACTOR := 0.4
## Melee damage multiplier against enemies that haven't noticed anyone yet.
const AMBUSH_MULTIPLIER := 2.5
const HIT_GRACE := 0.5
const RESPAWN_DELAY := 1.0
const RESPAWN_GRACE := 1.5
## Co-op (M7): a contestant who falls while a teammate is still up is downed for DOWNED_TIME seconds; a
## teammate standing within REVIVE_RADIUS for REVIVE_TIME stands them back up where they fell, at
## REVIVE_HEALTH, without spending a Sponsor Bailout. Solo play is unchanged.
const DOWNED_TIME := 20.0
const REVIVE_TIME := 2.5
const REVIVE_RADIUS := 30.0
const REVIVE_HEALTH := 0.35
## Noise radius (px) of a melee swing when the skill doesn't say.
const MELEE_NOISE := 110.0
const LEVEL_CURVE: LevelCurve = preload("res://data/progression/contestant_curve.tres")
## Co-op: XP picked up by one contestant goes in full to every living contestant this close.
const XP_SHARE_RADIUS := 400.0
## Seconds between "not enough mana" complaints.
const DENY_COOLDOWN := 0.8
## The finisher (full hype): a big nova around the contestant. Damage = base x level factor x DAMAGE
## stat; kills within FINISHER_WINDOW seconds count toward its multikill.
const FINISHER_RADIUS := 120.0
## How much a finisher slows the enemies in reach (they gawp), for the sponsor's finisher_stun seconds.
const FINISHER_GAWP_SLOW := 0.6
const FINISHER_DAMAGE := 42.0
const FINISHER_PER_LEVEL := 0.12
const FINISHER_WINDOW := 0.5
const FINISHER_TITLES: Array[String] = ["OBLITERATED!", "TOTAL CARNAGE!", "WIPEOUT!", "CLEAN SWEEP!",
	"OVERKILL!", "NO SURVIVORS!", "DEVASTATING!", "FLATTENED!"]

signal state_changed(state: State)

var player_index: int = 0
var input: PlayerInput
var definition: CharacterDefinition
var world: Node2D
var spawn_position: Vector2
## Corpse runs: this contestant's unrecovered corpse (PlayerCorpse), or null.
var corpse: Node2D = null
var color: Color = COLORS[0]
var state: State = State.IDLE
var gold: int = 0
## The fraction of an XP point CampaignPace left over.
var _xp_carry := 0.0
var experience := Experience.new(LEVEL_CURVE)
## Potions carried, four columns with a button each.
var belt := PotionBelt.new()
var _health_pour := PotionPour.new()
var _mana_pour := PotionPour.new()
var _pour_acc := 0.0
## Sponsor Bailouts (revives) left; -1 means unlimited (the M0 arena has no run).
var bailouts: int = -1
## Seconds left to be revived where they fell (0 = not downed), and how far a teammate's revive has got.
var downed_left := 0.0
var revive_progress := 0.0
var _downed_prompt: WorldPrompt
## Inside a Green Room: union rules, so no attacking and no taking damage.
var safe: bool = false
var dodge_cooldown: float = 0.0
## Celebrity unique state (ItemPowers): hits landed (screech counts them), the floor's first hit taken.
var power_hits: int = 0
## Landed hits with a biome weapon that does something every few (WeaponTrick fourth_*).
var trick_hits: int = 0
var first_hit_spent: bool = false
## Set before the node enters the tree to override the default (title-screen race, unclassed).
var build: CharacterBuild
var mana := ResourcePool.new()
## skill id -> seconds left.
var cooldowns: Dictionary = {}
## skill id -> RemoteCharge waiting for its detonation press.
var remote_charges: Dictionary = {}
var melee_hitbox: Hitbox
var _aim_guide: Node2D
var _offer_rng := RandomNumberGenerator.new()

var _phase: Phase = Phase.WINDUP
var _phase_time: float = 0.0
## The swing being performed: combo steps (basic attack) or a single strike step (a skill).
var _attack_def: SkillDefinition
var _attack_params: Dictionary = {}
var _combo: Array = []
var _combo_index: int = 0
var _attack_chains: bool = false
var _attack_speed: float = 1.0
var _combo_window: float = 0.0
var _attack_buffer: float = 0.0
## Set when the attack button fired an aimed skill: no basic attack until that button is released.
var _attack_spent := false
var _swing_dir: Vector2 = Vector2.RIGHT
## The held weapon's drawn angle (see _update_weapon_angle), a cast's thrust and a skill's pose.
var _weapon_angle: float = 0.0
var _cast_kick: float = 0.0
var _shot_pose: StringName = &""
var _shot_time: float = 1.0
var _pose: StringName = &""
var _pose_time: float = 0.0
var _pose_color: Color = Color.WHITE
## The painted pose of the skill being cast (AttackLook.POSES), none for the plain cast.
var _body_pose: StringName = &""
## The somersault this attack ends in (AttackLook.flip; {} for none), seconds since it left the ground (-1: hasn't),
## which way it goes, and how long the landing is still held once the attack is over. Drawing only.
var _flip := {}
var _flip_time := -1.0
var _flip_dir := Vector2.RIGHT
var _landing := 0.0
## The swing smear: from the angle the sweep started at to the weapon's latest, fading after.
var _active_start: float = 0.0
var _state_time: float = 0.0
var _sprite: ActorSprite
## The species-and-gear look the sprite wears; rebuilt (null) whenever the build changes.
var _look: ContestantLook = null
var _weapon_layer: Node2D
var _overlay: Node2D
var _dodge_dir: Vector2 = Vector2.RIGHT
var _dodge_def: SkillDefinition
var _dodge_params: Dictionary = {}
var _dodge_buffer: float = 0.0
var _skill_buffer: Array[float] = []
## Tumble rank 3: the next bow shot within this many seconds is fully drawn.
var _quickdraw: float = 0.0
var _shot_timer: float = 0.0
## Bow follow-through: seconds left of the release (string snap, recoil, streak) and how drawn it was.
var _loosed: float = 0.0
var _loosed_power: float = 0.0
const LOOSE_TIME := 0.3
var _aim_slot: int = -1
var _dash_def: SkillDefinition
var _dash_params: Dictionary = {}
var _dash_dir: Vector2 = Vector2.RIGHT
var _dash_spec: DamageSpec
## skill id -> {"time": left, "heal_rate": hp/s, "acc": fractional hp}.
## Unopened loot boxes (LootBox tiers), opened at the Green Room terminal.
var boxes: Array[int] = []
## Why each box was awarded (same order as boxes; "" when unknown), shown when it's opened.
var box_reasons: Array[String] = []
var hype := HypeMeter.new()
## Sponsoring patron id (PatronDefinition) or &"" and favour points with them.
var patron: StringName = &""
var favour: int = 0
## Highest favour tier reached with this patron (each new tier pays a box once).
var patron_best: int = 0
## Kills counted for the finisher in flight (ShowTracker adds them while finisher_window > 0).
var finisher_window: float = 0.0
## The finisher being performed (its effect node) and how long the contestant is still locked in it.
var _finisher: Finisher = null
var _finisher_lock: float = 0.0
## Seconds left of the finisher's invulnerability (the whole move, Finisher.guard_of).
var _finisher_guard: float = 0.0
var finisher_kills: int = 0
var _hype_tier: int = 0
var _buffs: Dictionary = {}
## Riposte: seconds left in which a blow is turned aside, and whether one was.
var _parry_left := 0.0
var _countered := false
## Untouchable for this step of a combo (Flip Kick's flip).
var _evading := false
## A drumbeat rallies the party once per swing, however many it hits.
var _rallied := false
## Steps left in a chain of them, and who it has been to (Roll Call).
var _hops_left := 0
var _hopped: Dictionary = {}
## Skills whose second use is free for a moment (Roll Through): id -> seconds left.
var _recast: Dictionary = {}
var _dash_free := false
## Enemies being carried along by a charge (Dramatic Entrance). Untyped: they can die on the way.
var _carried: Array = []
## The next swing out of the shadows (Shade Step) hits this much harder, for this long.
var _opening := 0.0
var _opening_left := 0.0
var _deny_timer: float = 0.0


func setup(p_index: int, p_input: PlayerInput, p_definition: CharacterDefinition, p_spawn: Vector2, p_world: Node2D) -> void:
	player_index = p_index
	input = p_input
	definition = p_definition
	spawn_position = p_spawn
	world = p_world
	position = p_spawn
	color = COLORS[p_index % COLORS.size()]
	name = "Player%d" % (p_index + 1)


func _ready() -> void:
	add_to_group("players")
	body_radius = 5.0
	if build == null:
		build = CharacterBuild.create(RunState.chosen_race)
		build.body_type = ContestantLook.body_or_default(RunState.chosen_body)
	_setup_actor(definition.to_stats(), Faction.PLAYER, 7.0, Vector2(0, -9))
	collision_layer = Layers.PLAYERS
	collision_mask = BODY_MASK
	health.grace_period = HIT_GRACE
	health.player = true
	input.name = "Input"
	add_child(input)
	_offer_rng.seed = hash("offers:%d" % player_index)
	_apply_level_stats()
	health.set_current(health.max_health)
	mana.fill()

	melee_hitbox = Hitbox.new()
	melee_hitbox.name = "MeleeHitbox"
	add_child(melee_hitbox)
	melee_hitbox.setup(Faction.PLAYER, 15.0)
	melee_hitbox.origin_node = self
	melee_hitbox.hit_landed.connect(_on_melee_hit)
	add_child(OcclusionSilhouette.new().setup(self, color, 26.0, 6.0))
	_sprite = ActorSprite.create(SPRITE_SHEET)
	add_child(_sprite)
	_weapon_layer = Node2D.new()
	_weapon_layer.name = "Weapon"
	_weapon_layer.draw.connect(_draw_weapon)
	add_child(_weapon_layer)
	_overlay = Node2D.new()
	_overlay.name = "Overlay"
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_update_sprite(0.0)
	_aim_guide = Node2D.new()
	_aim_guide.name = "AimGuide"
	_aim_guide.z_index = 6
	_aim_guide.draw.connect(_draw_aim_guide)
	add_child(_aim_guide)

	PlayerRegistry.register(self)
	EventBus.player_spawned.emit(self)


func _exit_tree() -> void:
	PlayerRegistry.unregister(self)


func can_dodge() -> bool:
	return state != State.DEAD and state != State.DASH and dodge_cooldown <= 0.0


func is_attack_active() -> bool:
	return state == State.ATTACK and _phase == Phase.ACTIVE


## Aiming, drawing and casting stay stealthy; only what the skill does makes noise.
func is_sneaking() -> bool:
	var quiet_state := state in [State.IDLE, State.MOVE, State.AIM, State.SKILL, State.DRAW]
	return quiet_state and input != null and input.sneak_held


# --- Build queries --------------------------------------------------------------------------------

## The attack button right now: a signature attack that costs mana (Fire Bolt) falls back to the
## weapon's plain attack (Staff Zap) while you can't pay for it.
func basic_def() -> SkillDefinition:
	var def := GameContent.skill(build.basic_attack())
	if def.mana_cost > 0.0 and mana != null and not mana.can_spend(def.mana_cost):
		return GameContent.skill(build.plain_attack())
	return def


func basic_params() -> Dictionary:
	return basic_def().params_at(build.basic_rank)


func dodge_def() -> SkillDefinition:
	return GameContent.skill(build.dodge_skill())


func dodge_params() -> Dictionary:
	return dodge_def().params_at(build.dodge_rank)


## Seconds between dodges for the class dodge at its rank (cooldown rate applies).
func dodge_cooldown_total() -> float:
	var def := dodge_def()
	return cooldown_total(def) * float(dodge_params().get("cooldown_scale", 1.0))


func slot_def(slot: int) -> SkillDefinition:
	if slot < 0 or slot >= build.slots.size() or build.slots[slot] == &"":
		return null
	return GameContent.skill(build.slots[slot])


func cooldown_left(skill_id: StringName) -> float:
	return float(cooldowns.get(skill_id, 0.0))


## Seconds the skill's full cooldown takes with the current cooldown rate.
func cooldown_total(def: SkillDefinition) -> float:
	return def.cooldown_at(build.rank(def.id)) / maxf(0.1, stats.get_value(StatBlock.COOLDOWN_RATE))


func has_charge_out(skill_id: StringName) -> bool:
	return remote_charges.has(skill_id) and is_instance_valid(remote_charges[skill_id])


func can_cast(def: SkillDefinition) -> bool:
	if def != null and _recast.has(def.id):
		return true
	return def != null and cooldown_left(def.id) <= 0.0 and mana.can_spend(def.mana_cost) \
		and gold >= int(def.params.get("gold_cost", 0))


## The skill being aimed (AIM state), or null.
## Gamepad aim target relative to the contestant while aiming (ZERO = not placed yet).
var _pad_cursor := Vector2.ZERO
## Seconds the aim stick has been pushed past half tilt (drives the cursor speed ramp).
var _pad_cursor_hold := 0.0


func aiming_def() -> SkillDefinition:
	return slot_def(_aim_slot) if state == State.AIM else null


## Bow draw progress 0..1 (DRAW state), else 0.
func draw_charge() -> float:
	if state != State.DRAW:
		return 0.0
	var draw_time := float(basic_params().get("charge_time", 1.0)) / basic_attack_speed()
	return clampf(_state_time / maxf(0.05, draw_time), 0.0, 1.0)


func draw_range() -> float:
	var p := basic_params()
	return float(p.range) * lerpf(1.0, float(p.get("charge_range", 1.0)), draw_charge())


## Reach of the skill being aimed: grows from max_range to charged_range for chargeable throws.
func aim_range() -> float:
	var def := aiming_def()
	if def == null:
		return 0.0
	var p := def.params_at(build.rank(def.id))
	var reach := float(p.max_range)
	if p.has("charged_range") and p.has("charge_time"):
		var t := clampf(_state_time / float(p.charge_time), 0.0, 1.0)
		reach = lerpf(reach, float(p.charged_range), t)
	return reach


func aim_target() -> Vector2:
	var def := aiming_def()
	if def == null:
		return global_position + facing * PlayerInput.STICK_AIM_DISTANCE
	var p := def.params_at(build.rank(def.id))
	var reach := aim_range()
	var distance := reach
	if input.aim_is_pointer:
		distance = clampf(input.aim_distance, float(p.get("min_range", 0.0)), reach)
	else:
		return global_position + _clamp_cursor(_pad_cursor if _pad_cursor != Vector2.ZERO else facing * reach, p, reach)
	return global_position + facing * distance


func _clamp_cursor(offset: Vector2, p: Dictionary, reach: float) -> Vector2:
	var near := minf(maxf(float(p.get("min_range", 0.0)), STICK_MIN_AIM), reach)
	var dir := offset.normalized() if offset.length() > 0.01 else facing
	return dir * clampf(offset.length(), near, reach)


## Gamepad: the right stick nudges the target point (slowly, proportional to tilt) instead of
## snapping it to stick direction x range; the left stick only walks.
func _steer_pad_cursor(def: SkillDefinition) -> void:
	var p := def.params_at(build.rank(def.id))
	var reach := aim_range()
	if _pad_cursor == Vector2.ZERO:
		var near := minf(maxf(float(p.get("min_range", 0.0)), STICK_MIN_AIM), reach)
		_pad_cursor = facing * lerpf(near, reach, PAD_CURSOR_START)
	var delta := get_physics_process_delta_time()
	_pad_cursor_hold = _pad_cursor_hold + delta if input.aim_stick.length() > 0.5 else 0.0
	var speed := lerpf(PAD_CURSOR_SPEED, PAD_CURSOR_FAST, clampf(_pad_cursor_hold / PAD_CURSOR_RAMP, 0.0, 1.0))
	_pad_cursor = _clamp_cursor(_pad_cursor + input.aim_stick * speed * delta, p, reach)
	facing = _pad_cursor.normalized()


# --- Pickups, XP and level-ups ----------------------------------------------------------------------

## Called by Combat when this contestant's hit kills an enemy (encore: the dodge comes back).
func on_kill() -> void:
	if ItemPowers.resets_dodge_on_kill(build.powers()):
		dodge_cooldown = 0.0


func collect_pickup(kind: StringName, amount: int) -> void:
	match kind:
		Pickup.GOLD:
			amount = roundi(amount * maxf(0.0, stats.get_value(StatBlock.GOLD_FIND)))
			gold += amount
			health.heal(roundi(ItemPowers.gold_heal(build.powers())))
		Pickup.HEALTH:
			health.heal(amount)
		Pickup.XP:
			for p in PlayerRegistry.get_alive_players():
				if p == self or p.global_position.distance_to(global_position) <= XP_SHARE_RADIUS:
					(p as PlayerCharacter).gain_xp(amount)
	EventBus.pickup_collected.emit(self, kind, amount)


## Picks up an item: worn at once if its slot is empty, otherwise bagged. Returns "equipped",
## "bagged" or "full" (left on the floor).
func take_item(item: Item) -> String:
	var result := build.take(item)
	if result == "equipped":
		refresh_build()
	if world and result != "full":
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28), item.name,
			item.color(), 9, 1.4))
	EventBus.item_found.emit(self, item, result)
	return result


## `band`: the level band the XP was earned in (CampaignPace; the map's own unless a ticket says otherwise).
func gain_xp(amount: int, band: Vector2i = CampaignPace.band) -> void:
	if amount <= 0 or not is_alive():
		return
	var worth := CampaignPace.worth(experience, amount, band) + _xp_carry
	amount = floori(worth + 0.0001)
	_xp_carry = maxf(0.0, worth - amount)
	if amount <= 0:
		return
	var levels := experience.add(amount)
	EventBus.xp_gained.emit(self, amount)
	if levels <= 0:
		return
	var before := health.max_health
	build.on_level(experience.level)
	_apply_level_stats()
	health.heal(health.max_health - before + int(health.max_health * LEVEL_CURVE.heal_on_level))
	mana.fill()
	if world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -30), "LEVEL %d" % experience.level,
			Color(0.55, 1.0, 0.75), 12, 1.2))
	EventBus.player_leveled.emit(self, experience.level)


## The open level-up offer (rolled on first look; [] if no pick is banked).
func open_offer() -> Array:
	return build.open_offer(_offer_rng)


## A fresh level-up hand (bought at the Concierge).
func reroll_offer() -> bool:
	return build.reroll_offer(_offer_rng)


## Banishes a card from the open offer for the rest of the season (bought at the Concierge).
func banish_offer(index: int) -> bool:
	return build.banish(index, _offer_rng)


func choose_offer(index: int) -> bool:
	if not build.choose(index):
		return false
	refresh_build()
	return true


## Re-derives stats after the build changed (offer, class, equipment). Keeps health and mana ratios.
func refresh_build() -> void:
	_look = null
	_apply_level_stats()
	# A new weapon mid-swing or mid-draw: drop the old attack rather than finish it with the new one.
	if (state == State.DRAW or (state == State.ATTACK and _attack_chains)) and _attack_def != basic_def():
		melee_hitbox.deactivate()
		_combo_window = 0.0
		_set_state(State.IDLE)
	EventBus.build_changed.emit(self)


## Spends one banked attribute point (level-up screen, character page).
func spend_stat_point(attribute: StringName) -> bool:
	if not build.spend_stat(attribute):
		return false
	refresh_build()
	return true


func _apply_level_stats() -> void:
	experience.apply_to(stats)
	build.apply_to(stats, experience.level)
	stats.remove_modifiers_from(&"patron")
	var sponsor := patron_def()
	if sponsor:
		for m in ModifierText.parse_all(sponsor.powers_at(sponsor.tier_for(favour)), &"patron"):
			stats.add_modifier(m)
	var ratio := float(health.current) / float(maxi(1, health.max_health))
	var new_max := int(stats.get_value(StatBlock.MAX_HEALTH))
	if new_max != health.max_health:
		health.set_max(new_max)
		if is_alive():
			health.set_current(maxi(1, roundi(new_max * ratio)))
	mana.set_max(stats.get_value(StatBlock.MAX_MANA))
	mana.regen = stats.get_value(StatBlock.MANA_REGEN)
	belt.rows = mini(PotionBelt.MAX_ROWS, PotionBelt.BASE_ROWS + build.belts)


func collect_potion(id: StringName) -> void:
	if not belt.add(id):
		return
	if world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28), Potions.name_of(id).to_upper(), Potions.color(id), 8, 1.0))
	EventBus.pickup_collected.emit(self, Pickup.POTION, 1)


## Drinks the bottom bottle of a belt column. Refused (false) when it would do nothing: the pool is full, or what
## is already pouring in will fill it.
func drink(column: int) -> bool:
	var id := belt.next(column)
	if id == &"" or not is_alive() or not wants_potion(id):
		return false
	belt.take(column)
	var share := Potions.share(id)
	match Potions.family(id):
		Potions.HEAL: _health_pour.add(ceilf(health.max_health * share), Potions.POUR_TIME)
		Potions.MANA: _mana_pour.add(mana.maximum * share, Potions.POUR_TIME)
		Potions.REJUV:
			health.heal(ceili(health.max_health * share))
			mana.restore(mana.maximum * share)
	if world:
		world.add_child(Puff.new().setup(global_position, Potions.color(id)))
	EventBus.potion_used.emit(self)
	return true


## Whether a potion of this kind would do any good right now.
func wants_potion(id: StringName) -> bool:
	var hurt := health.current + pouring_health() < health.max_health
	var dry := mana.current + _mana_pour.left < mana.maximum - 0.5
	match Potions.family(id):
		Potions.HEAL: return hurt
		Potions.MANA: return dry
		Potions.REJUV: return hurt or dry
	return false


## Health and mana still on their way from potions (the HUD shows them as the pale end of the bar).
func pouring_health() -> int:
	return ceili(_health_pour.left)


func pouring_mana() -> float:
	return _mana_pour.left


func _tick_pours(delta: float) -> void:
	if not is_alive():
		_health_pour.stop()
		_mana_pour.stop()
		_pour_acc = 0.0
		return
	if _mana_pour.active():
		mana.restore(_mana_pour.tick(delta))
	if _health_pour.active():
		_pour_acc += _health_pour.tick(delta)
		# Whole points only; the last step rounds up so none is lost.
		var whole := roundi(_pour_acc) if not _health_pour.active() else floori(_pour_acc)
		health.heal(whole)
		_pour_acc = _pour_acc - whole if _health_pour.active() else 0.0


## Restores this contestant from the run state (floor start or resume). A contestant who ended the
## last floor dead comes back at half health.
func load_record(record: Dictionary) -> void:
	gold = int(record.gold)
	belt.load_array(record.get("belt", []))
	bailouts = int(record.bailouts)
	var stored: Dictionary = record.get("build", {})
	if not stored.is_empty():
		build = CharacterBuild.from_dict(stored)
	boxes.assign(Array(record.get("boxes", [])))
	box_reasons.clear()
	for reason: Variant in record.get("box_reasons", []):
		box_reasons.append(str(reason))
	hype.value = float(record.get("hype", 0.0))
	patron = StringName(String(record.get("patron", ""))) if Features.SPONSORS else &""
	favour = int(record.get("favour", 0))
	patron_best = int(record.get("patron_best", 0))
	_hype_tier = hype.tier()
	experience.set_total(int(record.xp))
	build.on_level(experience.level)
	# _ready already dressed the sprite from the fresh default build; dress it from the loaded one.
	_look = null
	_apply_level_stats()
	var ratio := float(record.health) if bool(record.alive) and float(record.health) > 0.0 else 0.5
	health.set_current(maxi(1, roundi(health.max_health * ratio)))
	mana.fill()


func save_record(record: Dictionary) -> void:
	record.gold = gold
	record.belt = belt.to_array()
	record.bailouts = bailouts
	record.xp = experience.total
	record.level = experience.level
	record.alive = is_alive()
	record.health = float(health.current) / float(health.max_health)
	record.build = build.to_dict()
	record.boxes = boxes.duplicate()
	record.box_reasons = box_reasons.duplicate()
	record.hype = hype.value
	record.patron = String(patron)
	record.favour = favour
	record.patron_best = patron_best


## The signed patron's definition, or null.
func patron_def() -> PatronDefinition:
	return GameContent.patron(patron) if patron != &"" else null


func patron_tier() -> int:
	var def := patron_def()
	return def.tier_for(favour) if def else 0


## The signed patron while their finisher contract is unlocked (best tier this run reached its
## finisher_tier), else null: no contract, no finisher at all (GAME_DESIGN §12).
func finisher_contract() -> PatronDefinition:
	var def := patron_def()
	return def if def and patron_best >= def.finisher_tier else null


## Adds hype for a show moment (HypeMeter.GAINS) and announces tier changes.
func add_hype(event: StringName, mult: float = 1.0) -> void:
	hype.add(event, mult)
	_check_hype_tier()


func _tick_hype(delta: float) -> void:
	hype.tick(delta)
	_check_hype_tier()
	if finisher_window > 0.0:
		finisher_window = maxf(0.0, finisher_window - delta)
		if finisher_window <= 0.0:
			EventBus.finisher_used.emit(self, finisher_kills)


func _check_hype_tier() -> void:
	var t := hype.tier()
	if t != _hype_tier:
		_hype_tier = t
		EventBus.hype_tier_changed.emit(self, t)


## True while finishers can't air yet: a season's first floor (HypeMeter.FINISHER_FLOOR).
func finisher_locked() -> bool:
	return RunState.current != null and RunState.current.depth < HypeMeter.FINISHER_FLOOR


## Spends full hype on the finisher. False (with a nudge) if the meter isn't full or it's too early.
func try_finisher() -> bool:
	if not is_alive() or safe or finisher_window > 0.0 or state in [State.DODGE, State.DASH]:
		return false
	if finisher_locked():
		if _deny_timer <= 0.0 and world:
			_deny_timer = DENY_COOLDOWN
			world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28),
				"Finishers air from floor %d. Pilots don't get one." % HypeMeter.FINISHER_FLOOR, Color(0.8, 0.8, 0.9), 7, 1.0))
		return false
	var contract := finisher_contract()
	if contract == null:
		# Finishers are a sponsor's: nobody starts with one (playtest 2026-12-07, evening).
		if _deny_timer <= 0.0 and world:
			_deny_timer = DENY_COOLDOWN
			world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28),
				"No sponsor, no finisher. Sign one at the Concierge." if patron == &"" else "Your sponsor's contract tier isn't reached yet.",
				Color(0.8, 0.8, 0.9), 7, 1.0))
		return false
	if not hype.is_full():
		if _deny_timer <= 0.0 and world:
			_deny_timer = DENY_COOLDOWN
			world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28),
				"HYPE %d%%: the audience isn't ready" % roundi(hype.ratio() * 100.0), Color(0.8, 0.8, 0.9), 7, 0.8))
		return false
	hype.spend()
	_check_hype_tier()
	var kind: StringName = contract.finisher_kind
	finisher_kills = 0
	finisher_window = Finisher.duration_of(kind) + FINISHER_WINDOW * 0.4
	# The contestant stands and performs: any swing or draw in progress is dropped.
	if state != State.IDLE:
		melee_hitbox.deactivate()
		_combo_window = 0.0
		_set_state(State.IDLE)
	_finisher_lock = Finisher.lock_of(kind)
	_finisher_guard = Finisher.guard_of(kind)
	_stun_nearby(Finisher.stun_of(contract.finisher_stun, patron_tier()))
	var spec := DamageSpec.new(finisher_damage(), 260.0)
	spec.damage_type = contract.finisher_type()
	spec.status = contract.finisher_status.duplicate()
	spec.crit_chance = stats.get_value(StatBlock.CRIT_CHANCE)
	spec.crit_multiplier = stats.get_value(StatBlock.CRIT_MULTIPLIER)
	spec.hitstop = 0.08
	spec.shake = 7.0
	spec.source = self
	if world:
		_finisher = Finisher.new().setup(kind, global_position, FINISHER_RADIUS, spec, _finisher_targets(),
			Rng.stream(&"finisher").randi(), patron_tier())
		var name_text: String = contract.finisher_name
		var pick := Rng.stream(&"announcer").randi() % FINISHER_TITLES.size()
		var tag := FINISHER_TITLES[pick]
		if tag.begins_with(name_text.to_upper()):
			# "SEASON FINALE - SEASON FINALE!" stutters: the next tag instead.
			tag = FINISHER_TITLES[(pick + 1) % FINISHER_TITLES.size()]
		_finisher.title = "%s  -  %s" % [name_text.to_upper(), tag]
		_finisher.title_color = contract.color.lightened(0.25)
		_finisher.billing = contract.finisher_billing
		_finisher.billing_color = contract.color
		world.add_child(_finisher)
	health.heal(ceili(health.max_health * 0.15))
	if contract.finisher_refund > 0.0:
		hype.add_points(HypeMeter.MAX * contract.finisher_refund)
		_check_hype_tier()
	GameFeel.shake(4.0, 0.2)
	return true


## Slows every living enemy inside the finisher's reach (they gawp at the spectacle). A slow, not
## a stun: frozen crowds made the whole floor feel paused (playtest 2026-12-10).
func _stun_nearby(seconds: float) -> void:
	if seconds <= 0.0:
		return
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Actor
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or not e.is_alive():
			continue
		if e.global_position.distance_to(global_position) <= FINISHER_RADIUS:
			e.apply_status({"slow": FINISHER_GAWP_SLOW, "slow_time": seconds}, self)


## Living enemies inside the finisher's reach, nearest first (arrows and fireworks aim at them).
func _finisher_targets() -> Array[Vector2]:
	var found: Array = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		var d := e.global_position.distance_to(global_position)
		if d <= FINISHER_RADIUS and (not e.has_method("is_alive") or e.call("is_alive")):
			found.append([d, e.global_position])
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var out: Array[Vector2] = []
	for f: Array in found:
		out.append(f[1])
	return out


## Finisher damage before armour (base x level factor x DAMAGE stat).
func finisher_damage() -> float:
	return FINISHER_DAMAGE * (1.0 + FINISHER_PER_LEVEL * (experience.level - 1)) * stats.get_value(StatBlock.DAMAGE)


func can_respawn() -> bool:
	return bailouts != 0 or CorpseRules.active()


# --- Frame ------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	input.hold_ready = {&"level_up": build.has_level_up(), &"ammo": uses_ammo()}
	for i in PotionBelt.COLUMNS:
		input.belt_filled[i] = belt.next(i) != &""
	input.poll(self, delta)
	_tick_timers(delta)
	safe = state != State.DEAD and GreenRoom.is_safe(get_tree(), global_position)
	health.shielded = safe or _finisher_guard > 0.0
	if not input.attack_held:
		_attack_spent = false
	if input.attack_pressed and not safe and state != State.AIM:
		_attack_buffer = ATTACK_BUFFER
	if input.dodge_pressed and state != State.DEAD:
		_dodge_buffer = DODGE_BUFFER
	_skill_buffer.resize(PlayerInput.SKILL_SLOTS)
	for i in PlayerInput.SKILL_SLOTS:
		if input.skill_pressed[i] and state != State.DEAD and not (state == State.AIM and i == _aim_slot):
			_skill_buffer[i] = SKILL_BUFFER
	if state != State.DEAD:
		for i in PotionBelt.COLUMNS:
			if input.belt_pressed[i]:
				drink(i)
		if input.level_up_pressed:
			EventBus.level_up_requested.emit(self)
		if input.ammo_pressed:
			cycle_ammo()
		if input.finisher_pressed:
			try_finisher()

	if _finisher_lock > 0.0 and state != State.DEAD:
		# Performing: free to walk or dodge (playtest 2026-12-10), but the weapon is up for the
		# pose, so no attack or skill fires until it drops.
		_attack_buffer = 0.0
		_skill_buffer.fill(0.0)
	var move_velocity := _process_state(delta)

	velocity = Tuning.iso(move_velocity) + _tick_knockback(delta)
	move_and_slide()
	_update_visibility()
	_update_sprite(delta)
	queue_redraw()
	_weapon_layer.queue_redraw()
	_overlay.queue_redraw()
	_aim_guide.queue_redraw()


func _process_state(delta: float) -> Vector2:
	var move_velocity := Vector2.ZERO
	match state:
		State.DEAD:
			_process_dead()
		State.IDLE, State.MOVE:
			move_velocity = _process_free()
		State.ATTACK:
			move_velocity = _process_attack(delta)
		State.SKILL:
			move_velocity = input.move * _speed() * 0.5
			if _state_time >= SKILL_CAST_TIME:
				_set_state(State.IDLE)
		State.AIM:
			move_velocity = _process_aim()
		State.DRAW:
			move_velocity = _process_draw()
		State.DODGE:
			move_velocity = _process_dodge()
		State.DASH:
			move_velocity = _process_dash()
	return move_velocity


func _tick_timers(delta: float) -> void:
	_state_time += delta
	_tick_flash(delta)
	_tick_pours(delta)
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	_attack_buffer = maxf(0.0, _attack_buffer - delta)
	_dodge_buffer = maxf(0.0, _dodge_buffer - delta)
	for i in _skill_buffer.size():
		_skill_buffer[i] = maxf(0.0, _skill_buffer[i] - delta)
	_quickdraw = maxf(0.0, _quickdraw - delta)
	_combo_window = maxf(0.0, _combo_window - delta)
	_shot_timer = maxf(0.0, _shot_timer - delta)
	_loosed = maxf(0.0, _loosed - delta)
	_cast_kick = maxf(0.0, _cast_kick - delta)
	_pose_time = maxf(0.0, _pose_time - delta)
	_shot_time += delta
	_deny_timer = maxf(0.0, _deny_timer - delta)
	_parry_left = maxf(0.0, _parry_left - delta)
	_opening_left = maxf(0.0, _opening_left - delta)
	for id: StringName in _recast.keys():
		_recast[id] = float(_recast[id]) - delta
		if float(_recast[id]) <= 0.0:
			_recast.erase(id)
	_finisher_lock = maxf(0.0, _finisher_lock - delta)
	_finisher_guard = maxf(0.0, _finisher_guard - delta)
	for id: StringName in cooldowns.keys():
		cooldowns[id] = maxf(0.0, float(cooldowns[id]) - delta)
	if is_alive():
		mana.tick(delta)
	_tick_buffs(delta)
	_tick_hype(delta)


func _speed() -> float:
	return stats.get_value(StatBlock.MOVE_SPEED)


func _free_speed(factor: float = 1.0) -> float:
	return _speed() * (minf(factor, SNEAK_SPEED_FACTOR) if input.sneak_held else factor)


func _process_free() -> Vector2:
	if input.aim.length() > 0.1:
		facing = input.aim
	if _try_dodge():
		return Vector2.ZERO
	if _try_buffered_skill(safe):
		return Vector2.ZERO
	if not safe:
		if _attack_buffer > 0.0 or (input.attack_held and not _attack_spent):
			if _try_basic_attack():
				return Vector2.ZERO
	_set_state(State.MOVE if input.move.length() > 0.1 else State.IDLE)
	return input.move * _free_speed()


# --- Basic attack -----------------------------------------------------------------------------------

## What the attack button does depends on the weapon (and the class's signature attack for it): a
## melee combo, a shot every interval, or (the Hunter's bow) hold to draw, release to loose.
func _try_basic_attack() -> bool:
	var def := basic_def()
	var p := basic_params()
	match def.delivery:
		&"melee_combo":
			var steps: Array = []
			for step: Dictionary in p.combo:
				var s := step.duplicate()
				s.damage = float(step.damage) * def.damage_factor(build.rank(def.id))
				steps.append(s)
			var next := (_combo_index + 1) % steps.size() if _combo_window > 0.0 and _attack_def == def else 0
			_start_attack(def, p, steps, next, true)
			return true
		&"projectile":
			if _shot_timer > 0.0:
				return false
			_attack_buffer = 0.0
			if p.has("charge_time"):
				if _quickdraw > 0.0:
					_loose_arrow()
					return false
				_set_state(State.DRAW)
				return true
			if def.tags.has("bow"):
				var shot := p.duplicate()
				var spec := SkillCaster.make_spec(self, def, p, float(p.damage))
				SkillCaster.apply_ammo(self, def, shot, spec)
				_imbue(shot, spec)
				SkillCaster.fire_projectiles(self, def, shot, spec, facing)
				EventBus.basic_attack_used.emit(self, &"bow", def.id, false)
				_loosed = LOOSE_TIME
				_loosed_power = 0.3
				if def.noise > 0.0:
					EventBus.noise_emitted.emit(global_position, def.noise, self)
			else:
				SkillCaster.cast(self, def, build.rank(def.id), Vector2.ZERO)
				show_cast(def, p)
				_cast_kick = CAST_KICK_TIME
				_shot_pose = StringName(str(p.get("pose", "")))
				_shot_time = 0.0
				EventBus.basic_attack_used.emit(self, &"spell", def.id, false)
			mana.spend(def.mana_cost)
			_shot_timer = float(p.interval) / _attack_speed_stat()
			return false
	return false


## Loads the next special ammo you hold (the "ammo" key).
func cycle_ammo() -> void:
	build.cycle_ammo()
	var def := build.loaded_ammo()
	if world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28),
			def.display_name if def else "Plain arrows", def.color if def else Color(0.85, 0.8, 0.7), 8, 0.9))
	EventBus.build_changed.emit(self)


## True when the basic attack fires something special ammo fits (bows, for now).
func uses_ammo() -> bool:
	var def := GameContent.skill(build.basic_attack())
	return def != null and def.tags.has("bow")


func collect_ammo(id: StringName, rounds: int) -> void:
	var def := GameContent.ammo_def(id)
	if def == null:
		return
	# Never switches what is loaded: the contestant picks their ammo (the ammo key or the Inventory).
	build.add_ammo(id, rounds)
	if FieldNotes.active:
		FieldNotes.active.record_item(id)
	if world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28),
			"+%d %s [%s]" % [rounds, def.display_name, Keybinds.short_label(&"ammo")], def.color, 8, 1.0))
	EventBus.build_changed.emit(self)


func _attack_speed_stat() -> float:
	return basic_attack_speed()


## Basic attack speed: the weapon's own speed times the ATTACK_SPEED stat.
func basic_attack_speed() -> float:
	var weapon := build.equipped(&"weapon")
	var weapon_speed := weapon.attack_speed if weapon else 1.0
	return maxf(0.1, weapon_speed * stats.get_value(StatBlock.ATTACK_SPEED))


## The attack button's numbers for the Character page: damage per hit (each combo step, or a fully
## drawn shot), hits per second and average damage per second with crits, before enemy armor.
func basic_attack_report() -> Dictionary:
	var def := basic_def()
	var p := basic_params()
	var aspd := basic_attack_speed()
	var hits: Array[int] = []
	var cycle := 0.0
	if def.delivery == &"melee_combo":
		for step: Dictionary in p.combo:
			var s := p.duplicate()
			s.merge(step, true)
			hits.append(roundi(SkillCaster.make_spec(self, def, s, float(step.damage) * def.damage_factor(build.rank(def.id))).amount))
			cycle += (float(step.windup) + float(step.active) + float(step.recovery) * CHAIN_FROM_RECOVERY) / aspd
	else:
		var dmg := float(p.get("damage", 0.0))
		if p.has("charge_time"):
			dmg *= float(p.get("charge_damage", 1.0))
			cycle += float(p.charge_time) / aspd
		cycle += float(p.get("interval", 1.0)) / aspd
		for i in maxi(1, int(p.get("count", 1))):
			hits.append(roundi(SkillCaster.make_spec(self, def, p, dmg).amount))
	var total := 0
	for h in hits:
		total += h
	cycle = maxf(0.05, cycle)
	var crit := stats.get_value(StatBlock.CRIT_CHANCE) * maxf(0.0, stats.get_value(StatBlock.CRIT_MULTIPLIER) - 1.0)
	return {"name": def.display_name, "hits": hits, "per_second": hits.size() / cycle, "dps": total / cycle * (1.0 + crit),
		"type": String(def.damage_type_in(p)), "mana": def.mana_cost, "combo": def.delivery == &"melee_combo"}


## The Gear tab's main numbers {dps, armor, health, mana}, as you are or as you'd be wearing `item`.
func gear_numbers(item: Item = null) -> Dictionary:
	var worn: Item = build.equipped(item.slot) if item else null
	if item:
		build.equipment[item.slot] = item
		build.apply_to(stats, experience.level)
	var out := {"dps": float(basic_attack_report().dps), "armor": stats.get_value(StatBlock.ARMOR),
		"health": stats.get_value(StatBlock.MAX_HEALTH), "mana": stats.get_value(StatBlock.MAX_MANA)}
	if item:
		if worn:
			build.equipment[item.slot] = worn
		else:
			build.equipment.erase(item.slot)
		build.apply_to(stats, experience.level)
	return out


## basic_attack_report as if `item` were the worn weapon (null = bare fists): the bag, shop and
## Sell tab show it, so comparing weapons doesn't mean wearing each one and opening the Character page.
func weapon_report(item: Item) -> Dictionary:
	var worn := build.equipped(&"weapon")
	if item == worn:
		return basic_attack_report()
	if item:
		build.equipment[&"weapon"] = item
	else:
		build.equipment.erase(&"weapon")
	build.apply_to(stats, experience.level)
	var report := basic_attack_report()
	if worn:
		build.equipment[&"weapon"] = worn
	else:
		build.equipment.erase(&"weapon")
	build.apply_to(stats, experience.level)
	return report


func _process_draw() -> Vector2:
	if input.aim.length() > 0.1:
		facing = input.aim
	if _try_dodge():
		return Vector2.ZERO
	if safe:
		_set_state(State.IDLE)
		return Vector2.ZERO
	if not input.attack_held:
		_loose_arrow()
		_set_state(State.IDLE)
		return Vector2.ZERO
	return input.move * _free_speed(DRAW_MOVE_FACTOR)


## Toxic Quiver: while it lasts, every arrow you loose carries its poison (on top of any special ammo).
func _imbue(shot: Dictionary, spec: DamageSpec) -> void:
	for id: StringName in _buffs:
		var extra: Dictionary = (_buffs[id] as Dictionary).get("imbue", {})
		if extra.is_empty():
			continue
		var status := spec.status.duplicate()
		for key: String in extra:
			status[key] = maxf(float(status.get(key, 0.0)), float(extra[key]))
		spec.status = status
		shot["color"] = _buffs[id].color
		if str(shot.get("trail", "")) == "":
			shot["trail"] = "glue"


func _loose_arrow() -> void:
	var def := basic_def()
	var p := basic_params()
	var t := draw_charge() if state == State.DRAW and _state_time >= MIN_DRAW else 0.0
	_loosed = LOOSE_TIME
	_loosed_power = maxf(t, 0.3)
	if _quickdraw > 0.0:
		t = 1.0
		_quickdraw = 0.0
	var shot := p.duplicate()
	shot.range = float(p.range) * lerpf(1.0, float(p.get("charge_range", 1.0)), t)
	if t >= 1.0 and p.has("charged_pierce"):
		shot.pierce = int(p.charged_pierce)
	var spec := SkillCaster.make_spec(self, def, p, float(p.damage) * lerpf(1.0, float(p.get("charge_damage", 1.0)), t))
	SkillCaster.apply_ammo(self, def, shot, spec)
	_imbue(shot, spec)
	SkillCaster.fire_projectiles(self, def, shot, spec, facing)
	EventBus.basic_attack_used.emit(self, &"bow", def.id, false)
	_shot_timer = float(p.interval) / _attack_speed_stat()
	if def.noise > 0.0:
		EventBus.noise_emitted.emit(global_position, def.noise, self)


## Starts a swing. Basic combos chain and speed up with attack speed; a strike skill is one step.
func _start_attack(def: SkillDefinition, p: Dictionary, steps: Array, index: int, chains: bool) -> void:
	_attack_def = def
	_attack_params = p
	_combo = steps
	_combo_index = index
	_attack_chains = chains
	_attack_speed = _attack_speed_stat() if chains else 1.0
	_rallied = false
	if index == 0:
		_flip = AttackLook.flip(p, steps)
		_flip_time = -1.0
		_landing = 0.0
		_countered = false
		_parry_left = float(p.get("parry", 0.0))
	_phase = Phase.WINDUP
	_phase_time = 0.0
	_attack_buffer = 0.0
	if input.aim.length() > 0.1:
		facing = input.aim
	_swing_dir = facing
	if p.has("swings") and float(p.reach) <= 0.0:
		# Blows that land all round are thrown all round (Flurry); only the drawing cares which way.
		_swing_dir = facing.rotated(TAU * 0.4 * index)
	_set_state(State.ATTACK)


func _process_attack(delta: float) -> Vector2:
	_phase_time += delta * _attack_speed
	if _flip_time >= 0.0:
		_flip_time += delta * _attack_speed
	var step: Dictionary = _combo[_combo_index]
	match _phase:
		Phase.WINDUP:
			if _try_dodge():
				return Vector2.ZERO
			if _phase_time >= float(step.windup):
				_phase = Phase.ACTIVE
				_phase_time = 0.0
				_activate_melee(step)
		Phase.ACTIVE:
			if _phase_time >= float(step.active):
				melee_hitbox.deactivate()
				_stop_evading()
				# Noise after the swing lands, so an ambush hits before the pack hears it.
				var noise := _attack_def.noise if _attack_def.noise > 0.0 else MELEE_NOISE
				EventBus.noise_emitted.emit(global_position, noise, self)
				_phase = Phase.RECOVERY
				_phase_time = 0.0
			else:
				if _attack_params.has("mobile"):
					return _attack_walk()
				# A drunk's punch goes one way while the drunk goes another (sway).
				return _swing_dir.rotated(float(step.get("sway", 0.0))) * float(step.get("lunge", 0.0))
		Phase.RECOVERY:
			if _try_dodge():
				return Vector2.ZERO
			if not safe and _try_buffered_skill():
				melee_hitbox.deactivate()
				return Vector2.ZERO
			if _attack_chains:
				var wants_next := _attack_buffer > 0.0 or input.attack_held
				if wants_next and _combo_index < _combo.size() - 1 and _phase_time >= float(step.recovery) * CHAIN_FROM_RECOVERY:
					_start_attack(_attack_def, _attack_params, _combo, _combo_index + 1, true)
					return Vector2.ZERO
			elif _combo_index < _combo.size() - 1 and _phase_time >= float(step.recovery):
				# A strike skill with several swings (Flurry) goes through them on its own.
				_start_attack(_attack_def, _attack_params, _combo, _combo_index + 1, false)
				return Vector2.ZERO
			if _phase_time >= float(step.recovery):
				if _hops_left > 0 and _attack_def == _dash_def and _next_hop():
					return Vector2.ZERO
				_combo_window = COMBO_WINDOW if _attack_chains else 0.0
				_set_state(State.IDLE)
			return _attack_walk() if _attack_params.has("mobile") else input.move * _speed() * ATTACK_MOVE_FACTOR
	return _attack_walk() if _attack_params.has("mobile") else Vector2.ZERO


## Walking all the way through an attack (`mobile`: Flurry).
func _attack_walk() -> Vector2:
	return input.move * _speed() * float(_attack_params.mobile)


func _activate_melee(step: Dictionary) -> void:
	var p := _attack_params.duplicate()
	p.merge(step, true)
	var spec := SkillCaster.make_spec(self, _attack_def, p, float(step.damage))
	if _countered:
		spec.amount *= float(p.get("counter", 1.0))
	if _opening_left > 0.0:
		spec.amount *= 1.0 + _opening
		_opening_left = 0.0
	if bool(step.get("evade", false)):
		_evading = true
		health.invulnerable = true
	if p.has("lane"):
		# A thrust: everything along the blade, nothing beside it.
		var length := float(p.reach) + float(p.radius)
		melee_hitbox.position = _swing_dir * length * 0.5 + Vector2(0, -6)
		melee_hitbox.set_lane(_swing_dir, length, float(p.lane))
	else:
		melee_hitbox.position = _swing_dir * float(step.reach) + Vector2(0, -6)
		melee_hitbox.set_radius(float(step.radius))
	melee_hitbox.activate(spec)
	if not _flip.is_empty() and _combo_index == int(_flip.from):
		_flip_time = 0.0
		_flip_dir = facing
		DashFx.tumble(self, &"chi", _attack_def.color, float(_flip.time))
	_show_swing(step)
	if p.has("echo"):
		_echo(p.echo, spec, global_position + _swing_dir * float(step.reach))
	EventBus.basic_attack_used.emit(self, &"swing", _attack_def.id, _attack_chains and _combo.size() > 1 and _combo_index == _combo.size() - 1)


## What the blow leaves in the air, out to where it hurts.
func _show_swing(step: Dictionary) -> void:
	var look_row := AttackLook.of(_attack_params)
	# A plain weapon swings in plain steel; everything a class or a subclass learned has its own colour.
	var fx := SwingFx.new().setup(look_row.trail, _swing_dir, _attack_def.color, maxf(16.0, float(step.reach) + float(step.radius)), float(step.active) / _attack_speed)
	fx.side = -1.0 if _combo_index % 2 == 1 else 1.0
	fx.arc = float(SWING_ARCS.get(weapon_look(), 1.1)) * (1.0 if _attack_chains else 1.25)
	fx.step = _combo_index
	fx.last = _combo_index == _combo.size() - 1
	fx.spin = _is_spin_step() and not _evading
	fx.landing = fx.last and _flip_time >= 0.0
	if fx.landing:
		_landing = LANDING_HOLD
	add_child(fx)


## Power Chord: the sound gets there a little after the lute does.
func _echo(echo: Dictionary, spec: DamageSpec, at: Vector2) -> void:
	var late := spec.share(float(echo.share))
	late.knockback = float(echo.get("knockback", 40.0))
	late.status = {}
	var tint := _attack_def.color
	SkillBeat.after(self, float(echo.delay), func() -> void:
		var ring := FlameNova.new().setup(Faction.PLAYER, at, float(echo.radius), late, tint)
		ring.look = &"sound"
		world.add_child(ring))


func _stop_evading() -> void:
	if _evading:
		_evading = false
		health.invulnerable = false


## Whatever a swing, a charge or a kick does the moment it connects.
func _on_melee_hit(target: Hurtbox, _result: DamageResult) -> void:
	var foe := target.get_parent() as EnemyBase
	if foe == null:
		return
	if state == State.ATTACK:
		HitFx.make(world, AttackLook.of(_attack_params).hit, foe.global_position + Vector2(0, -8), foe.global_position - global_position,
			_attack_def.color, _combo_index == _combo.size() - 1)
	elif state == State.DASH:
		HitFx.make(world, StringName(str(_dash_params.get("hit", "thump"))), foe.global_position + Vector2(0, -8), _dash_dir, _dash_def.color, true)
	if state == State.ATTACK and _attack_params.has("rally") and not _rallied:
		_rallied = true
		rally(_attack_def, _attack_params.rally)
	if state != State.DASH:
		return
	if _dash_params.has("refund"):
		# Nimble Step: every body on the way is time off the next one.
		cooldowns[_dash_def.id] = maxf(0.0, cooldown_left(_dash_def.id) - float(_dash_params.refund))
	if bool(_dash_params.get("carry", false)) and foe.is_alive() and foe.definition.behavior != &"boss":
		_carried.append(foe)
	if bool(_dash_params.get("stop_on_hit", false)):
		_end_dash.call_deferred()


## A short boost for everyone in earshot, on top of whatever else they have (Battle Drum, March).
func rally(def: SkillDefinition, boost: Dictionary) -> void:
	var p := {"duration": boost.duration, "modifiers": boost.modifiers, "quiet": true}
	for other in PlayerRegistry.get_alive_players():
		var mate := other as PlayerCharacter
		if mate and (mate == self or mate.global_position.distance_to(global_position) <= float(boost.radius)):
			mate.apply_buff(def, p)


## Riposte: a blow that lands during the stance does nothing, and the thrust goes back at whoever threw it.
func try_parry(blow: DamageSpec) -> bool:
	if _parry_left <= 0.0 or state != State.ATTACK or not is_alive():
		return false
	if not _countered:
		_countered = true
		_parry_left = maxf(_parry_left, 0.25)
		var from := blow.source as Node2D if is_instance_valid(blow.source) else null
		if from and from.global_position.distance_to(global_position) > 1.0:
			facing = (from.global_position - global_position).normalized()
			_swing_dir = facing
		if _phase == Phase.WINDUP:
			_phase_time = float(_combo[_combo_index].windup)
		GameFeel.hitstop(0.06)
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28), "PARRY", _attack_def.color, 9, 0.6))
	return true


## Damage taken while throwing slow, planted punches (Iron Fist).
func guard_multiplier() -> float:
	return 1.0 - float(_attack_params.get("guard", 0.0)) if state == State.ATTACK else 1.0


## Planted (Iron Fist mid-swing, Stone Stance): nothing shoves you.
func apply_knockback(impulse: Vector2) -> void:
	if state == State.ATTACK and _attack_params.has("guard"):
		return
	for id: StringName in _buffs:
		if bool((_buffs[id] as Dictionary).get("steady", false)):
			return
	super(impulse)


# --- Skills -----------------------------------------------------------------------------------------

## Casts the first skill whose press is still buffered and can go now. A press that can't (no mana,
## or a cooldown longer than the buffer) complains once and is dropped; a short wait stays queued.
## In a safe room (safe_only) only skills allowed there go off (SkillDefinition.safe_room_ok: a heal
## like Hydration Break); the rest stay buffered and lapse.
func _try_buffered_skill(safe_only: bool = false) -> bool:
	for i in _skill_buffer.size():
		if _skill_buffer[i] <= 0.0:
			continue
		var def := slot_def(i)
		if def == null:
			_skill_buffer[i] = 0.0
			continue
		if safe_only and not def.safe_room_ok():
			continue
		var castable := can_cast(def) or (def.delivery == &"remote_charge" and has_charge_out(def.id))
		if not castable:
			if cooldown_left(def.id) > _skill_buffer[i] or (cooldown_left(def.id) <= 0.0 and not mana.can_spend(def.mana_cost)):
				_skill_buffer[i] = 0.0
				_deny(def)
			continue
		_skill_buffer[i] = 0.0
		if _try_skill(i):
			return true
	return false


func _try_skill(slot: int) -> bool:
	var def := slot_def(slot)
	if def == null:
		return false
	if def.delivery == &"remote_charge" and has_charge_out(def.id):
		(remote_charges[def.id] as RemoteCharge).detonate()
		remote_charges.erase(def.id)
		return true
	if not can_cast(def):
		_deny(def)
		return false
	if input.aim.length() > 0.1:
		facing = input.aim
	if def.is_aimed():
		_aim_slot = slot
		_pad_cursor = Vector2.ZERO
		_set_state(State.AIM)
		return true
	var p := def.params_at(build.rank(def.id))
	_dash_free = _recast.has(def.id)
	_pay(def)
	match def.delivery:
		&"strike":
			var radius := float(p.radius)
			if float(p.reach) <= 0.0:
				# A spin (Cleave) is centred on you and reaches at least as far as your weapon's own stroke.
				radius = maxf(radius, weapon_stroke())
			var step := {"damage": float(p.damage), "windup": p.windup, "active": p.active, "recovery": p.recovery,
				"reach": p.reach, "radius": radius, "lunge": float(p.get("lunge", 0.0))}
			if p.has("lane"):
				step["lane"] = p.lane
			var steps: Array = []
			for i in int(p.get("swings", 1)):
				var one := step.duplicate()
				one.damage = float(p.damage) * float(p.get("swing_share", 1.0))
				if p.has("finish") and i == int(p.swings) - 1:
					# The last one is different: its own share of the damage, and whatever else it says.
					one.merge(p.finish, true)
					one.damage = float(p.damage) * float(p.finish.share)
				steps.append(one)
			_start_attack(def, p, steps, 0, false)
		&"dash":
			_start_dash(def, p)
		_:
			SkillCaster.cast(self, def, build.rank(def.id), aim_target())
			_set_state(State.SKILL)
			_start_pose(def)
	return true


## A skill's body language (AttackLook): the pose its delivery or its own `pose` calls for, what rises round a
## buff (`aura`) and what gathers at the hand for a shot.
func _start_pose(def: SkillDefinition) -> void:
	_pose = &"raise" if def.delivery == &"buff" else &"point"
	_pose_time = POSE_TIME
	_pose_color = def.color
	var p := def.params_at(build.rank(def.id))
	_body_pose = StringName(str(p.get("pose", AttackLook.DELIVERY_POSES.get(def.delivery, ""))))
	if p.has("aura"):
		AuraFx.make(self, StringName(str(p.aura)), def.color)
	if def.delivery == &"projectile":
		show_cast(def, p)
	if _pose == &"point":
		_cast_kick = CAST_KICK_TIME


func _pay(def: SkillDefinition) -> void:
	if _recast.has(def.id):
		_recast.erase(def.id)
		EventBus.skill_cast.emit(self, def.id)
		return
	mana.spend(def.mana_cost)
	gold -= int(def.params.get("gold_cost", 0))
	if def.cooldown > 0.0:
		cooldowns[def.id] = cooldown_total(def)
	EventBus.skill_cast.emit(self, def.id)


## A short complaint when a skill can't go off (once per DENY_COOLDOWN).
func _deny(def: SkillDefinition) -> void:
	if _deny_timer > 0.0 or world == null:
		return
	_deny_timer = DENY_COOLDOWN
	var text := "COOLDOWN"
	if cooldown_left(def.id) <= 0.0:
		text = "NO MANA" if not mana.can_spend(def.mana_cost) else "NO MONEY"
	world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28), text, Color(0.6, 0.7, 1.0), 8, 0.6))


func _process_aim() -> Vector2:
	var def := aiming_def()
	if input.aim_is_pointer:
		if input.aim.length() > 0.1:
			facing = input.aim
	elif def != null:
		_steer_pad_cursor(def)
	if _try_dodge():
		return Vector2.ZERO
	if safe or def == null:
		_set_state(State.IDLE)
		return Vector2.ZERO
	# Fires on releasing the skill key, or on the attack button while still holding it.
	if not input.skill_held[_aim_slot] or input.attack_pressed:
		if input.attack_pressed:
			_attack_spent = true
			_attack_buffer = 0.0
		var target := aim_target()
		if not can_cast(def):
			_set_state(State.IDLE)
			return Vector2.ZERO
		_pay(def)
		var rank := build.rank(def.id)
		if def.delivery == &"lob":
			SkillCaster.cast(self, def, rank, target)
		else:
			SkillCaster.cast(self, def, rank, SkillCaster.aimed_point(self, target, aim_range()))
		_set_state(State.SKILL)
		_start_pose(def)
		return Vector2.ZERO
	return input.move * _free_speed(AIM_MOVE_FACTOR)


func _start_dash(def: SkillDefinition, p: Dictionary) -> void:
	_dash_def = def
	_dash_params = p
	_dash_dir = input.move.normalized() if input.move.length() > 0.1 else facing
	_carried.clear()
	_hopped.clear()
	_hops_left = 0
	if bool(p.get("behind", false)) and _step_behind(def, p, p.has("hops")):
		_hops_left = int(p.get("hops", 1)) - 1
		return
	facing = _dash_dir
	_dash_spec = SkillCaster.make_spec(self, def, p, float(p.damage))
	health.invulnerable = true
	melee_hitbox.position = Vector2(0, -6)
	melee_hitbox.set_radius(float(p.radius))
	if not bool(p.get("leap", false)):
		melee_hitbox.activate(_dash_spec)
	else:
		# Over the furniture, not through it (_end_dash).
		collision_mask = BODY_MASK & ~Layers.PROP_FOOTPRINT
	_set_state(State.DASH)
	DashFx.make(self, StringName(str(p.wake)), def.color, float(p.distance) / float(p.get("speed", 400.0)))


## Roll Call: on to the nearest one it hasn't been to; with nobody new in reach, back to the last. False when there's
## no one left standing.
func _next_hop() -> bool:
	_hops_left -= 1
	if _step_behind(_dash_def, _dash_params, true):
		return true
	_hopped.clear()
	return _step_behind(_dash_def, _dash_params, true)


## Shadow Step: out of the floor behind the nearest enemy you're facing, knife first. False if there's nobody
## there, or no room behind them (then it's a plain slide). `around`: any enemy in reach, faced or not.
func _step_behind(def: SkillDefinition, p: Dictionary, around: bool = false) -> bool:
	var best: EnemyBase = null
	var best_d := float(p.distance)
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e == null or not e.is_alive() or e.fog_visibility < 0.5 or _hopped.has(e.get_instance_id()):
			continue
		var to := e.global_position - global_position
		if to.length() < best_d and (around or absf(facing.angle_to(to)) < 0.9):
			best = e
			best_d = to.length()
	if best == null:
		return false
	var dir := (best.global_position - global_position).normalized()
	var beside := dir * (best.body_radius + body_radius + 5.0)
	var spot := best.global_position + beside
	if not _can_step_to(spot, dir):
		# Somebody with a wall at their back still gets a visit on the way round, from the front.
		spot = best.global_position - beside
		if not around or not _can_step_to(spot, dir) or not _can_step_to(best.global_position, Vector2.ZERO):
			_hopped[best.get_instance_id()] = true
			return around and _step_behind(def, p, true)
		dir = -dir
	_hopped[best.get_instance_id()] = true
	var from := global_position
	global_position = spot
	reset_physics_interpolation()
	DashFx.jump(self, StringName(str(p.wake)), def.color, from)
	health.grant_grace(0.35)
	facing = -dir
	_start_attack(def, p, [{"damage": float(p.damage), "windup": 0.05, "active": 0.1, "recovery": 0.12,
		"reach": 12.0, "radius": float(p.radius) + 4.0, "lunge": 0.0}], 0, false)
	# The stick may still point the other way; the knife doesn't.
	facing = -dir
	_swing_dir = -dir
	return true


func _can_step_to(spot: Vector2, dir: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, spot + dir * body_radius, Layers.WORLD | Layers.PITS)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty() and not _in_furniture(spot)


## How high a leap has you off the floor just now (Stage Dive, Body Slam).
func _leap_lift() -> float:
	if state != State.DASH or not bool(_dash_params.get("leap", false)):
		return 0.0
	var k := _state_time * float(_dash_params.get("speed", 400.0)) / maxf(1.0, float(_dash_params.distance))
	return sin(clampf(k, 0.0, 1.0) * PI) * 22.0


func _process_dash() -> Vector2:
	var speed := float(_dash_params.get("speed", 400.0))
	for i in _carried.size():
		var foe: Variant = _carried[i]
		if is_instance_valid(foe) and foe.is_alive():
			foe.hold_knockback(Tuning.iso(_dash_dir * speed))
	if _state_time >= float(_dash_params.distance) / speed:
		_end_dash()
		return Vector2.ZERO
	return _dash_dir * speed


func _end_dash() -> void:
	if state != State.DASH:
		return
	melee_hitbox.deactivate()
	health.invulnerable = false
	for i in _carried.size():
		var foe: Variant = _carried[i]
		if is_instance_valid(foe) and foe.is_alive():
			foe.hold_knockback(_dash_dir * float(_dash_params.knockback))
	_carried.clear()
	if _dash_params.has("again") and not _dash_free:
		_recast[_dash_def.id] = float(_dash_params.again)
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -26), "AGAIN", _dash_def.color, 7, 0.6))
	if _dash_params.has("end_blast") and world:
		world.add_child(Explosion.new().setup(Faction.PLAYER, global_position, float(_dash_params.end_blast),
			_dash_spec, _dash_def.color))
	if _dash_def.noise > 0.0:
		EventBus.noise_emitted.emit(global_position, _dash_def.noise, self)
	_set_state(State.IDLE)


## A timed buff: stat modifiers under its own source, plus healing spread over the duration.
func apply_buff(def: SkillDefinition, p: Dictionary) -> void:
	var source := StringName("buff:" + String(def.id))
	var duration := float(p.duration)
	stats.replace_source(source, ModifierText.parse_all(PackedStringArray(p.get("modifiers", [])), source))
	var heal := float(p.get("heal", 0.0)) * health.max_health * Attributes.scaling(stats, def.scaling)
	_buffs[def.id] = {"time": duration, "total": duration, "heal_rate": heal / maxf(0.1, duration), "acc": 0.0,
		"name": def.display_name, "color": def.color, "steady": bool(p.get("steady", false)), "imbue": {}}
	if p.has("imbue"):
		_buffs[def.id].imbue = SkillCaster.make_spec(self, def, p.imbue, 0.0).status
	if p.has("thorns"):
		_buffs[def.id]["thorns"] = SkillCaster.make_spec(self, def, p, float(p.damage) * float(p.thorns))
	if p.has("beat"):
		_buffs[def.id]["beat"] = p.beat
		_buffs[def.id]["beat_left"] = 0.0
		_buffs[def.id]["blow"] = SkillCaster.make_spec(self, def, p, float(p.damage) * float(p.beat.share))
		_buffs[def.id]["look"] = SkillCaster.nova_look(def, p)
	_buffs[def.id]["undying"] = bool(p.get("undying", false))
	_refresh_undying()
	_refresh_pools()
	if world and not bool(p.get("quiet", false)):
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -30), def.display_name.to_upper(),
			def.color, 9, 1.0))


## Too Angry to Die: while it lasts, nothing takes the last point of health.
func _refresh_undying() -> void:
	health.undying = _buffs.values().any(func(b: Dictionary) -> bool: return bool(b.get("undying", false)))


## A blow got through. Hit Me: whoever threw it, if they're close enough to have used their hands, gets it back.
const THORNS_REACH := 60.0


func on_struck(blow: DamageSpec) -> void:
	var foe := blow.source as EnemyBase if is_instance_valid(blow.source) else null
	var caught := ItemPowers.struck_status(build.powers())
	if not caught.is_empty() and foe and foe.is_alive():
		foe.apply_status(caught, self)
	if foe == null or not foe.is_alive() or not is_alive() or foe.global_position.distance_to(global_position) > THORNS_REACH + foe.body_radius:
		return
	for id: StringName in _buffs:
		var answer: DamageSpec = (_buffs[id] as Dictionary).get("thorns")
		if answer == null or not foe.is_alive():
			continue
		var away := (foe.global_position - global_position).normalized()
		HitFx.make(world, &"crack", foe.global_position + Vector2(0, -8), away, _buffs[id].color, true)
		var result := Combat.apply_direct(foe, answer)
		if result and foe.is_alive() and foe.definition.behavior != &"boss":
			foe.apply_status(answer.status, self)
			foe.apply_knockback(away * answer.knockback * Stagger.shove_taken(foe.definition))


static func clear_line(from: PlayerCharacter, to: Vector2) -> bool:
	return from.get_world_2d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters2D.create(from.global_position, to, Layers.WORLD)).is_empty()


func has_buff(skill_id: StringName) -> bool:
	return _buffs.has(skill_id)


## Statuses the HUD names on the player's panel, with their colours.
const STATUS_NAMES := {&"burn": "BURN", &"bleed": "BLEED", &"slow": "SLOW", &"root": "ROOT", &"stun": "STUN"}
## Debuffs drain against this many seconds (longer ones start full), like the enemy pips.
const STATUS_FULL_TIME := 3.0


## Timed buffs (War Cry...) then statuses on this player, for the HUD: [{name, color, time, ratio, buff}].
func timed_effects() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in _buffs:
		var b: Dictionary = _buffs[id]
		var t := maxf(0.0, float(b.time))
		out.append({"name": str(b.get("name", id)).to_upper(), "color": b.get("color", Color.WHITE), "time": t,
			"ratio": clampf(t / maxf(0.1, float(b.get("total", t))), 0.0, 1.0), "buff": true})
	for id: StringName in STATUS_NAMES:
		var t := status_time(id)
		if t > 0.0:
			out.append({"name": STATUS_NAMES[id], "color": EnemyStatus.STATUS_LOOKS[id], "time": t,
				"ratio": clampf(t / STATUS_FULL_TIME, 0.0, 1.0), "buff": false})
	return out


func _tick_buffs(delta: float) -> void:
	if _buffs.is_empty():
		return
	for id: StringName in _buffs.keys():
		var b: Dictionary = _buffs[id]
		b.time = float(b.time) - delta
		if is_alive() and float(b.heal_rate) > 0.0:
			b.acc = float(b.acc) + float(b.heal_rate) * delta
			if float(b.acc) >= 1.0:
				health.heal(int(b.acc))
				b.acc = float(b.acc) - floorf(float(b.acc))
		if b.has("beat") and is_alive() and world and not safe:
			b.beat_left = float(b.beat_left) - delta
			if float(b.beat_left) <= 0.0:
				b.beat_left = float(b.beat_left) + float(b.beat.every)
				var ring := FlameNova.new().setup(Faction.PLAYER, global_position, float(b.beat.radius), b.blow, b.color)
				ring.look = b.look
				world.add_child(ring)
		if float(b.time) <= 0.0:
			stats.remove_modifiers_from(StringName("buff:" + String(id)))
			_buffs.erase(id)
			_refresh_undying()
			_refresh_pools()


func _refresh_pools() -> void:
	health.set_max(int(stats.get_value(StatBlock.MAX_HEALTH)))
	mana.set_max(stats.get_value(StatBlock.MAX_MANA))
	mana.regen = stats.get_value(StatBlock.MANA_REGEN)


# --- Dodge, death, respawn --------------------------------------------------------------------------

## The class dodge (a movement skill): roll, Shoulder Check (hits what it touches), Blink (silent
## teleport) or Tumble. Pressed too early (mid-swing, mid-cast, on cooldown) it's buffered and goes
## off as soon as it can.
func _try_dodge() -> bool:
	if _dodge_buffer <= 0.0 or not can_dodge():
		return false
	_dodge_buffer = 0.0
	melee_hitbox.deactivate()
	_dodge_def = dodge_def()
	_dodge_params = dodge_params()
	_dodge_dir = input.move.normalized() if input.move.length() > 0.1 else facing
	dodge_cooldown = dodge_cooldown_total()
	health.invulnerable = true
	_set_state(State.DODGE)
	if world and not _dodge_params.has("blink"):
		DashFx.make(self, StringName(str(_dodge_params.wake)), _dodge_def.color, float(_dodge_params.duration))
	var p := _dodge_params
	if p.has("rally"):
		rally(_dodge_def, p.rally)
	if p.has("opening"):
		_opening = float(p.opening)
		_opening_left = float(p.get("opening_time", 1.5))
	if p.has("blink"):
		_leave_behind(p)
		_blink(float(p.blink))
	elif p.has("radius") and _dodge_def.damage > 0.0:
		var spec := SkillCaster.make_spec(self, _dodge_def, p, float(p.damage))
		if p.has("root_time"):
			spec.status = {"root_time": float(p.root_time)}
		melee_hitbox.position = Vector2(0, -6)
		melee_hitbox.set_radius(float(p.radius))
		melee_hitbox.activate(spec)
	if _dodge_def.noise > 0.0:
		EventBus.noise_emitted.emit(global_position, _dodge_def.noise, self)
	EventBus.player_dodged.emit(self)
	return true


## What a blink leaves where you stood: a fire (Flame Blink), or a crowd looking at the wrong spot (Stage Exit).
func _leave_behind(p: Dictionary) -> void:
	if world == null:
		return
	if p.has("leave_fire"):
		var fire: Dictionary = p.leave_fire
		var spec := SkillCaster.make_spec(self, _dodge_def, {"damage_type": "fire"}, float(fire.dps) * SkillZone.DEFAULT_TICK)
		SkillZone.ground_layer(world).add_child(SkillZone.new().setup(Faction.PLAYER, global_position,
			PackedVector2Array([Vector2.ZERO]), float(fire.radius), float(fire.time), SkillZone.DEFAULT_TICK, spec, _dodge_def.color))
	if p.has("vanish_radius"):
		for node in get_tree().get_nodes_in_group("enemies"):
			var foe := node as EnemyBase
			if foe and foe.is_alive() and foe.global_position.distance_to(global_position) <= float(p.vanish_radius):
				foe.lose_track(float(p.blind_time))


## What stops a contestant walking: walls, pits and the furniture.
const BODY_MASK := Layers.WORLD | Layers.PITS | Layers.PROP_FOOTPRINT


## True when a contestant standing at `spot` would be inside a piece of furniture.
func _in_furniture(spot: Vector2) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = body_radius
	query.shape = circle
	query.transform = Transform2D(0.0, spot)
	query.collision_mask = Layers.PROP_FOOTPRINT
	return not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


## Teleports up to `distance` along the dodge direction, stopping at walls and pits. Furniture is no
## obstacle on the way, only a bad place to arrive: then it's the last clear spot before it.
func _blink(distance: float) -> void:
	var from := global_position
	var motion := Tuning.iso(_dodge_dir * distance)
	collision_mask = BODY_MASK & ~Layers.PROP_FOOTPRINT
	var hit := move_and_collide(motion, true)
	collision_mask = BODY_MASK
	var travel := hit.get_travel() if hit else motion
	for step in range(10, -1, -1):
		var spot := from + travel * step / 10.0
		if step == 0 or not _in_furniture(spot):
			global_position = spot
			break
	reset_physics_interpolation()
	DashFx.jump(self, StringName(str(_dodge_params.wake)), _dodge_def.color, from)
	if _dodge_params.has("arrival_blast") and world:
		var spec := SkillCaster.make_spec(self, _dodge_def, _dodge_params, float(_dodge_params.damage))
		world.add_child(Explosion.new().setup(Faction.PLAYER, global_position, float(_dodge_params.arrival_blast),
			spec, _dodge_def.color))


func _process_dodge() -> Vector2:
	var p := _dodge_params
	var duration := float(p.duration)
	if _state_time >= float(p.iframes):
		health.invulnerable = false
	if _state_time >= duration:
		health.invulnerable = false
		melee_hitbox.deactivate()
		if p.has("quickdraw") and uses_ammo():
			_quickdraw = float(p.quickdraw)
			if world:
				world.add_child(FloatingText.new().setup(global_position + Vector2(0, -26), "READY", _dodge_def.color, 7, 0.6))
		_set_state(State.IDLE)
		return Vector2.ZERO
	if p.has("blink"):
		return Vector2.ZERO
	var t := _state_time / duration
	return _dodge_dir * float(p.speed) * lerpf(1.2, 0.6, t)


func _on_died() -> void:
	melee_hitbox.deactivate()
	health.invulnerable = false
	_set_state(State.DEAD)
	revive_progress = 0.0
	downed_left = DOWNED_TIME if not PlayerRegistry.get_alive_players().is_empty() else 0.0
	EventBus.player_died.emit(self)


func _process_dead() -> void:
	_process_downed(get_physics_process_delta_time())
	if state != State.DEAD:
		return
	if _state_time >= RESPAWN_DELAY and can_respawn() and (input.attack_pressed or input.interact_pressed):
		respawn()


## Downed in co-op: the clock runs down while a teammate close by fills the revive.
func _process_downed(delta: float) -> void:
	if downed_left <= 0.0:
		_set_downed_prompt("")
		return
	downed_left = maxf(0.0, downed_left - delta)
	var helper := reviver()
	revive_progress = revive_progress + delta if helper else maxf(0.0, revive_progress - delta)
	if helper and revive_progress >= REVIVE_TIME:
		revive_here(helper)
		return
	if downed_left <= 0.0:
		revive_progress = 0.0
	_set_downed_prompt("DOWN %ds - STAND CLOSE TO REVIVE" % ceili(downed_left) if downed_left > 0.0 else "")
	queue_redraw()


## The living teammate close enough to revive this contestant, or null.
func reviver() -> PlayerCharacter:
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc and pc != self and pc.global_position.distance_to(global_position) <= REVIVE_RADIUS:
			return pc
	return null


## Stood back up by a teammate where they fell, at REVIVE_HEALTH; no Bailout spent.
func revive_here(by: Node) -> void:
	downed_left = 0.0
	revive_progress = 0.0
	_set_downed_prompt("")
	_knockback = Vector2.ZERO
	health.revive()
	health.set_current(maxi(1, roundi(health.max_health * REVIVE_HEALTH)))
	health.grant_grace(RESPAWN_GRACE)
	_attack_buffer = 0.0
	_set_state(State.IDLE)
	EventBus.player_revived.emit(self, by)
	EventBus.player_respawned.emit(self)


func _set_downed_prompt(text: String) -> void:
	if text == "" and _downed_prompt == null:
		return
	if _downed_prompt == null:
		_downed_prompt = WorldPrompt.new()
		_downed_prompt.position = Vector2(0, -30)
		_downed_prompt.color = Color(1.0, 0.5, 0.45)
		add_child(_downed_prompt)
	_downed_prompt.text = text


## Back on your feet at the spawn point (floor start or the last Green Room). Spends a Sponsor
## Bailout unless they're unlimited.
func respawn() -> void:
	downed_left = 0.0
	revive_progress = 0.0
	_set_downed_prompt("")
	if CorpseRules.active():
		_leave_corpse()
	elif bailouts > 0:
		bailouts -= 1
		EventBus.bailout_used.emit(self)
	global_position = spawn_position
	reset_physics_interpolation()
	_knockback = Vector2.ZERO
	health.revive()
	health.grant_grace(RESPAWN_GRACE)
	mana.fill()
	_attack_buffer = 0.0
	_set_state(State.IDLE)
	EventBus.player_respawned.emit(self)


## Corpse runs: everything worn and carried stays on a corpse where you fell, you pay the reprinting fee
## and wake in the gown kit. A death before the corpse is reached makes no second corpse and no second fee, on whichever
## map the first one lies.
func _leave_corpse() -> void:
	if is_instance_valid(corpse) or world == null:
		return
	if CampaignState.current and CampaignState.current.body_waiting(player_index):
		return
	var dead_look := look()
	var held := CorpseRules.strip(build)
	var fee := CorpseRules.reprint_fee(gold)
	gold -= fee
	corpse = PlayerCorpse.new().setup(self, held, global_position, dead_look)
	world.add_child(corpse)
	refresh_build()
	EventBus.player_corpse_left.emit(self, corpse)
	EventBus.announcer_line.emit("P%d reprinted. Reprinting fee: $%d. Your gear is where you left it, on the old you. Go and get it." % [player_index + 1, fee])


func _set_state(new_state: State) -> void:
	if state == new_state:
		return
	if (state == State.DASH or state == State.DODGE) and new_state != State.IDLE:
		melee_hitbox.deactivate()
		health.invulnerable = false
	if state == State.DASH:
		# A leap is over: whoever comes down on a table is shoved off it.
		collision_mask = BODY_MASK
	if new_state != State.ATTACK:
		_stop_evading()
		_parry_left = 0.0
	state = new_state
	_state_time = 0.0
	state_changed.emit(state)


func _update_visibility() -> void:
	var blinking := state != State.DODGE and state != State.DASH and state != State.DEAD \
		and health.is_invulnerable() and not safe and not DevTools.god_mode
	modulate.a = 0.45 if blinking and int(Time.get_ticks_msec() / 70.0) % 2 == 0 else 1.0


# --- Drawing ----------------------------------------------------------------------------------------

## The sprite (ActorSprite, a child) shows the body; the parent draws what lies under it.
func _draw() -> void:
	_draw_shadow(8.0 if state == State.DEAD else 7.0)
	if state == State.DEAD and downed_left > 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		FastDraw.ring(self, Vector2.ZERO, REVIVE_RADIUS, Color(1.0, 0.5, 0.45, 0.35))
		if revive_progress > 0.0:
			draw_arc(Vector2.ZERO, REVIVE_RADIUS, -PI * 0.5, -PI * 0.5 + TAU * revive_progress / REVIVE_TIME, 32, Color(0.5, 1.0, 0.6), 2.0)
		draw_set_transform(Vector2.ZERO)


## Picks the sprite's animation, view and colours from the contestant's state: the jacket is the
## player colour, the skin the species', the collar the class accent (the jacket's own when unclassed).
func _update_sprite(delta: float) -> void:
	var crouch := SNEAK_CROUCH if is_sneaking() else 1.0
	if _look == null or _look.outfit != color:
		_look = look()
		_sprite.set_look(_look)
	_sprite.scale = Vector2(_look.width, _look.height * crouch)
	_sprite.set_facing(_body_facing())
	match state:
		State.DEAD:
			_sprite.show_progress(&"death", _state_time / DEATH_ANIM_TIME)
		State.DODGE, State.DASH:
			var pose := StringName(str((_dash_params if state == State.DASH else _dodge_params).get("pose", "")))
			if pose == &"":
				_sprite.play(&"roll")
				_sprite.advance(delta)
			else:
				_sprite.show_progress(pose, 0.5)
		State.ATTACK:
			if is_flipping():
				_sprite.show_progress(&"flip", _flip_part())
			elif _flip_time >= 0.0:
				_sprite.show_progress(&"land", _attack_progress() * 0.8)
			else:
				_sprite.show_progress(AttackLook.pose(_attack_params, _combo_index), _attack_progress())
		State.SKILL, State.AIM, State.DRAW:
			if state == State.SKILL and _body_pose != &"":
				_sprite.show_progress(_body_pose, 0.3 + 0.69 * clampf(1.0 - _pose_time / POSE_TIME, 0.0, 1.0))
			else:
				_sprite.play(&"cast")
				_sprite.advance(delta)
		State.IDLE when _landing > 0.0:
			_landing -= delta
			_sprite.show_progress(&"land", 0.6 if _landing > LANDING_HOLD * 0.4 else 0.9)
		State.IDLE, State.MOVE when _shot_pose != &"" and _shot_time < (SHOT_POSE_RUN if state == State.MOVE else SHOT_POSE_TIME):
			_sprite.show_progress(_shot_pose, 0.3 + 0.69 * _shot_time / SHOT_POSE_TIME)
		State.MOVE:
			_sprite.play(&"run")
			_sprite.advance(delta, 0.6 if crouch < 1.0 else 1.0)
		_:
			_sprite.play(&"idle")
			_sprite.advance(delta)
	if _finisher_lock > 0.0 and state == State.IDLE:
		_sprite.play(&"cast")
	# The finisher's jump (the shadow stays on the floor).
	var lift := _finisher.lift() if is_instance_valid(_finisher) else 0.0
	lift += _leap_lift() + _flip_lift()
	_sprite.rotation = _body_turn()
	# Turning about the hips, not the feet.
	_sprite.position = (HIPS - HIPS.rotated(_sprite.rotation) + _body_shift() + Vector2(0, -lift)).round()
	# Over the heads of whoever is standing round, not behind the one at the back.
	_sprite.z_index = FLIP_Z if is_flipping() else 0
	_weapon_layer.z_index = _sprite.z_index
	_weapon_layer.position = _sprite.position
	_weapon_layer.rotation = _sprite.rotation
	if _flash > 0.0 and state in [State.IDLE, State.MOVE]:
		_sprite.show_progress(&"hurt", 0.0)
	# White for a blink, then thin enough to see what hit you.
	_sprite.set_flash(0.0 if _flash <= 0.0 else (1.0 if _flash > FLASH_TIME - FLASH_WHITE else FLASH_THIN))
	_sprite.show_status(self)
	if crouch < 1.0 and not (is_burning() or is_rooted() or is_slowed()):
		_sprite.set_tint(Color.BLACK, 0.25)
	# The weapon goes behind the body when facing away from the camera, and when raised overhead
	# (so a wind-up or a shout doesn't draw the weapon across the face).
	_update_weapon_angle(delta)
	var behind := _sprite.view == 1 or (not BOW_LOOKS.has(weapon_look()) and sin(_weapon_angle) < -0.6)
	if (_weapon_layer.get_index() < _sprite.get_index()) != behind:
		move_child(_weapon_layer, _sprite.get_index() if behind else _sprite.get_index() + 1)
	_weapon_layer.visible = state != State.DEAD and (state not in [State.DODGE, State.DASH] or _sprite.anim != &"roll")


## Which way the body is turned. A dodge that hits what it runs into (Palm Slide, Shoulder Check) goes hands first,
## wherever the aim is.
func _body_facing() -> Vector2:
	if state == State.ATTACK:
		return _flip_dir if _flip_time >= 0.0 else _swing_dir
	if state == State.DODGE and _dodge_params.has("radius"):
		return _dodge_dir
	return facing


## How this contestant looks now: species, player colour, class accent and worn gear.
func look() -> ContestantLook:
	return ContestantLook.for_build(build, color, GameContent.item_bases())


## 0..1 through the attack animation: wind-up on the first frame, the active window across the
## middle two, recovery on the last.
## Backhand steps (odd combo steps swing the other way) play it in reverse, so the arm starts low
## and finishes raised instead of the weapon hanging across the body from a raised hand.
func _attack_progress() -> float:
	var p := 0.9
	match _phase:
		Phase.WINDUP:
			p = 0.0
		Phase.ACTIVE:
			p = 0.25 + 0.49 * clampf(_phase_time / float(_combo[_combo_index].active), 0.0, 1.0)
	if _combo_index % 2 == 1 and not _is_spin_step() and AttackLook.pose(_attack_params, _combo_index) == &"attack":
		p = 0.99 - p if p > 0.0 else 0.9
	return p


## The somersault out of a Flip Kick: once round, backwards, while it can't be hit.
func _body_turn() -> float:
	if is_flipping():
		# Over forwards, fastest in the tuck, and all the way round just before it lands.
		var side := 1.0 if _flip_dir.x >= 0.0 else -1.0
		return side * TAU * float(_flip.turns) * smoothstep(0.08, 0.86, _flip_part())
	if not _evading or state != State.ATTACK or _phase != Phase.ACTIVE:
		return 0.0
	return -TAU * _facing_side() * clampf(_phase_time / maxf(0.01, float(_combo[_combo_index].active)), 0.0, 1.0)


## In the air, in the somersault a Flurry ends in. Only the picture leaves the floor.
func is_flipping() -> bool:
	return state == State.ATTACK and _flip_time >= 0.0 and not (_combo_index == _combo.size() - 1 and _phase != Phase.WINDUP)


## Where the middle of a somersaulting body is drawn (in the world), and how far round it is.
func flip_centre() -> Vector2:
	return global_position + HIPS + Vector2(0, -_flip_lift())


func flip_turn() -> float:
	return _body_turn()


## 0..1 through the somersault.
func _flip_part() -> float:
	return clampf(_flip_time / maxf(0.01, float(_flip.time)), 0.0, 0.999)


## Up quickly, a hang at the top, and down hard.
func _flip_lift() -> float:
	if not is_flipping():
		return 0.0
	var u := _flip_part()
	return float(_flip.height) * (_ease_out(u / 0.5) if u < 0.5 else 1.0 - pow((u - 0.5) / 0.5, 3.0))


## The body behind the blow: back a little on the wind-up, thrown forward as it lands, up off the floor for the last
## one. Drawing only; the lunge is what moves you.
func _body_shift() -> Vector2:
	if state == State.DRAW:
		# Leaning into the draw.
		return -facing * 2.0 * draw_charge()
	if state != State.ATTACK:
		# A spell is pushed out; a bow pushes back.
		return facing * 2.5 * _cast_kick / CAST_KICK_TIME - facing * 3.0 * _loosed_power * maxf(_loosed, 0.0) / LOOSE_TIME
	if _flip_time >= 0.0:
		return Vector2.ZERO
	var step: Dictionary = _combo[_combo_index]
	match _phase:
		Phase.WINDUP:
			return -_swing_dir * 2.0 * _ease_out(_phase_time / maxf(0.01, float(step.windup)))
		Phase.ACTIVE:
			var k := clampf(_phase_time / maxf(0.01, float(step.active)), 0.0, 1.0)
			var hop := 7.0 * sin(k * PI) if AttackLook.pose(_attack_params, _combo_index) == &"smash" and k < 0.6 else (9.0 * sin(k * PI) if _evading else 0.0)
			return _swing_dir * 3.0 * _ease_out(k) + Vector2(0, -hop)
	return _swing_dir * 3.0 * clampf(1.0 - _phase_time / maxf(0.01, float(step.recovery)) * 2.0, 0.0, 1.0)


## A fading copy of the contestant as they are now, for DashFx: `tint` over the whole figure.
func after_image(parent: Node2D, at: Vector2, tint: Color, strength: float) -> ActorSprite:
	var ghost := ActorSprite.create(_sprite.sheet)
	ghost.set_look(_look)
	ghost.view = _sprite.view
	ghost.flip_h = _sprite.flip_h
	ghost.show_progress(_sprite.anim, (_sprite.frame_index + 0.5) / float(_sprite.meta.anims[String(_sprite.anim)].count))
	ghost.set_tint(tint, strength)
	ghost.scale = _sprite.scale
	ghost.rotation = _sprite.rotation
	ghost.position = at + _sprite.position - parent.position
	ghost.modulate.a = 0.65
	# Last, so it is never drawn anywhere but where it stands.
	parent.add_child(ghost)
	return ghost


## What gathers at the hand as a shot leaves it, in the shot's own school (AttackLook.SHOT_CASTS).
func show_cast(def: SkillDefinition, p: Dictionary) -> void:
	var kind: StringName = AttackLook.SHOT_CASTS.get(StringName(str(p.get("style", "ball" if def.damage_type_in(p) == &"fire" else ""))), &"")
	if kind != &"":
		CastFx.make(self, kind, _sprite.hand_anchor(), facing, def.color)


## Above the sprite: the parry's glint and, in co-op, the player tag.
func _draw_overlay() -> void:
	if _parry_left > 0.0 and state == State.ATTACK:
		# The guard is up: a glint travelling along an arc on the side you face, gone when the stance is.
		var way := facing.angle()
		_overlay.draw_arc(Vector2(0, -9), 13.0, way - 0.9, way + 0.9, 10, Color(0.85, 0.92, 1.0, 0.35), 1.0)
		var glint := way + 0.9 - 1.8 * fmod(_parry_left * 3.0, 1.0)
		_overlay.draw_arc(Vector2(0, -9), 13.0, glint - 0.25, glint + 0.25, 4, Color(1, 1, 1, 0.9), 1.5)
	if PlayerRegistry.count() > 1 and state != State.DEAD:
		var font := ThemeDB.fallback_font
		_overlay.draw_string(font, Vector2(-6, -31 * _sprite.scale.y), "P%d" % (player_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)


## What the contestant visibly holds: the worn weapon's base (or family), else the basic attack's
## own prop. Placeholder shapes until the art milestone gives each weapon sprites and animations.
func weapon_look() -> String:
	var item := build.equipped(&"weapon") if build else null
	if item:
		if WEAPON_LOOKS.has(item.base):
			return WEAPON_LOOKS[item.base]
		if WEAPON_LOOKS.has(item.family):
			return WEAPON_LOOKS[item.family]
	return str(basic_params().get("weapon", "chair"))


## Where the weapon's grip pivots for a given angle: the drawing hand, pulled back so the shapes
## (which start a few pixels out) sit in it, plus a cast's thrust toward the aim.
func _weapon_pivot(angle: float) -> Vector2:
	var thrust := 4.0 * (_cast_kick / CAST_KICK_TIME)
	if _is_thrust_step():
		thrust = -4.0 if _phase == Phase.WINDUP else 9.0
	return _sprite.hand_anchor() - Vector2.from_angle(angle) * (4.0 - thrust)


## 1 for a contestant facing right (the sprite's own side), -1 facing left.
func _facing_side() -> float:
	return 1.0 if cos(facing.angle()) >= 0.0 else -1.0


func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


## How far the basic attack's longest step reaches from your centre (reach + hit radius).
func weapon_stroke() -> float:
	var best := 0.0
	var basic := basic_def()
	if basic == null:
		return best
	for step: Variant in basic.params_at(build.basic_rank).get("combo", []):
		if step is Dictionary and not (step as Dictionary).has("lane"):
			best = maxf(best, float(step.get("reach", 0.0)) + float(step.get("radius", 0.0)))
	return best


## True on the step of a combo that hits all around (Longsword rank 3: no reach).
func _is_spin_step() -> bool:
	return state == State.ATTACK and _combo_index < _combo.size() and float(_combo[_combo_index].get("reach", 1.0)) <= 0.0


func _is_thrust_step() -> bool:
	return state == State.ATTACK and _combo_index < _combo.size() \
		and (_combo[_combo_index].has("lane") or AttackLook.motion(_attack_params, _combo_index) == &"thrust")


## The weapon's angle through a swing: pulled back past the wind-up angle (anticipation), a fast
## eased sweep through the active window that overshoots, then settles in recovery. Combo steps
## alternate sides; a strike skill swings wider; the spin goes all the way round.
func _swing_angle(weapon: String) -> float:
	var step: Dictionary = _combo[_combo_index]
	var side := -1.0 if _combo_index % 2 == 1 else 1.0
	var arc := float(SWING_ARCS.get(weapon, 1.1)) * (1.0 if _attack_chains else 1.25)
	var base := _swing_dir.angle()
	match AttackLook.motion(_attack_params, _combo_index):
		&"thrust", &"hold":
			return base
		&"chop":
			# Overhead, then down to where it was aimed (the short way round, over the top).
			var top := -PI * 0.5 - 0.5 * _facing_side()
			var low := base + 0.35 * _facing_side()
			if _phase == Phase.WINDUP:
				return top
			return lerp_angle(top, low, _ease_out(_phase_time / maxf(0.01, float(step.active))) if _phase == Phase.ACTIVE else 1.0)
	var start := base - side * arc * (1.0 + SWING_PULLBACK)
	match _phase:
		Phase.WINDUP:
			var w := _ease_out(_phase_time / maxf(0.01, float(step.windup)))
			return base - side * arc * (1.0 + SWING_PULLBACK * w)
		Phase.ACTIVE:
			var u := _ease_out(_phase_time / maxf(0.01, float(step.active)))
			if _is_spin_step():
				return start + side * TAU * u
			return lerpf(start, base + side * arc * (1.0 + SWING_OVERSHOOT), u)
	if _is_spin_step():
		return start + side * TAU
	var r := _ease_out(minf(1.0, _phase_time / maxf(0.01, float(step.recovery)) * 2.0))
	return base + side * arc * (1.0 + SWING_OVERSHOOT * (1.0 - r))


## Where the weapon points when not swinging: raised for a finisher or a shout, at the aim while
## aiming, casting or shooting, otherwise carried at rest (blades and clubs low and forward, a staff
## upright like a walking stick).
func _weapon_target_angle(weapon: String) -> float:
	var side := _facing_side()
	if _finisher_lock > 0.0 or (_pose == &"raise" and _pose_time > 0.0):
		return -PI * 0.5 + 0.3 * side
	var shooting := input != null and input.attack_held and basic_def().delivery == &"projectile"
	if state in [State.AIM, State.SKILL, State.DRAW] or _cast_kick > 0.0 or _pose_time > 0.0 or shooting:
		return facing.angle()
	if STAFF_LOOKS.has(weapon):
		return -PI * 0.5 + 0.25 * side
	return PI * 0.5 - 0.9 * side


## Turns the drawn weapon toward where it should be: swings are drawn exactly; everything else
## (back to rest after a swing, raising for a shout) turns smoothly so nothing pops.
func _update_weapon_angle(delta: float) -> void:
	var weapon := weapon_look()
	if BOW_LOOKS.has(weapon):
		return
	if _is_thrust_step():
		_weapon_angle = _swing_dir.angle()
		return
	if state == State.ATTACK and _phase != Phase.WINDUP:
		var a := _swing_angle(weapon)
		_weapon_angle = a
		return
	var target := _swing_angle(weapon) if state == State.ATTACK else _weapon_target_angle(weapon)
	if state == State.ATTACK:
		_active_start = _swing_dir.angle() - (-1.0 if _combo_index % 2 == 1 else 1.0) \
			* float(SWING_ARCS.get(weapon, 1.1)) * (1.0 if _attack_chains else 1.25) * (1.0 + SWING_PULLBACK)
	var speed := 40.0 if state == State.ATTACK else WEAPON_TURN_SPEED
	_weapon_angle = lerp_angle(_weapon_angle, target, 1.0 - exp(-speed * delta))


func _draw_weapon() -> void:
	var weapon := weapon_look()
	if BOW_LOOKS.has(weapon):
		var raised := _finisher_lock > 0.0 or (_pose == &"raise" and _pose_time > 0.0)
		_draw_bow(-PI * 0.5 + 0.35 * _facing_side() if raised else facing.angle(), weapon, raised)
		return
	var angle := _weapon_angle
	_weapon_layer.draw_set_transform(_weapon_pivot(angle), angle)
	var kick := _cast_kick / CAST_KICK_TIME
	var jab := 6.0 if state == State.ATTACK and _phase == Phase.ACTIVE else 0.0
	# The shapes live in WeaponArt, so inventory icons and the paper doll draw exactly the same weapon.
	WeaponArt.draw_held(_weapon_layer, weapon, kick, basic_def().color, jab)
	_weapon_layer.draw_set_transform(Vector2.ZERO)


## The bow's three beats: carried low at rest; raised and drawn (limbs bend, the string and the
## drawing hand come back, an arrow is nocked, a tremble and a glint at full draw); then the
## release (the string snaps and quivers, the bow kicks back, a streak follows the arrow out).
## The compound bow has straight limbs with cams and a cable; the crossbow is a stock with a prod
## across it: its string is cranked back (no drawing hand) and a bolt sits in the groove.
func _draw_bow(angle: float, look_id: String = "bow", raised: bool = false) -> void:
	var c := draw_charge()
	var drawing := state == State.DRAW
	var r := _loosed / LOOSE_TIME
	var at := _sprite.hand_anchor() - Vector2.from_angle(angle) * 4.0
	if not raised and not drawing and r <= 0.0 and state != State.ATTACK:
		# Carried at the side, tipped toward the floor.
		angle += 0.75 * (1.0 if cos(angle) >= 0.0 else -1.0)
	elif not raised and sin(angle) > 0.6:
		# Aimed at the camera: held lower and out to the side, so it doesn't cover the chest.
		at += Vector2(3.0 * _facing_side(), 2.0)
	if drawing and c >= 1.0:
		at += Vector2(0, sin(_state_time * 55.0) * 0.6)
	at -= Vector2.from_angle(angle) * 2.5 * r
	if WeaponArt.CROSSBOW_LOOKS.has(look_id):
		_draw_crossbow(at, angle, c, drawing, r, look_id)
		_weapon_layer.draw_set_transform(Vector2.ZERO)
		return
	var pull := 2.0 + 6.0 * c if drawing else sin(r * 26.0) * 2.5 * r
	# Limbs, riser, cams and string are WeaponArt's (shared with the inventory icon).
	var nock := WeaponArt.draw_bow(_weapon_layer, look_id, Transform2D(angle, at), c, drawing, pull)
	if drawing:
		_draw_nocked_arrow(nock, 15.0, c)
		FastDraw.disc(_weapon_layer, nock + Vector2(-1, 0), 1.6, look().skin)
	elif r > 0.0:
		_draw_release_streak(r, 10.0)
	_weapon_layer.draw_set_transform(Vector2.ZERO)


func _draw_crossbow(at: Vector2, angle: float, c: float, drawing: bool, r: float, look_id: String) -> void:
	# The string sits forward when slack and is cranked back to the latch as the draw charges.
	var back := lerpf(0.0, 7.0, c) if drawing else (7.0 * (1.0 - r * 3.0) if r > 0.66 else sin(r * 30.0) * r)
	var nock := WeaponArt.draw_crossbow(_weapon_layer, Transform2D(angle, at), back, look_id)
	if drawing and c > 0.25:
		_draw_nocked_arrow(nock, 11.0, c)
	elif r > 0.0:
		_draw_release_streak(r, 12.0)
	if drawing and c < 1.0 and look_id == "crossbow":
		# The crank turning on the stock.
		var spin := Vector2.from_angle(_state_time * 25.0) * 2.0
		_weapon_layer.draw_line(Vector2(3, 3), Vector2(3, 3) + spin, Color("cfd8dc"), 1.0)


func _draw_nocked_arrow(nock: Vector2, length: float, c: float) -> void:
	var shaft := Color("d7ccc8")
	var tip := nock + Vector2(length, 0)
	_weapon_layer.draw_line(nock, tip, shaft, 1.0)
	_weapon_layer.draw_colored_polygon(PackedVector2Array([tip + Vector2(2, 0), tip + Vector2(-1, -1.5), tip + Vector2(-1, 1.5)]), Color("cfd8dc"))
	var fletch := basic_def().color
	_weapon_layer.draw_line(nock + Vector2(1, 0), nock + Vector2(-1, -2), fletch, 1.0)
	_weapon_layer.draw_line(nock + Vector2(1, 0), nock + Vector2(-1, 2), fletch, 1.0)
	if c >= 1.0:
		var glint := 0.5 + 0.5 * sin(_state_time * 12.0)
		FastDraw.disc(_weapon_layer, tip + Vector2(1, 0), 1.5 + glint, Color(1, 1, 0.8, 0.35 + 0.4 * glint))


func _draw_release_streak(r: float, from_x: float) -> void:
	var reach := 10.0 + 22.0 * _loosed_power
	var gone := (1.0 - r) * reach
	for i in 3:
		var y := float(i - 1) * 1.5
		_weapon_layer.draw_line(Vector2(from_x + gone, y), Vector2(from_x + gone + reach * 0.5 * (1.0 - absf(y) * 0.2), y),
			Color(1, 1, 0.9, 0.6 * r * (1.0 if i == 1 else 0.5)), 1.0)


## Aiming previews: reach ring plus the landing area (lob arc, zone line, trap, scouting circle),
## or the bow's current range while drawing.
func _draw_aim_guide() -> void:
	if state == State.DRAW:
		var reach := draw_range()
		var col := basic_def().color
		var full := draw_charge() >= 1.0
		FastDraw.ring(_aim_guide, Vector2.ZERO, reach, Color(1, 1, 1, 0.35 if full else 0.18), 1.0)
		var dir := facing
		var from := Vector2(0, -7)
		for i in 12:
			if i % 2 == 0:
				_aim_guide.draw_line(from + dir * reach * i / 12.0, from + dir * reach * (i + 1) / 12.0, Color(col, 0.7), 1.0)
		return
	var def := aiming_def()
	if def == null:
		return
	var p := def.params_at(build.rank(def.id))
	var reach := aim_range()
	var col := def.color
	var charged := not p.has("charged_range") or reach >= float(p.charged_range) - 0.5
	FastDraw.ring(_aim_guide, Vector2.ZERO, reach, Color(1, 1, 1, 0.35 if charged else 0.18), 1.0)
	var space := get_world_2d().direct_space_state
	var target: Vector2
	if def.delivery == &"lob":
		target = LobbedProjectile.impact_point(space, global_position + Vector2(0, -1), aim_target()) - global_position
		var start := Vector2(0, -10)
		var segments := 10
		for i in segments:
			if i % 2 == 1:
				continue
			var a := float(i) / segments
			var b := float(i + 1) / segments
			var arc_a := start.lerp(target, a) + Vector2(0, -sin(a * PI) * 24.0)
			var arc_b := start.lerp(target, b) + Vector2(0, -sin(b * PI) * 24.0)
			_aim_guide.draw_line(arc_a, arc_b, Color(col, 0.8), 1.0)
	else:
		target = SkillCaster.aimed_point(self, aim_target(), reach) - global_position
		_aim_guide.draw_line(Vector2(0, -6), target, Color(col, 0.35), 1.0)
	var radius := float(p.get("radius", p.get("vision_radius", 12.0)))
	if def.delivery == &"remote_view":
		radius = float(p.vision_radius)
	if def.delivery == &"barrage":
		radius += float(p.scatter)
	var centers := PackedVector2Array([Vector2.ZERO])
	if def.delivery == &"zone":
		centers = SkillCaster.zone_offsets(self, target + global_position, p)
	for c in centers:
		FastDraw.disc(_aim_guide, target + c, radius, Color(col, 0.15))
		FastDraw.ring(_aim_guide, target + c, radius, Color(col, 0.9), 1.0)
	if p.has("lure"):
		# Throw Rock: who will hear it.
		FastDraw.ring(_aim_guide, target, float(p.lure), Color(col, 0.4), 1.0)


## Why the box at index i was awarded ("" when nobody wrote it down).
func box_reason(i: int) -> String:
	return box_reasons[i] if i >= 0 and i < box_reasons.size() else ""


## Takes the box at index i off the pile (and its reason with it).
func take_box(i: int) -> void:
	boxes.remove_at(i)
	if i < box_reasons.size():
		box_reasons.remove_at(i)
