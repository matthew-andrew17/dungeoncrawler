class_name LotHub
extends Node
## The Lot (M5, GAME_DESIGN §8): the studio's space deck between seasons. main.gd builds the deck from
## ROWS (no fog, no monsters, no run; the tiles are art/lot_art.py's space_lot set) and this node puts
## up the buildings: the Stage Door (pick a show, species, season and rerun, start or resume a season), the Studio
## Tour, Accounts Payable (unlocks), the Wall of Fame, the staffed facilities (the Merch Store and
## Craft Services: closed until a retiree is hired at their Help Wanted sign, Profile.hire), the
## Gravemark Prop Master (a construction plot until it opens), the Network Door (central thread) and the
## Tavern (CAMPAIGN.md C0: a hired barman serves one season-long dish a season).
## Retirees looking for work sit about the Tavern and wander out to the Plaza and back; crew drones fly
## about and the System AI makes announcements.
## A guide beacon hangs over the booth Profile.next_step_booth() names; a Lot HUD replaces the run's.

## True while the game scene should build The Lot instead of a floor (static: survives reloads).
static var pending := false
## --lot is read once, so starting a season from The Lot doesn't send you straight back.
static var arg_consumed := false

## The deck plan (rows, building cells, districts, furniture) is LotLayout.
const ROWS := LotLayout.ROWS
const DRONES := 3
## Buildings show their names to players within this many pixels.
const NAME_RANGE := 140.0
const FLOOR_COLORS := [Color("2c3240"), Color("303747"), Color("343c4c")]
const WALL_COLORS := [Color("7d8798"), Color("566072"), Color("3d4555")]
## Seconds between the System AI's deck announcements (the first comes sooner).
const PA_FIRST := 14.0
## Seconds between retirees leaving the Tavern for a stroll round the Plaza, and how long they stay out.
const OUTING_EVERY := Vector2(8.0, 15.0)
const OUTING_STAY := Vector2(14.0, 26.0)
const PA_EVERY := Vector2(38.0, 60.0)
const PA_LINES := [
	"Would all deck staff please remember that the airlock is not a shortcut. It is technically an exit.",
	"The oxygen on this deck is provided as a courtesy, and it may be turned off if we run late.",
	"We've had some lost property handed in. It's a left boot and somebody's will to live. You can claim them both at Accounts Payable, for a fee.",
	"The gravity will be adjusted at the top of the hour. Please hold on to your drinks, and to anything else you'd rather not lose.",
	"The stars you can see today are a projection. The real ones wanted to be paid.",
	"Retirees are welcome to loiter, but please remember that it's a privilege and not a pension.",
	"The maintenance drone that was reported missing has been found. It says it was avoiding you.",
	"The Help Wanted signs are not there for decoration, and I'm sorry to say that neither are you.",
	"Craft Services would like everyone to know the soup is 'mostly' synthetic.",
	"The Network Door is for staff only, although every badge you collect makes that harder for me to say.",
	"The Holding Pen would like to remind you that you're allowed one dish a season. It isn't a dare.",
]
## The System AI, as you step into the Tavern (one per visit, in turn).
const TAVERN_LINES := [
	"This is the Holding Pen. The wood is real, the fire is real, and the people have nowhere else to be. Wipe your feet.",
	"Welcome back to the Holding Pen. Please don't ask what they're burning on the fire. It's keeping the roof up.",
	"This is the Holding Pen, where careers come to sit down. I'd watch the floorboards. They remember everyone.",
	"This is the Tavern. Everyone in here used to be somebody, and some of them will tell you about it.",
]
const TOUR_COLOR := Color(0.55, 0.95, 1.0)
const STAGE_COLOR := Color(1.0, 0.85, 0.3)
const ACCOUNTS_COLOR := Color(0.55, 0.9, 1.0)
const FAME_COLOR := Color(0.8, 0.65, 1.0)
const MERCH_COLOR := Color(1.0, 0.55, 0.8)
const CRAFT_COLOR := Color(1.0, 0.7, 0.35)
const TAVERN_COLOR := Color(1.0, 0.62, 0.37)
const HELP_COLOR := Color(1.0, 0.82, 0.3)
const PROP_COLOR := Color(0.75, 0.6, 1.0)
const NETWORK_COLOR := Color(1.0, 0.45, 0.45)
const BUILD_COLOR := Color(0.7, 0.75, 0.6)
## The Prop Master in person, at their tent and in their window (a Profile-style record, dressed like one).
const PROP_MASTER_LOOK := {"race": "human", "class": "", "body_type": "female", "color": "5a3f8c"}
const BACK_MASK_COLOR := Color("05060d")
## How far the wing's walls rise above their cells (px), so the mask covers their faces too.
const BACK_MASK_RISE := 64.0
const VAT_COLOR := Color(0.45, 1.0, 0.6)
## Dr. Vask's memo, pinned to the Vat (the System AI shows it the first time you find the Engine).
const VASK_MEMO := {"kind": "report", "title": "Continuity Engine: Final Report",
	"text": "To the Board.\nThe Engine works. A contestant who dies wakes up in the nearest Continuity Pod: damp, cross, and with all their memories. Spare bodies are grown in the Vat from a cheek swab and a strongly worded consent form.\nCost per revival: about one season's catering.\n- Dr. Ottoline Vask, Head of Research\n\nBOARD RESPONSE (stamped): DECLINED. Recruitment is cheaper than resurrection. Seasons stay permanent. Lab closed; lights off; somebody unplug that thing."}
## The System AI, as you find the Vat (the campaign opens: Profile.campaign_found).
const VAT_LINES := [
	{"speaker": "The System AI", "text": "The door did say STAFF ONLY, and you aren't staff. I have you down as inventory. Well, you're in here now, so please don't tap the glass."},
	{"speaker": "The System AI", "text": "That's the Continuity Engine. Doctor Vask built it to bring people back from the dead. She sent the Board a report about it, and they put it on a shelf. You ought to read it. I had to.", "item": VASK_MEMO},
	{"speaker": "The System AI", "text": "So now you know why nobody comes back at the end of a season. It's cheaper that way. But you've been bringing her parts, and the machine is working again, and I haven't told the Board.", "item": VASK_MEMO},
	{"speaker": "The System AI", "text": "If you grow somebody in there, they'll get up again when they die. They'd have one long road ahead of them, and no strike clock. Your seasons won't change. You'll still only die once in those."},
]
## The barman's talks about the back room (Profile.vat_talks): the first once a barman is hired, then one
## per Vat part handed over (VaskParts); the last opens the door. "{barman}" is the barman's name.
const VAT_TALK_LINES := [
	[{"speaker": "{barman}", "look": "contestant", "text": "You hear things on the night shift. You know that door at the back that says STAFF ONLY? It hums. There's a Doctor Vask in there most nights, swearing at a broken machine."},
		{"speaker": "{barman}", "look": "contestant", "text": "She comes in for a drink sometimes. She says the Board stripped her lab and used the parts to dress the sets. What she needs first is a Bio-Gel Regulator, whatever that is."},
		{"speaker": "{barman}", "look": "contestant", "text": "You're out on those sets anyway, so if you find any of her bits, bring them to me and I'll pass them on. She reckons you might find one a season, if you're lucky."},
		{"speaker": "The System AI", "text": "I'd like to say that door is none of your business. I'd like to, but I can see you're not going to listen."}],
	[{"speaker": "{barman}", "look": "contestant", "text": "You found the Bio-Gel Regulator? She nearly cried when I gave it to her. Then she hit it with a spanner. She says that's how you calibrate them."},
		{"speaker": "{barman}", "look": "contestant", "text": "She's after a Continuity Coil now. It's copper, and it hums a bit. I expect somebody's got it wired into a lamp."},
		{"speaker": "The System AI", "text": "So now there's a woman behind my wall with a spanner and no budget. That's how most of my problems start."}],
	[{"speaker": "{barman}", "look": "contestant", "text": "She's put the coil in. You can tell, because the wall's humming in a different key, and it's upset the jukebox."},
		{"speaker": "{barman}", "look": "contestant", "text": "There's only one more thing she needs, and it's a Memory Spool. She says that without it the machine gets halfway through building somebody and forgets who they were."},
		{"speaker": "The System AI", "text": "I wouldn't mind being able to forget things. I've just remembered every one of them again."}],
	[{"speaker": "{barman}", "look": "contestant", "text": "That's everything she needed. It's running again, she says, and she'd like to meet whoever's been bringing her the parts. Here, you'd better have the staff key."},
		{"speaker": "{barman}", "look": "contestant", "text": "And if anybody asks how you got in there, it wasn't me."},
		{"speaker": "The System AI", "text": "I heard that, and I'm going to ignore it. The back door's unlocked. Wipe your feet, because it's a laboratory."}],
]
## The System AI, at the locked back door.
const LOCKED_DOOR_LINE := "STAFF ONLY, and locked. Something broken hums behind it. The barman has a key, and opinions. Staff the bar and ask."
## The System AI, stepping into the back room before the Vat is found.
const BACK_ROOM_LINE := "STAFF ONLY. You read that and walked in anyway. Very contestant of you. Something in here is bubbling."

var game: Node
var map: ArenaMap
var world: Node2D
## Booth id (as Profile.next_step_booth names them) -> its LotKiosk, for the guide beacon.
var booths: Dictionary = {}
## Staffed facility id -> [its building, its Help Wanted sign] (they light up or close as staff change).
var facilities: Dictionary = {}
var beacon: Beacon
var minimap: Minimap
## One LotRetiree per Profile.retirees entry (same order).
var retirees: Array[LotRetiree] = []
var _pointer: Pointer
var _hud_layer: CanvasLayer
var _hud_column: VBoxContainer
var _hud_purse: HBoxContainer
var _hud_stats: Label
var _hud_next: PanelContainer
var _hud_next_icon: CenterContainer
var _hud_next_head: Label
var _hud_next_text: Label
## The vendor you asked the way to in the Studio Tour (&"" = follow the next step).
var _waypoint: StringName = &""
var _confirm := ""
var _pa_left := PA_FIRST
var _pa_index := 0
var _outing_left := OUTING_EVERY.x
## Retiree index -> seconds left on their stroll round the Plaza (then they walk back to the Tavern).
var _away: Dictionary = {}
var _in_tavern := false
var _tavern_line := 0
var _in_back_room := false
## The STAFF ONLY door while it's locked (a solid shutter; freed when the barman hands over the key).
var _back_door: Node2D
## Opaque cover over the whole STAFF ONLY wing while its door is locked (nothing behind it shows).
var _back_mask: Polygon2D


## The deck's look, made in code (no floor generator runs here): the space_lot tiles.
static func biome() -> BiomeDefinition:
	var b := BiomeDefinition.new()
	b.id = &"the_lot"
	b.display_name = "The Lot"
	b.floor_colors = PackedColorArray(FLOOR_COLORS)
	b.wall_colors = PackedColorArray(WALL_COLORS)
	b.pit_colors = PackedColorArray([Color("05060d"), Color("1a2040")])
	b.tile_art = &"space_lot"
	return b


func setup(p_game: Node, p_map: ArenaMap, p_world: Node2D) -> LotHub:
	game = p_game
	map = p_map
	world = p_world
	return self


