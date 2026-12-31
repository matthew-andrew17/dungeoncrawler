class_name BossMoves
extends RefCounted
## Every boss's ordinary attacks, the ones between its signature routines (EnemyDefinition.boss_moves). Until
## 2026-12-23 all bosses shared five (a round slam, a charge, a circle in front, scattered lobs, a line); now
## each attack belongs to one boss and works its own way. All of it is data, and Boss plays it. Pure logic.
##
## Every move: `text` (bestiary), `sound` (AttackSounds.BOSS_MOVES), `pose` (the sheet's wind-up/attack pair,
## art/enemy_art.py BOSS_POSES), `near`/`far` (how far the target may be to start it), `sight` (needs a clear line), `tell`
## (wind-up, seconds), `two` (what half health changes: these keys replace the move's own), and exactly one of:
##  - `beats`: planted, a MeleePattern list. A beat may also be `on_target` (its shapes sit on the spot the
##    target stood on, not on the boss), leave a `pool` (a sticky patch) and have a `look` (BossFx).
##  - `rush`: it goes somewhere. `speed`, `time` (longest run), `runs`, `gap` (between runs), `turn` (`aim` again or
##    straight `back`), `leap` (over everything, onto the target), `ghost` (passes through without hurting),
##    `past` (stops that far behind the target), `accel` (starts slow, ends fast), `trail` (leaves pools), `shed` (drops things on
##    the way), `daze` (seconds it sees stars after running into a wall). Then `then`: beats where it stops.
##  - `lobs`: `count`, `at` (LOBS), `gap` (between throws), `spread`, `r`, `flight`, `share`, `thing` (ShotArt), `pool`.
##  - `shots`: `count`, `fan` (radians, all told), `gap` (0: all at once, else one by one across the fan), `speed`,
##    `range`, `r`, `share`, `thing` or `style`, `weave`, `bounces`, `returns`.

const LOBS: Array[StringName] = [&"follow", &"scatter", &"march", &"rank", &"cross"]
const MODES: Array[StringName] = [&"beats", &"rush", &"lobs", &"shots"]

