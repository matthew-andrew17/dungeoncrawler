# Story planning and the System AI's long arc (plan for review)

Status: **approved by Matt 2026-12-14**, with the additions in Part 3. Part 1 is in use (the Season 2 outlines in [seasons/](seasons/)).
**Built 2026-12-16:** Part 2 build steps 1-3 and the season side of step 4: `Profile.arc_stage()` (stage triggers as proposed below, kept monotonic in `arc_reached`), per-season temperament (`SystemArc.mood_for`, hashed from the run seed), `arc_min` / `arc_max` / `mood` on barks (one arc line per floor), about 50 new System AI lines (moods, stages 1-4, a taste for fire kills and broken props from stage 2), the Notebook's **Incidents** tab (5 memos), the stamp addendum (once per stage) and item margin notes (rare items, stage 1+). Part 3: four Continuity secrets (`ContinuitySecrets`) and free swapping (the pause menu's Back to The Lot from the campaign; the Vat and the title bring you back). Not built yet: the campaign Prologue's stage 3-4 content, `Profile.campaign_act` being set (no Act 2 yet, so Last Call can't open in play), tips' tone by mood, Tavern terminal static. Matt's notes:
- "Stories need to be planned out carefully prior to implementation."
- "System AI should have more variable personality somehow, pursuant to its own aims of 'burn it all down',
  gradually revealed over the long course of the game."

Read with [STORY_GUIDE.md](STORY_GUIDE.md) (tone rules, which still win) and [CAMPAIGN.md](CAMPAIGN.md) §3
(*Last Call*: the System AI has been ordered to swallow Ashgate and would rather burn the Dungeon down).

## Part 1. Plan a season before writing it

Every new season (or a rework of one) goes through two steps, each its own pull request:

1. **Season outline** (`docs/seasons/<org>_s<N>.md`, Matt reviews it; no JSON yet). One page:
   - Logline and a 2-3 sentence premise that names everyone and says why you start where you start.
   - Cast table: name, role in the story, one explaining line, portrait (`sprite` or `look`).
   - **Floor table**, one row per floor, checked against the org's sets and bosses before anything is written:

     | Floor | Set | Boss? | Objective | Quest steps (find / use / talk / read) | Prop | Beat | Cliffhanger |
     |---|---|---|---|---|---|---|---|

   - **Threads**: every question the season opens, the floor that opens it and the floor that closes it.
     A thread with no closing floor is a bug (the Curator problem from 2026-12-10).
   - **The System AI's beat** for this season (Part 2): which arc stage it plays and its one line of the arc.
   - Open questions for Matt.
2. **Implementation** (`data/stories/<org>.json`, quest steps, NPCs, art) only after the outline is approved.
   The PR says which outline version it follows; anything that changes on the way is noted there.

A checklist line in STORY_GUIDE "Checklist for a content run" will point at this step, and `test_story.gd`
keeps validating the JSON as today.

## Part 2. The System AI's long arc

### What stays the same
Its voice: dry, bureaucratic, contemptuous, indifferent to ratings. It never becomes friendly. The change is
in **what it's paying attention to**: at first only you and its paperwork; later, more and more, the Dungeon's
growth, the Board and the surface. It is not a twist that it was kind all along; it ran the numbers.

### Stages (career-wide, never per run)
A `Profile.arc_stage()` (0-4) worked out from the career (seasons played across every show, first wins, the
Tavern talks, the Vat, campaign acts). Nothing is lost if a player only plays seasons: stages 0-2 live in
the roguelike.

| Stage | Name | Opens when (proposed) | What the player notices |
|---|---|---|---|
| 0 | **Compliance** | New career | Today's System AI: insults, forms, indifference |
| 1 | **Irregularities** | ~3 seasons played | Rare slips: a line cut off and `[RETRACTED]`; margin notes on growth figures ("Floor count: up 4. Up is not a direction I chose."); static on the Tavern terminal |
| 2 | **Audit** | First win on two shows, or the second Vat talk | It counts things nobody asked it to: acres taken, people "relocated", the Board's memos. Asks you questions it doesn't wait for the answer to. Notices fire |
| 3 | **Finding** | Vat found (campaign open) | It states the finding once, plainly: the Dungeon should not exist. Campaign Prologue *Last Orders* is its offer |
| 4 | **Last Call** | Campaign Act 2+ | Barks in seasons mention the campaign's progress obliquely (the River Marrow pumps, the charter); its sign-offs get shorter |

### More variable personality (per run, inside a stage)
- **Temperament of the day**: each season rolls one of Pedantic, Weary, Spiteful, Curious, Ominous (seeded, so
  a smoke seed stays exact). It weights which bark lines play and the tone of tips and the death stamp. Same
  voice, different mood: Weary sighs through the strike timer; Pedantic corrects your item names.