func _ready() -> void:
	add_to_group("lot_hub")
	add_child(Starfield.new())
	var profile := Profile.active
	var L := LotLayout
	_build_tavern()
	_build_back_room()
	_building(&"studio_tour", L.TOUR, "Studio Tour", &"studio_tour", TOUR_COLOR, _open_tour)
	_building(&"stage_door", L.STAGE_DOOR, "Stage Door", &"stage_door", STAGE_COLOR, _open_stage)
	_building(&"wall_of_fame", L.FAME_WALL, "Wall of Fame", &"wall_of_fame", FAME_COLOR, _open_fame)
	# Staffed buildings: each with its Help Wanted sign beside it (booth id "help_<facility>").
	var colors := {&"accounts_payable": ACCOUNTS_COLOR, &"merch_store": MERCH_COLOR, &"craft_services": CRAFT_COLOR,
		&"tavern": TAVERN_COLOR}
	var openers := {&"accounts_payable": _open_accounts, &"merch_store": _open_merch, &"craft_services": _open_craft,
		&"tavern": _open_tavern}
	for facility in MetaRules.STAFFED:
		var cell := L.facility_cell(facility)
		var help := func(_pc: PlayerCharacter) -> LotMenu: return _open_help(facility)
		var store := _building(facility, cell, MetaRules.facility_name(facility), facility, colors[facility], openers[facility])
		var sign := _building(StringName("help_" + facility), L.help_cell(facility), "Hiring: " + MetaRules.facility_name(facility),
			&"help_wanted", HELP_COLOR, help)
		sign.yields_to = store
		sign.sign.purpose = "%s is hiring" % MetaRules.facility_name(facility)
		sign.sign.verb = "Hire"
		facilities[facility] = [store, sign]
	if profile.prop_master_open():
		_building(&"prop_master", L.PROP_MASTER, "Prop Master", &"prop_master", PROP_COLOR, _open_prop_master)
		world.add_child(Clerk.new().setup(map.cell_to_world(L.PROP_MASTER + Vector2i(0, 2)), PROP_MASTER_LOOK))
	else:
		var plot := _building(&"prop_master", L.PROP_MASTER, "Construction Plot", &"construction", BUILD_COLOR, _open_construction)
		plot.sign.icon = &"build"
		plot.sign.title = "CONSTRUCTION PLOT"
		plot.sign.purpose = "The Prop Master, one day"
	_building(&"network_door", L.NETWORK, "Network Door", &"network_door", NETWORK_COLOR, _open_network,
		false)
	for d: Array in L.DECOR:
		world.add_child(LotProp.new().setup(_feet(d[1]), d[0]))
	for i in profile.retirees.size():
		var home := _retiree_home(i)
		var retiree := LotRetiree.new().setup(home[0], profile.retirees[i], i).wander(home[1])
		retiree.post = profile.post_of(i)
		retirees.append(retiree)
		world.add_child(retiree)
	for i in DRONES:
		world.add_child(Drone.new().setup(map, L.DRONE_AREA, i))
	_build_wayfinding()
	beacon = Beacon.new()
	world.add_child(beacon)
	_build_hud()
	_refresh_banner()
	if profile.seasons == 0 and profile.retirees.is_empty():
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			EventBus.announcer_line.emit("Welcome aboard The Lot, Station Deck 7. The Studio Tour explains things, if you read. The Stage Door, up the gold lane, starts a season. Follow the blinking arrow; everyone else does."))


func _process(delta: float) -> void:
	# The big map has the vendors' names and jobs on it: nothing else on screen meanwhile.
	if _hud_layer and minimap:
		_hud_layer.visible = not minimap.big
	if get_tree().paused:
		return
	_pa_left -= delta
	if _pa_left <= 0.0:
		var rng := Rng.stream(&"lot_pa")
		_pa_left = rng.randf_range(PA_EVERY.x, PA_EVERY.y)
		_pa_index = (_pa_index + 1 + rng.randi_range(0, PA_LINES.size() - 2)) % PA_LINES.size()
		EventBus.announcer_line.emit("DECK PA: " + str(PA_LINES[_pa_index]))
	_tick_outings(delta)
	_tick_tavern_door()
	_tick_waypoint()


## Stepping into the Tavern: the System AI says where you are (once per visit).
func _tick_tavern_door() -> void:
	var inside := false
	for player: Node2D in PlayerRegistry.get_players():
		if LotLayout.TAVERN_ROOM.has_point(map.world_to_cell(player.global_position)):
			inside = true
	if inside and not _in_tavern:
		EventBus.announcer_line.emit(str(TAVERN_LINES[_tavern_line % TAVERN_LINES.size()]))
		_tavern_line += 1
	_in_tavern = inside
	var back := false
	for player: Node2D in PlayerRegistry.get_players():
		if LotLayout.in_back_wing(map.world_to_cell(player.global_position)):
			back = true
	if back and not _in_back_room and not Profile.active.campaign_found:
		EventBus.announcer_line.emit(BACK_ROOM_LINE)
	_in_back_room = back


## The Tavern is its own room: timber floorboards, a rug and warm lamplight laid over the deck plates
## (on the floor decal layer), wood wainscot and a hearth against its back walls.
func _build_tavern() -> void:
	var decals: Node = game.get("decals") if game else null
	(decals if decals else world).add_child(TavernFloor.new().setup(map))
	for w: Array in LotLayout.TAVERN_WALL:
		var art: StringName = w[0]
		var cell: Vector2i = w[1]
		# Half a cell back toward the wall the piece stands against: (x, y - 1/2) or (x - 1/2, y).
		var back := Vector2(8, -4) if String(art).begins_with("panel_ne") or art == &"fireplace" else Vector2(-8, -4)
		world.add_child(LotProp.new().setup(map.cell_to_world(cell) + back, art))
	# The door frame stands on the room side of the doorway, between its two cells.
	world.add_child(LotProp.new().setup(map.cell_to_world(LotLayout.TAVERN_DOOR[0]) + Vector2(0, 8), &"door_frame"))


## Comings and goings: now and then a retiree looking for work leaves the Tavern for a stroll round the
## Plaza, then walks back. At most half of them are out at once.
func _tick_outings(delta: float) -> void:
	var p := Profile.active
	for i: int in _away.keys():
		_away[i] = float(_away[i]) - delta
		if float(_away[i]) > 0.0:
			continue
		_away.erase(i)
		if i < retirees.size() and p.post_of(i) == &"":
			var home := _retiree_home(i)
			retirees[i].walk_to(map.find_path(retirees[i].position, home[0]), home[0], home[1])
	_outing_left -= delta
	if _outing_left > 0.0:
		return
	var rng := Rng.stream(&"lot_tavern")
	_outing_left = rng.randf_range(OUTING_EVERY.x, OUTING_EVERY.y)
	var idle := p.looking_for_work()
	var candidates: Array[int] = []
	for i in idle:
		if i < retirees.size() and not _away.has(i) and not retirees[i].is_commuting():
			candidates.append(i)
	if candidates.is_empty() or _away.size() >= maxi(1, idle.size() / 2):
		return
	var who := candidates[rng.randi_range(0, candidates.size() - 1)]
	var spot := map.cell_to_world(LotLayout.OUTINGS[rng.randi_range(0, LotLayout.OUTINGS.size() - 1)])
	retirees[who].walk_to(map.find_path(retirees[who].position, spot), spot, 18.0)
	_away[who] = rng.randf_range(OUTING_STAY.x, OUTING_STAY.y)


## Where a building on this cell stands: the bottom tip of the cell's diamond.
func _feet(cell: Vector2i) -> Vector2:
	return map.cell_to_world(cell) + Vector2(0, ArenaTiles.TILE_SIZE.y * 0.5 - 2.0)


## A booth: a painted building that opens a menu. id names it for the guide beacon (&"" = none).
func _building(id: StringName, cell: Vector2i, label: String, art: StringName, color: Color, open: Callable, dark := false) -> LotKiosk:
	var kiosk := LotKiosk.new().setup_building(_feet(cell), art, label, color, open, dark)
	kiosk.idle_range = NAME_RANGE
	var vendor := LotGuide.vendor(id)
	if not vendor.is_empty() or art == &"help_wanted":
		kiosk.sign = LotSign.new()
		kiosk.sign.icon = StringName(vendor.get("icon", &"staff"))
		kiosk.sign.title = str(vendor.get("name", "Help Wanted")).to_upper()
		kiosk.sign.purpose = str(vendor.get("purpose", ""))
		kiosk.sign.color = Term.tint(color)
	world.add_child(kiosk)
	if id != &"":
		booths[id] = kiosk
	return kiosk


## How you find your way about the deck: lit floor lanes from the Plaza to every building, a signpost
## at each district's corridor mouth, and a minimap with every building on it (the map key enlarges it).
func _build_wayfinding() -> void:
	var lanes := Lanes.new()
	var decals: Node = game.get("decals") if game else null
	(decals if decals else world).add_child(lanes)
	for district: Dictionary in LotLayout.DISTRICTS:
		for lane: Array in district.lanes:
			lanes.add(map.cell_to_world(lane[0]), map.cell_to_world(lane[1]), district.color)
		var guide: Dictionary = LotGuide.DISTRICTS[district.name]
		var post := Signpost.new().setup(_feet(district.sign), str(district.name), str(guide.purpose), district.color)
		for id: StringName in guide.vendors:
			post.icons.append(LotGuide.icon(id))
		world.add_child(post)
	var fog: FogOfWar = game.get("fog") if game else null
	if fog:
		minimap = Minimap.new()
		minimap.setup(map, fog, null)
		if _back_mask:
			minimap.hidden_rect = LotLayout.BACK_ROOM
		for id: StringName in booths:
			# Help Wanted signs stay off the map: the store they stand by is on it.
			if not LotGuide.VENDORS.has(id):
				continue
			var kiosk: LotKiosk = booths[id]
			minimap.markers.append({"pos": kiosk.position, "color": kiosk.color, "label": LotGuide.vendor(id).name,
				"detail": LotGuide.purpose(id), "icon": LotGuide.icon(id), "label_left": id == &"prop_master" or id == &"network_door"})
		add_child(minimap)


## The Lot HUD (the run HUD's player panels are off here): your purse, top left, with the next step under
## it. The rest of the top edge belongs to the district signposts and the arrow.
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_hud_layer = layer
	var panel := PanelContainer.new()
	panel.theme = Term.theme()
	panel.add_theme_stylebox_override("panel", Term.panel(5, 0.88))
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var column := VBoxContainer.new()
	_hud_column = column
	column.position = Vector2(5, 5)
	column.add_theme_constant_override("separation", 4)
	layer.add_child(column)
	column.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	panel.add_child(box)
	box.add_child(_hud_label("THE LOT", 8, Term.CYAN))
	_hud_purse = HBoxContainer.new()
	_hud_purse.add_theme_constant_override("separation", 4)
	box.add_child(_hud_purse)
	_hud_stats = _hud_label("", 7, Term.MID)
	box.add_child(_hud_stats)
	box.add_child(_hud_label("[%s] map of vendors" % Keybinds.short_label(&"map"), 7, Term.DIM))
	_hud_next = PanelContainer.new()
	_hud_next.theme = Term.theme()
	_hud_next.add_theme_stylebox_override("panel", Term.panel(5, 0.88))
	_hud_next.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(_hud_next)
	var next := HBoxContainer.new()
	next.add_theme_constant_override("separation", 6)
	_hud_next.add_child(next)
	_hud_next_icon = CenterContainer.new()
	next.add_child(_hud_next_icon)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -1)
	next.add_child(words)
	_hud_next_head = _hud_label("", 7, STAGE_COLOR)
	words.add_child(_hud_next_head)
	_hud_next_text = _hud_label("", 8, Term.TEXT)
	_hud_next_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_next_text.custom_minimum_size.x = 146.0
	words.add_child(_hud_next_text)
	_pointer = Pointer.new()
	_pointer.keep_clear = _hud_column
	layer.add_child(_pointer)
	_pointer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _hud_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", Term.size(font_size))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Where retiree i belongs: [world position, wander radius]. Staff stand at their facility (each at
## their own post, barely moving); everyone else hangs about the Tavern's tables, then the Backlot.
func _retiree_home(i: int) -> Array:
	var p := Profile.active
	var post := p.post_of(i)
	if post != &"":
		var staff := p.retirees_at(post)
		var k := maxi(0, staff.find(p.retirees[i]))
		return [map.cell_to_world(LotLayout.staff_cell(post, k)), 4.0]
	var n := maxi(0, p.looking_for_work().find(i))
	if n < LotLayout.LOUNGE.size():
		return [map.cell_to_world(LotLayout.LOUNGE[n]), 12.0]
	return [map.cell_to_world(LotLayout.overflow_cell(n - LotLayout.LOUNGE.size())), 10.0]


## After a hire: everyone whose home changed walks there (around the walls).
func _send_staff() -> void:
	var p := Profile.active
	# Retirees who joined while the Lot was up (scenario, dev tools) step off the shuttle on the Plaza.
	while retirees.size() < p.retirees.size():
		var arrival := map.cell_to_world(map.layout.spawn_cells[0])
		var retiree := LotRetiree.new().setup(arrival, p.retirees[retirees.size()], retirees.size())
		retirees.append(retiree)
		world.add_child(retiree)
	for i in mini(retirees.size(), p.retirees.size()):
		var retiree := retirees[i]
		var home := _retiree_home(i)
		var post := p.post_of(i)
		if post == retiree.post and ((home[0] as Vector2).distance_to(retiree.home) < 1.0 or _away.has(i)):
			continue
		_away.erase(i)
		retiree.post = post
		var path := map.find_path(retiree.position, home[0])
		retiree.walk_to(path, home[0], home[1])


## The signs, the HUD and the guide arrow (after anything that can change the profile).
func _refresh_banner() -> void:
	var p := Profile.active
	for facility: StringName in facilities:
		var tier := p.facility_tier(facility)
		var store: LotKiosk = facilities[facility][0]
		var help: LotKiosk = facilities[facility][1]
		store.set_dark(tier <= 0 and not MetaRules.TEMP_DESK.has(facility))
		# The Help Wanted sign only goes out when there is someone to hire.
		help.active = _can_hire(facility)
	for id: StringName in booths:
		var kiosk: LotKiosk = booths[id]
		if kiosk.sign == null or not LotGuide.VENDORS.has(id):
			continue
		var state := LotGuide.state(p, id)
		var n := LotGuide.affordable(p, id)
		kiosk.sign.state = ""
		if state.kind != &"open" or str(state.text) != "Open":
			kiosk.sign.state = str(state.text)
			kiosk.sign.state_color = Term.AMBER if state.kind == &"hire" else Term.MID
		elif n > 0:
			kiosk.sign.state = "You can afford %d thing%s" % [n, "" if n == 1 else "s"]
			kiosk.sign.state_color = Term.GREEN
		kiosk.sign.queue_redraw()
	_send_staff()
	_refresh_hud()


