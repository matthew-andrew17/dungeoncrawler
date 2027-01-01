class_name EnemyDefinition
extends Resource
## Data for one enemy type. Behavior lives in the enemy script; numbers live here.

@export var id: StringName = &""
@export var display_name: String = ""
## Bestiary / target-frame blurb, written in the System AI's voice.
@export_multiline var description: String = ""
## Which AI script drives this enemy ("grunt" melee lunger, "spitter" ranged lobber). See EnemyFactory.
@export var behavior: StringName = &"grunt"

## Behaviours EnemyFactory can build. Kept here (not in the factory) so pure-logic validators and
## tests can check data without loading scene scripts.
const KNOWN_BEHAVIORS: Array[StringName] = [&"grunt", &"spitter", &"boss", &"generator"]

## Bestiary taxonomy: id -> [title, System AI blurb]. Every enemy belongs to one family.
const FAMILIES := {
	&"workforce": ["The Workforce", "Entry-level talent. Plentiful, underpaid, and lunging at you for the same reason they do anything: someone told them to."],
	&"management": ["Management", "The people who give the Workforce its orders, and occasionally its notice. Slower to act, harder to remove."],
	&"wildlife": ["Local Wildlife", "Fauna that came with the set. Not on payroll, not unionised, not happy."],
	&"rehired": ["The Rehired", "Former contestants and staff, brought back on worse terms. A corpse is just a contract that hasn't been renewed yet."],
	&"cast": ["The Cast", "Extras, character actors and the deeply committed. They hit their marks. The marks are you."],
	&"crew": ["The Crew", "Below-the-line talent who keep the production running: lighting, rewrites, set dressing, raising the dead."],
	&"fixtures": ["Fixtures & Fittings", "Furniture, freight and fitted units that have stopped waiting to be moved. Not on any inventory. Will not be signed out."],
	&"paperwork": ["Records & Paperwork", "Forms, files and the things that eat them. Everything in the Archive has been filed. Some of it has been filed with teeth."],
	&"site": ["The Building Site", "Hazards pending since 1712: signs, materials and tools that were never signed off and never put away. None of it is up to code. All of it is up to something."],
	&"woods": ["The Wychwood", "Everything that lives in the old woods above the Dungeon and resents the traffic. None of it was hired. All of it has teeth, thorns or a sting, and some of it has all three."],
	&"board": ["The Board's Men", "Retrieval staff of the Board, the people who own the Dungeon's charter. They recover Board property. You are, according to a form you never saw, Board property."],
	&"fields": ["The Fields", "What lives in, on or under Lowfield. Half of it was farm animals until the ground opened. The other half was farm equipment. It is all freehold, and it all minds."],
	&"city": ["Ashgate", "The old city, after dark, with the people taken out. What is left is the stone, the canal and whatever has been waiting under both. None of it was evacuated. Nobody thought to ask."],
	&"household": ["The Household", "Hollowmere Manor's family and staff, all in period costume, all in mourning, all in your way."],
}
## How a non-boss attacks. Grunts: lunge (dash in), double (two lunges), cleave (wide arc in front),
## slam (ring around itself), pounce (leaps onto a marked landing spot), spin (a travelling whirl),
## flurry (three quick, re-aimed jabs), charge (a long run; hitting a wall dazes it), latch (a lunge that holds on
## and chews), skid (a long slide that leaves a wet patch), vortex (a whirl that sucks you in), overrun (the
## wind-up ends, nothing happens, it starts again, then two lunges), whistle (hurries its pack), rebound (a long
## ride that comes back off the walls, twice), and the planted
## routines in MeleePattern: herd, raps, backswing, snip, chops, lash, quake, shatter, fissure, reel.
## Spitters and generators: lob (arcing glob), fan (three straight shots), bolt (one fast straight
## shot), puddle (a lob that leaves a lingering pool), burst (a ring of slow shots in every direction), ricochet
## (a bolt that bounces off walls), boomerang (thrown pans that come back), seeker (a slow light that follows),
## volley (three lobs that lead you), cluster (a lob that bursts into smaller ones), firewall (a burning line
## across your path), spiral (a turning spray), toll (rings of sound), weave (two shots that cross and re-cross),
## stitch (a row of shots swept across you).
const MELEE_STYLES: Array[StringName] = [&"lunge", &"double", &"cleave", &"slam", &"pounce", &"spin", &"flurry",
	&"charge", &"latch", &"skid", &"vortex", &"overrun", &"whistle", &"backswing", &"snip", &"chops", &"lash", &"quake", &"shatter",
	&"fissure", &"reel", &"rebound", &"swoop", &"scuttle", &"hops", &"burrow", &"drop", &"reap", &"stakes", &"roots", &"herd", &"raps"]