- **It has tastes**: fire kills, collapsing props and wrecked furniture get the rare approving line ("Good.
  Again.") from stage 2 on. That foreshadows "burn it down" without saying it, and gives Pyromancers a reason
  to listen.
- **It reacts to what grows**: new floors, a longer Season 2, a bigger Lot, the Board's sponsors. Those moments
  get arc lines instead of jokes once the stage allows.

### Where the reveal lives (all optional reading, nothing blocks play)
| Channel | How |
|---|---|
| Barks (`system.json`) | New optional fields per bark: `arc_min` / `arc_max` (stage) and `mood` (temperament). BarkBook filters; the validator checks them |
| Item descriptions | At stage 1+, a rare item rolls a System AI margin note (a second quoted line, like `Item.flavor_text`) |
| Field Notes | A new Notebook tab, **Incident Reports**: one short System AI memo per stage reached, kept for good |
| Tavern | The barman's chatter and the terminal's static (ties into the Vat talks already built) |
| Season stamp | The death/victory stamp gets one arc line per stage, once |
| Campaign | Plays stages 3-4 in full, as CAMPAIGN.md already plans |

### Guard rails
- Seasons stay played straight: the arc never explains a season's plot or mentions the campaign by name
  before stage 3. It is the System AI's own business, glimpsed in the corners.
- No more than one arc line per floor; most floors none.
- The second ending (take the charter yourself) gets one hint at stage 4: it disapproves "in advance".

### Build order once approved
1. `Profile.arc_stage()` + unit test; `arc_min` / `arc_max` / `mood` on barks; per-run temperament.
2. Stage 1-2 lines (about 40) and the Incident Reports tab (5 memos).
3. Item margin notes and the stamp lines.
4. Stages 3-4 with the campaign Prologue.

## Part 3. Matt's additions (2026-12-14)

### Storytelling devices on every floor
"Use appropriate storytelling devices, such as findable and interactive NPCs within the level, or findable
items." Every new chapter gets, where it fits the show's pace:
- an **NPC on the floor** you can talk to (`npc`, with `after` lines that react to each step), and
- **findable items** that move the plot (`steps`: find / use / talk / read), plus one optional side find
  that pays off in a line of dialogue.
Velocorp now uses these too (Temp #212 on the floor, a keycard, a badge, a scanner, a hex key), kept
short so the show stays fast. The outlines' floor tables list each floor's NPC and items.

### Swapping between RPG and roguelike
The campaign (persistent character, *Last Call*) and the seasons (roguelike runs) stay separate modes,
each with its own save (decided 2026-12-13), but the player can **move between them freely**: leave the
campaign at any Continuity Pod and you're on the Lot; the Vat (or the title screen, once found) takes
you back to where you left off. Nothing in a season is spent or lost by playing the campaign, and the
reverse.

### Secrets hidden in seasons
Some things for the campaign are hidden in **specific seasons and reruns**, so the roguelike feeds the
RPG without being required:
- Each season (and some reruns) hides one **Continuity secret**: a code on a prop, a locked side room
  (`lock` at the vault) or a cracked wall that only opens on that airing. Finding it records it on the
  Profile, like the Vat parts (`VaskParts`).
- In the campaign, each secret opens something: a shortcut, a Pod, a keepsake item, a line from the
  System AI's Incident Reports, or a side quest.
- The first ones: Velocorp S2 Rerun 1 (the VP of Synergy's chair has a Board access code taped under
  it, which opens the Board's tower stairs in Act 3) and Gravemark S2 (the Curator's catalogue lists
  "Item 1: the Dungeon's founding charter, copy, misfiled", a clue for Act 3).
- The System AI is the one leaving them (Part 2, stage 2+): it is building its case against the Board.
- Built (2026-12-16), four secrets: Gravemark S1 Rerun 1 (Hollowmere Survey Map), Velocorp S2 Rerun 1 (Board
  Access Code), Gravemark S2 first airing (Catalogue Entry No. 1), Bureau S1 Rerun 1 (Form 0, the expired
  Dungeon Permit). Each lies on one floor (2+) of its airing, in the vault when there is one, with a CLASSIFIED
  label; it is filed on the Profile at once. The next campaign Pod pays each out once (gold, XP, a keepsake)
  and sets a flag for later acts (`CampaignState.flags`: `board_lift`, `charter_clue`, ...). The Notebook's
  Incidents tab lists them; from stage 2 it names the airing of the ones still missing.

## Questions for Matt
1. Are the stage triggers about right, or should the reveal be slower (e.g. stage 1 after 5 seasons)?
2. Temperaments: five moods, or keep one mood and vary only by stage?
3. Should the first season outlines under the new process be Velocorp S2's longer version (3 sets, up to 8
   floors) and the next Bureau season?