func _refresh_hud() -> void:
	var p := Profile.active
	if _hud_stats:
		UiUtil.clear(_hud_purse)
		_hud_purse.add_child(LotIcon.create(&"residuals", Vector2(16, 16), Term.AMBER))
		_hud_purse.add_child(_hud_label("R%d" % p.residuals, 11, Term.AMBER))
		_hud_purse.add_child(_hud_label(" ", 7, Term.MID))
		_hud_purse.add_child(LotIcon.create(&"fame", Vector2(16, 16), FAME_COLOR))
		_hud_purse.add_child(_hud_label(str(p.fame()), 11, FAME_COLOR))
		_hud_stats.text = "Residuals to spend. %s." % p.fame_title()
	var booth := _waypoint if _waypoint != &"" else StringName(p.next_step_booth())
	var hint := "%s, %s: %s." % [LotGuide.vendor(_waypoint).name, LotGuide.vendor(_waypoint).district,
		LotGuide.purpose(_waypoint).to_lower()] if _waypoint != &"" else p.next_step()
	if _hud_next:
		_hud_next.visible = hint != ""
		_hud_next_head.text = "ON YOUR WAY TO" if _waypoint != &"" else "NEXT STEP"
		_hud_next_text.text = hint.trim_prefix("Next: ").left(1).to_upper() + hint.trim_prefix("Next: ").substr(1)
		UiUtil.clear(_hud_next_icon)
		var mark := &"staff" if String(booth).begins_with("help_") else LotGuide.icon(booth)
		if mark != &"":
			_hud_next_icon.add_child(LotIcon.create(mark, Vector2(24, 24), STAGE_COLOR))
	if beacon:
		beacon.target = booths.get(booth) as Node2D
	if _pointer:
		_pointer.target = beacon.target if beacon else null


## Whoever you asked the way to in the Studio Tour: the arrow points there until you arrive.
func _tick_waypoint() -> void:
	var kiosk := booths.get(_waypoint) as LotKiosk
	if kiosk == null:
		return
	for player in PlayerRegistry.get_alive_players():
		if kiosk.is_near(player as PlayerCharacter):
			_waypoint = &""
			_refresh_hud()
			return


## Opens a booth by name (scenario runner and screenshots): stage, tour, accounts, fame, merch, craft,
## tavern, help_accounts, help_merch, help_craft, help_tavern, prop (the Prop Master, or its construction
## plot), network and vat (unfound: plays the discovery and returns null).
func open_booth(id: String) -> LotMenu:
	var openers := {"stage": _open_stage, "tour": _open_tour, "accounts": _open_accounts, "fame": _open_fame,
		"merch": _open_merch, "craft": _open_craft, "tavern": _open_tavern, "prop": _open_prop_master if Profile.active.prop_master_open() else _open_construction,
		"network": _open_network, "vat": _open_vat,
		"help_accounts": func(_pc: PlayerCharacter) -> LotMenu: return _open_help(&"accounts_payable"),
		"help_merch": func(_pc: PlayerCharacter) -> LotMenu: return _open_help(&"merch_store"),
		"help_craft": func(_pc: PlayerCharacter) -> LotMenu: return _open_help(&"craft_services"),
		"help_tavern": func(_pc: PlayerCharacter) -> LotMenu: return _open_help(&"tavern")}
	var opener: Callable = openers.get(id, Callable())
	return opener.call(null) if opener.is_valid() else null


# --- The Vat (the campaign) -------------------------------------------------------------------------

## The STAFF ONLY room behind the Tavern: the Board's old research lab, a door frame, a sign on the
## Tavern side, the lab benches and Dr. Vask's Vat (a booth: finding it opens the campaign).
func _build_back_room() -> void:
	var L := LotLayout
	world.add_child(LotProp.new().setup(map.cell_to_world(L.BACK_DOOR[0]) + Vector2(0, 8), &"door_frame"))
	for d: Array in L.BACK_DECOR:
		world.add_child(LotProp.new().setup(_feet(d[1]), d[0]))
	world.add_child(Signpost.new().setup(_feet(L.BACK_DOOR[0] + Vector2i(-1, 2)), "STAFF ONLY", "Research. Closed. Keep out.", VAT_COLOR))
	if not Profile.active.vat_door_open():
		_back_door = LockedDoor.new().setup(map.cell_to_world(L.BACK_DOOR[0]), "Staff Only door", "", VAT_COLOR, func(_pc: PlayerCharacter) -> LotMenu:
			EventBus.announcer_line.emit(LOCKED_DOOR_LINE)
			return null)
		world.add_child(_back_door)
		_add_back_mask()
	var found := Profile.active.campaign_found
	# Unfound, it stays off the minimap (no booth id) and says nothing from across the room.
	var vat := _building(&"vat" if found else &"", L.VAT, "The Vat", &"vat", VAT_COLOR, _open_vat)
	vat.idle_range = 60.0


## Covers the wing (its floor, walls and what stands in it) with the deck's void until the door opens.
## World-space polygon above props, actors and fog; the HUD and minimap are canvas layers over it.
func _add_back_mask() -> void:
	var r := LotLayout.BACK_ROOM
	var up := Vector2(0, -BACK_MASK_RISE)
	# The footprint's four corner points (diamond tips of its outermost cells).
	var n := map.cell_to_world(r.position) + Vector2(0, -8)
	var e := map.cell_to_world(Vector2i(r.end.x - 1, r.position.y)) + Vector2(16, 0)
	var s := map.cell_to_world(r.end - Vector2i.ONE) + Vector2(0, 8)
	var w := map.cell_to_world(Vector2i(r.position.x, r.end.y - 1)) + Vector2(-16, 0)
	_back_mask = Polygon2D.new()
	_back_mask.polygon = PackedVector2Array([n + up, e + up, e, s, w, n])
	_back_mask.color = BACK_MASK_COLOR
	_back_mask.z_index = 90
	world.add_child(_back_mask)


## The door opened: the wing fades in on the deck and the minimap.
func _lift_back_mask() -> void:
	if minimap:
		minimap.reveal_hidden()
	if not is_instance_valid(_back_mask):
		return
	var mask := _back_mask
	_back_mask = null
	var tween := mask.create_tween()
	tween.tween_property(mask, "modulate:a", 0.0, 0.8)
	tween.tween_callback(mask.queue_free)


## The Vat: the first time, the System AI shows you what it is (and the campaign opens); after that, its
## menu (continue the campaign, or grow a new contestant).
func _open_vat(_pc: PlayerCharacter) -> LotMenu:
	if not Profile.active.campaign_found:
		discover_vat()
		return null
	return _menu("vat", "THE CONTINUITY ENGINE", "Dr. Vask's Vat. It hums. Something in it is nearly a person.", VAT_COLOR, _vat_rows)


## Finding the Continuity Engine: the campaign opens for good (Profile.campaign_found, saved), the
## System AI explains (a dialogue, then the Vat's menu). Returns the dialogue.
func discover_vat() -> StoryDialogue:
	var p := Profile.active
	p.campaign_found = true
	p.save()
	var book := StoryBook.new()
	book.host = "The System AI"
	var dialogue := StoryDialogue.new().setup(book, VAT_LINES, "STAFF ONLY", "Found: the Continuity Engine", VAT_COLOR)
	dialogue.tree_exited.connect(func() -> void:
		if is_instance_valid(self) and is_inside_tree() and get_tree().get_first_node_in_group("modal_prompt") == null:
			_open_vat(null))
	game.add_child(dialogue)
	return dialogue


## The barman's next talk about the back room (Tavern menu): a dialogue; the last unlocks the door.
## Returns the dialogue, or null when nothing new is ready (Profile.vat_talk_blocker).
func barman_talk() -> StoryDialogue:
	var p := Profile.active
	var index := p.vat_talk()
	if index < 0:
		return null
	var barman := _barman_name()
	var lines: Array = []
	for line: Dictionary in VAT_TALK_LINES[index]:
		var l := line.duplicate()
		l.speaker = str(l.speaker).replace("{barman}", barman)
		lines.append(l)
	if p.vat_door_open():
		if is_instance_valid(_back_door):
			_back_door.queue_free()
		_lift_back_mask()
	return _play_tavern_talk(lines, "Dr. Vask's machine: %d of %d parts in" % [mini(index, VaskParts.count()), VaskParts.count()])


## The barman's name ("The barman" when nobody is hired).
func _barman_name() -> String:
	var r := _barman_record()
	return str(r.get("name", "The barman")) if not r.is_empty() else "The barman"


## The hired barman's Profile record ({} when the bar has none).
func _barman_record() -> Dictionary:
	for r in Profile.active.retirees:
		if StringName(str(r.get("facility", ""))) == &"tavern":
			return r
	return {}


## A retiree speaks in their own look: attaches the Profile record of the named speaker (so the portrait
## is that retiree's species, body and class outfit, not the player's contestant).
func _dress_lines(lines: Array) -> Array:
	var out: Array = []
	for line: Dictionary in lines:
		var l := line.duplicate()
		l.erase("look")
		for r in Profile.active.retirees:
			if str(r.get("name", "")) == str(l.speaker):
				l["retiree"] = r
				break
		if not l.has("retiree") and str(l.speaker) != "The System AI":
			l["look"] = "contestant"
		out.append(l)
	return out


## Plays a Tavern exchange (closing the menu first); returns the dialogue.
func _play_tavern_talk(lines: Array, goal: String) -> StoryDialogue:
	var menu := get_tree().get_first_node_in_group("fullscreen_menu") as LotMenu
	if menu:
		menu.close()
	var book := StoryBook.new()
	book.host = "The System AI"
	var dialogue := StoryDialogue.new().setup(book, _dress_lines(lines), "THE TAVERN", goal, TAVERN_COLOR)
	game.add_child(dialogue)
	return dialogue


## "This season's rumours": the barman on the season the player airs next (the title screen's pick).
func rumour_talk() -> StoryDialogue:
	var org := RunState.chosen_org
	var airing := TitleScreen.chosen_airing(org)
	var book := StoryBook.load_for(org, airing[0], airing[1])
	var info := {}
	if not book.is_empty():
		info = {"title": book.title, "blurb": book.blurb, "objective": book.objective(1), "rerun": book.rerun}
	return _play_tavern_talk(TavernTalk.rumour_lines(_barman_name(), info), "Rumours about the next show")


## "Retirees' gossip": who is drinking in the lounge and who has found work.
func gossip_talk() -> StoryDialogue:
	var p := Profile.active
	var regulars: Array = []
	for i in p.looking_for_work():
		var n := regulars.size()
		regulars.append({"name": str(p.retirees[i].get("name", "?")), "bark": MetaRules.bark(&"", p.seasons + n)})
	var staff: Array = []
	for i in p.retirees.size():
		var post := p.post_of(i)
		if post != &"" and post != &"tavern":
			staff.append({"name": str(p.retirees[i].get("name", "?")), "post": MetaRules.facility_name(post)})
	return _play_tavern_talk(TavernTalk.gossip_lines(_barman_name(), regulars, staff, p.seasons), "Gossip from the lounge")


## "N Continuity secrets wait at the next Pod." for the Vat's continue row ("" when none).
func _secrets_waiting(saved: CampaignState) -> String:
	var n := ContinuitySecrets.unclaimed(Profile.active.secrets, saved.claimed).size()
	if n <= 0:
		return ""
	return "\n%d Continuity secret%s from your seasons wait%s at the next Pod you use." % [n, "" if n == 1 else "s", "s" if n == 1 else ""]