const RANGED_STYLES: Array[StringName] = [&"lob", &"fan", &"bolt", &"puddle", &"burst", &"ricochet", &"boomerang", &"seeker",
	&"volley", &"cluster", &"firewall", &"spiral", &"toll", &"weave", &"stitch", &"sinkhole"]
## Ranged styles that throw an object (EnemyDefinition.shot); the others draw their own.
const THROWN_STYLES: Array[StringName] = [&"lob", &"fan", &"bolt", &"puddle", &"burst", &"volley", &"cluster"]
## Styles with no pool of their own that take `pool_slow`: where they land stays slippery (no damage).
const SLICK_STYLES: Array[StringName] = [&"slam", &"skid", &"roots"]
## Each boss's own multi-stage attack (BossSignature.KINDS) and how the bestiary puts it. One boss each:
## test_boss_signatures fails when two share one.
const SIGNATURES := {
	&"all_hands": "Calls an all-hands meeting: rings of memos, then the interns.",
	&"pie_chart": "Presents a slide deck on the floor: every other slice of the pie gets restructured, and the slices move.",
	&"freight": "Brings the freight in: walls of crates cross the room, each with one gap.",
	&"reach_truck": "Takes a three-point turn through the room, leg after leg, and drops a flat-pack at every corner.",
	&"dotted_line": "Sets a pen on you. It writes wherever you run, the ink stays, and then all of it is witnessed at once.",
	&"clockwork": "Overwinds: two clock hands sweep the room, and then run backwards. Walk round with them.",
	&"hedge_rings": "Grows rings of thorn outward, with gaps that never line up. Thread them.",
	&"down_the_sink": "Drains into the floor, slides after you and comes up underneath in a spout.",
	&"approved_box": "Denies the entire floor, except for the boxes marked APPROVED. Stand in one.",
	&"recall": "Throws itself out as rings of pages, then recalls every copy, through you.",
	&"the_harvest": "Mows the field: the blades go round and round it, from the hedge in. What has been cut stays cut. Stand on the stubble.",
	&"water_hammer": "Shuts every valve: a knock runs out along the pipes in the floor and bursts each joint it passes, then comes back.",
	&"grand_opening": "Declares the floor open: runs giant scissors along every ribbon, and what was under the ribbon goes. Stand between them.",
	&"vacant_possession": "Lets the floor out from under you, a plot at a time. The plots marked TO LET are going. Stand on one that isn't.",
	&"the_hunt": "Looses hounds across the room along marked runs, one by one and then the whole pack abreast.",
}
## Creature types (Damage.TYPE_CHART keys) and their bestiary names.
## Construct = stone and metal; paper and wood (plants included) burn; spirits have no body to hit.
const CREATURE_TYPES := {&"flesh": "Flesh", &"undead": "Undead", &"spirit": "Spirit", &"construct": "Construct",
	&"paper": "Paper", &"wood": "Wood", &"ooze": "Ooze"}
const DAMAGE_TYPE_NAMES := {&"physical": "physical", &"fire": "fire", &"blast": "blast", &"arcane": "arcane", &"blunt": "blunt",
	&"acid": "acid", &"magic": "magic"}
