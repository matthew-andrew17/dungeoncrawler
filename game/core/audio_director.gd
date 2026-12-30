extends Node
## Autoload: plays the music and the sound effects. Every set has its own track (BiomeDefinition.music):
## an explore loop that always plays and a fight layer that fades in while enemies are hunting a
## contestant. A sealed boss arena swaps to the show's boss track (OrgDefinition.boss_music), whose
## second layer joins at phase 2. Sound effects are cues (SoundBank.CUES) fired from EventBus.
## Presentation only: nothing here feeds back into gameplay, so bot runs stay frame-exact.

const FADE_TIME := 1.2
const FIGHT_IN := 1.0
const FIGHT_OUT := 3.0
## An enemy this close to a contestant and hunting counts as a fight.
const FIGHT_RADIUS := 360.0
const POLL_TIME := 0.25
const SILENT_DB := -60.0
## The blow that ends a combo.
const LAST_BLOW_PITCH := 0.88

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _track: StringName = &""
## The set's track while a boss track plays, to come back to.
var _set_track: StringName = &""
var _boss_track: StringName = SoundBank.DEFAULT_BOSS
var _boss := false
var _boss_phase2 := false
var _fight := 0.0
var _fight_target := 0.0
var _poll := 0.0
## Each music player's running fade, so a new one replaces it (an old fade-out must never stop a track
## that has started again on the same player).
var _fades: Dictionary = {}

var _streams: Dictionary = {}
var _voices: Dictionary = {}
var _last_played: Dictionary = {}
var _last_take: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _hype_tiers: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()  # pitch variety only; never read by gameplay
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music"
		p.volume_db = SILENT_DB
		add_child(p)
		_players.append(p)
	_connect_events()
	get_tree().node_added.connect(_on_node_added)


## The music for a floor: its set's track, and the boss track a sealed arena switches to.
func play_floor(set_track: StringName, boss_track: StringName = &"") -> void:
	_set_track = set_track
	_boss_track = boss_track if SoundBank.has_music(boss_track) else SoundBank.DEFAULT_BOSS
	play_music(set_track)


## Leaves any boss fight behind and crossfades to a track (SoundBank.music_path); the same track keeps
## playing where it is.
func play_music(track: StringName, fade: float = FADE_TIME) -> void:
	_boss = false
	_boss_phase2 = false
	_switch_to(track, fade)


func current_track() -> StringName:
	return _track


func _switch_to(track: StringName, fade: float = FADE_TIME) -> void:
	if track == _track and _players[_active].playing:
		return
	if not SoundBank.has_music(track):
		stop_music()
		return
	_track = track
	_fight = 0.0
	_fight_target = 0.0
	var old := _players[_active]
	_active = 1 - _active
	var p := _players[_active]
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = SoundBank.LAYERS.size()
	for i in SoundBank.LAYERS.size():
		sync.set_sync_stream(i, _stream(SoundBank.music_path(track, SoundBank.LAYERS[i]), true))
	sync.set_sync_stream_volume(1, SILENT_DB)
	p.stream = sync
	p.volume_db = SILENT_DB
	p.play()
	_fade(p, SoundBank.music_db(track), fade)
	if old.playing:
		_fade_out(old, fade)


func stop_music(fade: float = FADE_TIME) -> void:
	_track = &""
	for p: AudioStreamPlayer in _players:
		if p.playing:
			_fade_out(p, fade)


## Plays a cue (SoundBank.CUES). With a position it's heard from there (quieter far off screen).
## An empty cue is silence.
func sfx(cue: StringName, at: Variant = null, pitch: float = 1.0) -> void:
	if cue == &"":
		return
	if not SoundBank.CUES.has(cue):
		push_warning("AudioDirector: unknown cue %s" % cue)
		return
	var c: Dictionary = SoundBank.CUES[cue]
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(cue, -100000)) < int(float(c.cooldown) * 1000.0):
		return
	_last_played[cue] = now
	var positional: bool = c.positional and at is Vector2
	var player := _voice(cue, int(c.voices), positional)
	player.stream = _stream(SoundBank.sfx_path(cue, _next_take(cue)), false)
	player.volume_db = float(c.db)
	var jitter := float(c.jitter)
	player.pitch_scale = pitch * (1.0 + (_rng.randf_range(-jitter, jitter) if jitter > 0.0 else 0.0))
	if positional:
		(player as AudioStreamPlayer2D).global_position = at
	player.play()


## Cuts a cue that's still sounding (a long one whose moment has passed).
func stop_sfx(cue: StringName) -> void:
	for key: String in [String(cue), "%s@" % cue]:
		for p: Node in _voices.get(key, []):
			p.stop()