func _vat_rows() -> Array:
	var p := Profile.active
	var rows: Array = []
	var saved := CampaignState.load_from() if CampaignState.has_save() else null
	if saved:
		var who := saved.run.player(0)
		rows.append({"text": "Continue the campaign", "color": Color(0.6, 1.0, 0.7), "icon": &"play", "primary": true, "verb": "Continue",
			"detail": "Level %d, $%d, last seen at %s. Wakes at the last Pod you used.%s" % [
				Experience.new(PlayerCharacter.LEVEL_CURVE, int(who.xp)).level, int(who.gold), String(saved.map_id).capitalize(),
				_secrets_waiting(saved)],
			"action": func() -> String: return _enter_campaign(false)})
	var race := GameContent.race(RunState.chosen_race)
	if race == null or not p.is_available(&"race", race.id):
		RunState.chosen_race = p.available_races()[0]
		race = GameContent.race(RunState.chosen_race)
	var races := p.available_races()
	rows.append({"text": "Species:  < %s >" % race.display_name, "name": "Species", "value": race.display_name, "icon": &"species",
		"color": Color(0.55, 0.9, 1.0), "art": _model(race.id, &"", StringName(RunState.chosen_body)), "kicker": "What the Vat grows",
		"gives": race.passive_text, "detail": race.description,
		"step": func(dir: int) -> String: return _step_race(races, dir)})
	rows.append({"text": "Grow a new contestant" if _confirm != "vat" else "Grow a new one: sure? (drops your campaign save)",
		"color": VAT_COLOR, "icon": &"vat", "primary": saved == null, "verb": "Grow them",
		"detail": "A fresh %s, grown overnight in the Vat, wakes in the Vat with nothing but their species' weapon. When they die, they wake at the last Continuity Pod they used; their gear waits where they fell.\nThe campaign is its own save. Your seasons are not affected." % race.display_name,
		"action": func() -> String:
			if saved and _confirm != "vat":
				_confirm = "vat"
				return "Press again to drop the old campaign. The Vat does not keep spares."
			return _enter_campaign(true)})
	rows.append({"text": "Read Dr. Vask's report", "icon": &"perk", "verb": "Read it again", "detail": str(VASK_MEMO.text),
		"action": func() -> String: return "Still declined. Still stamped. Still bubbling."})
	return rows


func _enter_campaign(fresh: bool) -> String:
	TitleScreen.begin_campaign(fresh)
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()
	return ""


# --- Vendor windows ---------------------------------------------------------------------------------

## The purse on every vendor's window.
func header() -> Array:
	var p := Profile.active
	return [["R%d" % p.residuals, "RESIDUALS"], [str(p.fame()), "FAME"]]


func _menu(id: String, title: String, blurb: String, color: Color, rows: Callable, tabs: Array = [], active := "") -> LotMenu:
	_confirm = ""
	var menu := LotMenu.new().setup(title, blurb, color, rows, header)
	menu.with_info(_vendor_info.bind(StringName(id), blurb))
	if not tabs.is_empty():
		menu.with_tabs(tabs, active)
	menu.changed.connect(_refresh_banner)
	game.add_child(menu)
	EventBus.tip_moment.emit("booth_" + id)
	return menu


## What a vendor's window says about itself (LotMenu.info_fn): its emblem and purpose (LotGuide), its state,
## and who is speaking. Read again after every purchase, so a new hire takes over the counter at once.
func _vendor_info(id: StringName, blurb: String) -> Dictionary:
	var p := Profile.active
	var info := {"icon": LotGuide.icon(id), "purpose": LotGuide.purpose(id), "blurb": blurb, "speaker": {"look": "system_ai"}}
	if id == &"construction":
		info.icon = &"build"
		info.purpose = "Something is being built here"
	elif id == &"prop_master":
		info.speaker = {"retiree": PROP_MASTER_LOOK}
	if not MetaRules.STAFFED.has(id):
		return info
	var tier := p.facility_tier(id)
	if tier > 0:
		var clerk: Dictionary = p.retirees_at(id)[0]
		info.speaker = {"retiree": clerk}
		info.blurb = "%s: \"%s\"" % [clerk.get("name", "A clerk"), MetaRules.bark(id, p.seasons)]
		info.badge = "Tier %d of %d" % [tier, MetaRules.MAX_TIER]
		info.badge_color = Term.GREEN
		return info
	var state := LotGuide.state(p, id)
	info.badge = state.text
	info.badge_color = Term.AMBER
	info.blurb = "The temp kiosk: \"I SELL SPECIES AND CLASSES. FOR EVERYTHING ELSE, HIRE A HUMAN. OR A GOBLIN. I DON'T JUDGE. I CAN'T.\"" \
		if MetaRules.TEMP_DESK.has(id) else "The System AI: \"%s needs staff. Retirees work for exposure, stars and the warm feeling of not being in the dungeon.\"" % MetaRules.facility_name(id)
	return info


## A staffed facility's window: what it sells, then its Staff page. The same window whether you come to the
## counter or the Help Wanted sign; closed, it opens on Staff and still shows what it would sell.
func _facility_menu(facility: StringName, title: String, color: Color, pages: Array, active := "") -> LotMenu:
	var p := Profile.active
	var tabs := pages.duplicate()
	tabs.append({"id": "staff", "label": func() -> String: return "Staff (hiring)" if _can_hire(facility) else "Staff",
		"rows": _staff_rows.bind(facility)})
	var closed := p.facility_tier(facility) <= 0 and not MetaRules.TEMP_DESK.has(facility)
	return _menu(String(facility), title, "", color, Callable(), tabs, active if active != "" else ("staff" if closed else str(tabs[0].id)))


func _can_hire(facility: StringName) -> bool:
	var p := Profile.active
	return not p.looking_for_work().is_empty() and p.retirees_at(facility).size() < MetaRules.MAX_STAFF


## The Help Wanted sign: the facility's own window, on its Staff page.
func _open_help(facility: StringName) -> LotMenu:
	var menu := _open_facility(facility, "staff")
	EventBus.tip_moment.emit("booth_help_wanted")
	return menu


func _open_facility(facility: StringName, active := "") -> LotMenu:
	match facility:
		&"accounts_payable":
			return _facility_menu(facility, "ACCOUNTS PAYABLE", ACCOUNTS_COLOR, [
				{"id": "class", "label": "Classes", "rows": _unlock_rows.bind(&"class")},
				{"id": "race", "label": "Species", "rows": _unlock_rows.bind(&"race")},
				{"id": "org", "label": "Shows", "rows": _unlock_rows.bind(&"org")},
				{"id": "perk", "label": "Perks", "rows": _unlock_rows.bind(&"perk")}], active)
		&"merch_store":
			return _facility_menu(facility, "MERCH STORE", MERCH_COLOR, [{"id": "stock", "label": "Stock", "rows": _merch_rows}], active)
		&"craft_services":
			return _facility_menu(facility, "CRAFT SERVICES", CRAFT_COLOR, [{"id": "stock", "label": "Stock", "rows": _loadout_rows.bind(facility)}], active)
		&"tavern":
			# Talk first (playtest 2026-12-16: talking belongs at the top of a menu with a person behind it).
			return _facility_menu(facility, "THE TAVERN", TAVERN_COLOR, [{"id": "talk", "label": "Talk", "rows": _tavern_talk_rows},
				{"id": "menu", "label": "Menu", "rows": _tavern_menu_rows}], active)
	return null


# --- Studio Tour ------------------------------------------------------------------------------------

func _open_tour(_pc: PlayerCharacter) -> LotMenu:
	return _menu("studio_tour", "STUDIO TOUR", "The System AI: \"Welcome to orientation. It's mandatory, unpaid and, like you, brief.\"", TOUR_COLOR, Callable(),
		[{"id": "who", "label": "Who's who", "rows": _directory_rows}, {"id": "how", "label": "How it works", "rows": _tour_rows}])


## Every vendor: what they're for, whether they're open, and Enter to be walked there by the arrow.
func _directory_rows() -> Array:
	var p := Profile.active
	var rows: Array = []
	var ids := LotGuide.DIRECTORY.duplicate()
	if p.campaign_found:
		ids.append(&"vat")
	for id in ids:
		var v := LotGuide.vendor(id)
		var state := LotGuide.state(p, id)
		var n := LotGuide.affordable(p, id)
		var tag := str(state.text)
		var ink: Color = {&"open": Term.GREEN, &"hire": Term.AMBER, &"done": Term.MID}.get(state.kind, Term.DIM)
		var gives := ""
		if n > 0:
			gives = "You can afford %d thing%s here." % [n, "" if n == 1 else "s"]
		elif state.kind == &"hire":
			gives = "A retiree is free to work here."
		rows.append({"text": str(v.name), "icon": v.icon, "tag": tag, "tag_color": ink, "color": _vendor_color(id),
			"kicker": "%s\n%s" % [v.purpose, v.district], "gives": gives, "detail": str(v.about), "verb": "Show me the way",
			"action": func() -> String:
				_waypoint = id
				return "Follow the arrow to the %s." % str(v.name).trim_prefix("The ")})
	return rows


func _vendor_color(id: StringName) -> Color:
	return {&"stage_door": STAGE_COLOR, &"accounts_payable": ACCOUNTS_COLOR, &"wall_of_fame": FAME_COLOR, &"merch_store": MERCH_COLOR,
		&"craft_services": CRAFT_COLOR, &"tavern": TAVERN_COLOR, &"prop_master": PROP_COLOR, &"network_door": NETWORK_COLOR,
		&"vat": VAT_COLOR}.get(id, TOUR_COLOR)


## How the meta works, in the order a career meets it, each with where you stand on it.
func _tour_rows() -> Array:
	var p := Profile.active
	var classes := p.available_classes().map(func(k: ClassDefinition) -> String: return k.display_name)
	var casting := GameContent.org(&"velocorp").casting_call_floor
	return [
		{"text": "1. Film a season", "icon": &"stage", "color": STAGE_COLOR, "kicker": "Stage Door",
			"gives": "Filmed so far: %d." % p.seasons,
			"detail": "A season is one run: floors down to a boss, against the strike timer. Each show has its own rules, sets and pay rate."},
		{"text": "2. Pick a class", "icon": &"unlocks", "color": Color(1.0, 0.75, 0.5), "kicker": "The Casting Call, floor %d" % casting,
			"gives": "On your books: %s." % ", ".join(classes),
			"detail": "Every contestant starts without a class and signs up for one during the season. More classes are sold at Accounts Payable."},
		{"text": "3. Get paid", "icon": &"residuals", "color": Term.AMBER, "kicker": "After every season, win or lose",
			"gives": "You hold R%d." % p.residuals,
			"detail": "Residuals pay for floors, kills, achievements, levels and wins, times the show's pay rate. Every vendor on the Lot takes them."},
		{"text": "4. Earn Fame", "icon": &"fame", "color": FAME_COLOR, "kicker": "Wall of Fame",
			"gives": "You are %s (%d)." % [p.fame_title(), p.fame()],
			"detail": "Fame isn't spent, just had. Best floors, wins, retirements and achievements add up to a title, and some unlocks ask for it."},
		{"text": "5. Retire a winner", "icon": &"retiree", "color": Color(1.0, 0.9, 0.6), "kicker": "The summary screen, after a win",
			"gives": "Retired so far: %d." % p.retirees.size(),
			"detail": "They move onto the Lot, look for work, and open their class's Guild Hall in the dungeon: a safe room where gold buys skill ranks."},
		{"text": "6. Staff the Lot", "icon": &"staff", "color": HELP_COLOR, "kicker": "The Staff page of any store",
			"gives": "Looking for work: %d." % p.looking_for_work().size(),
			"detail": "Stores run on retirees. Hiring one opens the store for good, and staff stars add up to its tier (up to %d): a higher tier sells more. A retiree keeps the job for life, so choose." % MetaRules.MAX_TIER},
		{"text": "7. The Network Door", "icon": &"network", "color": NETWORK_COLOR, "kicker": "Far end of the Backlot",
			"gives": str(LotGuide.state(p, &"network_door").text) + ".",
			"detail": "Nobody knows what's behind it, which is the most honest thing about this studio."},
		{"text": "Getting around", "icon": &"tour", "color": TOUR_COLOR, "kicker": "[%s] opens the map" % Keybinds.short_label(&"map"),
			"detail": "You arrive on the Plaza. A lit lane on the floor runs to every building, and each corridor has a signpost. The yellow arrow marks your next step, or whoever you picked in Who's Who."},
	]


# --- Stage Door -------------------------------------------------------------------------------------

func _open_stage(_pc: PlayerCharacter) -> LotMenu:
	return _menu("stage_door", "STAGE DOOR", "The System AI: \"Pick a show. Pick a body. Pick a season. Sign here, here and, regrettably, here.\"", STAGE_COLOR, Callable(),
		[{"id": "book", "label": "Book a season", "rows": _stage_rows},
			{"id": "kit", "label": func() -> String: return "Starting kit (%d)" % _kit().size(), "rows": _kit_rows}])


## A stand-in Profile record, so a card can show what the choice looks like: {"member": {"retiree": ...}}.
static func _model(race: StringName, klass: StringName = &"", body: StringName = &"male") -> Dictionary:
	var def := GameContent.get_class_def(klass) if klass != &"" else null
	return {"member": {"retiree": {"race": String(race), "class": String(klass), "body_type": String(body),
		"wear": {"weapon": String(def.starting_weapon)} if def and def.starting_weapon != &"" else {}}}}