const STYLE_TEXT := {
	&"lunge": "Lunges after a wind-up.", &"double": "Lunges twice in a row; the second one is the one that gets you.",
	&"cleave": "Swings a wide arc in front of itself. Get behind it.", &"slam": "Slams the ground; the ring around it hurts.",
	&"lob": "Lobs arcing shots; the landing spot is marked.", &"fan": "Fires a fan of three straight shots. Stand between them, or close.",
	&"bolt": "Fires one fast, straight shot. Sidestep when it stops to aim.", &"puddle": "Lobs a glob that leaves a lingering pool. Don't stand in it.",
	&"pounce": "Leaps onto the marked circle. Be somewhere else when it lands.",
	&"spin": "Spins up, then whirls after you for a second. Back off; it gets dizzy.",
	&"burst": "Bursts a ring of slow shots in every direction. Slip through a gap.",
	&"flurry": "Jabs three times, re-aiming each time. Don't stand there and count.",
	&"charge_mob": "Lowers its head and runs a long way in a straight line. Put a wall behind you: it dazes itself.",
	&"latch": "Lunges, and if it catches you, holds on and chews. Hit it or dodge to shake it off.",
	&"skid": "Slides a long way and leaves the floor wet behind it.",
	&"vortex": "Whirls, and drags you towards it while it does. Walk away early.",
	&"overrun": "Winds up, doesn't, winds up again, then lunges twice. Don't dodge the first deadline.",
	&"whistle": "Blows a whistle: its pack hurries.",
	&"backswing": "Swings in front, then straight behind. Getting behind it is what it's waiting for.",
	&"snip": "Shears a long, narrow strip. Standing beside the blades is fine.",
	&"chops": "Three chops, walking after you between them. The third is the big one.",
	&"lash": "Lashes out in a cross, then along the diagonals. Stand between, then swap.",
	&"quake": "Slams the ground around itself, then a wider ring. Back off, then step in.",
	&"shatter": "Slams the ground, and splinters fly out in a ring.",
	&"fissure": "Splits the floor in a line in front of it. Step to the side.",
	&"reel": "Hooks you from across the room, drags you in and swings. Sidestep the hook, or roll out of the swing.",
	&"rebound": "Rides a long way in a straight line and comes back off the wall, twice. The marked line shows every turn.",
	&"swoop": "Swoops through you on a curve and out the other side. Step inside the curve.",
	&"scuttle": "Scuttles in zigzags and bites at every corner. Stand between the corners.",
	&"hops": "Three short hops, each at where you are by then. Keep moving; it gets tired first.",
	&"burrow": "Dives, and the mound comes after you. When the mound stops, don't.",
	&"drop": "Goes straight up. Watch the shadow, not the ceiling, and leave when it stops.",
	&"reap": "Three swings from alternate sides, a step between each. Behind it is always free.",
	&"stakes": "Pegs out two boundary lines, then turns over everything between them. Don't be property.",
	&"roots": "Sends roots out in three directions, near to far. Stand between the rows.",
	&"herd": "Walks its sign into you, twice, and moves you where it wants you. Step round the sign, not back.",
	&"raps": "Raps left, raps right, then brings it down in the middle. The middle is where the first two put you.",
	&"sinkhole": "Opens a hole under you that drags you in, then caves in. Walk out early.",
	&"ricochet": "Fires one fast shot that bounces off walls. Mind the one behind you.",
	&"boomerang": "Throws three at once, and they come back.",
	&"seeker": "Sends out a slow light that follows you. Lead it into a wall.",
	&"volley": "Lobs three in a row at where you're going. Change your mind on the way.",
	&"cluster": "Lobs one that bursts into smaller ones. Give the landing spot more room than it asks for.",
	&"firewall": "Lays a line of fire across your path. Go round, not through.",
	&"spiral": "Sprays shots as it turns. Walk round with the gap.",
	&"toll": "Sends out rings of sound. Roll through them or put a wall in between.",
	&"weave": "Sends two shots that cross and re-cross. The middle is only safe some of the time.",
	&"stitch": "Sweeps a row of shots from one side to the other. Cross behind the first one.",
	&"charge": "charges down a lane", &"barrage": "rains marked shots around you", &"line": "sends a marching line of blasts at you",
}

