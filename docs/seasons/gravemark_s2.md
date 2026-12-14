# Season outline: Gravemark Season 2, *The Reading of the Will* (8 floors)

Status: **approved 2026-12-14 and built**: every new floor has an NPC and findable items (STORY_ARC_PLAN Part 3). The season already has three sets (Grounds, Manor,
Kitchens) over 6 floors; this stretches it to 8. Process: [../STORY_ARC_PLAN.md](../STORY_ARC_PLAN.md)
Part 1. No JSON changes until approved.

**Logline and premise:** unchanged.

**Route:** Grounds 1-2 > Hollowmere Manor 3-5 > Kitchens 6-8 (finale). The Manor gains one floor and the
Kitchens gain one.

## Cast
Unchanged (Viktor, Lady Hollowmere, Mr. Thrushwood, Cousin Percival, Edmund, the Topiary Dragon, the Ossuary
Curator, You). The Curator's role line changes to say why he is in the house (below).

## Floors
Quests follow QUEST_PLAN: 2-4 steps per floor, one *use*, one character, and the main steps open the exit.

| Floor | Set | Boss? | Objective | Steps (find / use / talk / read) | Prop | Change |
|---|---|---|---|---|---|---|
| 1 | Grounds | | Cross the grounds and find the summons in the boathouse. | as built | Summons | unchanged |
| 2 | Grounds | Topiary Dragon | Find the knot garden and the empty grave. | as built | Note on the headstone | unchanged |
| 3 | Manor | | Find the will before midnight. | as built | The Will | unchanged |
| 4 | Manor | | Search upstairs for the missing relatives and find the solicitor's bill. | as built | Thrushwood invoice | No longer the boss floor: the Curator moves to 5, so its boss line moves too |
| 5 | Manor | Ossuary Curator | **New.** *The Back Stairs*: follow the labels down the back stairs and find who is cataloguing the relatives. | find the catalogue key (Edmund knows where); **use** it on the specimen cabinet; **read** the Curator's catalogue ("Relative, minor, slightly damp"); talk to Percival, filed under P | The Curator's Catalogue of the Hollowmere Collection | The Curator has been "acquiring" relatives for the family museum because the will leaves the house to whoever holds the gravy boat, and he wants the collection kept together. His fall (`boss_dialogue`) points below stairs: "the gravy boat went to be washed" |
| 6 | Kitchens | | Go down to the old kitchens, get into the scullery, find the gravy boat's instructions. | as built | Scullery Instructions, 1806 | unchanged |
| 7 | Kitchens | | **New.** *The Cold Store*: get into the ice house and bring the frozen relatives round before dawn. | find the ice-house key in the cook's ledger; **use** it; **talk** to Thrushwood (he is billing the frozen relatives by the hour); find the warming pan (side) | The Cook's Ledger, 1806 ("gravy: do not let it set") | The trail shows the gravy itself has been taking people. That sets up floor 8 |
| 8 | Kitchens | The Gravy | Reach the great sink, free the relatives, wash the gravy boat before dawn. | as built | The Scullery Maid's Resignation | unchanged |

## Threads
| Thread | Opens | Closes |
|---|---|---|
| Who is taking the relatives? | 3 | 5 (the Curator took some) and 7-8 (the Gravy took the rest) |
| Where did the gravy boat go? | 4 | 5 (sent to be washed) and 8 (washed) |
| Thrushwood's bill | 4 | 7 (he tries to bill the frozen) and finale |
| Edmund walked out | 4 | 5 (he knows the back stairs) and finale (unchanged) |

**System AI arc beat:** stage 1 at most. One aside on floor 7 about the house "filing" relatives the way it
files floors.

## Engine work this needs
The same season-level `floors` / per-floor `biomes` as Velocorp S2. Moving the Curator's boss beat from
floor 4 to 5 follows from the set split (Manor 3-5).

## Questions for Matt
1. Is the Curator collecting relatives for a family museum the right reason for him being in the house?
2. Should the Cold Store floor be a straight quest floor, or should it also have a timed "thaw them before
   dawn" step?
