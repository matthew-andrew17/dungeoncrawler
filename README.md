# Dungeon Crawler (working title)

An isometric pixel-art action roguelike set on a satirical intergalactic dungeon game show.
Hack-and-slash combat, lots of builds and loot, and runs shaped by the show-runner org.

- Design: [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md)
- Roadmap and milestone plans: [docs/ROADMAP.md](docs/ROADMAP.md)
- Art direction and pipeline: [docs/ART_DIRECTION.md](docs/ART_DIRECTION.md)
- AI developers: [AGENTS.md](AGENTS.md)

**Status:** M4: the show. Pick a **show** on the title screen: the fast, loot-heavy **Velocorp** mini-season (the Sewers, then the Cubicle Farm) or
**Gravemark**'s dark prestige drama on the Ossuary Set and Hollowmere Manor (per-tile darkness that hides you and the
enemies, lamps, fewer and tougher monsters, and stealth that pays: alarms, ambushes with any attack, bonus loot for
unseen kills and a Critics' Choice box for quiet floors). Each set has its own floor plan (sewer tunnels, an
open-plan office, eroded caves, a manor of packed rooms), and each show runs a floor quest (Velocorp: Express
Delivery; Gravemark: Critics' Choice), tracked on the pause menu's **The Show** page. Stylish play fills a **Hype** meter that unlocks a **finisher**; achievements, bosses, finishers and
sponsors award **loot boxes** opened in the Green Room; sign a **patron** (fourteen sponsors, each paying for a different play style) for favour
powers. Show-runners heckle you in an ON AIR banner (barks are data, with a Commentary setting). Packs have leaders
with auras and break and flee, the Inhuman Resources Rep raises corpses as ghouls, and the Hunter can summon a Trash Panda.
Since M3: pick a **species** on the title screen (Human, Hill Dwarf, Goblin) and a **class** at the
floor-2 **Casting Call** (Fighter, Pyromancer, Hunter, Bard, Rogue, Monk). Five attributes, mana, data-driven skills with ranks, behaviour
breakpoints, categories and class trees (incl. Remote Viewing and a Remote Charge), weapon-driven attacks (any class can
use any weapon; classes add signature attacks), a class dodge skill, banked level-up cards plus 2 attribute points per level, and loot: items with rarity
and affixes, 7 equipment slots and a 12-slot bag, compared, worn or sold on the pause menu's Inventory page, plus a
three-tab Green Room Concierge (services and skill licenses, rolled gear, selling). Everyone starts with melee only:
the contestant swings a folding chair, and each class brings its own weapon. All of it runs on the M2
loop: a 5-floor **Velocorp mini-season** of procedural Sewers floors with a strike timer, Green Rooms every other floor (safe room,
shop, save point), Sponsor Bailouts (none to start; insurance is sold in the Green Room), enemy packs with levels around the floor's depth ("Lv 3 Unpaid Intern"), a two-phase boss, and suspend/resume. The M0 wave arena is still there (`--arena`).
M4 (the show) and five M4 playtests are worked in. **M5 meta progression** adds a profile with Residuals and Fame, an unlock
pool, **The Lot** hub (a space deck: buildings, retirees hired at Help Wanted signs, the Network Door), retirement after a win, the Merch Store and Craft Services, the **Tavern** (the Holding Pen: unhired retirees wait there, a hired barman serves one Residuals dish a season), and class **Guild Halls** in runs (opened by retirees) where gold buys skill ranks. Classes past the Fighter are unlocked.

## Requirements
- **Godot 4.7.2-stable** (pinned, standard build, not .NET). Download it from
  <https://godotengine.org/download/archive/4.7.2-stable/>.

## Run
Open `game/project.godot` in Godot and press **F5**, or from the command line:

```powershell
godot --path game
```
The title screen starts a new season, continues the saved one or opens **The Lot** (the hub between seasons: unlocks,
facilities, retirees; walk to a booth and press E / A). Career progress lives in `user://profile.json`. The game saves at every stairs transition and
the first time you enter a floor's Green Room; quitting (Esc, then Quit to Title or Exit Game) resumes from the last save.

## Controls
Defaults below. Keys, mouse buttons **and gamepad buttons** are rebindable from the pause menu (**Esc / START →
Controls**) or the title screen (**Options**): select a slot (click or A), then press the new key / mouse button
(key slots) or gamepad button / trigger (pad slots). Esc / START cancel, Backspace clears. Saved to
`user://keybinds.cfg`. Every Steam Deck button can be bound; the back paddles (R4 / L4 / R5 / L5) default to
dodge / sneak / belt column 1 / belt column 2. The whole UI works from a controller: D-pad (or left stick) to move,
**A** to select / press, **B** to step back, **LB / RB** to switch tabs.

| Action | Keyboard + mouse | Gamepad |
|---|---|---|
| Move | WASD / arrows | Left stick |
| Aim | Mouse | Right stick (else move direction); light aim assist by default (Options > Play) |
| Range of aimed skills (grenade, fireball, bear trap...) | Mouse distance | Right-stick tilt: a nudge lobs short, full tilt reaches the maximum (it stays put while the stick springs back on release) |
| Inspect an enemy (name, health, hunting/unaware) | Hover it, or hit it | Hit it |
| Basic attack: set by your **weapon** (chair slam, sword slash, hammer bludgeon, staff zap, bow shot, fists with nothing equipped); your class swaps in its signature version for its weapons (Fighter: Longsword combo, Mage: Magic Missile (Pyromancer: Fire Bolt, Geomancer: Stone Shard, Necromancer: Grave Bolt), Hunter: Shortbow, hold to draw and release to fire, range and damage grow with the draw). Weapon **attack speed** changes the swing/draw rate. Hold to keep attacking | Left mouse / J | X |
| Cycle special ammo (bows: flaming, bodkin, glue, party-popper; plain arrows are unlimited). Buy bundles from the Concierge or find them | X | Hold D-pad left |
| Skill 1-4 (shown in your panel with key, mana and cooldown). Aimed skills (grenade, fireball, fire wall, bear trap, Remote Viewing...): hold to aim with a preview, then release or press Attack to cast. Remote Charge: press to place, press again to detonate. A press during a swing, roll or the last moments of a cooldown is queued (0.4 s) instead of ignored. Unclassed contestants start with no skills (the grenade comes from level-ups or a shop license) | Right mouse or Q / R / G / V | RB / Y / LB / RT |
| Level up: open the picker when the panel shows **LEVEL UP** (its own strip under the panel): one card from two rows (four skill cards: new skills, ranks, weapon training; four general upgrades: perks; W/S or D-pad up/down switch rows) then your 2 attribute points per level (also spendable on the Character page). Banked picks keep; time slows to 15% in single player. In the picker, Reroll all (R / pad Y) redraws the offer and Banish (X / pad X) removes a card for the season. Rerolls and banishes are bought from the Concierge (hold up to 3 of each); the Writers' Room unlock (Accounts Payable) starts every contestant with one of each | L | Hold D-pad right |
| Inventory: equipment, bag, item details with a vs-worn comparison, the weapon's attack (melee combo / ranged shot, your class's signature version), speed and the System AI's appraisal; wear / take off / sell (50% away from the Concierge); quiver row to load ammo. Click / A selects an item and jumps to its actions; B lets go. Double-click wears. On a gamepad the right stick scrolls long item text | I / K | View |
| Finisher: only with a sponsor's finisher contract (sign one at the Concierge); when the hype bar is full (VIRAL, the panel reads FINISHER) your sponsor's own move hits everything around you (Grimtooth's Flambe Service, Mother Brine's Bath Time; eight in all); 5+ kills earn a Silver loot box. Without a sponsor the panel reads NO SPONSOR | H | L3 |
| Field Guide: Skills (known skills incl. weapon attack and dodge, your class tree and general skills, with categories and requirements), **Skill Tree** (unlocked by your first level-up: every class's weapon signature, dodge, starting skill and unlock chain, plus general skills, with what each rank adds; skills you've never held or been offered show as ???), Armory (every item and ammo you've found) and Bestiary | B | Share |
| Sneak (slow; enemies notice you at 40% range; unaware enemies take 2.5× melee damage; you can aim and throw grenades while sneaking) | Ctrl / C (hold) | LT (hold) / L4 |
| Dodge: your class dodge skill (Roll, Fighter's Shoulder Check, Pyromancer's Blink, Hunter's Tumble, Bard's Soft Shoe, Rogue's Roll, Monk's Palm Slide; ranked by level-up cards). Pressed mid-swing or mid-cast it goes off as soon as it can | Space / Shift | A / R4 |
| Drink from belt column 1 / 2 / 3 / 4. Each column holds one colour: red heals, blue restores mana (both over a few seconds), purple does both at once. They drop from enemies and chests; the Green Room sells red and blue, and a Bandolier that makes the belt deeper. Swap columns on the Gear page | 1 / 2 / 3 / 4 (also F / T) | D-pad up / down / left / right (R5 / L5) |
| Use a Sponsor Bailout when dead (respawn at the floor start or the last Green Room) | Attack | Attack |
| Join as another player (local co-op): START on a controller nobody is using yet. You appear next to your friend; the camera zooms out to keep everyone on screen | — | START (second pad) |
| Take the stairs (stand on the hatch, whole party nearby) / use the Green Room shop terminal (tabs: Services, Gear, Workshop, Sell, Loot Boxes, Sponsors; mouse, or Q/E tabs, W/S pick, Enter buy, Esc leave; pad: LB/RB tabs, A on a Gear row jumps to Buy, B steps back, START leaves) | E / Enter | B |
| Map: corner radar / full map | Tab / M | R3 / Touchpad |
| Pause menu: Resume, Character (Gear, Skills and Stats tabs; LB / RB or Q / E switch. On Skills: pick a skill up with A / Enter / click, then press the button you want it on, choose a slot, or drag it), The Show (show-runner, quests with live status, the season's sets), Controls (rebinding), Field Guide, Notebook, Settings (fog), New Season, Back to The Lot, Quit to Title, Exit Game. The page scrolls to follow the selection; right stick scrolls text pages. B inside a page returns to the sidebar, B on the sidebar resumes | Esc | START (on your own pad) |
| Run summary: Enter / A to The Lot, Esc / B to the title; after a death R / Y restarts the run (same show, floor 1); after a win R / Y retires player 1 (R re-rolls the name, Enter confirms) | Keys | A / B / Y |
| Title screen: Continue, New Season (asks before replacing a save), The Lot, Show (org), Species (only unlocked ones), Options (Play (difficulty, aim assist) / Sound / Video / Controls / Game tabs; Q / E or LB / RB switch), Quit. Mouse, or W/S + Enter; show / species with A/D or left/right (right-click: back). The Lot's Stage Door rows cycle the same way. Pause menu: Q/E or LB/RB switch Field Guide and Notebook tabs; right from the sidebar enters the page at its top | Mouse / keys | D-pad (left/right change), A, B, LB / RB |
| Debug overlay + hitboxes | F3 | — |
| FPS overview: frame rate, slowest frame, time per part, awake enemies (needs Options > Game > Dev tools; remembered) | Pause > Dev Tools | Pause > Dev Tools |
| Cycle fog of war (radius → hybrid → line of sight → off) | F4 | — |
| Fog vision radius bigger / smaller (admin setting) | PageUp / PageDown | — |
| Add a bot player (co-op test) | F2 | — |
| New floor with a random seed (Shift: rebuild the same seed) | F5 | — |
| Generation visualizer (rooms, graph, critical path, packs) | F6 | — |
| Type a seed / skip to the next floor | F7 / F8 | — |

## Tests
Everything runs through one error-checked entry point (fails on any script/engine error, timeout, bad
exit code or missing expected output). From `game/`:
```powershell
godot --headless -s res://tools/dev.gd -- setup     # first time, and after adding class_name scripts
godot --headless -s res://tools/dev.gd -- test      # unit tests (~9 min; tests/run_tests.gd -- --only=meta for one file)
godot --headless -s res://tools/dev.gd -- smoke     # bot smoke suites: floor, floors3, coop, arena, season, classes, gravemark
godot --headless -s res://tools/dev.gd -- scenario  # in-game scripted button/flow checks: menus, show, title, lot, dev
godot --headless -s res://tools/dev.gd -- ci        # everything CI runs
godot --headless -s res://tools/dev.gd -- bench 3   # difficulty benchmark: 3 bot seasons, averages per floor
godot --headless -s res://tools/dev.gd -- playtest 4 # balance playtest: bots that play like people, and what stands out
godot --headless -s res://tools/dev.gd -- balance 5 # paper balance: kit DPS and seconds-to-kill per class, enemy and depth
godot --headless -s res://tools/dev.gd -- run --smoke-test --seed=7 --players=4   # any checked game run
godot --headless -s res://tools/dev.gd -- dump --seed=42 --depth=1                # print a floor as ASCII
godot --headless -s res://tools/dev.gd -- help
```
Game options (after `--`): `--seed=N` (run seed; skips the title screen), `--depth=N` (also skips it), `--arena`,
`--bot`, `--lazy-bot` (the bot ignores telegraphs), `--players=N`, `--debug`, `--genview`,
`--fog=hybrid|los|radius|off`, `--vision=PX`, `--smoke-test`, `--floors=N`, `--org=velocorp|gravemark`, `--biome=ID` (shoot every generated floor on this set, e.g. `wychwood`), `--race=human|hill_dwarf|goblin`, `--body=male|female`,
`--class=fighter,pyromancer,hunter,bard,rogue,monk` (contestant i gets class i from the start), `--items=N` (start with N random items), `--level=N` (start at level N), `--weapon=A,B` (wield a plain copy of weapon base A, the rest in the bag),
`--ranks=N` (learn the whole class skill pool at rank N), `--bailouts=N` (start the season with N Sponsor Bailouts), `--perf=N` (print frame stats every second, quit after N s; bot runs print a `[frames]` summary per floor by themselves), `--crowd=N` (spawn N extra aggroed enemies round the player: a frame-rate stress test),
`--clean` (a screenshot without the HUD), `--look=X,Y` (points the camera at a map cell for it), `--overview[=ZOOM]` (a still picture of the floor, no HUD or darkness; fits the whole map without a zoom; use with `--fog=off --screenshot`), `--prompts=auto|keyboard|controller` (HUD prompt style for this session, not saved), `--title` (go to the title screen), `--cold-open` (play the title's opening scene even in a screenshot or scenario run; people get it once per launch unless Options > Video turns it off), `--lot` (start in The Lot), `--demo-profile` (a sample in-memory career; automated runs only), `--tips` (show Contestant Orientation tips in an automated run, kept for the session only; `--bot --tips` records a demo), `--story-season=N` (play season N of the show's storyline; automated runs default to 1), `--rerun=N` (air it as rerun N: harder, more XP and Residuals; automated runs default to 0), `--premiere` (show the season premiere splash in an automated run), `--dialogue` (play story beats as the pop-up dialogue box in an automated run), `--arc=N` (force the System AI's arc stage 0-4 for this session), `--secrets=all` (file every Continuity secret on an automated run's profile), `--screenshot=PATH --screenshot-frames=N` (works while paused), `--screenshot-burst=N --screenshot-step=S` (N numbered shots every S frames, for animation captures) and
`--open=inventory|character|controls|guide|guide_tree|guide_armory|guide_bestiary|exit|shop|shop_gear|shop_workshop|shop_sell|shop_boxes|shop_sponsors|shop_unbox|level_up|guild|green_room|guild_room|lot_stage|lot_tour|lot_accounts|lot_fame|lot_merch|lot_craft|lot_help_merch|lot_help_craft|lot_tavern|lot_help_tavern|tavern_room|back_room|lot_prop|lot_network|lot_vat|lot_at|lot_map|notebook_rules|notebook_story|notebook_incidents|show_quests|show_cast|dev|options_game` (opens that UI before the shot; shop views add 3 loot boxes and some hype; `lot_*` needs `--lot`; `lot_at` stands at `--lot-at=<vendor>`; `--lot-tab=<page>` picks a window's page; `dev` needs `--dev-tools`). `--dev-tools` enables the dev tools (title Options > Game launcher, pause-menu Dev Tools page); `--god` starts in god mode (player takes no damage). `--campaign` starts or continues the campaign (its own save, separate from seasons). `--campaign-map=ID` (with `--campaign`, its tickets too) plays a hand-built campaign map (`data/campaign/`) instead of a generated floor. `--corpse-runs` turns on corpse-run death (campaign prototype: your gear stays on a corpse where you fell). `--finisher=flambe|viral|slam|arrow_rain|fireworks|confetti` picks the move `--open=finisher` previews.
Automated runs (bots, smoke tests, screenshots) never write the run save or the profile.

CI (GitHub Actions) runs the same commands on every push. AI assistants: start with [AGENTS.md](AGENTS.md).
## Project layout
```
art/          make_slice.py: the pixel-art rig that generates the M6 sprites, tiles and SpriteMeta (py art\make_slice.py)
game/
  assets/     generated art (sprites, tiles, shaders); see docs/ART_DIRECTION.md "Pipeline"
  core/       autoloads (EventBus, PlayerRegistry, Rng, GameFeel, DebugFlags) + shared constants
  systems/    stats (StatBlock, attributes, mana pool), build (races/classes/skills content, CharacterBuild, level-up
              offers, perks, balance sim), combat (incl. status effects), loot (items, affixes, roller, drops, loot boxes),
              audience (hype, barks, announcer, patrons, ShowTracker), vision (incl. LightMap darkness), progress (achievements, bestiary), progression (XP), run (run state + save, strike clock, shop), meta (Profile save, MetaRules: Residuals, Fame, unlocks, retirement, facilities)
              — pure logic where possible
  entities/   player (input → intents → character, SkillCaster), skills (skill projectiles, zones, traps, vision
              beacons, remote charges), enemies (incl. the boss, ghoul-raising Generator, pack marks), allies (Trash Panda), props (crates, traps, stairs,
              Green Room, shop terminal, overtime rigs), projectiles, pickups (gold, health, XP), effects
  data/       content Resources (.tres): races, classes, skills, items (bases, affixes), characters, enemies, biomes (room prefabs, packs, budgets, boss),
              orgs (show-runners), patrons, unlocks (meta unlock pool), progression (level curves), barks/*.json (System AI and show-runner lines)
  world/      layout/tiles/map, generation (pure-logic floor generator + scene builder), fog of war, camera,
              run director (season rules), The Lot hub (LotHub), main scene
  ui/         title screen (species), HUD, player panels, card picker (level-up, Casting Call), pause menu (character page: gear, skills, stats), inventory and skills panels, shop (tabs incl. loot boxes and sponsors, box reveal), run summary (payout, retirement), Lot menu, minimap, debug overlay, generation debug tools
  tools/      dev.gd (checked test/smoke/CI entry point), checked_run.gd, dump_floor.gd
  tests/      headless test runner + unit tests
```

## License
GPL-3.0. See [LICENSE](LICENSE).