## Bestiary family (see FAMILIES).
@export var family: StringName = &"workforce"
## What it's made of, for super effective hits (Damage.TYPE_CHART; see CREATURE_TYPES).
@export var creature_type: StringName = &"flesh"
## Attack pattern (see MELEE_STYLES / RANGED_STYLES); bosses use boss_moves instead.
@export var attack_style: StringName = &""
## What its blows leave behind (MobFx.STRIKES): teeth, tools or what it's made of. Every melee mob has one.
@export var strike: StringName = &""
## What it throws (ShotArt.KINDS), for the ranged styles without a look of their own.
@export var shot: StringName = &""
## A second style, used every `alt_every`th attack (grunts only; empty = always the same one). Pack leaders have
## one so a fight with them isn't the same swing on repeat.
@export var alt_style: StringName = &""
@export_range(2, 5) var alt_every: int = 3
## Hits and runs: spends its recovery getting away (melee) or to a new spot (ranged) instead of standing there.
@export var skirmish: bool = false
## The moves a boss picks from (see BossMoves.MOVES).
@export var boss_moves: Array[StringName] = []
## Bosses only: its own multi-stage attack (see SIGNATURES), the name it goes by from half health (boss
## bar and shout) and what the System AI says when it starts.
@export var signature: StringName = &""
@export var phase_title: String = ""
@export_multiline var phase_bark: String = ""
@export var color: Color = Color.WHITE
@export var body_radius: float = 6.0
## Animated sprite sheet (SpriteMeta.SHEETS); empty = drawn in code by its script.
@export var sprite: StringName = &""

@export_group("Stats")
@export var max_health: float = 30.0
@export var move_speed: float = 60.0
@export var armor: float = 0.0
## How hard a hit has to be to stagger it (Stagger); 0 = by its size and make. Bosses never are.
@export var poise: float = 0.0

@export_group("Attack")
@export var damage: float = 10.0
## What its attacks deal (DAMAGE_TYPE_NAMES): fire, arcane and acid are what armour resistances stop.
@export var damage_type: StringName = &"physical"
@export var knockback: float = 100.0
@export var aggro_radius: float = 120.0
@export var attack_range: float = 30.0
@export var telegraph_time: float = 0.5
@export var attack_time: float = 0.2
@export var recover_time: float = 0.6
@export var attack_cooldown: float = 0.5
## Wind-up of its first strike shortly after it notices someone (an ambush); -1 = telegraph_time.
@export var opener_telegraph: float = -1.0
## Lies hidden in the floor until it notices someone, then climbs out (grunts only).
@export var buried: bool = false
## Puddle spitters: how much a step in the pool slows you (0 = no slow, at most 0.6). A slamming boss
## with it leaves a slowing mark where it slams, and so do SLICK_STYLES mobs (wet cement, thorns, a wet floor).
@export_range(0.0, 0.6) var pool_slow: float = 0.0
## Freezes like a statue while it stands in light at least this bright and a contestant is facing it
## (LightMap, EnemyBase._watched; 0 = never). Only
## on dark floors: in the dark it moves and lunges, in lamplight it can't (the Topiary Hound).
@export_range(0.0, 1.0) var freeze_in_light: float = 0.0

## Generators only: hatch this enemy from the generator itself instead of raising corpses
## (a Wasp Nest's wasps). Null = the Inhuman Resources way (corpses get up as ghouls).
@export var spawns: EnemyDefinition = null

@export_group("Drops")
@export var gold_min: int = 1
@export var gold_max: int = 2
@export_range(0.0, 1.0) var health_orb_chance: float = 0.1
## Chance to drop an item (bosses always drop LootDropper.BOSS_ITEMS).
@export_range(0.0, 1.0) var item_drop_chance: float = 0.045
## XP dropped as orbs on death (before the org's xp_mult).
@export var xp_value: int = 3

