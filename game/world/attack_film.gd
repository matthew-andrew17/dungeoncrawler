class_name AttackFilm
extends AttackChecks
## `--scenario=film --film=DIR [--film-of=ID,ID]` (windowed): film strips of attacks as they really play, one PNG
## per attack, for looking at animation frame by frame. Subjects are class ids (their main attack), skill ids and
## enemy ids; without --film-of, every class's main attack and every mob. A design tool: it checks nothing.

const CELL := Vector2i(120, 84)
const COLUMNS := 12

## Physics frames between pictures (`--film-every=N`: a slow skill needs more than 3 to fit on its strip).
var every := 3
## `--film-crowd`: four of them standing about, for skills that want more than one.
var crowd := false
## `--film-pictures=N`, `--film-rank=N`: how many pictures of a skill, and at which rank.
var pictures := 24
var rank := 1
var folder := ""
var only := PackedStringArray()
var _strip: Array[Image] = []


func shoot(p_runner: ScenarioRunner, p_pc: PlayerCharacter, p_map: ArenaMap, p_center: Vector2) -> void:
	runner = p_runner
	pc = p_pc
	map = p_map
	# Clear of the stairs in the middle of the room, and without their sign.
	center = p_center + Vector2(-70.0, -60.0)
	get_tree().call_group("hud", "hide")
	pc.input.source = PlayerInput.Source.BOT
	pc.input.bot = hands
	DirAccess.make_dir_recursive_absolute(folder)
	await clear()
	await wait(1.0)
	for base in GameContent.selectable_classes():
		await _film_class(base.id, &"")
		for sub in Promotion.subclasses_of(base.id):
			await _film_class(base.id, sub.id)
	for file in DirAccess.get_files_at("res://data/enemies"):
		var def := load("res://data/enemies/" + file) as EnemyDefinition
		if def and def.behavior != &"boss" and (only.is_empty() or only.has(String(def.id))):
			await _film_mob(def)


func _film_class(base: StringName, sub: StringName) -> void:
	var id := String(sub if sub != &"" else base)
	become(base, sub)
	var def := pc.build.class_def()
	if only.is_empty() or only.has(id):
		var basic := GameContent.skill(pc.build.basic_attack())
		await clear()
		await dummy(MELEE_GAP if basic.delivery == &"melee_combo" else CASTER_GAP)
		hands.press = {"attack": true}
		await _roll(24)
		hands.press = {}
		_save("class_%s" % id)
	for skill_id in def.skill_pool + ([def.dodge_skill] as Array[StringName]):
		if not only.has(String(skill_id)):
			continue
		await clear()
		var skill := GameContent.skill(skill_id)
		await dummy(MELEE_GAP if skill.delivery in [&"strike", &"nova"] else 45.0)
		if skill.delivery == &"strike" and float(skill.params.reach) <= 0.0:
			# One that hits all round needs a crowd to show it.
			for o: Vector2 in [Vector2(-24, 2), Vector2(4, 22), Vector2(-20, -20)]:
				await dummy(o.x, o.y)
		if crowd:
			for o: Vector2 in [Vector2(60, 24), Vector2(68, -22), Vector2(34, -26)]:
				await dummy(o.x, o.y)
		if skill.delivery == &"dodge":
			hands.move = Vector2.RIGHT
			await dodge()
		else:
			await cast(skill_id, rank, 45.0)
		await _roll(pictures)
		hands.move = Vector2.ZERO
		_save("skill_%s" % skill_id)


func _film_mob(def: EnemyDefinition) -> void:
	await clear()
	var gap := 26.0 if def.behavior == &"grunt" else 58.0
	var mob := EnemyFactory.create(def, pc.world, map, center + Vector2(gap, 0.0))
	mob.always_aggro = true
	pc.world.add_child(mob)
	mob.fog_visibility = 1.0
	mob.alert()
	var styles := [&"main"]
	if def.alt_style != &"":
		styles.append(&"alt")
	for which: StringName in styles:
		pc.global_position = center
		mob.global_position = center + Vector2(gap, 0.0)
		if mob is Grunt:
			mob.set("_attacks", def.alt_every - 1 if which == &"alt" else 0)
		mob.call("_set_ai", EnemyBase.AI.CHASE)
		for i in 180:
			await wait(0.02)
			if not is_instance_valid(mob) or mob.ai == EnemyBase.AI.TELEGRAPH:
				break
		await _roll(36)
		_save("mob_%s%s" % [def.id, "_alt" if which == &"alt" else ""])
	mob.queue_free()


func _roll(count: int) -> void:
	_strip.clear()
	for i in count * every:
		pc.health.set_max(100000, true)
		await get_tree().physics_frame
		if i % every != 0:
			continue
		await RenderingServer.frame_post_draw
		var view := get_viewport()
		var shot := view.get_texture().get_image()
		var scale_up := float(shot.get_width()) / view.get_visible_rect().size.x
		var at := Vector2i((pc.get_viewport().get_canvas_transform() * (center + Vector2(16, -8))) * scale_up)
		var zoom := pc.get_viewport().get_canvas_transform().get_scale().x * scale_up
		var size := Vector2i(Vector2(CELL) * zoom)
		var cell := shot.get_region(Rect2i(at - size / 2, size))
		cell.convert(Image.FORMAT_RGB8)
		_strip.append(cell)


func _save(label: String) -> void:
	if _strip.is_empty():
		return
	var size := _strip[0].get_size()
	var sheet := Image.create(size.x * COLUMNS, size.y * ceili(_strip.size() / float(COLUMNS)), false, Image.FORMAT_RGB8)
	for i in _strip.size():
		sheet.blit_rect(_strip[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % COLUMNS, i / COLUMNS) * size)
	sheet.save_png(folder.path_join(label + ".png"))
	print("[film] %s" % label)