const MOVES := {
	# --- The Regional Manager: a desk, a deadline and a plunger ---
	&"desk_slam": {"text": "slams the desk, then the paperwork lands", "sound": &"slam", "pose": &"slam", "near": 0.0, "far": 48.0, "tell": 0.8,
		"beats": [
			{"at": 0.0, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 42.0, "share": 1.0, "look": &"desk"},
			{"at": 0.6, "kind": &"ring", "angles": [0.0], "r0": 46.0, "r": 74.0, "share": 0.6, "look": &"memos"}]},
	&"deadline": {"text": "charges at a deadline and puts the plunger down where it ends", "sound": &"charge", "pose": &"charge", "near": 60.0, "far": 230.0, "sight": true, "tell": 0.75,
		"rush": {"speed": 300.0, "time": 0.55},
		"then": [{"at": 0.3, "kind": &"disc", "angles": [0.0], "out": 22.0, "r": 26.0, "share": 0.7, "re_aim": true, "look": &"desk"}]},
	&"circle_back": {"text": "throws the plunger, reels you in and circles back to you", "sound": &"swing", "pose": &"throw", "near": 50.0, "far": 125.0, "sight": true, "tell": 0.7,
		"beats": [
			{"at": 0.0, "kind": &"lane", "angles": [0.0], "r": 135.0, "half": 7.0, "share": 0.4, "pull": true, "look": &"plunger"},
			{"at": 0.75, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 40.0, "share": 0.9, "look": &"desk"}]},
	# --- The VP of Synergy ---
	&"pivot": {"text": "pivots: three short charges, each at wherever you are by then", "sound": &"charge", "pose": &"charge", "near": 55.0, "far": 210.0, "sight": true, "tell": 0.6,
		"rush": {"speed": 290.0, "time": 0.32, "runs": 3, "gap": 0.42, "turn": &"aim"}, "two": {"rush": {"speed": 320.0, "time": 0.32, "runs": 4, "gap": 0.36, "turn": &"aim"}}},
	&"right_sizing": {"text": "right-sizes the room from the outside in", "sound": &"slam", "pose": &"slam", "near": 0.0, "far": 80.0, "tell": 0.75,
		"beats": [
			{"at": 0.0, "kind": &"ring", "angles": [0.0], "r0": 66.0, "r": 92.0, "share": 0.7, "look": &"chart"},
			{"at": 0.42, "kind": &"ring", "angles": [0.0], "r0": 38.0, "r": 64.0, "share": 0.7, "look": &"chart"},
			{"at": 0.84, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 36.0, "share": 1.0, "look": &"chart"}]},
	&"action_items": {"text": "assigns you action items, one after another, wherever you go", "sound": &"throw", "pose": &"throw", "near": 45.0, "far": 200.0, "sight": true, "tell": 0.5,
		"lobs": {"count": 4, "at": &"follow", "gap": 0.32, "r": 19.0, "flight": 0.7, "share": 0.6, "thing": &"form"},
		"two": {"lobs": {"count": 7, "at": &"follow", "gap": 0.26, "r": 19.0, "flight": 0.7, "share": 0.6, "thing": &"form"}}},
	# --- The Dock Master ---
	&"overweight": {"text": "stamps three times, and weighs more each time", "sound": &"slam", "pose": &"slam", "near": 0.0, "far": 50.0, "tell": 0.65,
		"beats": [
			{"at": 0.0, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 30.0, "share": 0.6, "look": &"stamp_foot"},
			{"at": 0.45, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 46.0, "share": 0.7, "look": &"stamp_foot"},
			{"at": 1.0, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 66.0, "share": 1.0, "look": &"stamp_foot"}]},
	&"scale_arm": {"text": "swings the scale's arm all the way round (under it is the safe place)", "sound": &"swing", "pose": &"sweep", "near": 0.0, "far": 74.0, "tell": 0.7,
		"beats": [
			{"at": 0.0, "kind": &"arc", "angles": [0.0], "r0": 32.0, "r": 84.0, "half": 0.6, "share": 0.9, "look": &"arm"},
			{"at": 0.18, "kind": &"arc", "angles": [1.05], "r0": 32.0, "r": 84.0, "half": 0.6, "share": 0.9, "look": &"arm"},
			{"at": 0.36, "kind": &"arc", "angles": [2.1], "r0": 32.0, "r": 84.0, "half": 0.6, "share": 0.9, "look": &"arm"},
			{"at": 0.54, "kind": &"arc", "angles": [PI], "r0": 32.0, "r": 84.0, "half": 0.6, "share": 0.9, "look": &"arm"},
			{"at": 0.72, "kind": &"arc", "angles": [4.19], "r0": 32.0, "r": 84.0, "half": 0.6, "share": 0.9, "look": &"arm"},
			{"at": 0.9, "kind": &"arc", "angles": [5.24], "r0": 32.0, "r": 84.0, "half": 0.6, "share": 0.9, "look": &"arm"}]},
	&"coming_through": {"text": "comes through, and then comes back through", "sound": &"charge", "pose": &"charge", "near": 60.0, "far": 230.0, "sight": true, "tell": 0.75,
		"rush": {"speed": 310.0, "time": 0.6, "runs": 2, "gap": 0.5, "turn": &"back"}},
	# --- Gordon on the Reach Truck ---
	&"beep": {"text": "drives at you flat out; let him find the wall and he'll need a moment", "sound": &"charge", "pose": &"charge", "near": 50.0, "far": 260.0, "sight": true, "tell": 0.9,
		"rush": {"speed": 340.0, "time": 0.95, "accel": true, "daze": 1.3}},
	&"forks_up": {"text": "puts both forks through where you stand; between them is fine, briefly", "sound": &"swing", "pose": &"slam", "near": 0.0, "far": 105.0, "sight": true, "tell": 0.8,
		"beats": [
			{"at": 0.0, "kind": &"lane", "angles": [0.0], "offs": [-17.0, 17.0], "r": 125.0, "half": 7.0, "share": 0.9, "look": &"forks"},
			{"at": 0.55, "kind": &"lane", "angles": [0.0], "offs": [0.0], "r": 125.0, "half": 9.0, "share": 0.9, "look": &"forks"}]},
	&"flat_packs": {"text": "drops flat-packs in a cross, then on the corners you ran to", "sound": &"throw", "pose": &"throw", "near": 50.0, "far": 210.0, "sight": true, "tell": 0.7,
		"lobs": {"count": 5, "at": &"cross", "gap": 0.0, "spread": 38.0, "r": 18.0, "flight": 0.85, "share": 0.7, "thing": &"parcel", "again": 0.6}},
	# --- Lady Hollowmere ---
	&"show_out": {"text": "sees you out: one sweep of the fan across the whole room, and it blows", "sound": &"swing", "pose": &"sweep", "near": 0.0, "far": 64.0, "tell": 0.75,
		"beats": [{"at": 0.0, "kind": &"wedge", "angles": [0.0], "r": 92.0, "half": 0.95, "share": 0.9, "shove": 2.4, "look": &"gale"}]},
	&"return_to_sender": {"text": "sends your letters across the room, and they come back", "sound": &"throw", "pose": &"throw", "near": 40.0, "far": 200.0, "sight": true, "tell": 0.7,
		"shots": {"count": 5, "fan": 1.3, "speed": 175.0, "range": 165.0, "r": 6.0, "share": 0.55, "thing": &"letter", "returns": true},
		"two": {"shots": {"count": 7, "fan": 1.7, "speed": 185.0, "range": 165.0, "r": 6.0, "share": 0.55, "thing": &"letter", "returns": true}}},
	&"excuse_me": {"text": "glides straight through you and strikes from behind", "sound": &"swing", "pose": &"charge", "near": 45.0, "far": 170.0, "sight": true, "tell": 0.55,
		"rush": {"speed": 330.0, "time": 0.65, "ghost": true, "past": 30.0},
		"then": [{"at": 0.42, "kind": &"wedge", "angles": [0.0], "r": 58.0, "half": 1.1, "share": 1.0, "re_aim": true, "look": &"gale"}]},
	# --- The Ossuary Curator ---
	&"tick_tock": {"text": "ticks on one side of the room and tocks on the other", "sound": &"swing", "pose": &"sweep", "near": 0.0, "far": 60.0, "tell": 0.75,
		"beats": [
			{"at": 0.0, "kind": &"wedge", "angles": [PI * 0.5], "r": 76.0, "half": PI * 0.5 + 0.3, "share": 0.9, "look": &"clock"},
			{"at": 0.6, "kind": &"wedge", "angles": [-PI * 0.5], "r": 76.0, "half": PI * 0.5 + 0.3, "share": 0.9, "look": &"clock"}],
		"two": {"beats": [
			{"at": 0.0, "kind": &"wedge", "angles": [PI * 0.5], "r": 76.0, "half": PI * 0.5 + 0.3, "share": 0.9, "look": &"clock"},
			{"at": 0.55, "kind": &"wedge", "angles": [-PI * 0.5], "r": 76.0, "half": PI * 0.5 + 0.3, "share": 0.9, "look": &"clock"},
			{"at": 1.1, "kind": &"wedge", "angles": [PI * 0.5], "r": 76.0, "half": PI * 0.5 + 0.3, "share": 0.9, "look": &"clock"}]}},
	&"chime": {"text": "strikes the hour in rings; walk in through them", "sound": &"slam", "pose": &"slam", "near": 0.0, "far": 100.0, "tell": 0.7,
		"beats": [
			{"at": 0.0, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 28.0, "share": 0.8, "look": &"chime"},
			{"at": 0.45, "kind": &"ring", "angles": [0.0], "r0": 32.0, "r": 56.0, "share": 0.7, "look": &"chime"},
			{"at": 0.9, "kind": &"ring", "angles": [0.0], "r0": 60.0, "r": 84.0, "share": 0.7, "look": &"chime"},
			{"at": 1.35, "kind": &"ring", "angles": [0.0], "r0": 88.0, "r": 112.0, "share": 0.7, "look": &"chime"}]},
	&"overdue": {"text": "bowls a skull off the walls", "sound": &"throw", "pose": &"throw", "near": 60.0, "far": 240.0, "sight": true, "tell": 0.6,
		"shots": {"count": 1, "fan": 0.0, "speed": 215.0, "range": 620.0, "r": 9.0, "share": 0.8, "thing": &"skull", "bounces": 3},
		"two": {"shots": {"count": 3, "fan": 0.9, "speed": 215.0, "range": 560.0, "r": 9.0, "share": 0.8, "thing": &"skull", "bounces": 2}}},
	# --- The Topiary Dragon ---
	&"tail_lash": {"text": "lashes its tail behind it and then bites in front", "sound": &"swing", "pose": &"sweep", "near": 0.0, "far": 52.0, "tell": 0.65,
		"beats": [
			{"at": 0.0, "kind": &"wedge", "angles": [PI], "r": 82.0, "half": 1.25, "share": 0.8, "look": &"tail"},
			{"at": 0.4, "kind": &"disc", "angles": [0.0], "out": 34.0, "r": 26.0, "share": 1.0, "re_aim": true, "look": &"bite"}]},
	&"thorn_breath": {"text": "breathes thorns, further each time", "sound": &"throw", "pose": &"throw", "near": 30.0, "far": 125.0, "sight": true, "tell": 0.75,
		"beats": [
			{"at": 0.0, "kind": &"wedge", "angles": [0.0], "r": 60.0, "half": 0.5, "share": 0.6, "look": &"breath"},
			{"at": 0.28, "kind": &"wedge", "angles": [0.0], "r": 100.0, "half": 0.42, "share": 0.6, "look": &"breath"},
			{"at": 0.56, "kind": &"wedge", "angles": [0.0], "r": 145.0, "half": 0.34, "share": 0.6, "look": &"breath"}]},
	&"pounce": {"text": "takes off, and lands where you are standing", "sound": &"charge", "pose": &"charge", "near": 60.0, "far": 210.0, "tell": 0.6,
		"rush": {"speed": 0.0, "time": 0.75, "leap": true},
		"then": [{"at": 0.0, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 42.0, "share": 1.0, "shards": 6, "look": &"thicket"}],
		"two": {"rush": {"speed": 0.0, "time": 0.65, "leap": true, "runs": 2, "gap": 0.45, "turn": &"aim"}}},
	# --- The Gravy ---
	&"slaps": {"text": "slaps with one arm, then the other, then both", "sound": &"slam", "pose": &"slam", "near": 0.0, "far": 54.0, "tell": 0.6,
		"beats": [
			{"at": 0.0, "kind": &"disc", "angles": [-0.65], "out": 32.0, "r": 26.0, "share": 0.6, "look": &"splat"},
			{"at": 0.35, "kind": &"disc", "angles": [0.65], "out": 32.0, "r": 26.0, "share": 0.6, "look": &"splat"},
			{"at": 0.9, "kind": &"disc", "angles": [0.0], "out": 40.0, "r": 38.0, "share": 1.0, "re_aim": true, "look": &"splat"}]},
	&"second_helpings": {"text": "serves second helpings; what misses you stays on the floor", "sound": &"throw", "pose": &"throw", "near": 45.0, "far": 200.0, "sight": true, "tell": 0.75,
		"lobs": {"count": 4, "at": &"scatter", "gap": 0.12, "spread": 58.0, "r": 21.0, "flight": 0.9, "share": 0.6, "thing": &"gravy", "pool": 3.5},
		"two": {"lobs": {"count": 6, "at": &"scatter", "gap": 0.1, "spread": 66.0, "r": 21.0, "flight": 0.9, "share": 0.6, "thing": &"gravy", "pool": 4.0}}},
	&"glorp": {"text": "slides across the kitchen and leaves the floor worse for it", "sound": &"charge", "pose": &"charge", "near": 60.0, "far": 220.0, "sight": true, "tell": 0.7,
		"rush": {"speed": 240.0, "time": 0.75, "trail": 3.0}},
	# --- The Great File ---
	&"drawers": {"text": "opens every drawer it has: the front one, the sides, then the back", "sound": &"swing", "pose": &"slam", "near": 0.0, "far": 70.0, "tell": 0.7,
		"beats": [
			{"at": 0.0, "kind": &"lane", "angles": [0.0], "r": 92.0, "half": 14.0, "share": 0.9, "look": &"drawer"},
			{"at": 0.4, "kind": &"lane", "angles": [PI * 0.5, -PI * 0.5], "r": 92.0, "half": 14.0, "share": 0.8, "look": &"drawer"},
			{"at": 0.8, "kind": &"lane", "angles": [PI, PI * 0.25, -PI * 0.25], "r": 92.0, "half": 14.0, "share": 0.8, "look": &"drawer"}]},
	&"enclosed": {"text": "files its way across the floor to you, a stack at a time", "sound": &"throw", "pose": &"throw", "near": 50.0, "far": 210.0, "sight": true, "tell": 0.6,
		"lobs": {"count": 7, "at": &"march", "gap": 0.11, "spread": 27.0, "r": 17.0, "flight": 0.6, "share": 0.7, "thing": &"script"}},
	&"loose_leaves": {"text": "sheds loose leaves in every direction", "sound": &"throw", "pose": &"sweep", "near": 30.0, "far": 170.0, "sight": true, "tell": 0.7,
		"shots": {"count": 12, "fan": TAU, "speed": 105.0, "range": 190.0, "r": 5.0, "share": 0.5, "style": &"page", "weave": 14.0},
		"two": {"shots": {"count": 18, "fan": TAU, "speed": 115.0, "range": 190.0, "r": 5.0, "share": 0.5, "style": &"page", "weave": 14.0}}},
	# --- The Clerk of Records ---
	&"approved": {"text": "walks you down with the Great Stamp, three approvals running", "sound": &"slam", "pose": &"slam", "near": 0.0, "far": 58.0, "tell": 0.7,
		"beats": [
			{"at": 0.0, "kind": &"disc", "angles": [0.0], "out": 34.0, "r": 25.0, "share": 0.7, "pool": 3.0, "look": &"approved"},
			{"at": 0.75, "kind": &"disc", "angles": [0.0], "out": 34.0, "r": 24.0, "share": 0.7, "re_aim": true, "step": 80.0, "pool": 3.0, "look": &"approved"},
			{"at": 1.5, "kind": &"disc", "angles": [0.0], "out": 36.0, "r": 29.0, "share": 1.0, "re_aim": true, "step": 80.0, "pool": 3.0, "look": &"approved"}]},
	&"denied": {"text": "crosses out the spot you are standing on", "sound": &"swing", "pose": &"throw", "near": 50.0, "far": 210.0, "sight": true, "tell": 0.85,
		"beats": [{"at": 0.0, "kind": &"lane", "angles": [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75], "r": 62.0, "half": 9.0, "share": 0.9, "on_target": true, "look": &"denied"}],
		"two": {"beats": [
			{"at": 0.0, "kind": &"lane", "angles": [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75], "r": 62.0, "half": 9.0, "share": 0.8, "on_target": true, "look": &"denied"},
			{"at": 0.7, "kind": &"lane", "angles": [0.0, PI * 0.5, PI, PI * 1.5], "r": 62.0, "half": 9.0, "share": 0.8, "on_target": true, "re_aim": true, "look": &"denied"}]}},
	&"citations": {"text": "writes you up, line after line", "sound": &"throw", "pose": &"sweep", "near": 60.0, "far": 230.0, "sight": true, "tell": 0.55,
		"shots": {"count": 5, "fan": 0.0, "gap": 0.24, "speed": 240.0, "range": 250.0, "r": 5.0, "share": 0.5, "thing": &"form"}},
	# --- Warden Ashby ---
	&"stand_there": {"text": "runs you down and swings the staff at the end of it", "sound": &"charge", "pose": &"charge", "near": 60.0, "far": 230.0, "sight": true, "tell": 0.65,
		"rush": {"speed": 300.0, "time": 0.5},
		"then": [{"at": 0.32, "kind": &"wedge", "angles": [0.0], "r": 58.0, "half": 1.7, "share": 0.8, "re_aim": true, "look": &"staff"}]},
	&"board_property": {"text": "a low sweep, a high sweep, and then the point of the staff", "sound": &"swing", "pose": &"sweep", "near": 0.0, "far": 60.0, "tell": 0.6,
		"beats": [
			{"at": 0.0, "kind": &"wedge", "angles": [0.55], "r": 64.0, "half": 0.95, "share": 0.7, "look": &"staff"},
			{"at": 0.4, "kind": &"wedge", "angles": [-0.55], "r": 64.0, "half": 0.95, "share": 0.7, "look": &"staff_back"},
			{"at": 0.95, "kind": &"lane", "angles": [0.0], "r": 116.0, "half": 8.0, "share": 1.0, "re_aim": true, "look": &"thrust"}]},
	&"loose": {"text": "has his men drop a rank of bolts across the way you are going", "sound": &"throw", "pose": &"throw", "near": 45.0, "far": 210.0, "tell": 0.55,
		"lobs": {"count": 6, "at": &"rank", "gap": 0.05, "spread": 26.0, "r": 16.0, "flight": 0.8, "share": 0.7, "thing": &"bolt"},
		"two": {"lobs": {"count": 6, "at": &"rank", "gap": 0.05, "spread": 26.0, "r": 16.0, "flight": 0.8, "share": 0.7, "thing": &"bolt", "again": 0.55}}},
	# --- The Threshing Engine ---
	&"threshing": {"text": "chews its way forward, flails first", "sound": &"swing", "pose": &"slam", "near": 0.0, "far": 62.0, "tell": 0.65,
		"beats": [
			{"at": 0.0, "kind": &"disc", "angles": [0.0], "out": 34.0, "r": 26.0, "share": 0.5, "look": &"flail"},
			{"at": 0.3, "kind": &"disc", "angles": [0.0], "out": 34.0, "r": 26.0, "share": 0.5, "creep": 110.0, "look": &"flail"},
			{"at": 0.6, "kind": &"disc", "angles": [0.0], "out": 34.0, "r": 26.0, "share": 0.5, "creep": 110.0, "look": &"flail"},
			{"at": 0.9, "kind": &"disc", "angles": [0.0], "out": 34.0, "r": 26.0, "share": 0.5, "creep": 110.0, "look": &"flail"},
			{"at": 1.2, "kind": &"disc", "angles": [0.0], "out": 34.0, "r": 30.0, "share": 0.8, "creep": 110.0, "look": &"flail"}]},
	&"let_off_steam": {"text": "lets off steam both sides, then out of the back", "sound": &"slam", "pose": &"sweep", "near": 0.0, "far": 60.0, "tell": 0.6,
		"beats": [
			{"at": 0.0, "kind": &"wedge", "angles": [PI * 0.5, -PI * 0.5], "r": 80.0, "half": 0.6, "share": 0.8, "look": &"steam"},
			{"at": 0.5, "kind": &"wedge", "angles": [PI, 0.0], "r": 80.0, "half": 0.6, "share": 0.8, "look": &"steam"}]},
	&"bales_out": {"text": "rolls bales at you, slow and very wide", "sound": &"throw", "pose": &"throw", "near": 50.0, "far": 220.0, "sight": true, "tell": 0.7,
		"shots": {"count": 3, "fan": 1.0, "speed": 120.0, "range": 280.0, "r": 13.0, "share": 0.8, "thing": &"bale"},
		"two": {"shots": {"count": 5, "fan": 1.7, "speed": 130.0, "range": 280.0, "r": 13.0, "share": 0.8, "thing": &"bale"}}},
	&"full_steam": {"text": "gets up steam, slowly, and then all at once", "sound": &"charge", "pose": &"charge", "near": 70.0, "far": 260.0, "sight": true, "tell": 0.8,
		"rush": {"speed": 320.0, "time": 1.0, "accel": true, "shed": 5}},
	# --- Head Keeper Penstock ---
	&"mind_the_pipes": {"text": "bangs on the floor, and six joints go round him", "sound": &"slam", "pose": &"slam", "near": 0.0, "far": 70.0, "tell": 0.75,
		"beats": [
			{"at": 0.0, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 34.0, "share": 0.9, "look": &"stamp_foot"},
			{"at": 0.5, "kind": &"disc", "angles": [0.0, PI / 3.0, PI * 2.0 / 3.0, PI, PI * 4.0 / 3.0, PI * 5.0 / 3.0], "out": 64.0, "r": 19.0, "share": 0.8, "look": &"jet"}]},
	&"righty_tighty": {"text": "turns the valve key a quarter at a time, clockwise; keep ahead of it", "sound": &"swing", "pose": &"sweep", "near": 0.0, "far": 64.0, "tell": 0.7,
		"beats": [
			{"at": 0.0, "kind": &"wedge", "angles": [0.0], "r": 78.0, "half": PI * 0.25, "share": 0.8, "look": &"key"},
			{"at": 0.38, "kind": &"wedge", "angles": [PI * 0.5], "r": 78.0, "half": PI * 0.25, "share": 0.8, "look": &"key"},
			{"at": 0.76, "kind": &"wedge", "angles": [PI], "r": 78.0, "half": PI * 0.25, "share": 0.8, "look": &"key"},
			{"at": 1.14, "kind": &"wedge", "angles": [PI * 1.5], "r": 78.0, "half": PI * 0.25, "share": 0.8, "look": &"key"},
			{"at": 1.52, "kind": &"wedge", "angles": [0.0], "r": 78.0, "half": PI * 0.25, "share": 0.8, "look": &"key"}]},
	&"hose_down": {"text": "opens the hose and hoses down the room from one side to the other", "sound": &"throw", "pose": &"throw", "near": 45.0, "far": 210.0, "sight": true, "tell": 0.7,
		"shots": {"count": 11, "fan": 1.8, "gap": 0.075, "speed": 250.0, "range": 210.0, "r": 5.0, "share": 0.45, "thing": &"water"}},
	# --- The Founder: ribbon-cutting scissors, a plinth and the pigeons that came with it ---
	&"cut_the_ribbon": {"text": "closes the scissors on you: wide, narrower, then shut", "sound": &"swing", "pose": &"sweep", "near": 0.0, "far": 95.0, "sight": true, "tell": 0.8,
		"beats": [
			{"at": 0.0, "kind": &"lane", "angles": [-0.62, 0.62], "r": 112.0, "half": 8.0, "share": 0.8, "look": &"blades"},
			{"at": 0.4, "kind": &"lane", "angles": [-0.3, 0.3], "r": 112.0, "half": 8.0, "share": 0.8, "look": &"blades"},
			{"at": 0.85, "kind": &"lane", "angles": [0.0], "r": 122.0, "half": 12.0, "share": 1.0, "look": &"blades"}]},
	&"step_down": {"text": "steps down off a plinth that isn't there, onto you, and the paving jumps", "sound": &"slam", "pose": &"slam", "near": 45.0, "far": 200.0, "tell": 0.7,
		"rush": {"speed": 0.0, "time": 0.85, "leap": true},
		"then": [
			{"at": 0.0, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 38.0, "share": 1.0, "look": &"stamp_foot"},
			{"at": 0.5, "kind": &"ring", "angles": [0.0], "r0": 42.0, "r": 78.0, "share": 0.6, "look": &"paving"}]},
	&"foundation_stones": {"text": "lays the foundation stones, one after another, in your direction", "sound": &"throw", "pose": &"throw", "near": 50.0, "far": 210.0, "sight": true, "tell": 0.65,
		"lobs": {"count": 6, "at": &"march", "gap": 0.17, "spread": 33.0, "r": 21.0, "flight": 0.65, "share": 0.75, "thing": &"cobble"}},
	&"pigeons": {"text": "puts up every pigeon he has. They go out, and they come home", "sound": &"throw", "pose": &"throw", "near": 0.0, "far": 190.0, "tell": 0.7,
		"shots": {"count": 9, "fan": TAU, "gap": 0.0, "speed": 135.0, "range": 125.0, "r": 6.0, "share": 0.5, "thing": &"pigeon", "returns": true},
		"two": {"shots": {"count": 13, "fan": TAU, "gap": 0.0, "speed": 145.0, "range": 135.0, "r": 6.0, "share": 0.5, "thing": &"pigeon", "returns": true}}},
	# --- Chair Calloway: a gavel, a purse and a quorum of one ---
	&"motion_carried": {"text": "brings the gavel down where you are, three times, for proposed, seconded and carried", "sound": &"slam", "pose": &"slam", "near": 0.0, "far": 130.0, "sight": true, "tell": 0.65,
		"beats": [
			{"at": 0.0, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 24.0, "share": 0.6, "on_target": true, "look": &"gavel"},
			{"at": 0.55, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 28.0, "share": 0.7, "on_target": true, "re_aim": true, "look": &"gavel"},
			{"at": 1.2, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 42.0, "share": 1.0, "on_target": true, "re_aim": true, "look": &"gavel"}]},
	&"golden_handshake": {"text": "crosses the floor to shake your hand, and shows you the door with it", "sound": &"charge", "pose": &"charge", "near": 60.0, "far": 230.0, "sight": true, "tell": 0.7,
		"rush": {"speed": 280.0, "time": 0.6},
		"then": [{"at": 0.32, "kind": &"wedge", "angles": [0.0], "r": 62.0, "half": 0.8, "share": 0.8, "shove": 2.2, "re_aim": true, "look": &"handshake"}]},
	&"dividend": {"text": "pays a dividend: gold coins that come back off the walls", "sound": &"throw", "pose": &"throw", "near": 45.0, "far": 220.0, "sight": true, "tell": 0.65,
		"shots": {"count": 5, "fan": 1.1, "gap": 0.09, "speed": 185.0, "range": 420.0, "r": 6.0, "share": 0.5, "thing": &"coin", "bounces": 1},
		"two": {"shots": {"count": 7, "fan": 1.5, "gap": 0.08, "speed": 190.0, "range": 480.0, "r": 6.0, "share": 0.5, "thing": &"coin", "bounces": 2}}},
	&"any_objections": {"text": "asks if there are any objections, and clears the room of them; close to her is the only seat left, until it isn't", "sound": &"slam", "pose": &"slam", "near": 0.0, "far": 85.0, "tell": 0.8,
		"beats": [
			{"at": 0.0, "kind": &"ring", "angles": [0.0], "r0": 44.0, "r": 112.0, "share": 0.9, "look": &"objection"},
			{"at": 0.75, "kind": &"disc", "angles": [0.0], "out": 0.0, "r": 42.0, "share": 0.9, "look": &"gavel"}]},
}
## The swing's follow-through after the last beat of a planted move.
const FOLLOW_THROUGH := 0.22