@export_group("Encounters")
## Points this enemy costs from a floor's encounter budget.
@export var budget_cost: int = 1


## The attack pattern in effect (defaults: grunts lunge, spitters lob).
func style() -> StringName:
	if attack_style != &"":
		return attack_style
	return &"lunge" if behavior == &"grunt" else &"lob"


## The bestiary's type line, e.g. "Undead. Weak to fire, blunt. Resists arcane."
func type_text() -> String:
	var ct := creature_type
	var text: String = "%s." % CREATURE_TYPES.get(ct, ct)
	var weak := Damage.types_against(ct, true)
	var strong := Damage.types_against(ct, false)
	if not weak.is_empty():
		text += " Weak to %s." % ", ".join(_names(weak))
	if not strong.is_empty():
		text += " Resists %s." % ", ".join(_names(strong))
	return text


static func _names(types: Array[StringName]) -> PackedStringArray:
	var out := PackedStringArray()
	for t in types:
		out.append(String(DAMAGE_TYPE_NAMES.get(t, t)))
	return out


## One line for the bestiary on how this thing fights.
func attack_text() -> String:
	if behavior == &"boss":
		var parts := PackedStringArray()
		for m in boss_moves:
			parts.append(String(BossMoves.of(m).get("text", m)))
		return "Boss: %s. %s From half health it does the whole routine. Every move is telegraphed." % ["; ".join(parts), SIGNATURES.get(signature, "")]
	var text: String = STYLE_TEXT.get(&"charge_mob" if style() == &"charge" else style(), "")
	if alt_style != &"":
		text += " Now and then: " + String(STYLE_TEXT.get(alt_style, "")).to_lower()
	if skirmish:
		text += " Doesn't stay where it hit you from."
	if behavior == &"generator":
		text += (" Hatches %s." % (spawns.display_name.to_lower() + "s").replace("mans", "men")) if spawns else " Raises corpses as ghouls."
	if buried:
		text += " Lies buried until you're close enough to regret it."
	if pool_slow > 0.0:
		text += " Where it lands stays slow going." if SLICK_STYLES.has(style()) else " The pool is sticky: it slows you down."
	if knockback >= Stagger.KNOCKBACK and behavior != &"boss":
		text += " Its blows throw you back."
	if Stagger.poise(self) >= Stagger.BRUTE:
		text += " Only a heavy blow staggers it."
	if freeze_in_light > 0.0:
		text += " Freezes while it stands in lamplight; it only moves in the dark."
	if opener_telegraph >= 0.0 and opener_telegraph < telegraph_time:
		text += " The first strike comes fast."
	if damage_type != &"physical":
		text += " Deals %s damage." % DAMAGE_TYPE_NAMES.get(damage_type, damage_type)
	return text


func to_stats() -> Dictionary:
	return {
		StatBlock.MAX_HEALTH: max_health,
		StatBlock.MOVE_SPEED: move_speed,
		StatBlock.ARMOR: armor,
	}


