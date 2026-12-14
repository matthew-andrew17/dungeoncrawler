# Story planning and the System AI's long arc (plan for review)

Status: **proposal**, from the Steam Deck playtest notes of 2026-12-13. Nothing here is built yet. Matt's notes:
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

## Questions for Matt
1. Are the stage triggers about right, or should the reveal be slower (e.g. stage 1 after 5 seasons)?
2. Temperaments: five moods, or keep one mood and vary only by stage?
3. Should the first season outlines under the new process be Velocorp S2's longer version (3 sets, up to 8
   floors) and the next Bureau season?