func _stage_rows() -> Array:
	var p := Profile.active
	var rows: Array = []
	if RunState.has_save():
		var saved := RunState.load_from()
		if saved:
			var saved_org := GameContent.org(saved.org_id)
			rows.append({"text": "Resume: %s, floor %d of %d" % [saved_org.display_name, saved.depth, saved.season_floors],
				"title": "Resume your season", "kicker": saved_org.display_name, "icon": &"play", "primary": true, "verb": "Resume",
				"gives": "Floor %d of %d." % [saved.depth, saved.season_floors],
				"detail": "Your saved season, exactly where you left it.", "color": Color(0.6, 1.0, 0.7),
				"action": func() -> String: return _resume(saved)})
	var org := GameContent.org(RunState.chosen_org)
	if not p.is_available(&"org", org.id):
		RunState.chosen_org = p.available_orgs()[0]
		org = GameContent.org(RunState.chosen_org)
	var race := GameContent.race(RunState.chosen_race)
	if race == null or not p.is_available(&"race", race.id):
		RunState.chosen_race = p.available_races()[0]
		race = GameContent.race(RunState.chosen_race)
	RunState.chosen_body = ContestantLook.body_or_default(RunState.chosen_body)
	var body := StringName(RunState.chosen_body)
	var orgs := p.available_orgs()
	var races := p.available_races()
	rows.append({"text": "Show:  < %s >" % org.display_name, "name": "Show", "value": org.display_name, "icon": &"show", "color": org.accent,
		"kicker": "%s, run by %s" % [org.genre, org.showrunner_name], "gives": "\"%s\"" % org.tagline,
		"detail": TitleScreen.org_summary(org),
		"step": func(dir: int) -> String: return _step_org(orgs, dir)})
	rows.append({"text": "Species:  < %s >" % race.display_name, "name": "Species", "value": race.display_name, "icon": &"species",
		"color": Color(0.55, 0.9, 1.0), "art": _model(race.id, &"", body), "gives": race.passive_text,
		"kicker": "MIG %d  AGI %d  INT %d\nVIT %d  CHA %d" % [race.might, race.agility, race.intellect, race.vitality, race.charisma],
		"detail": race.description,
		"step": func(dir: int) -> String: return _step_race(races, dir)})
	rows.append({"text": "Body:  < %s >" % ContestantLook.BODY_LABELS[RunState.chosen_body], "name": "Body",
		"value": ContestantLook.BODY_LABELS[RunState.chosen_body], "icon": &"body", "color": Color(0.55, 0.9, 1.0), "art": _model(race.id, &"", body),
		"detail": "How your contestant is drawn. Looks only; all gear fits either.",
		"step": func(dir: int) -> String: return _step_body(dir)})
	var org_id := org.id
	var pick := TitleScreen.chosen_airing(org_id)
	var book := StoryBook.load_for(org_id, pick[0], pick[1])
	var airing := "Season %d" % pick[0] + (": %s" % book.title if not book.is_empty() else "")
	rows.append({"text": "Season:  < %d%s >" % [pick[0], ": " + book.title if not book.is_empty() else ""], "name": "Season",
		"value": "%d%s" % [pick[0], ": " + book.title if not book.is_empty() else ""], "title": airing, "icon": &"season", "color": Color(1.0, 0.7, 0.45),
		"detail": TitleScreen.airing_detail(org_id),
		"step": func(dir: int) -> String: return _step_season(org_id, dir)})
	var rerun := "Rerun %d" % pick[1] if pick[1] > 0 else "First airing"
	rows.append({"text": "Rerun:  < %s >" % rerun, "name": "Rerun", "value": rerun, "icon": &"rerun", "color": Color(1.0, 0.7, 0.45),
		"detail": TitleScreen.airing_detail(org_id),
		"step": func(dir: int) -> String: return _step_rerun(org_id, dir)})
	var replacing := RunState.has_save()
	var kit := PackedStringArray(_kit().map(func(k: Dictionary) -> String: return str(k.text)))
	rows.append({"text": "Start the season" if _confirm != "start" else "Start the season: sure? (replaces your save)",
		"title": "On air", "kicker": "%s\n%s, %s" % [org.display_name, airing, rerun.to_lower()],
		"color": STAGE_COLOR, "icon": &"play", "primary": true, "verb": "Start the season", "art": _model(race.id, &"", body),
		"gives": "%d floors as a %s." % [TitleScreen.airing_floors(org), race.display_name],
		"detail": "Starting kit: %s.\n\nClasses you can sign for at the Casting Call: %s." % [
			", ".join(kit) if not kit.is_empty() else "your species' weapon and nothing else",
			", ".join(PackedStringArray(p.available_classes().map(func(c: ClassDefinition) -> String: return c.display_name)))],
		"action": func() -> String:
			if replacing and _confirm != "start":
				_confirm = "start"
				return "Press again to replace your saved season."
			_start()
			return ""})
	return rows


func _step_org(orgs: Array, dir: int) -> String:
	RunState.chosen_org = orgs[wrapi(orgs.find(RunState.chosen_org) + dir, 0, orgs.size())]
	RunState.chosen_season = -1
	RunState.chosen_rerun = -1
	return "" if orgs.size() > 1 else "Only one show is taking your calls. Accounts Payable sells introductions."


func _step_season(org_id: StringName, dir: int) -> String:
	if Profile.active.story_season(org_id) < 2:
		return "One season on the books. Win it and the next one opens, once the writers deliver it."
	TitleScreen.step_season(org_id, dir)
	return ""


func _step_rerun(org_id: StringName, dir: int) -> String:
	if Profile.active.rerun_cap(org_id, TitleScreen.chosen_airing(org_id)[0]) < 1:
		return "Nothing to rerun yet. Win this season and its reruns open, one per win."
	TitleScreen.step_rerun(org_id, dir)
	return ""


func _step_body(dir: int) -> String:
	var bodies := ContestantLook.BODY_TYPES
	RunState.chosen_body = bodies[wrapi(bodies.find(RunState.chosen_body) + dir, 0, bodies.size())]
	return ""


func _step_race(races: Array, dir: int) -> String:
	RunState.chosen_race = races[wrapi(races.find(RunState.chosen_race) + dir, 0, races.size())]
	return "" if races.size() > 1 else "Only humans on the books. Accounts Payable can fix that, for a fee."


## What the profile adds to a fresh contestant: one row each, with where it came from.
func _kit() -> Array:
	var p := Profile.active
	var rows: Array = []
	for attr: String in p.training:
		if int(p.training[attr]) > 0:
			rows.append({"text": "+%d %s" % [int(p.training[attr]), attr.capitalize()], "icon": &"perk", "tag": "Every season"})
	if p.starting_skill != "":
		rows.append({"text": GameContent.skill(StringName(p.starting_skill)).display_name, "icon": &"perk", "tag": "Every season"})
	for perk: Array in [[&"signing_bonus", "$%d signing bonus" % MetaRules.SIGNING_BONUS_GOLD], [&"union_rep", "A union Bailout"],
			[&"writers_room", "A level-up reroll and banish"]]:
		if p.has_perk(perk[0]):
			rows.append({"text": perk[1], "icon": &"perk", "tag": "Every season", "kicker": "A perk from Accounts Payable"})
	if not p.preorder.is_empty():
		var item := Item.from_dict(p.preorder)
		rows.append({"text": item.name, "icon": item, "color": item.color(), "tag": "Next season", "kicker": "Pre-ordered at the Merch Store",
			"gives": "\n".join(item.describe_lines())})
	for id: String in p.loadout:
		var entry: Dictionary = MetaRules.LOADOUT[StringName(id)]
		rows.append({"text": "%dx %s" % [int(p.loadout[id]), entry.name], "icon": _stock_icon(StringName(id)), "tag": "Next season",
			"kicker": "From %s" % MetaRules.facility_name(StringName(entry.facility))})
	if p.tavern_order != "":
		var dish: Dictionary = MetaRules.TAVERN_MENU[StringName(p.tavern_order)]
		rows.append({"text": str(dish.name), "icon": _dish_icon(StringName(p.tavern_order)), "tag": "Next season", "kicker": "On order at the Tavern",
			"gives": MetaRules.tavern_effect(StringName(p.tavern_order)), "detail": str(dish.text)})
	return rows


func _kit_rows() -> Array:
	var rows := _kit()
	if rows.is_empty():
		rows.append({"text": "Nothing but your species' weapon", "icon": &"kit",
			"detail": "Vendors pack things into your next season. Craft Services sells potions, the Merch Store sells gear, the Tavern sells one season-long buff, and Accounts Payable's perks come every time."})
	return rows


func _start() -> void:
	TitleScreen.begin_season()
	pending = false
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()


func _resume(saved: RunState) -> String:
	TitleScreen.resume_season(saved)
	pending = false
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()
	return ""


# --- Accounts Payable -------------------------------------------------------------------------------

## Staffed, a retiree serves you (tier = their stars); unstaffed, the temp kiosk sells the basics.
func _open_accounts(_pc: PlayerCharacter) -> LotMenu:
	return _open_facility(&"accounts_payable")


## One page of the catalogue (UnlockDefinition.kind): cheapest shelf first, owned ones last.
func _unlock_rows(kind: StringName) -> Array:
	var p := Profile.active
	var rows: Array = []
	var owned: Array = []
	for def: UnlockDefinition in GameContent.unlock_list():
		if def.kind != kind:
			continue
		var bought := p.is_bought(def)
		var short := p.residuals < def.cost
		var row := {"text": def.display_name, "name": LotGuide.short_name(def), "detail": def.description, "price": def.cost, "short": short,
			"icon": {&"race": &"species", &"org": &"show", &"perk": &"perk"}.get(kind, &"unlocks"),
			"kicker": {&"class": "Class: sign for it at the Casting Call", &"race": "Species: pick it at the Stage Door",
				&"org": "Show: pick it at the Stage Door"}.get(kind, "Perk: yours every season"),
			"blocker": p.unlock_blocker(def), "verb": "Unlock for good",
			"action": func() -> String:
				return "Signed: %s. A copy of the contract has been lost for you." % def.display_name if p.buy_unlock(def) else "No."}
		match kind:
			&"class":
				var klass := GameContent.get_class_def(def.target)
				if klass:
					row.icon = {"class": def.target}
					row.color = klass.accent
					row.gives = klass.role_text
				row.art = _model(&"human", def.target)
			&"race":
				row.art = _model(def.target)
				row.gives = GameContent.race(def.target).passive_text
			&"org":
				var org := GameContent.org(def.target)
				row.color = org.accent
				row.gives = "%s. Pays x%.2f Residuals." % [org.genre, org.residuals_mult]
		if bought:
			row.merge({"tag": "OWNED", "tag_color": Term.GREEN, "done": true, "price": 0}, true)
			owned.append(row)
			continue
		var needs: Array = []
		if def.is_earned():
			needs.append([MetaRules.challenge_text(def.challenge), p.challenge_met(def.challenge)])
			row.merge({"tag": "EARN IT", "tag_color": Term.AMBER, "price": 0}, true)
		else:
			if def.fame > 0:
				needs.append(["%d Fame (you have %d)" % [def.fame, p.fame()], p.fame() >= def.fame])
			if def.staff_tier > 0:
				needs.append(["Accounts Payable at tier %d (now %d)" % [def.staff_tier, p.facility_tier(&"accounts_payable")],
					p.facility_tier(&"accounts_payable") >= def.staff_tier])
			if short:
				needs.append(["R%d (you have R%d)" % [def.cost, p.residuals], false])
		row.needs = needs
		rows.append(row)
	rows.append_array(owned)
	if p.grandfathered and kind == &"race":
		rows.append({"text": "Revoke grandfathered contracts" if _confirm != "revoke" else "Revoke: sure? Species and shows lock again",
			"color": Color(1.0, 0.6, 0.4), "icon": &"lock", "verb": "Revoke",
			"detail": "You played before The Lot opened, so every species and show was signed over for free. Revoke that to earn them with Residuals instead. Perks you bought stay.",
			"action": func() -> String:
				if _confirm != "revoke":
					_confirm = "revoke"
					return "Press again to give it all back. Legal is thrilled."
				p.grandfathered = false
				_confirm = ""
				return "Contracts revoked. You now own exactly what you paid for."})
	return rows


# --- Wall of Fame -----------------------------------------------------------------------------------

func _open_fame(_pc: PlayerCharacter) -> LotMenu:
	return _menu("wall_of_fame", "WALL OF FAME", "The System AI: \"Fame: best floors, wins, retirements and achievements, weighed by a committee of one.\"",
		FAME_COLOR, Callable(), [{"id": "record", "label": "Your record", "rows": _fame_rows},
			{"id": "retirees", "label": "Retirees (%d)" % Profile.active.retirees.size(), "rows": _retiree_rows}])