static func has(id: StringName) -> bool:
	return MOVES.has(id)


## The move as it's done now: from half health, with what `two` changes.
static func of(id: StringName, phase: int = 1) -> Dictionary:
	var move: Dictionary = MOVES.get(id, {})
	if phase < 2 or not move.has("two"):
		return move
	var out := move.duplicate()
	out.merge(move.two as Dictionary, true)
	return out


static func mode(move: Dictionary) -> StringName:
	for m in MODES:
		if move.has(m):
			return m
	return &""


## The beats of a planted move, or the ones a rush ends with.
static func beats(move: Dictionary) -> Array:
	return move.get("beats", move.get("then", []))


static func beats_time(move: Dictionary) -> float:
	var list := beats(move)
	return float(list[-1].at) + FOLLOW_THROUGH if not list.is_empty() else 0.0


## How far from the boss (or, `on_target`, from the target) its beats reach.
static func extent(move: Dictionary) -> float:
	var far := 0.0
	for b: Dictionary in beats(move):
		far = maxf(far, float(b.get("out", 0.0)) + float(b.r) + (float(move.far) if b.get("on_target", false) else 0.0))
	return far


static func fits(move: Dictionary, dist: float, sight: bool) -> bool:
	return dist >= float(move.near) and dist <= float(move.far) and (sight or not move.get("sight", false))


