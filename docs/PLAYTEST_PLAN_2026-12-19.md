# Playtest 2026-12-19: what shipped, and plans for the rest

Matt's Dec 19 notes. The first half shipped in one PR; the bigger items below are plans waiting
on Matt's pick.

## Shipped

| Note | What changed |
|---|---|
| Mage base should cast an element-free Magic Missile, not Fire Bolt | New `magic_missile` signature: a violet homing dart (`params.homing`, `SkillProjectile._steer`), damage type `magic` (neutral against everything). Base Mage kit is now element-free: **Arcane Orb** (starting skill), **Repulse** (force nova), **Arcane Ward** (armour + resist buff); Blink deals `magic`. |
| Pyromancer is basically the default Mage | The fire school moved to the subclass: Fire Bolt signature, **Flame Blink** dodge, pool Ignite, Fireball, Flame Nova, Fire Wall, Scorched Earth. |
| Geomancer borrows Pyromancer animations | Own signature **Stone Shard** (tumbling rock, blunt, `style: rock`), own dodge **Tremor Step** (short hop, slam landing), and Quake now draws rock spikes and cracks instead of a fire ring. Necromancer gets **Grave Bolt** (green wisp, arcane, pierces). |
| (same) every class's nova was a fire ring | `FlameNova.look`: fire, earth, sound (Bard), arcane, blood (Berserker), gold (Midas Touch), impact (Monk). Picked by `SkillCaster.nova_look` from damage type and tags, or `params.look`. |
| Elemental sensitivities seem random; paper resists fire | New creature types **Paper**, **Wood** (plants and timber) and **Spirit** (ghosts). Fire burns paper and wood; blunt crumples into paper and passes through spirits; arcane unbinds spirits; acid eats constructs. Paper Golem, the Great File, Reply-All Slinger and the Wasp Nest are paper; topiary, brambles, pallets, flat-pack, crates, scarecrow and spriggans are wood; poltergeist, wisp and governess are spirits. |
| Only start with the base attack | `CharacterBuild.set_class` no longer teaches the starting skill; it arrives with the first level-up after the Casting Call (`CharacterBuild.on_level`), on top of that level's pick, so the opening stretch is base attack only. (Making it a card instead cost the bot Fighter a skill all season: season smoke wins fell from 3 of 4 seeds on master to 0 of 6.) The Casting Call card says "First skill (next level)". Promotion still teaches the subclass skill (it's earned). |
| Option to turn telegraphs off | Settings > Play > **Red attack warnings**. Off hides the red ground markers, the red flicker and the occluded-silhouette flash; wind-up animations stay. |
| Wasp nests should launch faster | First wasp 0.6 s after the nest notices you, then one every 1.8 s (was 2.25 s / 4.5 s). Brood caps unchanged (3 alive, 8 total). |

## Plan A: distinct kits for every subclass (same directive as the Mage)

Today every subclass outside the Mage still copies its base's signature attack and dodge. Proposal:
each subclass gets its own attack and dodge (and a look to match), base classes keep a neutral kit.

| Subclass | Attack (new) | Dodge (new) |
|---|---|---|
| Berserker | Reaving Swing: wide, slow two-hit sword combo, blood nova look | Bull Rush: short charge that knocks back |
| Duelist | Thrust: fast single-target lunge, pierces one | Sidestep: very short, long i-frames, riposte window |
| Gladiator | Crowd Pleaser: spinning sword combo that pays hype | Showboat Roll: roll that taunts nearby enemies |
| Sniper | Long Draw: slower, longer-range charged shot | Fall Back: backward hop |
| Beastmaster | Whistle Shot: arrow that marks for the panda | Call Off: swap places with the panda |
| Poacher | Barbed Shot: arrow that bleeds | Snare Roll: leaves a slowing trap behind |
| Shadow | Shiv: fast stab, big ambush bonus | Shadow Step dodge (blink to behind a target) |
| Acrobat | Flip Kick: dagger + kick combo | Wall Run as the dodge |
| Cutpurse | Lift: stab that knocks gold loose | Slip: roll that steals a coin on contact |
| Warcaller | Battle Drum: lute strike with a war-cry ring | March: dash that buffs allies passed |
| Dissident | Feedback Riff: lute shot that disrupts casters | Stage Exit: blink that leaves a noise decoy |
| Lorekeeper | Citation: slow bolt that reveals weakness (bonus vs type) | Footnote: short blink back to a placed mark |
| Drunken Master | Stagger Fist: erratic, wide combo | Stumble: random-angle roll, long i-frames |
| Iron Body | Iron Fist: slow heavy punch, blunt, stun | Brace: no movement, short full block |
| Pressure Point | Needle Jab: fast jabs that stack a slow | Palm Slide kept but roots on contact |

