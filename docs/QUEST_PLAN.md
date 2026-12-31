# Quest plan: upping the storytelling (Hollowmere first)

Status: **built, 2026-12-13** (Matt chose "main steps lock the exit"). Section 5 lists where the build
differs from the plan below. Matt's note (2026-12-12): "I still think the
Hollowmere story needs work. The NPC helps things, but the quest should feel more questy: maybe you have to
find the key and the portrait? Velocorp is OK as the story is simple, and that suits a fast-paced show."

Read [STORY_GUIDE.md](STORY_GUIDE.md) first; its tone rules still apply to every line below.

## 1. What is wrong today
Every chapter is one glowing page on the floor. You walk over it, a dialogue plays, and the floor is the same
whether you found it or not. Hollowmere tells a mystery (letter, portrait, ledger, crypt, timesheet, deed),
but the player never *does* anything with the clues:
- **The objective promises more than the floor has.** Floor 2 says "find the portrait *and* the restorer's
  report", but the only thing on the floor is the report. The portrait, the key and the locked study are all
  things we talk about and never show.
- **Nothing depends on anything.** A clue never opens a door, changes what a character says or unlocks the
  next step, so the story feels like reading, not questing.
- **Clues are optional, but later lines assume them.** On floor 4 Edmund says "You read the ledger, then",
  even if you never found it.
- **The Intern is a hint box.** His lines are the same however far you've got, and he never asks you for
  anything or reacts to what you found.
- **Leftover show-meta from before the rewrite** works against the straight story: the finale boss is
  *Lady Hollowmere, Award Bait* (her description is about Oscar clips and "charging the camera"), the Curator's
  description still says it "arranges heirlooms" rather than guarding the crypt stair, a manor mob is the
  *Brooding Heir* (confusing when the plot is a hunt for the missing heir), the premiere cast puts "The Intern:
  nobody remembers hiring him" next to "nobody ever looks at the staff" (it gives the twist away), and the
  player's cast role is "The Contestant" in a story where everyone calls you *the finder*.

## 2. The rule for slow shows (Gravemark and later story-led shows)
- **A chapter is a short quest, not a pickup.** Two to four steps per floor, shown as a checklist under the
  GOAL. At least one step uses something (a key on a lock, solvent on a painting, a ledger shown to someone),
  and at least one involves a character (talk, deliver, confront).
- **Clues are things in the world, not only pages.** A portrait on the wall, a locked study door, a winding
  key, footprints on the floor. The document is the payoff of the steps, not the whole quest.
- **The main steps open the way on.** The exit stays shut (in-world: a locked door, a stuck dumbwaiter, the
  crypt gate) until the chapter's main steps are done. Side steps pay loot and extra lines.
- **Characters react to progress.** An NPC's lines change after each step, and a later chapter only refers to
  what the player has certainly done (main steps).
- **Velocorp stays as it is**: one memo per floor, never a lock. Fast shows keep fast stories. A show opts in
  with `OrgDefinition.story_quests`.

## 3. Hollowmere, floor by floor
The plot, cast and ending stay the same (the curse, Edmund hiding as the Intern, the Curator, the clause,
"don't sign"). What changes is how you find each piece. M = main step (opens the exit), S = side step.