## Where the throws of a volley land: `from` the boss, `to` the target, `lead` where the target will be.
static func lob_spots(lobs: Dictionary, from: Vector2, to: Vector2, lead: Vector2, rng: RandomNumberGenerator) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := int(lobs.count)
	var spread := float(lobs.get("spread", 0.0))
	var dir := (to - from).normalized() if to.distance_to(from) > 1.0 else Vector2.RIGHT
	match lobs.at:
		&"scatter":
			out.append(to)
			for i in count - 1:
				out.append(to + Vector2.from_angle(TAU * i / (count - 1) + rng.randf_range(-0.4, 0.4)) * rng.randf_range(spread * 0.55, spread))
		&"march":
			for i in count:
				out.append(from + dir * (30.0 + spread * i))
		&"rank":
			for i in count:
				out.append(lead + dir.orthogonal() * spread * (i - (count - 1) * 0.5))
		&"cross":
			out.append(to)
			for i in 4:
				out.append(to + Vector2.from_angle(PI * 0.5 * i) * spread)
		_:
			for i in count:
				out.append(to)
	return out


## The second wave of a volley with `again`: the corners a cross left open, or a rank set back a step.
static func second_wave(lobs: Dictionary, from: Vector2, to: Vector2, first: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var spread := float(lobs.get("spread", 0.0))
	if lobs.at == &"cross":
		for i in 4:
			out.append(to + Vector2.from_angle(PI * 0.25 + PI * 0.5 * i) * spread * 1.15)
		return out
	var dir := (to - from).normalized()
	for p in first:
		out.append(p + dir * float(lobs.r) * 2.2)
	return out


static func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	for id: StringName in MOVES:
		for phase in [1, 2]:
			var m := of(id, phase)
			var modes := MODES.filter(func(k: StringName) -> bool: return m.has(k))
			if modes.size() != 1:
				errors.append("%s: needs exactly one of %s" % [id, MODES])
			for key: String in ["text", "sound", "pose", "near", "far", "tell"]:
				if not m.has(key):
					errors.append("%s: no %s" % [id, key])
			if float(m.get("tell", 0.0)) < 0.45:
				errors.append("%s: a boss's move needs a wind-up you can read" % id)
			var last := -1.0
			for b: Dictionary in beats(m):
				if float(b.at) <= last:
					errors.append("%s: beats out of order" % id)
				last = float(b.at)
			if m.has("lobs") and not LOBS.has(m.lobs.at):
				errors.append("%s: unknown volley '%s'" % [id, m.lobs.at])
			for part: String in ["lobs", "shots"]:
				var thing: StringName = (m[part] as Dictionary).get("thing", &"") if m.has(part) else &""
				if thing != &"" and not ShotArt.KINDS.has(thing):
					errors.append("%s: unknown thing '%s'" % [id, thing])
	return errors