func _fame_rows() -> Array:
	var p := Profile.active
	var next := MetaRules.next_title_at(p.fame())
	var ladder: Array = []
	for entry: Array in MetaRules.FAME_TITLES:
		ladder.append(["%s (%d)" % [entry[1], int(entry[0])], p.fame() >= int(entry[0])])
	var rows: Array = [{"text": p.fame_title(), "icon": &"fame", "color": FAME_COLOR, "tag": "%d / %d" % [p.fame(), next] if next > 0 else str(p.fame()),
		"kicker": "Fame %d" % p.fame(), "gives": "Next title at %d Fame." % next if next > 0 else "There are no higher titles. We checked. We're annoyed.",
		"needs": ladder},
		{"text": "Residuals earned", "icon": &"residuals", "tag": "R%d" % p.residuals_total, "tag_color": Term.AMBER,
			"kicker": "All time", "detail": "Seasons filmed: %d." % p.seasons}]
	for org: OrgDefinition in GameContent.org_list():
		var s := p.series_stats(org.id)
		rows.append({"text": org.display_name, "icon": &"show", "color": org.accent,
			"tag": "%d won" % int(s.victories) if int(s.played) > 0 else "Not played", "tag_color": Term.GREEN if int(s.victories) > 0 else Term.MID,
			"kicker": org.genre, "gives": "%d played, %d won, best floor %d." % [int(s.played), int(s.victories), int(s.best_floor)],
			"detail": "Pays x%.2f Residuals.%s" % [org.residuals_mult,
				" Winning earns the %s." % org.victory_key_name if org.victory_key_name != "" else ""]})
	return rows


func _retiree_rows() -> Array:
	var p := Profile.active
	var rows: Array = []
	for r in p.retirees:
		var item: Dictionary = r.get("item", {})
		rows.append({"text": str(r.get("name", "?")), "icon": &"retiree", "color": Color(1.0, 0.9, 0.6), "art": {"member": {"retiree": r}},
			"tag": _stars(r), "tag_color": Term.AMBER,
			"kicker": "%s %s" % [GameContent.race(StringName(str(r.get("race", "human")))).display_name, _class_name(r)],
			"gives": _job_text(r) + ".",
			"detail": "Retired after a level %d win on %s.%s" % [int(r.get("level", 1)), GameContent.org(StringName(str(r.get("org", "")))).display_name,
				"\nSignature item: %s." % item.get("name", "") if not item.is_empty() else ""]})
	if rows.is_empty():
		rows.append({"text": "No retirees yet", "icon": &"retiree", "color": Color(0.6, 0.6, 0.68),
			"detail": "Win a season and choose Retire on the summary screen: your contestant moves onto the deck, opens their class's Guild Hall in the dungeon and can be hired to run a store here."})
	return rows


func _stars(r: Dictionary) -> String:
	var n := int(r.get("stars", 1))
	return "%d star%s" % [n, "" if n == 1 else "s"]


# --- Merch Store and Craft Services -----------------------------------------------------------------

func _open_merch(_pc: PlayerCharacter) -> LotMenu:
	return _open_facility(&"merch_store")


func _open_craft(_pc: PlayerCharacter) -> LotMenu:
	return _open_facility(&"craft_services")


func _merch_rows() -> Array:
	var p := Profile.active
	var tier := p.facility_tier(&"merch_store")
	var rows: Array = [{"header": "SIGNATURE GEAR: ORDER ONE FOR NEXT SEASON", "color": MERCH_COLOR}]
	if not p.preorder.is_empty():
		var ordered := Item.from_dict(p.preorder)
		rows.append({"text": "On order: %s" % ordered.name, "name": ordered.name, "icon": ordered, "color": ordered.color(), "tag": "ON ORDER", "tag_color": Term.GREEN,
			"gives": "\n".join(ordered.describe_lines()), "detail": "Player 1 gets it at the start of the next season."})
	var any := false
	for i in p.retirees.size():
		var r: Dictionary = p.retirees[i]
		if (r.get("item", {}) as Dictionary).is_empty():
			continue
		any = true
		var item := MetaRules.replica(Item.from_dict(r.item), maxi(tier, 1))
		var cost := MetaRules.replica_cost(item.rarity)
		rows.append({"text": item.name, "icon": item, "color": item.color(), "price": cost, "short": p.residuals < cost,
			"kicker": "%s copy of %s's best item" % [item.rarity_name(), r.get("name", "?")], "gives": "\n".join(item.describe_lines()),
			"detail": "Player 1 starts the next season with it. Copies are capped at %s until the store has more staff stars." % Item.RARITY_NAMES[MetaRules.replica_rarity_cap(maxi(tier, 1))] \
				if tier < MetaRules.MAX_TIER else "Player 1 starts the next season with it.",
			"blocker": p.preorder_blocker(i), "verb": "Order it",
			"action": func() -> String:
				return "Pre-ordered. Ships in one season, or never, depending." if p.buy_preorder(i) else "No."})
	if not any:
		rows.append({"text": "Nothing to copy yet", "icon": &"retiree", "detail": "The store copies your retirees' best items. Retire a winner who was wearing something good."})
	rows.append({"header": "SUPPLIES FOR NEXT SEASON", "color": MERCH_COLOR})
	rows.append_array(_loadout_rows(&"merch_store"))
	return rows


## A facility's starting-kit stock (MetaRules.LOADOUT entries it sells).
func _loadout_rows(facility: StringName) -> Array:
	var p := Profile.active
	var rows: Array = []
	for id: StringName in MetaRules.LOADOUT:
		var entry: Dictionary = MetaRules.LOADOUT[id]
		if StringName(entry.get("facility", &"")) != facility:
			continue
		var held := int(p.loadout.get(String(id), 0))
		var needs: Array = []
		if int(entry.tier) > 1:
			needs.append(["%s at tier %d (now %d)" % [MetaRules.facility_name(facility), int(entry.tier), p.facility_tier(facility)],
				p.facility_tier(facility) >= int(entry.tier)])
		rows.append({"text": str(entry.name), "name": "%s  %d/%d" % [entry.name, held, int(entry.max)], "title": str(entry.name),
			"icon": _stock_icon(id), "price": int(entry.cost), "short": p.residuals < int(entry.cost), "needs": needs,
			"kicker": "Packed: %d of %d" % [held, int(entry.max)],
			"gives": {&"potion": "Restores health when you drink it.", &"mana_potion": "Restores mana when you drink it.",
				&"flaming_arrows": "Bow ammo that sets targets on fire."}.get(id, ""),
			"detail": "Player 1 starts the next season with it. Gone after that one.",
			"blocker": p.loadout_blocker(id), "verb": "Pack one",
			"action": func() -> String:
				return "Packed for your next season." if p.buy_loadout(id) else "No."})
	return rows


static func _stock_icon(id: StringName) -> StringName:
	return {&"potion": &"potion", &"mana_potion": &"mana_potion", &"flaming_arrows": &"arrows"}.get(id, &"kit")


# --- Tavern -----------------------------------------------------------------------------------------

func _open_tavern(_pc: PlayerCharacter) -> LotMenu:
	return _open_facility(&"tavern")


## The barman's back-room talks, rumours and gossip.
func _tavern_talk_rows() -> Array:
	var p := Profile.active
	var rows: Array = []
	var quiet := "" if p.facility_tier(&"tavern") > 0 else "Nobody behind the bar. Hire someone on the Staff page."
	if p.vat_talks < Profile.VAT_TALKS:
		var handing := p.vat_talks >= 1
		rows.append({"text": "Hand over the %s" % VaskParts.title(p.vat_talks - 1) if handing else "Ask about the STAFF ONLY door", "color": VAT_COLOR,
			"icon": &"vat", "verb": "Hand it over" if handing else "Ask",
			"detail": (VaskParts.ALL[p.vat_talks - 1].text + "\nFor Dr. Vask's machine, behind the STAFF ONLY door (%d of %d parts found)." % [p.vat_parts, VaskParts.count()]) if handing \
				else "The barman hears things on the night shift. Something behind the back wall hums.",
			"blocker": p.vat_talk_blocker(),
			"action": func() -> String:
				barman_talk.call_deferred()
				return ""})
	rows.append({"text": "This season's rumours", "color": Color(0.6, 0.75, 1.0), "icon": &"season", "verb": "Listen", "blocker": quiet,
		"detail": "What the bar says about the show you'll be playing next.",
		"action": func() -> String:
			rumour_talk.call_deferred()
			return ""})
	var idle := p.looking_for_work()
	var regulars := PackedStringArray()
	for n in idle.size():
		var r: Dictionary = p.retirees[idle[n]]
		regulars.append("%s: \"%s\"" % [r.get("name", "?"), MetaRules.bark(&"", p.seasons + n)])
	rows.append({"text": "Retirees' gossip", "color": Color(1.0, 0.9, 0.6), "icon": &"talk", "verb": "Listen", "blocker": quiet,
		"kicker": "%d looking for work" % idle.size(),
		"detail": "Who is drinking in the lounge, and who found a job.\n" + ("\n".join(regulars) if not regulars.is_empty() \
			else "Nobody looking for work. The barman finds this unsettling."),
		"action": func() -> String:
			gossip_talk.call_deferred()
			return ""})
	return rows


## The dish of the season: one order, eaten by player 1's next contestant.
func _tavern_menu_rows() -> Array:
	var p := Profile.active
	var rows: Array = [{"header": "ONE DISH A SEASON" if p.tavern_order == "" else "ONE DISH A SEASON: YOURS IS ON ORDER", "color": TAVERN_COLOR}]
	for id: StringName in MetaRules.TAVERN_MENU:
		var dish: Dictionary = MetaRules.TAVERN_MENU[id]
		var ordered := p.tavern_order == String(id)
		var needs: Array = []
		if int(dish.tier) > 1:
			needs.append(["Tavern at tier %d (now %d)" % [int(dish.tier), p.facility_tier(&"tavern")], p.facility_tier(&"tavern") >= int(dish.tier)])
		var row := {"text": str(dish.name), "icon": _dish_icon(id), "price": int(dish.cost), "short": p.residuals < int(dish.cost), "needs": needs,
			"kicker": "Lasts player 1's whole next season", "gives": MetaRules.tavern_effect(id), "detail": str(dish.text),
			"blocker": p.tavern_blocker(id), "verb": "Order it",
			"action": func() -> String:
				return "Ordered. It will be waiting, congealing, at the start of your next season." if p.buy_tavern(id) else "No."}
		if ordered:
			row.merge({"tag": "ON ORDER", "tag_color": Term.GREEN, "done": true, "price": 0}, true)
		rows.append(row)
	return rows


static func _dish_icon(id: StringName) -> StringName:
	return {&"house_red": &"drink", &"bottomless_coffee": &"coffee", &"hair_of_the_dog": &"potion", &"the_regular": &"tavern"}.get(id, &"dish")


# --- Staff pages ------------------------------------------------------------------------------------

## Who works at a facility, who could, and what each tier sells. Hires are for life, so hiring asks twice.
func _staff_rows(facility: StringName) -> Array:
	var p := Profile.active
	var fname := MetaRules.facility_name(facility)
	var tier := p.facility_tier(facility)
	var staff := p.retirees_at(facility)
	var opens: Array = []
	var lines := LotGuide.tier_lines(facility)
	for i in lines.size():
		opens.append(["Tier %d: %s" % [i + 1, lines[i]], tier > i])
	var rows: Array = [{"text": "%s: tier %d of %d" % [fname, tier, MetaRules.MAX_TIER], "name": "What each tier sells", "title": "%s tiers" % fname, "icon": LotGuide.icon(facility),
		"color": HELP_COLOR, "tag": "TIER %d" % tier if tier > 0 else ("TEMP DESK" if MetaRules.TEMP_DESK.has(facility) else "CLOSED"),
		"tag_color": Term.GREEN if tier > 0 else Term.AMBER, "kicker": "Tier = staff stars, up to %d" % MetaRules.MAX_TIER, "needs": opens}]
	rows.append({"header": "STAFF  %d OF %d" % [staff.size(), MetaRules.MAX_STAFF], "color": HELP_COLOR})
	for r in staff:
		rows.append({"text": "Staff: %s" % r.get("name", "?"), "name": str(r.get("name", "?")), "icon": &"retiree", "art": {"member": {"retiree": r}},
			"tag": "WORKS HERE", "tag_color": Term.GREEN, "kicker": "%s, %s" % [_class_name(r), _stars(r)],
			"detail": "Once hired, a retiree keeps the job for good. %s" % _retired_from(r)})
	if staff.is_empty():
		rows.append({"text": "Nobody works here yet", "icon": &"lock", "color": Color(0.6, 0.6, 0.68),
			"detail": "%s Hire a retiree to open it for good." % MetaRules.FACILITIES[facility].blurb if not MetaRules.TEMP_DESK.has(facility) else str(MetaRules.FACILITIES[facility].blurb)})
	rows.append({"header": "LOOKING FOR WORK", "color": HELP_COLOR})
	for i in p.looking_for_work():
		var r: Dictionary = p.retirees[i]
		var asking := _confirm == "hire:%d" % i
		var after := mini(MetaRules.MAX_TIER, tier + int(r.get("stars", 1)))
		rows.append({"text": "Hire %s" % r.get("name", "?") if not asking else "Hire %s: sure? It's for life" % r.get("name", "?"),
			"title": str(r.get("name", "?")), "icon": &"staff", "color": Color(0.6, 1.0, 0.7), "art": {"member": {"retiree": r}},
			"tag": _stars(r), "tag_color": Term.AMBER, "kicker": "%s, %s" % [_class_name(r), _stars(r)],
			"gives": "%s goes to tier %d." % [fname, after] if after != tier else "%s stays at tier %d." % [fname, tier],
			"detail": "They'll work here for the rest of their career and can't be moved. %s" % _retired_from(r),
			"blocker": p.hire_blocker(i, facility), "verb": "Hire for life" if asking else "Hire",
			"action": func() -> String:
				if _confirm != "hire:%d" % i:
					_confirm = "hire:%d" % i
					return "Hires are for life. Press again to sign %s up." % r.get("name", "?")
				_confirm = ""
				return "%s is now staffing %s and is walking over. Paperwork filed, enthusiasm not found." % [r.get("name", "?"), fname] if p.hire(i, facility) else "No."})
	if p.looking_for_work().is_empty():
		rows.append({"text": "No applicants", "icon": &"staff", "color": Color(0.6, 0.6, 0.68),
			"detail": "Only retired contestants apply. Win a season and choose Retire on the summary screen."})
	return rows