## A random take of the cue, never the one just heard.
func _next_take(cue: StringName) -> int:
	var count := SoundBank.takes(cue)
	if count <= 1:
		return 1
	var last := int(_last_take.get(cue, 0))
	var take := _rng.randi_range(1, count - 1) if last > 0 else _rng.randi_range(1, count)
	if last > 0 and take >= last:
		take += 1
	_last_take[cue] = take
	return take


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL_TIME
		_fight_target = 1.0 if _boss_phase2 or (not _boss and _enemies_hunting()) else 0.0
	var rate := delta / (FIGHT_IN if _fight_target > _fight else FIGHT_OUT)
	var before := _fight
	_fight = move_toward(_fight, _fight_target, rate)
	if _fight != before:
		var sync := _players[_active].stream as AudioStreamSynchronized
		if sync:
			sync.set_sync_stream_volume(1, linear_to_db(maxf(_fight, 0.001)))


func _enemies_hunting() -> bool:
	if not is_inside_tree():
		return false
	var players := PlayerRegistry.get_alive_players()
	if players.is_empty():
		return false
	for e: Variant in get_tree().get_nodes_in_group(&"enemies"):
		if not is_instance_valid(e) or not (e is Node2D) or not e.has_method("is_hunting") or not e.is_hunting():
			continue
		for p: Node2D in players:
			if (e as Node2D).global_position.distance_to(p.global_position) <= FIGHT_RADIUS:
				return true
	return false


func _stream(path: String, loop: bool) -> AudioStream:
	if not _streams.has(path):
		var s := load(path) as AudioStream
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = loop
		_streams[path] = s
	return _streams[path]


## A free player for the cue, or its oldest one when all its voices are busy.
func _voice(cue: StringName, voices: int, positional: bool) -> Node:
	var key := "%s%s" % [cue, "@" if positional else ""]
	var pool: Array = _voices.get(key, [])
	for p: Node in pool:
		if not p.playing:
			pool.erase(p)
			pool.append(p)
			return p
	if pool.size() < voices:
		var p: Node
		if positional:
			var p2 := AudioStreamPlayer2D.new()
			p2.max_distance = 900.0
			p2.attenuation = 1.5
			p = p2
		else:
			p = AudioStreamPlayer.new()
		p.set("bus", SoundBank.CUES[cue].get("bus", &"SFX"))
		add_child(p)
		pool.append(p)
		_voices[key] = pool
		return p
	var oldest: Node = pool.pop_front()
	pool.append(oldest)
	return oldest


## Fades in amplitude along a quarter sine, so a crossfade keeps its loudness (fading in decibels left
## a hole in the middle).
func _fade(p: AudioStreamPlayer, db: float, time: float) -> Tween:
	var old := _fades.get(p) as Tween
	if old:
		old.kill()
	var t := create_tween()
	var rising := db > SILENT_DB
	t.tween_property(p, "volume_linear", db_to_linear(db) if rising else 0.0, time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if rising else Tween.EASE_IN)
	_fades[p] = t
	return t


func _fade_out(p: AudioStreamPlayer, time: float) -> void:
	_fade(p, SILENT_DB, time).finished.connect(p.stop)


func _connect_events() -> void:
	EventBus.damage_dealt.connect(_on_damage)
	EventBus.entity_died.connect(_on_died)
	EventBus.player_died.connect(func(_p: Node) -> void: sfx(&"player_down"))
	EventBus.player_revived.connect(func(_p: Node, _by: Node) -> void: sfx(&"revive"))
	EventBus.player_respawned.connect(func(_p: Node) -> void: sfx(&"revive"))
	EventBus.player_dodged.connect(_on_dodged)
	EventBus.skill_cast.connect(func(_p: Node, id: StringName) -> void: sfx(AttackSounds.skill(GameContent.skill(id))))
	EventBus.basic_attack_used.connect(_on_basic_attack)
	EventBus.enemy_winding_up.connect(_on_enemy_winding_up)
	EventBus.enemy_attacked.connect(_on_enemy_attacked)
	EventBus.prop_sounded.connect(func(cue: StringName, at: Vector2) -> void: sfx(cue, at))
	EventBus.pickup_collected.connect(_on_pickup)
	EventBus.potion_used.connect(func(_p: Node) -> void: sfx(&"potion"))
	EventBus.player_leveled.connect(func(_p: Node, _l: int) -> void: sfx(&"level_up"))
	EventBus.stairs_used.connect(func(_d: int) -> void: sfx(&"stairs"))
	EventBus.trap_triggered.connect(func(t: Node) -> void: sfx(&"trap", (t as Node2D).global_position if t is Node2D else null))
	EventBus.prop_broken.connect(func(_k: StringName, at: Vector2) -> void: sfx(&"prop_break", at))
	EventBus.enemy_alerted.connect(func(e: Node, _t: Node) -> void: sfx(&"alert", (e as Node2D).global_position if e is Node2D else null))
	EventBus.boss_arena_sealed.connect(_on_boss_sealed)
	EventBus.boss_arena_opened.connect(_on_boss_opened)
	EventBus.boss_arena_reset.connect(_on_boss_opened)
	EventBus.boss_phase_changed.connect(_on_boss_phase)
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.loot_box_awarded.connect(func(_p: Node, _t: int, _r: String) -> void: sfx(&"loot_box"))
	EventBus.loot_box_opened.connect(func(_p: Node, _t: int, _c: Dictionary) -> void: sfx(&"unbox"))
	EventBus.finisher_used.connect(func(_p: Node, _k: int) -> void: sfx(&"finisher"))
	EventBus.hype_tier_changed.connect(_on_hype)
	EventBus.achievement_unlocked.connect(func(_t: String, _d: String) -> void: sfx(&"achievement"))
	EventBus.secret_found.connect(func(_k: String, _at: Vector2) -> void: sfx(&"secret"))
	EventBus.item_found.connect(func(_p: Node, _i: Item, _r: String) -> void: sfx(&"item_found"))
	EventBus.item_bought.connect(func(_p: Node, _i: String) -> void: sfx(&"buy"))
	EventBus.guild_rank_bought.connect(func(_p: Node, _s: StringName) -> void: sfx(&"buy"))
	EventBus.strike_warning.connect(func(_s: int) -> void: sfx(&"strike_warning"))
	EventBus.quest_step.connect(func(_d: int, _id: String, _l: String) -> void: sfx(&"quest_step"))
	EventBus.story_found.connect(func(_p: Node, _o: StringName, _d: int) -> void: sfx(&"quest_step"))
	EventBus.story_dialogue.connect(func(_l: Array, _h: String, _g: String) -> void: sfx(&"story_sting"))