| Floor | Set | Steps | The exit |
|---|---|---|---|
| 1 The Letter | Manor | M Talk to the Intern ("the young master's letter is in the study; Her Ladyship keeps the key on her chatelaine, which she threw at a footman"). M Find the **Study Key** (carried by a Period Footman pack leader, or dropped in the dining hall). M Unlock **The Locked Study** (the vault room behind a real locked door) and read Edmund's letter. | The main stair is "closed for the evening"; the letter names the servants' stair. |
| 2 Portrait No. 14 | Manor | M Find **Portrait No. 14** in the gallery (a wall prop: a boy with his face painted out). M Find the **restorer's solvent** (in the conservatory, guarded). M Use the solvent on the portrait: the face comes back and the boy is holding a **brass winding key**. The restorer's report is the reveal document. S Show the uncovered portrait to the Intern: he goes pale and asks you to stop looking at his hands. | Unlocked by the gallery's key cabinet, which opens once the portrait is cleaned. |
| 3 The Staff Ledger | Manor | M Find **the butler's ledger** below stairs. M Find **the winding key** where the Intern left it, with a note ("Gone down. Don't follow. Please."). Boss: the Curator guards the crypt stair; it is overdue for winding, and with the key in your pocket it fights you rather than letting you pass. S Wind the Curator after it falls (a short boss-fall beat that frees the stair politely). | The crypt stair, behind the Curator. |
| 4 The Family Crypt | Ossuary | M Talk to **Edmund** (unmasked): he begs you not to tell Mother and asks for her orders before she finds you. M Find Lady Hollowmere's **empty tomb** ("NOT YET") and her orders to the staff. M Bring the orders back to Edmund: he reads them, and says there is an old deed further in with a clause he's never been brave enough to read. | The ossuary gate, which Edmund opens with the winding key. |
| 5 Final Timesheet | Ossuary | M Follow **Edmund's footprints** (a trail of floor decals from the start to a tomb). M Read his last timesheet (the clause). S Find the **missing page of the deed** in a sealed reliquary (cracked wall) for a better box and an extra line in the finale. | The bone lift, which only goes down once the clause is read. |
| 6 The Deed | Ossuary | Boss: Lady Hollowmere with the deed and the pen. Before the fight, a one-off **choice**: *Refuse* (the fight, and the real ending) or *Sign* (a short joke ending: you inherit the house, its debts and the gravy boat, she dies at once, and the System AI files you as the new undying head of the family; the season counts as lost). | - |

Small fixes that ride along with the rework (all System AI or story voice, no show-meta):
- Lady Hollowmere's boss name becomes **Lady Hollowmere, Not Yet Dead**; her description is about the curse,
  the deed and the pen. The Curator's description says it guards the crypt stair and is wound every season.
- The *Brooding Heir* mob becomes the **Brooding Cousin** (the family has plenty of those).
- Premiere cast: The Intern's line no longer hints at the twist, and "You" is **The Finder**.
- Every later line that assumes a clue refers only to a main step.

