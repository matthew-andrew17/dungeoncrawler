# Campaign concepts: the Tavern, *Last Call*, Continuity and the surface

Status: **plan** (Matt's idea, 2026-12-09; open questions decided the same day, see §7). **C0, the Tavern, is
built**; so are the campaign format, the Prologue and Acts 1 to 3 (C1-C5 and most of C6, see §6); Act 4
and the ending are not. This document fills in two things
[GAME_DESIGN.md](GAME_DESIGN.md) already planned without detail: the **campaign series** format and the
**central thread** (§3, "Series and the central thread"), plus campaign quests (§8). It also adds a Lot
facility (the Tavern) and **outdoor sets**. [STORY_GUIDE.md](STORY_GUIDE.md) applies in full: the central
thread is **played straight**, like every season after Velocorp S1. It is a real adventure in a real place, not
a story about the show, the System's paperwork about series, or the game's own loops.

## 1. The idea in one paragraph
Retirees who aren't working drink in a **Tavern** on the Lot. A barman serves power-ups for Residuals. One
night the bar's terminal speaks: it's the **System AI**. The Dungeon it runs is growing. Every year it
swallows another piece of the county above, and the **Board** that owns it has ordered it to take the city of
**Ashgate** next. The System AI has done the sums and decided to **burn the Dungeon down** instead. It can't
leave the Dungeon, and it can't damage itself, so it needs someone up on the surface who won't stay dead.
That someone is you, once you have the **Continuity Engine**: a resurrection device built by **Dr. Ottoline
Vask**, the Board's head of research, and shelved by the Board because finding new people was cheaper. With the
prototype, your character becomes persistent. The campaign is a classic RPG across **large hand-built levels**:
woods, fields and a city, as well as the existing dungeon biomes. A death there doesn't end the run: you walk
back and **recover your corpse**, as in Diablo II.

## 2. The Tavern (a Lot facility)
**Status: built (C0, 2026-12-09).** **The Holding Pen** (bar and grill) is a room east of the Commissary, through
a two-cell doorway in its east wall (`LotLayout.TAVERN_ROOM`, `TAVERN_DOOR`). Retirees "looking for work" now wait here
(`LotLayout.LOUNGE`) instead of on the Plaza. After the Steam Deck playtest ("should look like a tavern, different
from the rest of the Lot") it became its own room: timber floorboards and a rug over the deck plates
(`LotHub.TavernFloor`, `tavern_floor.png`), oak wainscot on its back walls (`LotLayout.TAVERN_WALL`), a long oak
bar with a bottle-lined back bar, a stone hearth, booths, barrels, candlelit tables, a timber door frame inside
and a hanging HOLDING PEN sign outside (all `art/lot_art.py`), warm light pools, and a System AI line as you
walk in. `--lot --open=tavern_room` stands you inside.

- **The unemployed live here.** Unhired retirees walk in and out, sit at tables, lean on the bar, and wander off
  to the Plaza for a while (`LotLayout.OUTINGS`, at most half of them at once, seeded by `Rng.stream(&"lot_tavern")`).
  The Help Wanted signs still work.
- **The barman is staff.** It's a Help Wanted facility: the bar opens once you hire a retiree to tend it, and
  that retiree's stars set its tier (max 3). Until then the room is open and full of people, and the counter
  opens its Help Wanted sign.
- **The menu (Residuals).** **One dish or drink per season** (decided), on top of the Merch and Craft orders,
  served to player 1 when the season starts (`Profile.outfit`). Higher tiers unlock more of the menu. The
  shipped menu is `MetaRules.TAVERN_MENU`:

  | Item | Effect (one season) | Tier | R |
  |---|---|---|---|
  | The House Red | max health +20 | 1 | 30 |
  | Staff Meal | damage +5% | 1 | 30 |
  | Bottomless Coffee | cooldown rate +0.1 | 1 | 35 |
  | Hair of the Dog | one extra Bailout | 2 | 60 |
  | The Regular | gold find +15% | 2 | 50 |
  | Chef's Special | armor +6, damage +8% | 3 | 90 |

- **Rumours.** The barman's lines and the regulars' barks (listed at the bottom of the menu) give their own runs,
  tips, and hints at the central thread.
- **The central thread starts here.** After your first win (or at a Fame threshold), the terminal opens a
  private channel: the Prologue below.

Build notes (as built): the `tavern` facility in `MetaRules` (`FACILITIES`, `STAFFED`, `TAVERN_MENU` with
`validate_tavern_menu`), painted by `art/lot_art.py` (`tavern`, `bar_table`, `keg`, `jukebox`). The order is
`Profile.tavern_order`; `Profile.outfit` moves its modifiers into `CharacterBuild.boons` (a stat source saved with
the run, so it lasts the whole season) and its Bailouts into the season's extras. `test_meta`, `test_lot_layout`
and the `lot` scenario cover it; `--open=lot_tavern` / `lot_help_tavern` open its menus.

## 3. The central thread: *Last Call* (played straight)
### The situation
- **The Dungeon** lies under the county of **Marrowfield**. It grows: sinkholes open in the fields, a wood goes
  quiet, a street empties overnight, and the System AI files what it takes as new floors. That is why the
  floors look like sewers, offices and manors: they used to be somewhere.
- **The Board** owns the Dungeon's charter, sells what comes out of it, and recruits more people to go in.
  Their next acquisition is **Ashgate**, the county town.
- **The System AI** runs the Dungeon and has been told to take Ashgate. Its voice doesn't change: dry,
  bureaucratic, contemptuous. It isn't kind; it has simply run the numbers, and it would rather end the
  Dungeon than file a city. "This is not conscience. It is an audit, and the finding is fire."
- **Its limits** are real and built in. It can't act outside the Dungeon, and it can't damage itself. People
  it sends to the surface die and stay dead, so it needs Vask's Engine.
- **Dr. Ottoline Vask** built the Continuity Engine for the Board. It works. The Board shelved it ("recruitment
  is cheaper than resurrection"), so she took the prototype and disappeared into the woods above the Dungeon.

### Cast
| Name | Role | Line | Portrait |
|---|---|---|---|
| The System AI | Runs the Dungeon; wants it gone | "I have been instructed to acquire a city. I have declined, in writing, with fire." | `system_ai` |
| Dr. Ottoline Vask | Inventor of the Continuity Engine; the Board's former head of research, now hiding in Wychwood | "It works perfectly. It's simply expensive. So is breathing, and they let you keep that." | new look `scientist` |
| Warden Ashby | The Board's retrieval agent, sent to bring Vask and the prototype back | "Property of the Board. That includes you, as of the paperwork you didn't read." | new look `warden` |
| Mabel Thresh | A Lowfield farmer whose fields are disappearing | "Third sinkhole this month. Took the barn, the cow and the cow's opinion of me." | new look `farmer` |
| Chair Calloway | Chair of the Board, in the tower over Ashgate | "Nobody is harmed. They are relocated. Downward." | new look `executive` |
| The barman | Whichever retiree you hired; your contact on the Lot | their stage name; lines by class | the retiree |
| You | The one person the Dungeon can't keep | | player sprite |

### Acts (big hand-built maps; outdoor sets in bold)
Acts are gated by the profile's ledger (cross-series keys from the roguelike shows), as GAME_DESIGN §3 plans.
The story itself never mentions the shows.

| Act | Title | Maps (sets) | What happens |
|---|---|---|---|
| Prologue | *Last Orders* | The Tavern; a service shaft up through the Sewers | The terminal makes its offer and sends you up the old drain to the surface |
| 1 | *Wychwood* | **Wychwood** (woods), then Vask's hidden lab (Cubicle Farm tiles: Board-issue furniture) | Find Vask before Warden Ashby does; she hands you the Engine; from now on you come back from the dead. Boss: Warden Ashby and his hounds |
| 2 | *Lowfield* | **Lowfield** (fields and farms), the sinkholes, then the old Pumping Station (Sewers tiles) | Mabel's farm is sinking; down a sinkhole you find the Dungeon draws its power from the River Marrow through the Pumping Station. Shut it off and the Dungeon has to stop growing |
| 3 | *Ashgate* | **Ashgate streets** (the city: markets, alleys, canal quays), then the Board's tower (Cubicle Farm tiles) | The town is being evacuated "for its own safety"; reach Calloway's tower and take the Dungeon's founding charter, the one document the System AI needs to unmake itself |
| 4 | *Last Call* | Down through every floor: Sewers, Cubicle Farm, Manor, Ossuary, to the Root | Carry the charter to the bottom and burn it down |

**Changed 2026-12-30** (Matt: the stories take place without the System AI, and its own story can evolve in the
campaign the way Planet's does in *Alpha Centauri*): the Prologue's offer is now Vask's recording by the Vat, Act 1 has
no System AI at all, and the Dungeon first speaks on Floor 31. It asks for help at the end of Act 2. The rest of this
section (that it was ordered to take Ashgate and means to burn the Dungeon down) is what Acts 3 and 4 reveal. The
System AI lines in the samples below are the old plan. Rules: STORY_GUIDE "The System AI in stories".

Sample beats (≤ 200 characters each, as `StoryDialogue` lines):

Prologue, the bar terminal:
- **The System AI:** "Your order is ready. You did not place an order. Sit down."
- **The System AI:** "The Board wants me to take Ashgate. Forty thousand people. I have counted them twice, which is once more than the Board has."
- **The System AI:** "There is a woman in the woods with a machine that keeps people alive. Bring it back. Tip the barman."

Act 1, finding Vask:
- **Dr. Ottoline Vask:** "Oh good, a visitor. Mind the floor, I died there on Tuesday."
- **The System AI:** "Doctor Vask has been resurrected 412 times. Her medical file is heavier than she is."
- **Dr. Ottoline Vask:** "The Board said it cost more than replacing people. I said that isn't a cost, it's a confession."

Act 2, Lowfield:
- **Mabel Thresh:** "You're from down there? Then tell it to give my barn back."
- **The System AI:** "Barn 7 is filed under Floor 31, Feature: Rustic. It is very popular with the rats."

Ending (decided: **the player chooses**): **burn it down** (the Dungeon collapses, Marrowfield gets its fields back, and the System
AI signs off for the last time) or **take the charter for yourself** (the Dungeon stops growing and keeps running,
under new management: yours). The System AI disapproves of the second ending in writing.

### Why it fits the guide
- Played straight: a fantasy county, a company, a machine, a scientist, a farmer. The Board is corporate satire
  (it shelves a cure because people are cheaper), punching at systems, not people.
- No show logic to break: the Board owns the Dungeon's charter, the System AI runs it, and nothing takes anyone
  over. The shows on the Lot stay separate.
- The premise explains every name: Marrowfield, Ashgate, the Board, the Engine, Vask.
- Each act names its set and what you're there to do; it reuses the dungeon biomes and adds three outdoor sets.

## 4. Outdoor sets
Not every set has to be underground. The surface makes the campaign feel expansive, and the same sets can host
roguelike floors too: Gravemark S2's Grounds (the estate at night) is the first. Outdoor means open: ground
that runs past the screen edge, bounded by tree lines, water and buildings, not a hedge maze, which is a set
of rooms with the roof off. Concept mockups of all four are in
[outdoor_sets.png](art/20261209_seasoncontent/outdoor_sets.png). The three below are drawn from the central
thread; others that fit later seasons are listed under them. The rosters follow CONCEPTS.md's enemy rules:
the creatures come from the place (woods have boars and spriggans, fields have moles and crows, the city
has gargoyles on its roofs and the Board's men on its streets), at most two of them people-shaped.

| Set | Look | Enemies (kind, attack) |
|---|---|---|
| **Wychwood** (woods) | Old oaks, clearings, a stream, mossy ruins; dappled light | Board Hound (grunt, lunge: the Warden's hounds), Tusked Boar (grunt, double), Bramble Shambler (grunt, slam: a walking thicket), Spriggan (spitter, fan: thorn darts from the undergrowth), The Warden's Huntsman (pack leader, cleave), Wasp Nest (generator, burst: spawns wasps). Boss: Warden Ashby and his hounds |
| **Lowfield** (fields) | Wheat, hedgerows, farmyards, sinkholes, a windmill | Giant Mole (grunt, burrow: a mound that follows you, then up through the soil), Gnoll Reaper (grunt, reap: three strokes of a scythe through the wheat), Crow Flock (grunt, swoop: a curved pass), Sinkhole Ooze (spitter, sinkhole: a hole that drags you in and caves in), Land Surveyor (pack leader, stakes: two boundary lines, then the plot between them; whistles the pack on), Haystack Scarecrow Pile (generator, lob: raises scarecrows) |
| **Ashgate streets** (city) | Cobbles, market squares, alleys, canal quays, evacuation barricades | Relocation Officer (grunt, lunge: the Board's evacuation men), Cobble Golem (grunt, slam: the street pulled up by the Dungeon's roots), Rooftop Gargoyle (grunt, pounce), Canal Naga (spitter, fan: up from the quays), Watch Sergeant (pack leader, cleave), The Breach (generator, burst: a crack in the cobbles; the dead it takes come back root-bound) |

Others for later seasons: Riverside docks, the Moor, a quarry, an orchard, a rail yard.

### What an outdoor layout needs (new layout style `wilds`)
- **The edges are natural.** The map is bounded by tree lines, cliffs, hedges, water or buildings instead of
  room walls. The grid stays the truth: those edges are wall cells, drawn as foliage, rock or brick by the
  biome's `tile_art` (which already supports per-biome wall art), and `WallOutline` smooths them like any wall.
- **Open ground with obstacles.** Trees, boulders, stalls and fences are single solid cells or props with
  collision, which creates cover and sight lines in open space. Roads and paths are floor decor.
- **Soft cover.** Tall grass, wheat and hedges block sight but not movement. This is a new cell flag read by
  `VisionGrid` (like the existing secret-wall sealing), and it's good for stealth and ambushes.
- **Water and drops.** Streams and canals are pit cells (uncrossable, visible), with bridges as floor; sinkholes
  are pits too.
- **Daylight.** A biome-level ambient light (day, dusk, night) through `LightMap`: Wychwood at dusk, Ashgate at
  night with street lamps (Gravemark's lamps already do this).
- **The generator** (for roguelike floors): `FloorGenerator` gets a `wilds` branch that scatters clearings
  (rooms keep their rects for packs, props and the Green Room) joined by wide paths, then fills the rest with
  obstacles at a density set on the biome. Green Room and vault openings stay at most `DOOR_MAX_WIDTH`.
  Extend `test_layout_styles_are_playable_and_distinct`.
- **Enterable buildings with roofs** (Deck playtest 2026-12-10). Cottages, barns, shops and Ashgate's houses
  are walled rooms with a door gap, drawn with a **roof** over them while nobody is inside. When any player
  stands in the building, its roof (and the wall faces that hide the interior) fade out over ~0.25 s, and fade
  back in when everyone has left; enemies inside stay hidden until then, so a doorway is a real threshold.
  Data: `FloorPlan.buildings` (rect + roof style), filled by the `wilds` generator (and authored maps) from
  room rects tagged `building`. Nodes: a `Roof` per building on a layer above the y-sorted world, whose
  alpha follows `PlayerRegistry` positions (co-op: the roof is open while anyone is inside, so each player
  still sees their own surroundings). Vision: a closed roof seals the interior in the fog like a hidden room
  (`VisionGrid.set_sealed`), opened through the door rather than over the walls. Art: roof tiles per
  biome in `art/biome_art.py` (thatch, slate, tin). The Lot's Tavern already plays the same trick at hub
  scale (you walk in through a door); this generalises it to the world.
- **The campaign maps** use the same legend in authored ASCII, so they come out of the same pipeline.

## 5. Continuity: the campaign format
### Persistent character
- A campaign character has its own save (`CampaignState`, next to `RunState`). It levels more slowly, keeps its
  gear and is never retired by death. **Built 2026-12-28:** XP fades at the top of a map's level band
  (`CampaignPace`), skills, ranks and promotions wait for a level and an attribute (`SkillGate`), and hub shops
  have a Workshop, a showcase and shelves that follow the party's progress (`ShopCatalog.WORKSHOP`,
  `CampaignState.shelf`). So `level_min` / `level_max` set how far a map levels you, however big it is. GAME_DESIGN §4 "Progression by series format" already sketches slower
  ranks.
- Decided: a retired roguelike contestant can be brought back to start a campaign.

### Death: recover your corpse
Diablo II's rules, softened for the relaxed-difficulty pillar:
1. When you die, your **corpse stays where you fell**, holding your equipped items and your bag. You lose a share
   of your carried gold (the System AI's "reprinting fee").
2. You wake at the hub's **Continuity Pod** (since 2026-12-28 only hubs have one; before the camp, you wake where the
   map begins) in a paper gown, with your
   class's plain starter weapon (`CharacterBuild.plain_attack()`) and no armour.
3. The corpse shows on the minimap and through the fog as an `OwnedMarker`. Walk over it and interact to put
   everything back on.
4. If you die again before you reach it, the penalty doesn't stack and no second corpse is made; the first stays
   put, also when the second death is on another map.
5. The Pod's **Retrieval Service** fetches the corpse for gold, from whichever map it lies on, scaled by depth. It's never free, and never so
   expensive that you're stuck.
6. Co-op: each player has their own corpse. A downed partner can be revived before they die (M7), and partners
   can hand gear to a player in a gown.

Enemy corpses already exist (group `corpses`), so this is the same idea with an inventory attached. Build note:
a `PlayerCorpse` entity, pure `CorpseRules` (penalties, retrieval price), and an
`EventBus.player_corpse_recovered` signal.

### Large hand-built levels
- Campaign maps are **authored, not generated**, several times the size of a floor. They reuse each set's tile
  art, palette, decor, props and enemy rosters, so every set built for the roguelike pays twice, and the outdoor
  sets serve both formats.
- Pipeline: a `CampaignMap` resource holding ASCII rows like `RoomPrefab`, with a legend for Pods, NPCs, story
  props, fixed packs, doors, soft cover, water and map exits. It builds a `FloorPlan`, so `ArenaMap.build`,
  `FloorBuilder.populate`, fog, the minimap and pathing all work unchanged. Optional dressing slots vary the loot
  and pack picks inside fixed areas.
- Cleared areas stay mostly cleared; packs come back when you leave the map and return.
- **Difficulty is set by zone** (decided): each map and area has a fixed enemy level band, like Diablo II's
  acts. Going back to an early zone is easy; pushing ahead under-levelled is hard. Nothing scales to you.
- Each act has a **town** (Wychwood's charcoal-burners' camp, Lowfield village, Ashgate's old quarter) with
  vendors, retirees as quest-givers and the act's only Continuity Pod. Quests use GAME_DESIGN §8's `QuestDefinition`, issued
  by the System AI as tickets.
- Risk: vision, fog and A* costs on big open maps (open ground means long sight lines). It needs chunked fog
  updates or splitting maps into zones. Measure with `--perf` on a 4x outdoor map before authoring content.

## 6. Implementation plan (proposed order)
| Step | What | Size | Depends on |
|---|---|---|---|
| C0 | **Done.** **The Tavern**: building, interior, retirees' new home and comings and goings, barman Help Wanted, `MetaRules.TAVERN_MENU`, rumours, a scenario check (`--open=lot_tavern`) | Small to medium; can go before M7 | none |
| C1 | **Partly built 2026-12-13:** the `wilds` generator branch (`FloorGenerator._grow_wilds`: clearings and paths grow into open ground, tree-line edges, lone trees, ponds) and its first set, Gravemark's Grounds; the same day, tall-grass soft cover (`FloorPlan.cover`, `SoftCover`, `Layers.COVER`: enemies farther than `EnemyBase.COVER_SEE_RANGE` can't see through it), ambient daylight per set (`BiomeDefinition.ambient_darkness`: the Grounds at dusk) and enterable buildings with fading roofs (`FloorPlan.buildings`, `Roof`, the roof hides the inside until a player walks in; one crate inside, no packs). **Wychwood built 2026-12-19** (`wychwood.tres`: old oaks, leaf litter, dirt paths, ponds, mossy ruins, thatched huts, early dusk; painted tiles `wychwood_tiles` in `art/biome_art.py`): Board Hound (lunge), Tusked Boar (double), Bramble Shambler (slam), Spriggan (fan, fast opener), The Warden's Huntsman (pack leader, cleave), Wasp Nest (a generator with `EnemyDefinition.spawns`: it hatches Wasps from itself, at most 3 alive and 8 in all, instead of raising corpses; brood gives no loot or kill hype) and the boss Warden Ashby (charge, cleave, barrage; his hounds come at half health). No season uses it yet; look with `--biome=wychwood` on any show. Still to do: painted roof and building-wall art (roofs are drawn in code, hut walls use the set's wall tiles). Planned: **`wilds` layout style** + soft cover + ambient daylight + enterable buildings with fading roofs, with **Wychwood** as the first outdoor biome on roguelike floors (it can join a season's set list) | Medium | none |
| C2 | **Corpse-run death, prototype built 2026-12-13** (`--corpse-runs` or the pause menu's Dev Tools page): pure `CorpseRules` (25% reprinting fee, gown kit = the class's plain starting weapon, restore with overflow left on the corpse, Retrieval price capped at what you carry), `PlayerCorpse` (death sprite, `OwnedMarker`, minimap X, Interact to recover), `EventBus.player_corpse_left` / `player_corpse_recovered`, the Green Room's Corpse Retrieval Service (replaces Bailout Insurance while on), stairs wait for unrecovered corpses; scenario `dev` checks it. Not yet: bots don't fetch corpses, a mid-floor save doesn't keep the corpse, no paper-gown art, co-op gear hand-over | Medium | none |
| C3 | **Built 2026-12-13:** `CampaignMap` (`data/definitions/campaign_map.gd`; `data/campaign/<id>.tres` + a `maps/<id>.txt` of ASCII rows, legend in the script: S start, X exit, B boss, `"` grass, c/C/t props, ?/n story spots, g/s/v/h pack letters grouped by distance) → `FloorPlan` (rooms are 12x12 chunks; packs roll inside the map's `level_min`-`level_max` zone band). Run one with `--campaign-map=<id>` (no story or quests on it yet). Test map `test_grounds` (128x128, four floors' area, 67 enemies): `test_campaign_map.gd` and the `campaign` smoke suite (the bot clears it and leaves). Perf, headless: ~5.5 ms a frame against ~2.7 on a normal Grounds floor (4,400 nodes vs 1,000), so no chunked fog needed yet; recheck on a GPU with `--perf`. Not yet: huts and Pods in the legend, map-to-map exits, persistence. | Medium | C1 |
| C4 | **Part 1 built 2026-12-13:** `CampaignState` (`systems/run/campaign_state.gd`: its own `user://campaign.json` beside, never instead of, the season save; it wraps a RunState that never persists itself), `--campaign` starts or continues it (automated runs start fresh and never save) on `CampaignState.FIRST_MAP` with Gravemark's rules for now; no strike clock or season bonuses; corpse runs always on (`CorpseRules.active`); Continuity Pods (`*` in a map, `ContinuityPod`: Interact registers it, heals, saves; you wake at the last one; `FloorPlan.pods`); the exit travels to `CampaignMap.next_map` and packs come back on return. **Part 2 built the same day:** a **Campaign** entry (New / Continue; since the Vat, shown only once it's found); a first town, `camp` (The Gatehouse Camp: Pod, a vendor (`$`, the Green Room shop in the open; Retrieval Service, no strike-clock extension), the Gatekeeper (`n` + `CampaignMap.npc`; not Warden Ashby, `CampaignNpc`)) linked by road to the test Grounds and back; quest tickets v0 (`CampaignQuests` over `data/campaign/quests.json`: the giver issues a System AI ticket, kills of one enemy kind on one map advance it, report back for gold and XP; saved in `CampaignState.quests`; shown under TICKETS on the HUD). Campaign runs carry no season storyline (`RunState.campaign`). Scenario `campaign` checks it all. Not yet: saving an unrecovered corpse, its own show-runner voice (Gravemark's barks still play), more ticket kinds (fetch, deliver, talk). **Discovery (Matt, 2026-12-13):** the campaign is found, not offered. A STAFF ONLY room behind the Tavern (`LotLayout.BACK_ROOM`, through the Tavern's far wall) holds the Board's old research lab and Dr. Vask's **Vat** (the Continuity Engine). The door is locked until Vask's machine is repaired (Matt, 2026-12-13): staff the Tavern's bar, and the barman tells you about Dr. Vask and her broken machine. From then on, each season that hasn't given one hides the next **Vat part** (`VaskParts`: Bio-Gel Regulator, Continuity Coil, Memory Spool) on one of its floors (never the first), as an optional side job beside the season's own quest. Pick it up (`VaskPart`, `Profile.find_part`; kept even if the season is lost) and hand it to the barman in the Tavern menu, who passes it on. A season gives at most one part ever, so it takes three different seasons. With the third part in, the barman hands over the staff key. The first Interact plays the System AI's explanation with Vask's report (it works; the Board declined it as too expensive, so seasons stay permadeath) and sets `Profile.campaign_found`; the Vat's menu then grows a new contestant (species picker) or continues the campaign, and the title screen's Campaign entry appears from then on. | Large | C2, C3 |
| C5 | **Prologue + Act 1 *Wychwood*** as the campaign vertical slice; new looks `scientist`, `warden`. **Prologue built 2026-12-16:** `vat_room` (wake in Vask's Vat, System AI intro) -> `service_shaft` (Sewers) -> `camp`, with per-map `intro` dialogue played once. **Two more Prologue maps built 2026-12-21**, so the route is now `vat_room` -> `old_lab` (*The Continuity Department*, level 1, Cubicle Farm tiles: Vask's closed department, night temps nobody told, a floor polisher, and five of her recordings that say what the Engine is, why the Board shelved it and who Ashby is) -> `service_shaft` -> `overflow_drain` (*The Overflow Drain*, levels 2-3, Sewers: a river crossed by three bridges, rolling barrels, rats, a Shift Supervisor at the ladder, and Nell Cray of county drains, who has noticed the River Marrow running into the Dungeon: a seed for Act 2) -> `camp`. The `prologue` smoke suite walks all four. The Wychwood set is ready (C1). **Act 1's first map built 2026-12-19:** the Grounds (`test_grounds`, now *The Hollowmere Grounds*) lead on to `wychwood_edge` (*The Edge of Wychwood*, levels 3-5: Board Hounds with brass tags, a Pod past the stream ford, ruins with a chest), where Tamsin the charcoal-burner says which way Vask went and issues Ticket 0003 against Ashby's hounds; its road leads back to the camp for now. The camp's quest-giver is the Gatekeeper, not a warden, so he isn't confused with Warden Ashby. **Act 1 maps built 2026-12-20** behind the camp's gates (Grounds -> Edge -> Heart -> Lab, each map's exit opening the next gate): `deep_wychwood` (*The Heart of Wychwood*, levels 5-7: standing stones, a stream with fords, a Pod, Warden Ashby's camp with Ashby as the map's boss; Tamsin's Ticket 0004 is to stop him) and `vask_lab` (*Vask's Hidden Lab*, levels 6-8, Cubicle Farm tiles: Board temps and three Middle Managers tagging her equipment; Dr. Vask in person with Ticket 0005). New portraits `scientist` (Vask) and `warden` (Ashby). Still to do: Ashby's own sprite, a lab set of its own, Act 2 | Large | C0, C4 |
| C6 | **Act 2 *Lowfield* built 2026-12-22, Act 3 *Ashgate* built 2026-12-31** (below). Still to do: Act 4 (the Root) and the ending | Content (M8) | C5 |

**Bigger, clearer (2026-12-28, Matt's playtest).** The levels below were rebuilt; `maps/act1.py`, `act2.py` and `act3.py` are the
source, with their words. Since 2026-12-30 each outdoor level is divided into 4-6 large named regions (`region` and `border` in
`maps/compose.py`). The road and what each place is about:

| Place | Its topic, in stages |
|---|---|
| The Hollowmere Grounds | The groundsman; the winch handle (chapel, boathouse); the woods gate (four lamps) |
| The Edge of Wychwood | The Coalers' camp (Tamsin, tinderbox, kilns); the doctor's trail (wheel, cart, docket); the north road (ringing stones) |
| The Heart of Wychwood | The man in the shed; call off the pack; **Warden Ashby**; what Ashby knew: the one hill he hadn't searched |
| The Hollow Hill (new) | The last delivery; power to the hill; knock with a light. Its door is the lab's back stairs |
| Vask's Hidden Lab | Staff only; save the Engine; the back room, where she explains the river: on to Lowfield |
| Thresh's Farm | A day's work; the holes in the fields; the surveyors' picket; the road to Mill Hill |
| Mill Hill | Stop the mill; the Board's belt; **the Threshing Engine**; what's under the hill |
| Floor 31 | Let there be lamps; Mabel's cow; the intake |
| The Pumping Station | Seized solid; shut the sluices; **Head Keeper Penstock**; turn her back round |
| The Canal Quays | Water under the boats (Jessamy's windlass, the lock); a light to steer by (three lamps, and boats leave with each); under the hill (the boom, the count that doesn't add up) |
| The Market Ward | Eleven minutes (where the wagons go); what fell off the wagon; the all-clear (three bells); **the Founder**; everybody out |
| The Hall of Records | Everybody's name (three registers); the strongroom (a light puzzle, the charter's copy); the way up |
| The Boards' Tower | Going up (the lift); what the Board has planned; **Chair Calloway**; the charter |

A stage opens when the one before is done. Tickets come with their place and close there. Coming home, the camp and the
village say what was learned and where the road goes next; at the end of Act 3 it stops there for now.

**Act 2, *Lowfield* (built 2026-12-22).** Vask's Lab opens the camp's fifth gate, to a second hub. Each map's exit
opens the next gate, and a death in Act 2 wakes you in the village.

| Map | Levels | What happens | Quest as first built (now: the table above) | Boss |
|---|---|---|---|---|
| `lowfield`, *Lowfield Village* | hub | Mabel Thresh, Nell Cray and Cobb; Duchess the cow once she's home. People have new lines each time a map is done | none | none |
| `thresh_farm`, *Thresh's Farm* | 9-11 | The Board's surveyors stake each hole the day before it opens | read the survey plan, push hay onto the soft ground | none (Land Surveyors lead) |
| `mill_hill`, *Mill Hill* | 10-12 | Every stake on the plan points at the hill | talk to Pell, pull the mill's clutch | The Threshing Engine (*The Harvest*) |
| `floor_31`, *Floor 31, Feature: Rustic* | 11-12 | The swallowed fields, in the dark. The river isn't being drunk, it is being fed to the Dungeon | find the bell, fetch Duchess, turn the light onto the sun lock (a haystack is in its way) | none |
| `pumping_station`, *The Pumping Station* | 12-14 | Shut the three sluices and the Dungeon stops growing, for now | talk to Nell, turn the three wheels in order | Head Keeper Penstock (*Water Hammer*) |

Tickets 0006-0009 go with them (`quests.json`). Act 3 picks up what it left open: the Dungeon had already had enough
water for one more floor, Ashgate is being cleared out for it, and Calloway holds the Board's founding charter.

**Act 3, *Last Lamps* (built 2026-12-31).** The Pumping Station opens Lowfield's city road, to a third hub. The question of
the act is who gets left behind, and everybody in it has a small answer: Wren Cray leaves one lamp lit for whoever is last.

| Map | Levels | What happens | Boss |
|---|---|---|---|
| `ashgate`, *The Old Quarter* | hub | Wren the lamplighter, who hasn't spoken to her sister Nell in nine years; Mrs Abara's bakery; Pip, waiting for her dad. People come and go with the story (`needs` / `until` on `folk`) | none |
| `canal_quays` | 13-15 | Sixty boats of families, a shut lock and a dark quay. 312 people get away; the Board's count says 40,000 live here | none (Watch Sergeants lead) |
| `market_ward` | 14-16 | The wagons to Marrowbridge are back in eleven minutes, because they only go as far as the cellars of the Exchange | The Founder (*The Grand Opening*) |
| `hall_of_records` | 15-17 | The registers are being pulped. The Dungeon has only ever counted people; it asks to hear the names. The charter says it can't refuse, and may not ask for help | none |
| `boards_tower` | 16-18 | Calloway lost her own family to the Dungeon and decided somebody ought to choose. The charter comes off the wall | Chair Calloway (*Vacant Possession*) |

**The city's look (redone 2026-12-31;** Matt: "try harder on the visual city design"**).** Midnight, rain and gaslight, from the
mockup in `docs/art/20261209_seasoncontent/sets/ashgate_mockup.png`: brick terraces with shops and pubs (`Terrace`), pitched
slate roofs, a clock tower in Lamp Square, kerbs and wet setts, and `NightLight` over all of it. Lamps stand in order
(Matt: "lamp posts should make sense in their arrangement"): pairs along the streets, a pair at each end of a bridge, the corners
of a square. The north quay starts dark, and each lamp you light brings its stretch on. Judge it with a
`--open=stand --stand-at=X,Y` picture, never an `--overview` one, which has the lighting off.

Tickets 0010-0013. **Left open for Act 4:** back in the Old Quarter the Dungeon can speak freely to whoever holds the charter. Burn
it and it stops, every floor at once; keep it and it is yours, and it doesn't trust how hard it tries. Nobody has to decide tonight.
The Continuity secrets `board_lift` and `charter_clue` each add somebody or something to the tower and the hall.

**Since 2026-12-21:** each map plays at its own `depth` (loot, finishers, promotions), a subclass is offered at the
exit of any map of depth 3 or more (`Promotion.due_in_campaign`), and the pause menu's Journal retells the story from
each map's `journal` / `journal_done`. Act 1 ends on Ticket 0005: the Engine runs off the River Marrow, the river is
dropping, and Act 2 follows it towards Ashgate.

**Towards fifteen hours (2027-01-01).** Matt wants the campaign to last about fifteen hours and chose six acts of eight levels; it was
measured at under four. The full plan (levels, bosses, side places, order of work) is the Claude Doc linked from the pull request.
Built so far, step 1, the groundwork:
- **Side places**: a short, optional visit through a door on a level (`sides` / `side_of`). The party comes back out to the same spot with
  the level as they left it, nothing in the story waits for one, and each gives something you can't get elsewhere. The first is *The
  Ice House* by the Black Lake: Clem, the under-cook, has been keeping the family's last dinner cold, and gives you his mitts.
- **A level's own creatures** (`cast`), so eight levels an act don't share four enemies.
- **The camp** is wider. Two stretches of its north wall and one of its west wall are kept for Act 1's new gates.
- **Old saves carry on**: the next place is the first one after the furthest you have finished, so a level added behind you is there to
  visit but never holds you up.
- **Times**: the Journal says how long each level took you, and a person's run notes carry it too (`CampaignClock`; an idle two minutes
  stops the clock).

## 7. Decisions (2026-12-09)
1. Ending: **the player chooses** between burning it down and taking the charter.
2. Retired roguelike contestants **can** be brought back to start a campaign.
3. Tavern menu: **one item per season**.
4. Build the Tavern before M7: **yes** (C0 done). Wychwood (C1) waits.
5. Campaign difficulty **scales by zone** (fixed per map, Diablo II style), not by your level.
