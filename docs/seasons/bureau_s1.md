# Season outline: The Bureau Season 1, *The Annual Inspection* (5 floors, quest pass)

Status: **approved 2026-12-18 ("Build as outlined") and built.** The Foreman wears the existing NPC outfit for now. Matt (2026-12-18): "make bureau a slow show
around quests." The season is built, but it was written before quests existed, with one report per floor.
This outline adds quests in the QUEST_PLAN shape and keeps the plot, props, dialogue and bosses as they are.
Process: [../STORY_ARC_PLAN.md](../STORY_ARC_PLAN.md) Part 1. No JSON changes until approved.

**Logline, premise and route:** unchanged. Archive 1-3 (the Great File guards the Clerk's desk on 3) >
Condemned Wing 4-5 (finale: the Clerk of Records with the Great Stamp). Form 7B (`Contracts`) stays as the
show's side objective; the quests are the plot.

## Cast (two new roles)
| Name | Role | Line | Portrait |
|---|---|---|---|
| Mavis Penhallow | **New.** Junior Archivist | The Clerk's assistant for forty-one years, still on probation. Knows where everything in the Archive is, because she filed it. | `intern` look |
| The Foreman | **New.** Site foreman, 1712 | Started the Condemned Wing in 1712 and is two weeks from finishing it. Has been for three hundred years. | `facilities` look |

Everyone else is unchanged (Prudence Vellum hosts; Harold Bligh, the Clerk of Records, the Great File, the
System AI, You).

## Floors
Quests follow QUEST_PLAN: 2-4 steps per floor, at least one *use* and one character, and the main steps open
the exit. Side steps are marked (side); no later line assumes one.

| Floor | Set | Boss? | Objective (rewritten to match) | Steps | Character on the floor | Prop |
|---|---|---|---|---|---|---|
| 1 *Form 7B* | Archive | | Get a reader's pass from the front desk, get into the Reading Room and find Harold's last report. | **talk** to Mavis at the front desk (she can't issue a pass without the Clerk's stamp, but Harold left his visitor's pass in the returns trolley); **find** Harold's visitor's pass (far); **use** it on the Reading Room gate; **read** his last report. (side) **find** Harold's packed lunch, untouched. | Mavis: nervous, helpful, never says the Clerk's name above a whisper | Form 7B: Floor B-1 (as built) |
| 2 *Pre-Approved* | Archive | | Find the index card for "Inspections, future", open the rolling stacks and find what was filed after Harold. | **find** the misfiled index card; **use** it at the rolling stacks' crank (opens the aisle); **read** Form 7B, next year; **talk** to Mavis, who admits she stamps the future inspections, on the Clerk's orders, every Tuesday | Mavis again, more nervous | Form 7B, next year (as built) |
| 3 *The Clerk's Desk* | Archive | The Great File | Take a number, get the Clerk's lift to the bottom of the Archive and find Harold's file at the desk. | **find** a Take-a-Number ticket (number 1,712); **use** it at the Now Serving board, which calls the lift; **read** Harold's personnel file at the desk; then the Great File (boss, as built). (side) **talk** to Mavis, who quietly hands in her own complaint | Mavis | Personnel File: H. Bligh (as built) |
| 4 *Not On Any Map* | Condemned Wing | | Find the site foreman, get into the site office and find the wing's building permit. | **talk** to the Foreman (he'll show anyone the permit who signs for his delivery); **find** the delivery note, three hundred years overdue (far); **use** it on the site office door; **read** the Building Permit, 1712 | The Foreman: cheerful, covered in dust, "two more weeks" | Building Permit, 1712 (as built) |
| 5 *Shelf 9* | Condemned Wing | The Clerk of Records | Cross the Wing to Shelf 9, free Harold and fail the Clerk of Records. | none: the finale stays a straight run to the boss, like the other shows' last floors | | Harold's Clipboard (as built) |

## Threads
| Thread | Opens | Closes |
|---|---|---|
| Where is Harold? | 1 (the report isn't in his handwriting) | 3 (filed on Shelf 9) and 5 (freed) |
| Who stamps everything PASSED? | 2 (Mavis, on orders) | 3 (the Clerk's own words) and the finale |
| Mavis | 1 | 3 (her complaint, side) and the finale: one new line for her in `finale_dialogue` |
| The Wing that was never finished | 3 (the door) | 4 (the Foreman, the permit) and the finale |

**System AI arc beat:** stage 1 at most. One aside on floor 2 about the System AI also having been "pre-approved".

## Engine and art work
- Two cast entries and four floors of `steps` and `npc` in `data/stories/bureau.json`; `test_quest.gd` and
  `test_story.gd` check placement and lines.
- Quest item looks reuse `QuestLog.LOOKS`: pass and ticket = `note`, gate = `gate`, stacks crank = `lock`,
  Now Serving board = `lift`, site office door = `lock`.
- NPCs: `StoryBook.NPC_OUTFITS` only has `intern`. Mavis wears it. The Foreman needs a hard-hat outfit
  (one costume on the NPC rig) or wears the intern outfit for now (question 2).

## Questions for Matt
1. Is Mavis, the Clerk's assistant who has been stamping future inspections on his orders, the right helper?
2. The Foreman: paint a hard-hat NPC outfit for him, or use the existing outfit for now?
3. Keep the finale floor without quest steps, like the other shows' last floors?