func _retired_from(r: Dictionary) -> String:
	return "Retired from %s at level %d." % [GameContent.org(StringName(str(r.get("org", "")))).display_name, int(r.get("level", 1))]


func _class_name(r: Dictionary) -> String:
	var klass := GameContent.get_class_def(StringName(str(r.get("class", ""))))
	return klass.display_name if klass else "Contestant"


## Where a retiree works, for the Wall of Fame.
func _job_text(r: Dictionary) -> String:
	var post := StringName(str(r.get("facility", "")))
	return "Now staffing the %s" % MetaRules.facility_name(post) if MetaRules.STAFFED.has(post) else "Looking for work on the deck"


# --- Construction plot ------------------------------------------------------------------------------

func _open_construction(_pc: PlayerCharacter) -> LotMenu:
	return _menu("construction", "CONSTRUCTION PLOT", "The System AI: \"Something is being built here. Slowly. By a union that bills by the decade.\"",
		BUILD_COLOR, _construction_rows)


func _construction_rows() -> Array:
	var p := Profile.active
	var org := GameContent.org(MetaRules.PROP_MASTER_ORG)
	var best := int(p.series_stats(org.id).best_floor)
	return [{"text": "Coming soon: the Prop Master", "icon": &"props", "color": PROP_COLOR, "tag": "FLOOR %d / %d" % [best, MetaRules.PROP_MASTER_FLOOR],
		"kicker": LotGuide.purpose(&"prop_master"), "detail": str(LotGuide.vendor(&"prop_master").about),
		"needs": [["Reach floor %d of a %s season (best: %d)" % [MetaRules.PROP_MASTER_FLOOR, org.display_name, best], best >= MetaRules.PROP_MASTER_FLOOR]]}]


# --- Central thread ---------------------------------------------------------------------------------

func _open_prop_master(_pc: PlayerCharacter) -> LotMenu:
	return _menu("prop_master", "PROP MASTER", "The Prop Master: \"Don't tell the director. This is the only copy of the script. Well. One of nine.\"",
		PROP_COLOR, _prop_rows)


func _prop_rows() -> Array:
	var p := Profile.active
	var key := MetaRules.PROP_MASTER_KEY
	if p.has_key(key):
		return [{"text": MetaRules.PROP_MASTER_KEY_NAME, "icon": &"key", "color": PROP_COLOR, "tag": "OWNED", "tag_color": Term.GREEN,
			"kicker": "Network Door key",
			"detail": "Keep it away from the Network Door until you have the lanyard too. Or do. I'm a prop master, not a cop."}]
	return [{"text": MetaRules.PROP_MASTER_KEY_NAME, "icon": &"key", "color": PROP_COLOR, "price": MetaRules.PROP_MASTER_COST,
		"short": p.residuals < MetaRules.PROP_MASTER_COST, "kicker": "Network Door key", "verb": "Buy",
		"gives": "One of the two keys to the Network Door.", "detail": "The other is the Velocorp Staff Lanyard, for winning a Velocorp season.",
		"blocker": "" if p.residuals >= MetaRules.PROP_MASTER_COST else "Needs R%d." % MetaRules.PROP_MASTER_COST,
		"action": func() -> String:
			if p.spend(MetaRules.PROP_MASTER_COST):
				p.grant_key(key)
				return "Script acquired. Do not read the ending."
			return "No."}]


static func key_name(key: StringName) -> String:
	for org: OrgDefinition in GameContent.org_list():
		if org.victory_key == key:
			return org.victory_key_name
	return MetaRules.PROP_MASTER_KEY_NAME if key == MetaRules.PROP_MASTER_KEY else String(key).capitalize()


static func key_hint(key: StringName) -> String:
	for org: OrgDefinition in GameContent.org_list():
		if org.victory_key == key:
			return "Win a %s season." % org.display_name
	return "Sold by the Gravemark Prop Master, who turns up once a Gravemark season reaches floor %d." % MetaRules.PROP_MASTER_FLOOR


func _open_network(_pc: PlayerCharacter) -> LotMenu:
	return _menu("network_door", "THE NETWORK DOOR", "The System AI: \"Staff only. Staff of every show. You are not staff. But you could collect the badges.\"",
		NETWORK_COLOR, _network_rows)


func _network_rows() -> Array:
	var p := Profile.active
	var rows: Array = [{"header": "THE KEYS", "color": NETWORK_COLOR}]
	var needs: Array = []
	for key in MetaRules.NETWORK_KEYS:
		var held := p.has_key(key)
		needs.append([key_name(key), held])
		rows.append({"text": key_name(key), "icon": &"key" if held else &"lock", "tag": "HELD" if held else "MISSING",
			"tag_color": Term.GREEN if held else Term.AMBER, "color": Color(0.6, 1.0, 0.7) if held else Color(0.6, 0.6, 0.68),
			"kicker": "Network Door key", "detail": "You have it." if held else key_hint(key)})
	rows.append({"header": "THE DOOR", "color": NETWORK_COLOR})
	if p.has_key(MetaRules.NETWORK_OPENED):
		rows.append({"text": "The door is open", "icon": &"network", "color": NETWORK_COLOR,
			"detail": "Behind it: the network's boardroom, a whiteboard of future shows and an empty chair with your name misspelled on it."})
	else:
		rows.append({"text": "Open the Network Door", "icon": &"network", "color": NETWORK_COLOR, "needs": needs, "verb": "Open it",
			"primary": p.network_ready(), "gives": "Pays R%d and %d Fame." % [MetaRules.NETWORK_REWARD, MetaRules.NETWORK_FAME],
			"detail": "What's behind it is not covered by your insurance.",
			"blocker": "" if p.network_ready() else "You need every key.",
			"action": func() -> String:
				return "The door opens. Someone inside says \"oh no\". R%d paid for your discretion." % MetaRules.NETWORK_REWARD if p.open_network() else "No."})
	return rows


# --- Deck life --------------------------------------------------------------------------------------

## Deep space behind the deck: twinkling stars, a nebula and a far planet, drifting a little with the
## camera (a screen-space layer under the world).
class Starfield extends CanvasLayer:
	const VIEW := Vector2(640, 360)
	const PARALLAX := 0.06
	var _stars: Array = []
	var _canvas: Node2D
	var _t := 0.0

	func _ready() -> void:
		layer = -1
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 170:
			_stars.append([Vector2(rng.randf() * VIEW.x, rng.randf() * VIEW.y), rng.randf_range(0.25, 1.0), rng.randf() * TAU,
				Color(0.75, 0.85, 1.0) if rng.randf() < 0.7 else Color(1.0, 0.85, 0.7)])
		_canvas = Node2D.new()
		_canvas.draw.connect(_draw_sky)
		add_child(_canvas)

	func _process(delta: float) -> void:
		_t += delta
		_canvas.queue_redraw()

	func _draw_sky() -> void:
		var cam := get_viewport().get_camera_2d()
		var shift := (cam.get_screen_center_position() if cam else Vector2.ZERO) * -PARALLAX
		_canvas.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.015, 0.02, 0.05))
		var neb := Vector2(fposmod(470.0 + shift.x * 0.5, VIEW.x + 200.0) - 100.0, 90.0 + shift.y * 0.5)
		for k in 5:
			_canvas.draw_circle(neb + Vector2(k * 18 - 36, sin(k * 1.3) * 14), 56.0 - k * 4.0, Color(0.35, 0.15, 0.5, 0.05))
		for star: Array in _stars:
			var p: Vector2 = star[0] + shift * float(star[1])
			p = Vector2(fposmod(p.x, VIEW.x), fposmod(p.y, VIEW.y))
			var a := float(star[1]) * (0.6 + 0.4 * sin(_t * 1.5 + float(star[2])))
			_canvas.draw_rect(Rect2(p.floor(), Vector2.ONE * (2.0 if star[1] > 0.93 else 1.0)), Color(star[3], a))
		var planet := Vector2(fposmod(110.0 + shift.x * 0.3, VIEW.x + 160.0) - 80.0, 290.0 + shift.y * 0.3)
		_canvas.draw_circle(planet, 30.0, Color(0.2, 0.35, 0.55))
		_canvas.draw_circle(planet + Vector2(-7, -7), 25.0, Color(0.3, 0.5, 0.7))
		_canvas.draw_arc(planet, 44.0, -0.35, PI + 0.35, 32, Color(0.75, 0.65, 0.5, 0.5), 2.0)


## The guide: an arrow bobbing over the booth where the next step happens (Profile.next_step_booth).
class Beacon extends Node2D:
	var target: Node2D
	var _t := 0.0

	func _ready() -> void:
		z_index = 7
		z_as_relative = false

	func _process(delta: float) -> void:
		_t += delta
		visible = target != null and is_instance_valid(target)
		if visible:
			position = target.global_position
			queue_redraw()

	func _draw() -> void:
		var kiosk := target as LotKiosk
		var top := LotProp.top_of(kiosk.art) + 22.0 if kiosk else 60.0
		var y := -top + sin(_t * 4.0) * 3.0
		var color := Color(1.0, 0.82, 0.3)
		draw_colored_polygon(PackedVector2Array([Vector2(-6, y - 6), Vector2(6, y - 6), Vector2(0, y + 2)]), Color.BLACK)
		draw_colored_polygon(PackedVector2Array([Vector2(-4.5, y - 5), Vector2(4.5, y - 5), Vector2(0, y)]), color)
		var ring := fmod(_t, 1.2) / 1.2
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 10.0 + ring * 16.0, 0.0, TAU, 28, Color(color, 0.7 * (1.0 - ring)), 1.5)


## Someone minding a stall (the Prop Master): stands there and looks at whoever comes up.
class Clerk extends Node2D:
	var look: ContestantLook
	var _sprite: ActorSprite

	func setup(p_position: Vector2, record: Dictionary) -> Clerk:
		position = p_position
		look = ContestantLook.for_retiree(record, GameContent.item_bases())
		return self

	func _ready() -> void:
		_sprite = ActorSprite.create(&"contestant")
		if _sprite == null:
			return
		_sprite.set_look(look)
		_sprite.scale = Vector2(look.width, look.height)
		_sprite.set_facing(Vector2(0.5, 1.0))
		_sprite.play(&"idle")
		add_child(_sprite)

	func _physics_process(delta: float) -> void:
		if _sprite == null:
			return
		_sprite.advance(delta)
		for player in PlayerRegistry.get_alive_players():
			if player.global_position.distance_to(global_position) < 60.0:
				_sprite.set_facing((player.global_position - global_position).normalized() + Vector2(0, 0.3))

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		FastDraw.disc(self, Vector2.ZERO, 7.0, Color(0, 0, 0, 0.3))
		draw_set_transform(Vector2.ZERO)