func _on_damage(target: Node, result: DamageResult, _source: Node) -> void:
	if result == null or result.amount <= 0:
		return
	if target.is_in_group(&"players"):
		sfx(&"player_hurt")
	elif not result.killed:
		sfx(&"hit_heavy" if result.is_crit or result.is_ambush else &"hit", result.position)


func _on_died(entity: Node, _killer: Node) -> void:
	if entity is Boss:
		sfx(&"boss_die")
	elif entity.is_in_group(&"enemies"):
		sfx(&"enemy_die", (entity as Node2D).global_position if entity is Node2D else null)


func _on_pickup(_p: Node, kind: StringName, _amount: int) -> void:
	match kind:
		Pickup.GOLD:
			sfx(&"pickup_gold")
		Pickup.HEALTH, Pickup.POTION:
			sfx(&"pickup_health")
		Pickup.XP:
			sfx(&"pickup_xp")


func _on_hype(player: Node, tier: int) -> void:
	var was := int(_hype_tiers.get(player.get_instance_id(), 0))
	_hype_tiers[player.get_instance_id()] = tier
	if tier > was:
		sfx(&"hype_up")


## The boss is the only enemy whose wind-up sounds: its hits are the ones worth stepping out of.
func _on_enemy_winding_up(e: Node) -> void:
	if e is Boss:
		sfx(&"boss_tell", (e as Boss).global_position)


func _on_enemy_attacked(e: Node) -> void:
	var enemy := e as EnemyBase
	if enemy == null or enemy.definition == null:
		return
	if enemy is Boss:
		sfx(AttackSounds.boss_move((enemy as Boss).move_id()), enemy.global_position)
		return
	var grunt := enemy as Grunt
	var style := grunt.style() if grunt else enemy.definition.style()
	for cue in AttackSounds.mob(enemy.definition, style, grunt.attack_beat() if grunt else 0):
		sfx(cue, enemy.global_position)


## A swing sounds like the weapon and the hand behind it (its look); the last blow of a combo lands lower.
func _on_basic_attack(_p: Node, kind: StringName, skill_id: StringName, last: bool) -> void:
	var def := GameContent.skill(skill_id)
	sfx(AttackSounds.swing(def) if kind == &"swing" else AttackSounds.skill(def), null, LAST_BLOW_PITCH if last else 1.0)


func _on_dodged(p: Node) -> void:
	sfx(AttackSounds.skill((p as PlayerCharacter).dodge_def()) if p is PlayerCharacter else &"dodge")


func _on_boss_sealed(boss: Node) -> void:
	sfx(&"boss_intro")
	_boss = true
	# A second attempt can start with the boss already in phase 2.
	_boss_phase2 = boss is Boss and (boss as Boss).phase >= 2
	_switch_to(_boss_track)


func _on_boss_phase(_boss_node: Node, phase: int) -> void:
	if phase >= 2:
		sfx(&"boss_phase")
		_boss_phase2 = true


func _on_boss_opened(_boss_node: Node) -> void:
	if _boss:
		play_music(_set_track)


func _on_run_ended(victory: bool) -> void:
	sfx(&"victory" if victory else &"defeat")
	_boss = false
	_boss_phase2 = false
	stop_music(0.6)


## Menu ticks: every button clicks when pressed and ticks when focus lands on it.
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var b := node as BaseButton
		b.pressed.connect(func() -> void: sfx(&"ui_confirm"))
		b.focus_entered.connect(func() -> void: sfx(&"ui_move"))


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and get_viewport().gui_get_focus_owner() != null:
		sfx(&"ui_back")
