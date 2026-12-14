# Season outline: Velocorp Season 2, *Asset Recovery* (8 floors, 3 sets)

Status: **approved 2026-12-14 and built**: every new floor has an NPC and findable items (STORY_ARC_PLAN Part 3). Matt picked "Both Season 2s" to grow to three sets
and up to 8 floors. The process is in [../STORY_ARC_PLAN.md](../STORY_ARC_PLAN.md) Part 1. No JSON
changes until this is approved.

**Logline (unchanged):** Velocorp bought every chair in the dungeon. Facilities is selling them.

**Premise (one sentence added for the new set):** Last season Velocorp bought Dungeon Management, which
turned out to mean its furniture and 400 temps on lifetime contracts. Nobody told Facilities. Gordon, the
Facilities Manager, has stripped head office bare, crated it and sent it down the freight lift to a
liquidation sale in the Showroom, the flat-pack warehouse where the dungeon's monsters furnish their lairs.
*Chad sends you into the empty head office to find out where it all went, and to get Velocorp's chairs back
before the last pallet is sold.*

**Route:** Cubicle Farm (head office, stripped) 1-2 > Loading Docks 3-5 > Showroom 6-8 (finale).

**Why the Cubicle Farm:** it is head office, the place the furniture was taken *from*, so the season now
starts at the scene of the crime and follows the crates down. It reuses the existing set and boss, so the
work is story, not art. The alternative is a brand-new set (see the questions at the end).

## Cast (one new role, the rest unchanged)
| Name | Role | Line | Portrait |
|---|---|---|---|
| Chad | Velocorp's Executive Producer (host) | unchanged | existing |
| Gordon from Facilities | Dungeon Management: Facilities | unchanged | existing |
| Temp #212 | One of the 400 lifetime temps | unchanged | existing |
| **The VP of Synergy** | **Dungeon Management's last executive, who won't give up his chair** | "Possession is nine-tenths of the org chart. I am sitting on the other tenth." | `vp_of_synergy` sprite |
| The Dock Master | Runs the Freight Scale | unchanged | existing |
| The System AI | Runs the dungeon | unchanged | existing |
| You | Asset Recovery | | player sprite |

## Floors
| Floor | Set | Boss? | Objective | Prop (one memo per floor: Velocorp stays fast) | Beat | Cliffhanger |
|---|---|---|---|---|---|---|
| 1 | Cubicle Farm | | Search the stripped head office and find out who took the furniture. | Facilities Work Order #0001 (moved from old ep. 1) | Every desk is gone; only carpet dents remain | The work order is signed by Gordon, and one office upstairs still has a chair |
| 2 | Cubicle Farm | VP of Synergy | Reach the corner office and take the last chair from the VP of Synergy. | The VP's Out-of-Office reply | **New.** He's been sitting on the last chair for a week so Facilities can't take it | `boss_dialogue`: he falls off it and tells you the rest went down the freight lift |
| 3 | Loading Docks | | Search the Docks' crate aisles and find Gordon's inventory. | Facilities Inventory, page 1 of 340 (old ep. 2) | | The inventory lists a pallet marked FRAGILE: CHAD'S |
| 4 | Loading Docks | | **New.** Follow the pallet labels through Goods Out and find where Chad's chair was routed. | A pallet label, scanned 14 times | Temp #212 has been relabelling crates "to stay busy" | The labels all say SHOWROOM, but the last pallet is still on the scale |
| 5 | Loading Docks | Dock Master | Reach the freight scale and find the shipping manifest before the last pallet goes down. | Shipping Manifest (old ep. 3) | | The manifest ends with "lot 1: the Big Chair, reserve price: one dungeon" |
| 6 | Showroom | | Follow the arrows through the model rooms and find the sale's price list. | Liquidation Sale: Price List (old ep. 4) | | |
| 7 | Showroom | | **New.** Get through the flat-pack aisles and find the boardroom table's assembly instructions before Gordon does. | Assembly Instructions: Boardroom Table (Some Assembly Required) | Monsters are queuing to buy Velocorp's desks; one is wearing Chad's lanyard | The instructions are missing step 1: "find Gordon" |
| 8 | Showroom | Gordon's reach truck | Get through the self-serve warehouse to Gordon and take back the Big Chair. | Gordon's Receipt (old ep. 5) | | Finale (unchanged) |

## Threads
| Thread | Opens | Closes |
|---|---|---|
| Who took the furniture? | 1 | 1 (Gordon's signature) |
| The last chair upstairs | 1 | 2 (the VP's fall) |
| Where is Chad's chair? | 3 | 8 (the Big Chair) |
| Temp #212's lifetime contract | 4 | finale line (Temp #212 is "returned to stock") |

**System AI arc beat:** stage 1 at most. On floor 1 it notes the empty office "for the record", as an
irregularity.

## Engine work this needs
- A season-level `floors` (and per-floor `biomes`) so Season 2 can run 8 floors while Season 1 keeps 5
  (`OrgDefinition.season_floors` stays the default). The strike timer is per floor, so the run gets
  roughly 60% longer, in line with "runs should get longer" (2026-12-08).
- The Cubicle Farm boss on floor 2 is handled by the existing "every set ends with its boss" rule and needs a
  `boss_dialogue`.

## Questions for Matt
1. Is the stripped head office (the Cubicle Farm) fine as the third set? The alternative is a new set, e.g.
   *The Returns Department*, with new tiles, enemies and a boss, which is roughly twice the work.
2. Should the VP of Synergy come back (S1's villain, now hanging on to his chair), or should a new
   character hold floor 2?
3. Velocorp keeps one memo per floor (fast show). Should it stay that way at 8 floors?