Each row is a new basic skill and dodge `.tres` plus a projectile or melee look; about a day of work
for all 15 with tests and screenshots. Base classes: the Fighter, Hunter, Bard, Rogue and Monk kits
are already element-free, so only the Mage needed the base rework.

## Plan B: the Gatehouse Camp as a gate hub

Today the campaign is a line: vat_room -> service_shaft -> camp -> test_grounds -> wychwood_edge -> camp.
Proposal (Matt's idea):

- The camp gets a row of **gates** (`G` cells in `camp.txt`, a `CampaignGate` prop), each leading to one
  map. A gate shows its name and zone level band; locked gates are barred with a System AI sign
  saying what opens them.
- **One gate open at the start** (the Hollowmere Grounds). Clearing a map (reaching its exit, or its
  boss) opens the next gate(s): `CampaignState.open_gates`, saved, migrated from old saves by marking
  every map already visited as open.
- **Death returns you to the camp** (the camp Pod), instead of the last Pod; the corpse stays on the
  map for a corpse run. Mid-map Pods still save progress inside a map? Proposal: they heal and refill
  but don't change where you respawn, so the camp is always home.
- A map's exit leads back to the camp (no more chains), so every trip is camp -> gate -> map -> camp.
- Data: `CampaignMap.unlocks` (map ids this map opens) and `CampaignMap.gate_label`; validator checks
  every map is reachable from the first gate.

Open questions for Matt: should Pods inside maps still be respawn points for long maps? Should a
cleared map stay replayable for farming (we'd say yes, with packs refilled)?

## Plan C: more first levels before the camp

The road to the camp is two maps (Vask's back room, the service shaft). Proposal: two more short
maps between them, each teaching one thing with no new art needed:

1. **The Board's Old Lab** (cubicle_farm): learn the attack and the dodge; a Vask recording per room.
2. **The Overflow Drain** (sewers, rivers on): first pack fight and first level-up at its exit, so the
   first earned skill arrives before the camp.

With Plan B, these stay a one-time prologue; the gates start at the camp.

## Plan D: moving elements and puzzles

All sets are static today. Ideas that fit the existing tech (grid + `ArenaMap.open_cell`, props, quests):

- **Moving hazards:** swinging blades / pendulum lamps (Gravemark), conveyor belts that push actors
  (Loading Docks), rolling filing carts on rails (Archive), patrolling Roomba-style floor polishers
  (Showroom), drifting fog banks that hide enemies (Wychwood). One `MovingHazard` prop with a path and
  a period; deterministic (driven by floor time, not RNG).
- **Lever and door puzzles:** pressure plates that open a portcullis while held (stand on it, or push a
  crate onto it), two levers that must both be pulled within N seconds (co-op friendly, solo by
  running), valves that drain a sewer channel to open a path.
- **Light puzzles** (Gravemark, uses LightMap): light braziers in order to open the crypt; Topiary
  Hounds already freeze in light.
- **Paperwork puzzles** (Bureau): stamp three forms at three desks in the right order (a quest-step
  chain using the existing `QuestLog` steps).

Suggested first slice: `MovingHazard` (pendulums + conveyors) and pressure-plate doors, one per show,
in the vault room so they're optional.