## 4. What the engine needs
Built so that other shows can use it, in this order:
1. **Quest steps in the story data.** A chapter gains `steps`: `[{id, label, kind, item?, at?, requires?,
   main, reward?, dialogue?}]`. Kinds: `find` (an item placed on the floor or carried by a pack leader), `use`
   (use a carried item on a world prop: a lock, a portrait), `talk` (an NPC, with lines per step), `deliver`
   (bring an item to an NPC), `follow` (a trail), `read` (today's document). `StoryBook.validate` checks ids,
   `requires`, kinds, that every `use` and `deliver` has an earlier `find`, and that main steps form a path.
2. **Placement.** `FloorGenerator` places one cell per step (hashed like `_place_story`, so seeds don't shift),
   with `at` choosing the room: a `vault`, a prefab id (`portrait_gallery`, `conservatory`), a pack leader or the start.
3. **Quest props.** `StoryProp` grows kinds for keys, solvent and portraits, plus a `QuestLock` (a door or
   gate that opens through `ArenaMap.open_cell`, like `SecretWall`) and footprint decals on `FloorDecals`.
4. **Progress.** `RunState.story_steps` (per depth, saved), `EventBus.story_step`, the GOAL panel and the
   Quests tab as a checklist with ticks, and `StoryNpc` lines keyed by step.
5. **The exit lock.** With `OrgDefinition.story_quests`, the stairs refuse until the main steps are done
   (the same pattern as banked level-ups). Bots need a `BotBrain` goal that walks to the next step, so the
   `gravemark` smoke suite keeps covering a full season; until that lands, automated runs skip the lock.
6. **The choice.** A two-option `StoryDialogue` card on the last chapter (`choice`), with the sign ending as
   its own short `finale_dialogue`.

Tests: `test_story.gd` validates steps; a `show` scenario check walks a Hollowmere floor's steps in order with
real interacts; the `gravemark` smoke suite stays green with the bot goal.

## 5. As built (2026-12-13)
- **Data:** a chapter's `steps` (`QuestLog`, validated by `StoryBook.validate`); an npc's `after` (step id ->
  lines); a dialogue line's `choice` (two options, `key` + `label`) and the chapter's `sign_dialogue`.
  `at` is `start`, `combat`, `far`, `vault`, `prefab:<room id>` or `near:<step id>`.
- **No `OrgDefinition.story_quests`:** a chapter with steps is a quest, so the show opts in through its story.
- **Scene:** `QuestTracker` (floor checkpoint `quest`, side steps pay `story_box`), `QuestItem`, `QuestTarget`,
  `QuestLock` (the vault's doorways, its packs removed), `QuestTrail`, `StoryProp.read_step`, the HUD's
  `QuestPanel` and the Quests tab checklist. The stairs refuse until the main steps are done; bots follow
  `QuestTracker.bot_goal()` once the floor is clear, so the `gravemark` smoke suite plays the quests.
- **Content changes from section 3:** floor 3's second step is *show the Intern the ledger* (he hands over
  the winding key), with his wages tin as the side step; floor 5's exit step is *wind open the crypt gate*
  back at the start; the floor-6 choice is on Lady Hollowmere's opening line (Refuse, or Sign: her
  `sign_dialogue`, then the run ends, "terminated by a fountain pen").
- Show-meta cleanup (2026-12-13): room names played straight ("Library of Unread Wills", "Founders' Crypt",
  "Reliquary of Small Bones"...), the Script Doctor is now *The Resurrectionist* (same id and sprite), and both
  biome blurbs lost their production jokes.
  The crypt's roster went the same way: Background Extra -> *Interred Relation*, Method Actor -> *Crypt
  Warden*, the Governess and Acolyte lost their show jokes, and all of them moved to the Household family.
  New mobs from the CONCEPTS backlog: Dust-Sheet Phantom (manor, spitter fan), Crypt Bat (ossuary, grunt
  double) and Bone Golem (ossuary, grunt slam), painted in `art/enemy_art.py`.

## 6. After Hollowmere
- Write Gravemark Season 2 (*The Reading of the Will*, [CONCEPTS.md](CONCEPTS.md) §2) with steps from the start.
- The campaign's quests (C4 in [CAMPAIGN.md](CAMPAIGN.md)) reuse the same step data.
- Velocorp stays one memo per floor. (Since 2026-12-20 its Season 2 has quests too.)

## 7. Puzzles (2026-12-20 and 2026-12-22)
Fetch quests get dull, so steps can be puzzles. `sequence` and `timed` came first; 2026-12-22 added:
- **`push`:** lean on a crate and it slides one cell. Each crate has its own plate (matching pips and colour). Crates only move on
  ground that is clear all round, so none can be jammed in a corner or block a door: no reset button is needed.
- **`beam`:** a lamp, one to three mirrors and a target. Interact turns a mirror a quarter; the light is drawn at once, so
  a turn shows what it did. Walls stop light, people and furniture don't.
- **A `blocker`** (2026-12-23, since turning mirrors alone was over too soon): something heavy stands in a beam's light and has to be
  shoved out of it. It has no plate, anywhere off the light will do, and it can be shoved back in.

**Clues** (Matt's playtest, 2026-12-31: nothing but the map said which Hollowmere lamp came next). A puzzle's `clue` is said once and
then stays under its step on the HUD and in the pause menu until it's done. The map marks every part still to work, all alike.
On a campaign map a sequence can also have a `clue_look`: a thing standing among the parts that shows the order (the
North Lawn's sundial carries the same four signs as the lamps, and lights one for each lamp done).

| Show | Chapter | Puzzle |
|---|---|---|
| Velocorp S2 | 3 *Inventory* | push Gordon's pallets onto the weighbridge |
| Velocorp S2 | 6 *Follow the Arrows* | aim the display spotlight at the price desk, past a flat-pack box |
| Gravemark S1 | 4 *The Family Crypt* | light the lock on Lady Hollowmere's tomb |
| Gravemark S2 | 5 *The Back Stairs* | bring noon to the Curator's sundial, past an occupied dust sheet |
| Gravemark S2 | 7 *The Cold Store* | push Cook's three barrels onto the counterweight |
| Bureau S1 | 4 *Not On Any Map* | push the Foreman's bricks onto their marks |

## 8. Campaign maps
A `CampaignMap` runs the same `steps`, placed by hand with `step_marks` (AGENTS.md "New campaign map"). Its exit waits on the main
steps, the pause menu's Journal lists them, and what's done outlasts a death or a trip to the hub.

## 9. Quest items (2026-12-28)

A step's `item` is what doing it puts in your hands, and `icon` is its picture (`QuestItemArtMeta`, painted in
`art/quest_item_art.py`). `find` steps pick it up; puzzles and `talk` steps hand it over. `look` is only for the things
you work (locks, taps, stamps, plates). A document's picture is its kind's (`doc_letter`, `doc_ledger`...) unless its `prop`
names an `icon` (the will, Harold's clipboard, the price list). Give a new item its own picture: telling the
scullery key from the boathouse key at a glance is the point.