## Returns a list of data problems; empty means valid. Encodes the design rule that an enemy can always
## notice what it can hit. Wind-ups vary by attack (rule 9): a quick jab may have none.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"":
		errors.append("%s: missing id" % who)
	if display_name.strip_edges() == "" or description.strip_edges() == "":
		errors.append("%s: display_name and description are required (bestiary)" % who)
	if sprite != &"" and not SpriteMeta.SHEETS.has(sprite):
		errors.append("%s: unknown sprite sheet %s" % [who, sprite])
	if not KNOWN_BEHAVIORS.has(behavior):
		errors.append("%s: unknown behavior '%s' (known: %s)" % [who, behavior, KNOWN_BEHAVIORS])
	for field: String in ["max_health", "move_speed", "body_radius", "attack_range", "attack_time", "recover_time"]:
		if float(get(field)) <= 0.0:
			errors.append("%s: %s must be > 0" % [who, field])
	if poise < 0.0:
		errors.append("%s: poise can't be negative" % who)
	if telegraph_time < 0.0:
		errors.append("%s: telegraph_time can't be negative" % who)
	if opener_telegraph < -1.0 or (opener_telegraph >= 0.0 and behavior == &"boss"):
		errors.append("%s: opener_telegraph must be -1 (off) or >= 0, and bosses don't ambush" % who)
	if not DAMAGE_TYPE_NAMES.has(damage_type):
		errors.append("%s: unknown damage_type '%s'" % [who, damage_type])
	if pool_slow > 0.0 and ((style() != &"puddle" and not SLICK_STYLES.has(style()) and behavior != &"boss") or pool_slow > 0.6):
		errors.append("%s: pool_slow is for puddle spitters, slams, skids and roots, at most 0.6" % who)
	if buried and behavior != &"grunt":
		errors.append("%s: only grunts can be buried" % who)
	if damage < 0.0 or armor < 0.0 or attack_cooldown < 0.0:
		errors.append("%s: damage, armor and attack_cooldown can't be negative" % who)
	if aggro_radius < attack_range:
		errors.append("%s: aggro_radius %.0f is below attack_range %.0f" % [who, aggro_radius, attack_range])
	if gold_min < 0 or gold_min > gold_max:
		errors.append("%s: gold range %d..%d is invalid" % [who, gold_min, gold_max])
	if not FAMILIES.has(family):
		errors.append("%s: unknown family '%s'" % [who, family])
	if not CREATURE_TYPES.has(creature_type):
		errors.append("%s: unknown creature_type '%s'" % [who, creature_type])
	if behavior == &"boss":
		if boss_moves.is_empty():
			errors.append("%s: a boss needs boss_moves" % who)
		for m in boss_moves:
			if not BossMoves.has(m):
				errors.append("%s: unknown boss move '%s'" % [who, m])
		if not SIGNATURES.has(signature):
			errors.append("%s: a boss needs a signature of its own (known: %s)" % [who, SIGNATURES.keys()])
		if phase_title.strip_edges() == "" or phase_bark.strip_edges() == "":
			errors.append("%s: a boss needs a phase_title and a phase_bark for its second stage" % who)
	elif attack_style != &"":
		var styles := MELEE_STYLES if behavior == &"grunt" else RANGED_STYLES
		if not styles.has(attack_style):
			errors.append("%s: attack_style '%s' doesn't fit behavior %s (allowed: %s)" % [who, attack_style, behavior, styles])
	elif behavior != &"boss":
		errors.append("%s: say how it attacks (attack_style)" % who)
	if behavior == &"grunt" and not MobFx.STRIKES.has(strike):
		errors.append("%s: say what its blows look like (strike, one of %s)" % [who, MobFx.STRIKES.keys()])
	if THROWN_STYLES.has(attack_style) and not ShotArt.KINDS.has(shot):
		errors.append("%s: say what it throws (shot, one of %s)" % [who, ShotArt.KINDS])
	if alt_style != &"" and (behavior != &"grunt" or not MELEE_STYLES.has(alt_style) or alt_style == style()):
		errors.append("%s: alt_style '%s' must be another melee style, on a grunt" % [who, alt_style])
	if attack_style == &"whistle":
		errors.append("%s: whistle is an alt_style: alone it hurts nobody" % who)
	if spawns != null:
		if behavior != &"generator":
			errors.append("%s: only generators can have spawns" % who)
		elif spawns.behavior != &"grunt" or spawns.gold_max > 0 or spawns.item_drop_chance > 0.0:
			errors.append("%s: spawns must be a grunt with no gold or item drops (it's brood, not a loot farm)" % who)
	if budget_cost < 1:
		errors.append("%s: budget_cost must be at least 1" % who)
	if xp_value < 0:
		errors.append("%s: xp_value can't be negative" % who)
	return errors
