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

## Plan A: distinct kits for every subclass (built 2026-12-20, Matt's pick)

Every subclass now has its own signature attack and its own dodge (weapon families stay the base's).
Signature combos with `params.tint` trail their own colour; the Bard's thrown attacks have new
projectile looks (`note`, `page`). Damage was tuned with `dev.gd -- balance` so each subclass sits
near or above its base on paper (riders such as bleed, slow, stun and pierce are extra).

| Subclass | Attack | Dodge |
|---|---|---|
| Berserker | Reaving Swing: two huge, slow swings; the second bleeds | Bull Rush: a charge that bowls enemies over (stuns at rank 3) |
| Duelist | Thrust: four narrow, long-reach lunges | Sidestep: very short, long i-frames, quick cooldown |
| Gladiator | Crowd Pleaser: two flourishes and a full spin | Showboat Roll: slows whatever you roll past |
| Sniper | Long Draw: slower, longer charged shot that pierces at full draw | Fall Back: a long hop with a quick draw after |
| Beastmaster | Pack Shot: two arrows in a fan (three at rank 3) | Bound: a leaping roll that shoves small things aside |
| Poacher | Barbed Shot: arrows that bleed and slow | Snare Roll: roots what you roll through |
| Shadow | Shiv: two quiet stabs with a 3x ambush | Shade Step: a silent short blink |
| Acrobat | Flip Kick: two slashes and a spinning kick | Somersault: a long flip, untouchable for most of it |
| Cutpurse | Lift: three jabs, the last one stuns | Slip: a short, fast duck on a 0.7 s cooldown |
| Warcaller | Battle Drum: a thump, then a shove ring | March: shoulders through the front row |
| Dissident | Feedback Riff: a thrown screech that briefly stuns | Stage Exit: a silent short blink |
| Lorekeeper | Citation: a slow arcane page that pierces and slows | Footnote Step: a short silent hop |
| Drunken Master | Stagger Fist: off-rhythm punches, a lurching stun haymaker | Stumble: a long, loose lurch with long i-frames |
| Iron Body | Iron Fist: two slow punches, the second stuns | Brace: barely moves, untouchable, shoves hard |
| Pressure Point | Needle Jab: five fast slowing jabs, the last roots | Palm Glide: roots what you glide past |
| Necromancer | Grave Bolt (built 2026-12-19) | Grave Step: a blink that chills where you surface |

## Plan B: the Gatehouse Camp as a gate hub

**Built 2026-12-20 (Matt picked it).** The camp has two gates (`G` in `camp.txt`, `CampaignMap.gates`, drawn by
`CampaignGate`): the Hollowmere Grounds open from the start, Wychwood opened by reaching the Grounds' exit
(`CampaignMap.unlocks`, `CampaignState.open_gates`, save version 2; old saves open every gate map they reached).
Every gate map's exit leads home. Any death once the camp is reached (Matt, 2026-12-20: not only on gate maps, and in co-op too unless revived) wakes the party at the
camp (its Pod if used, else the start); the corpse waits on the map. Answers to the open questions (my call):
Pods inside a gate map only count while you're on it (a quit and Continue wakes you there); going through a
gate always starts the map at its start; cleared maps stay replayable with packs refilled. The Prologue
(Vat room, service shaft) keeps its own Pods. More gates need more maps (Plan C).

Original proposal:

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

**Built 2026-12-21 (Matt: "more maps before camp").** Both maps below: `old_lab` between the Vat and the service shaft
(five Vask recordings, a trap hall, a floor polisher) and `overflow_drain` between the shaft and the camp. In bot
runs the first level-up lands in the lab and the party reaches the drain at level 3-4.

**2026-12-20 (Matt's pick: more maps behind the gates):** built as Act 1's last two gate maps, `deep_wychwood` and
`vask_lab` (CAMPAIGN.md C5); the camp now has four gates.

The road to the camp is two maps (Vask's back room, the service shaft). Proposal: two more short
maps between them, each teaching one thing with no new art needed:

1. **The Board's Old Lab** (cubicle_farm): learn the attack and the dodge; a Vask recording per room.
2. **The Overflow Drain** (sewers, rivers on): first pack fight and first level-up at its exit, so the
   first earned skill arrives before the camp.

With Plan B, these stay a one-time prologue; the gates start at the camp.

## Plan D: moving elements and puzzles

**Built 2026-12-20 inside the quest structure** (Matt: "the finding and fetching seems dull and samey - puzzles might be
fun"): quest steps `sequence` (levers, gas taps, rubber stamps, flat-pack panels worked in a hinted order) and `timed`
(sundial plates, badge readers within N seconds), guarded by moving hazards (mower, cleaver, filing cart, floor
polisher, pendulum blade) that sweep the puzzle room on a fixed rhythm. Five chapters swap their key hunt for a puzzle:
Gravemark S2 ep 1 and 6, the Bureau S1 ep 2, Velocorp S2 ep 1 and 7. **Hazards outside quests built 2026-12-20:** every set
has its own sweeper on ordinary floors (Manor blade, Ossuary censer, Kitchens cleaver, Grounds mower, Wychwood log,
Sewers sludge skip, Cubicle Farm and Showroom polisher, Loading Docks forklift, Archive cart, Condemned Wing wrecking ball):
one from floor 2, two from floor 4, never in the start or stairs room. They hurt hunting enemies as well, so luring a
pack through one pays. Not built yet: pushable crates, light puzzles.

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