## A little crew drone: hovers from spot to spot over the deck (flying: ignores walls and furniture),
## its shadow on the floor, an eye light blinking.
class Drone extends Node2D:
	const SPEED := 22.0
	const HOVER := 18.0
	var _map: ArenaMap
	var _area: Rect2i
	var _rng := RandomNumberGenerator.new()
	var _target := Vector2.ZERO
	var _wait := 0.0
	var _t := 0.0
	var _facing := 1.0

	func setup(p_map: ArenaMap, area: Rect2i, index: int) -> Drone:
		_map = p_map
		_area = area
		_rng.seed = 91 + index * 7
		position = _pick()
		_target = _pick()
		_t = index * 1.1
		return self

	func _pick() -> Vector2:
		var cell := Vector2i(_rng.randi_range(_area.position.x, _area.end.x - 1), _rng.randi_range(_area.position.y, _area.end.y - 1))
		return _map.cell_to_world(cell)

	func _process(delta: float) -> void:
		_t += delta
		if _wait > 0.0:
			_wait -= delta
		else:
			var to := _target - position
			if to.length() <= SPEED * delta:
				position = _target
				_target = _pick()
				_wait = _rng.randf_range(0.5, 2.5)
			else:
				position += to.normalized() * SPEED * delta
				if absf(to.x) > 1.0:
					_facing = signf(to.x)
		queue_redraw()

	func _draw() -> void:
		var bob := sin(_t * 3.0) * 1.5
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 5.0, Color(0, 0, 0, 0.25))
		draw_set_transform(Vector2.ZERO)
		var c := Vector2(0, -HOVER + bob)
		draw_rect(Rect2(c + Vector2(-6, -3), Vector2(12, 6)), Color("1c2230"))
		draw_rect(Rect2(c + Vector2(-5, -3), Vector2(10, 5)), Color("aab4c6"))
		draw_rect(Rect2(c + Vector2(-5, 1), Vector2(10, 1)), Color("6b7588"))
		draw_rect(Rect2(c + Vector2(-8, -5), Vector2(4, 1)), Color(0.8, 0.85, 0.95, 0.7))
		draw_rect(Rect2(c + Vector2(4, -5), Vector2(4, 1)), Color(0.8, 0.85, 0.95, 0.7))
		var eye := Color(0.48, 0.97, 1.0) if fmod(_t, 2.4) > 0.15 else Color(0.2, 0.3, 0.35)
		draw_rect(Rect2(c + Vector2(1 if _facing > 0 else -3, -1), Vector2(2, 2)), eye)
		draw_line(c + Vector2(0, 3), c + Vector2(0, 6), Color("6b7588"), 1.0)


## The Tavern's floor: painted floorboards (art/lot_art.py's tavern_floor.png) on every cell of the room
## and its doorway, a rug in the middle, and pools of warm light by the hearth and the bar.
class TavernFloor extends Node2D:
	const TILES := "res://assets/tiles/tavern_floor.png"
	var map: ArenaMap
	var _cells: Array[Vector2i] = []
	var _texture: Texture2D
	var _t := 0.0

	func setup(p_map: ArenaMap) -> TavernFloor:
		map = p_map
		var room := LotLayout.TAVERN_ROOM
		for x in range(room.position.x, room.end.x):
			for y in range(room.position.y, room.end.y):
				if map.layout.is_walkable(Vector2i(x, y)):
					_cells.append(Vector2i(x, y))
		_cells.append_array(LotLayout.TAVERN_DOOR)
		_texture = load(TILES) as Texture2D
		return self

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _corner(cell: Vector2i, corner: Vector2) -> Vector2:
		return map.cell_to_world(cell) + corner

	func _draw() -> void:
		if _texture:
			for cell in _cells:
				var v := posmod(cell.x * 7 + cell.y * 13, 4)
				draw_texture_rect_region(_texture, Rect2(map.cell_to_world(cell) - Vector2(16, 8), Vector2(32, 16)), Rect2(v * 32, 0, 32, 16))
		# The rug: a gold border, red field and a diamond in the middle.
		var r := LotLayout.TAVERN_RUG
		var top := _corner(r.position, Vector2(0, -8))
		var right := _corner(Vector2i(r.end.x - 1, r.position.y), Vector2(16, 0))
		var bottom := _corner(r.end - Vector2i.ONE, Vector2(0, 8))
		var left := _corner(Vector2i(r.position.x, r.end.y - 1), Vector2(-16, 0))
		var mid := (top + bottom) * 0.5
		var outer := PackedVector2Array([top, right, bottom, left])
		draw_colored_polygon(outer, Color("c9a24a"))
		var inner := PackedVector2Array()
		for p in outer:
			inner.append(mid + (p - mid) * 0.88)
		draw_colored_polygon(inner, Color("8f2f2f"))
		var core := PackedVector2Array()
		for p in outer:
			core.append(mid + (p - mid) * 0.38)
		draw_colored_polygon(core, Color("c9a24a"))
		var heart := PackedVector2Array()
		for p in outer:
			heart.append(mid + (p - mid) * 0.26)
		draw_colored_polygon(heart, Color("5c1d24"))
		# Warm light: the hearth flickers, the bar glows steadily.
		var flicker := 0.85 + 0.15 * sin(_t * 7.3) * sin(_t * 3.1 + 1.0)
		_pool(map.cell_to_world(Vector2i(52, 12)) + Vector2(8, -4), 70.0, Color(1.0, 0.55, 0.2, 0.16 * flicker))
		_pool(map.cell_to_world(LotLayout.TAVERN) + Vector2(0, 8), 80.0, Color(1.0, 0.75, 0.35, 0.10))
		_pool(map.cell_to_world(LotLayout.TAVERN_RUG.get_center()), 90.0, Color(1.0, 0.7, 0.4, 0.06))

	func _pool(at: Vector2, radius: float, color: Color) -> void:
		draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
		for i in 4:
			draw_circle(Vector2.ZERO, radius * (1.0 - i * 0.22), Color(color, color.a * (0.5 + i * 0.25)))
		draw_set_transform(Vector2.ZERO)


## The floor lanes: rows of chevrons from the Plaza to each building, in the district's colour, with a
## pulse running along them toward the buildings (on the floor decal layer, under everything).
class Lanes extends Node2D:
	const STEP := 9.0
	## [from, to, colour] in world space.
	var _lanes: Array = []
	var _t := 0.0

	func add(from: Vector2, to: Vector2, color: Color) -> void:
		_lanes.append([from, to, color])

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		for lane: Array in _lanes:
			var a: Vector2 = lane[0]
			var b: Vector2 = lane[1]
			var color: Color = lane[2]
			var length := a.distance_to(b)
			if length < 1.0:
				continue
			var dir := (b - a) / length
			# Perpendicular on the floor plane: iso floors squash y by half.
			var side := Vector2(-dir.y * 2.0, dir.x * 0.5).normalized()
			var d := 0.0
			while d <= length:
				var p := a + dir * d
				var pulse := maxf(0.0, sin(d * 0.06 - _t * 4.0))
				var c := Color(color, 0.22 + 0.5 * pulse * pulse)
				draw_polyline(PackedVector2Array([p - dir * 2.5 + side * 3.0, p + dir * 1.5, p - dir * 2.5 - side * 3.0]), c, 1.5)
				d += STEP


## A district's signpost at its corridor mouth: a post with a lit board saying the district and what's
## in it. Y-sorted with actors; the board text stays readable above walls (drawn high on the post).
class Signpost extends Node2D:
	var title := ""
	var detail := ""
	var color := Color.WHITE
	## The emblems of the vendors down this way (LotGuide.DISTRICTS).
	var icons: Array[StringName] = []

	func setup(p_position: Vector2, p_title: String, p_detail: String, p_color: Color) -> Signpost:
		position = p_position
		title = p_title
		detail = p_detail
		color = p_color
		return self

	func _ready() -> void:
		add_to_group("lot_signposts")

	func _draw() -> void:
		var font := Term.font()
		var big := Term.size(9)
		var small := Term.MIN_SIZE
		var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
		var dw := font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		var iw := icons.size() * 18.0
		var w := roundf(maxf(tw, dw) + 10.0 + (iw + 3.0 if iw > 0.0 else 0.0))
		var top := -56.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 5.0, Color(0, 0, 0, 0.3))
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(-1.5, top + 24.0, 3.0, -top - 24.0), Color("566072"))
		draw_rect(Rect2(-0.5, top + 24.0, 1.0, -top - 24.0), Color("aab4c6"))
		var board := Rect2(roundf(-w * 0.5), top, w, 26.0)
		draw_rect(board, LotSign.INK)
		draw_rect(board, color, false, 1.0)
		draw_rect(Rect2(board.position, Vector2(w, 2.0)), color)
		for i in icons.size():
			LotIcon.paint(self, Rect2(board.position + Vector2(4.0 + i * 18.0, 6.0), Vector2(16, 16)), icons[i])
		var left := board.position.x + 5.0 + (iw + 3.0 if iw > 0.0 else 0.0)
		draw_string(font, Vector2(left, top + 13.0).round(), title, HORIZONTAL_ALIGNMENT_LEFT, -1, big, color)
		draw_string(font, Vector2(left, top + 22.0).round(), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(0.85, 0.88, 0.95))


## When the guide beacon's building is off screen: an arrow at the screen edge pointing at it, with
## its name, so the next step is always one glance away on the bigger deck.
class Pointer extends Control:
	const MARGIN := 18.0
	const BOTTOM := 76.0
	const TOP := 14.0
	var target: Node2D
	## The purse and next step: the arrow slides along the edge past them.
	var keep_clear: Control
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if target == null or not is_instance_valid(target) or get_tree().paused:
			return
		var view := get_viewport_rect().size
		var at := target.get_global_transform_with_canvas().origin + Vector2(0, -30)
		# The bottom edge stays clear of the minimap in the corner.
		var inner := Rect2(Vector2(MARGIN, TOP), view - Vector2(MARGIN * 2.0, TOP + BOTTOM))
		if inner.has_point(at):
			return
		var center := inner.get_center()
		var dir := (at - center).normalized()
		# Where the ray from the centre leaves the inner rectangle.
		var tx := (inner.size.x * 0.5) / maxf(absf(dir.x), 0.001)
		var ty := (inner.size.y * 0.5) / maxf(absf(dir.y), 0.001)
		var p := center + dir * minf(tx, ty)
		if keep_clear and keep_clear.get_global_rect().grow_individual(0, 0, 70, 22).has_point(p):
			var taken := keep_clear.get_global_rect().end
			p = Vector2(taken.x + 70.0, p.y) if ty < tx else Vector2(p.x, taken.y + 22.0)
		var color := Color(1.0, 0.82, 0.3)
		var bob := dir * sin(_t * 5.0) * 2.0
		var side := Vector2(-dir.y, dir.x)
		var tip := p + dir * 7.0 + bob
		draw_colored_polygon(PackedVector2Array([tip + dir * 1.5, p - dir * 4.0 + side * 7.5 + bob, p - dir * 4.0 - side * 7.5 + bob]), Color.BLACK)
		draw_colored_polygon(PackedVector2Array([tip, p - dir * 3.0 + side * 6.0 + bob, p - dir * 3.0 - side * 6.0 + bob]), color)
		var kiosk := target as LotKiosk
		var text := kiosk.label if kiosk else ""
		if text == "":
			return
		var font := Term.font()
		var size := Term.size(8)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at_text := (p - dir * 16.0 - Vector2(w * 0.5, -3.0)).clamp(Vector2(2, 10), view - Vector2(w + 2.0, 4.0))
		# Against a side edge the name would cover the arrow: it goes under it instead.
		if absf(p.y - at_text.y) < size + 6.0 and p.x > at_text.x - 14.0 and p.x < at_text.x + w + 14.0:
			at_text.y = p.y + size + 12.0
		draw_rect(Rect2(at_text + Vector2(-4, -size * 0.8), Vector2(w + 8.0, size * 1.1)), LotSign.INK)
		draw_string(font, at_text, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## The STAFF ONLY door behind the Tavern while it is locked: a steel shutter across the doorway that
## blocks the way (a booth: Interact has the System AI say why). Freed when the barman hands over the key.
class LockedDoor extends LotKiosk:
	const HEIGHT := 30.0
	## The doorway's floor outline (its two cells, x = 55 at y and y + 1), from the first cell's centre.
	const OUTLINE := [Vector2(0, -8), Vector2(16, 0), Vector2(-16, 16), Vector2(-32, 8)]

	func _ready() -> void:
		super._ready()
		idle_text = ""
		var body := StaticBody2D.new()
		body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		var shape := CollisionPolygon2D.new()
		shape.polygon = PackedVector2Array(OUTLINE)
		body.add_child(shape)
		add_child(body)

	func _draw() -> void:
		# The shutter: a steel slab across the door frame (the doorway's far edge), hazard stripe and a lamp.
		var a: Vector2 = OUTLINE[2]
		var b: Vector2 = OUTLINE[1]
		var up := Vector2(0, -HEIGHT)
		draw_colored_polygon(PackedVector2Array([a, b, b + up, a + up]), Color(0.27, 0.3, 0.36))
		draw_colored_polygon(PackedVector2Array([a + up * 0.15, b + up * 0.15, b + up * 0.25, a + up * 0.25]), Color(0.95, 0.76, 0.3))
		for i in 4:
			var t := (i + 1) / 5.0
			draw_line(a.lerp(b, t) + up * 0.3, a.lerp(b, t) + up * 0.95, Color(0.2, 0.22, 0.27), 1.0)
		draw_rect(Rect2(a.lerp(b, 0.5) + up * 1.05 - Vector2(2, 2), Vector2(4, 3)), Color(1.0, 0.3, 0.35))
