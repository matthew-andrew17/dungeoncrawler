# Concepts: base classes and subclass promotions

Status: **built 2026-12-15**: promotions and all eighteen subclasses (three per base) ("Build status" at the end), and the Bard, Rogue and Monk bases ("Built: the new bases"). Concepts from 2026-12-09. Follows
[CONCEPTS.md](CONCEPTS.md) (the Season 2 content run); this is the class-side of the same pass.

In the campaign (2026-12-21) the offer comes at the exit of the first map of depth 3 or more (the Edge of Wychwood).

## The ask

Start a run with a **base class**; earn a **subclass promotion** later in the dungeon. Subclasses are
all *earned upgrades* — never picked off the shelf. The base kit (basic weapon attack, dodge,
starting skill and the first tree tier) is the floor; the subclass adds higher-order skills, bonuses
**and downsides** (the promo paperwork is binding).

## How it would work

1. **Casting Call** picks a base class exactly as today (order-sorted, role_text, accent).
2. **Promotion**: on a cleared floor past the mid-point of the season (the strike timer, the boss
   floor's lead-in, or a promo prop on a special floor), the show offers a promotion — a
   `CardPicker` in the Broadcast style: three subclass cards, one of them the class's own signature
   line, plus a "stay base" row. The promo is permanent and save-safe (it is just a class swap plus
   a `promoted_from` field on the build).
3. **What a subclass is, in data**: a `ClassDefinition` with `promotes_from = &"base_id"`,
   `selectable = false` (it never appears at the Casting Call), an accent that tints the base's, and
   its own kit fields. The subclass's `skill_pool` may *extend* the base pool; `starting_skill`
   upgrades are granted on promo; attribute growth shifts toward the subclass's fantasy; `modifiers`
   carry the bonus **and** the downside ("mana_regen +0.5, max_health -10%").
4. **Validator**: a subclass must name a real base; its weapon families must be a superset of the
   base's (a promotion never takes weapons away); total growth stays 0.3..2; its signature attacks
   must use its families. `test_data_validation` grows a case per subclass.
5. **UI**: the Casting Call shows base classes; after a promo the Character sheet's class row shows
   the promotion line ("Pyromancer, promoted from Mage"); the skill tree grows the subclass branch
   under the base's row (the `SkillTree.layout` already groups by class — a subclass groups under
   its base, indented).
6. **Retirement**: the retiree's stars count the promo (a promoted retiree is 1 star richer); the
   Guild Hall they open is the subclass's.

## The bases: three existing, three new

Existing bases stay: **Fighter**, **Hunter**, and **Pyromancer**, which is re-concepted as the
**Mage** base (its fire kit becomes the Pyromancer subclass — see the open questions below about
saving). New bases: **Bard**, **Rogue**, **Monk**. Attribute totals per level stay in the 0.3..2
band the validator enforces; the numbers are starting points for `dev.gd -- balance`.

| Base | Role | Weapon family | Starting skill | Dodge | Attributes (bonus / growth) | Signature line |
|---|---|---|---|---|---|---|
| **Mage** *(Pyromancer re-concepted as the base)* | Ranged caster, mana | staff | magic_missile | blink | intellect 4 / 0.35 | Arcane Orb (earned at the first level-up; element-free kit since 2026-12-19) |
| **Bard** *(new)* | Support, crowd, hype | lute (blunt) | war_cry | tumble | charisma 4 / 0.35 | Power Chord |
| **Rogue** *(new)* | Stealth, crits, mobility | dagger (blade) | throw_rock | dodge_roll | agility 4 / 0.35 | Sickening Steel |
| **Monk** *(new)* | Unarmed brawler, status | fists (blunt) | bludgeon | shoulder_check | might 2 / 0.3, vitality 2 / 0.3 | Open Hand |
| Fighter, Hunter *(unchanged)* | | | | | | |

Parked (on the books, not in the three): **Paladin** (frontline auras; overlaps Fighter+Mage and
would want a sixth Casting Call slot at M8), **Warlock** (mana-for-health; wants a life-tax stat).

### Built: the new bases (2026-12-15)

Playable Casting Call classes, bought at The Lot like the Hunter and Pyromancer (`data/unlocks/bard|rogue|monk.tres`, 120 / 140 / 160 Residuals). The table above held; the engine-driven changes:

| Base | Weapons (family) | Skills | Dodge | Notes |
|---|---|---|---|---|
| **Bard** | `lute`: Rented Lute, Battered Banjo, Kazoo of War | Power Chord (basic), Rousing Chorus (start; party buff), Feedback (stun nova), Stage Dive, Mosh Pit (slowing zone), Crescendo (piercing fan), Power Ballad (party heal) | Soft Shoe | Charisma-scaled. `party_radius` buff param applies the buff to nearby contestants. Starts on Rousing Chorus, not War Cry (War Cry hangs off the Fighter's tree). |
| **Rogue** | `dagger`: Prop Dagger, Letter Opener, Shiv | Sickening Steel (basic, 4-hit, bleed finisher), Throwing Knives (start), Backstab (4x ambush), Smoke Bomb, Caltrops, Knife Storm, Adrenaline | Dodge Roll | Starts on Throwing Knives, not Throw Rock (that stays a generic skill everyone can take). Smoke Bomb's `vanish_radius`/`blind_time` makes hunters lose track (`EnemyBase.lose_track`); damage ends the blindness. |
| **Monk** | `fists`: Hand Wraps, Knuckle Tape, Oven Mitts of Violence | Open Hand (basic), Palm Strike (start; shove, stun at rank 3), Flurry, Meditate (heal + armor), Flying Kick, Chi Blast, Iron Palm | Palm Slide | Might + Vitality. Starts on Palm Strike (Bludgeon is a basic attack and can't be a slotted starter). Fists-family weapons all use Open Hand. |

Any skill can now carry `stun_time`, `root_time`, `slow` + `slow_time` params (`SkillCaster.make_spec`); the validator checks them. Kit DPS sits inside the Fighter/Hunter/Pyromancer band (`dev.gd -- balance`). Bots exercise them in the `classes2` smoke suite.

## Subclasses (3 per base, all earned)

### Mage base (`mage`, ex-Pyromancer)
| Subclass | Fantasy | New skills (pool) | Bonus | Downside |
|---|---|---|---|---|
| **Pyromancer** | burn everything | fire_wall rank-up branch, *Ignite* (zone on burning targets) | mana_regen +0.25 | max_health -10% ("fireproof except you") |
| **Geomancer** | control the floor | *Stone Spikes* (trap line), * quake* (root nova) | armor +4, slow immune | move_speed -8% ("rooted academics") |
| **Necromancer** | corpses are resources | *raise_ghoul* (ally from corpses), *cost_of_death* (mana leech) | mana pool +20, kills refund mana | allies cap -1, charisma growth 0 ("the dead don't talk") |

### Fighter base
| Subclass | Fantasy | New skills | Bonus | Downside |
|---|---|---|---|---|
| **Berserker** | hurt you, hurt me | *bloodletting* (damage aura), *last_stand* (below 30% HP: +50% damage) | damage +15%, lifesteal on kills | healing received -50%, armor -2 |
| **Gladiator** | the crowd loves it | *spotlight* (taunt + hype bonus on kill), *finale* (finisher upgrade) | hype gain +25%, finisher damage +25% | shop prices +10% ("the crowd expects gifts") |
| **Duelist** | one blade, one chance | *riposte* (parry window after dodge), *nimble_step* (dash-strike) | crit chance +10%, attack speed +15% | max_health -15% ("glass cannon paperwork") |

### Hunter base
| Subclass | Fantasy | New skills | Bonus | Downside |
|---|---|---|---|---|
| **Sniper** | one shot, one roar | *headshot* (charge-shot pierce branch), *mark* (execute below 20%) | charge damage +40%, vision radius +20% | move_speed -5%, no ammo drops ("self-reliance") |
| **Beastmaster** | the Trash Panda, promoted | *panda_army* (summon a second ally), *handle_in* (ally taunt) | ally damage +30%, ally leash +50% | own damage -10% ("you stopped aiming") |
| **Poaker** *(name TBD — venom theme)* | status everything | *venom_vials* (lob), *toxic_quiver* (ammo status) | poison/burn duration +50%, slow immunity | shop ammo prices +15% |

### Bard base
*(Built 2026-12-15; the table is the concept, "Build status" has what shipped.)*

| Subclass | Fantasy | New skills | Bonus | Downside |
|---|---|---|---|---|
| **Warcaller** | hype as a weapon | *battle_hymn* (party damage aura zone), *encore* (cooldown reset on finisher) | party damage +10%, cooldowns -10% | self damage -10% |
| **Dissident** | the banned song | *dissonance* (fear nova), *blackout* (silence zone: enemies can't bark/summon) | fear application +50%, unseen_bonus +10% | hype gain -25% ("the network doesn't air dissent") |
| **Lorekeeper** | knowledge is loot | *field_notes* (reveals a room on the minimap), *identify* (see affixes before buying) | loot quality +10%, shop knowledge (rarity reveal) | charisma growth 0 after promo (the books close) |

### Rogue base
| Subclass | Fantasy | New skills | Bonus | Downside |
|---|---|---|---|---|
| **Shadow** | unseen bonus, personified | *shadow_step* (blink-dodge with ambush bonus), *vanish* (drop aggro) | ambush damage +50%, stealth duration +50% | light sensitivity: -20% vision in the dark ("the office is lit, you're not") |
| **Cutpurse** | gold is the real loot | *pickpocket* (gold on hit), *midas_touch* (gold burst nova) | gold_find +30% | XP gain -15% ("you were never here") |
| ** Acrobat** *(name TBD)* | movement as a build | *wall_run*, *roll_through* (pass through enemies) | move_speed +15%, dodge cooldown -30% | armor -3 ("cloth armour is a statement") |

### Monk base (invented 2026-12-15; the concept had none)
| Subclass | Fantasy | New skills | Bonus | Downside |
|---|---|---|---|---|
| **Iron Body** | a wall that pays rent | *Stone Stance* (armor and damage buff), *Body Slam* (stunning shove ring) | armor +4, max health +10%, damage +6% | move speed -8% |
| **Drunken Master** | fall over, hit someone | *Tipsy Fist* (heavy lunging punch), *Liquid Courage* (burning bottle lob) | damage +4%, crit chance +4 points | armor -3, max health -5% |
| **Pressure Point** | precision on a nervous system | *Nerve Strike* (stunning jab), *Pressure Wave* (root nova) | crit chance +7 points, attack speed +8% | max health -12% |

## Visual concepts

A concept board per base class (accent ramp, kit row, promotion-flow diagram, three subclass cards
with bonus/downside), rendered by [art/concept_classes.py](../art/concept_classes.py)
(`py art\concept_classes.py`) into `docs/art/classes/`. Where an enemy costume already fits the
fantasy the board reuses it recoloured (Berserker off the Middle Manager rig, Gladiator off the
Period Footman, Duelist off the Seasonal Temp, etc.); the rest are flat tint blocks until the
implementation pass paints real costumes.

![Overview](art/classes/overview.png)

| Base | Board |
|---|---|
| Mage | [mage_board.png](art/classes/mage_board.png) |
| Fighter | [fighter_board.png](art/classes/fighter_board.png) |
| Hunter | [hunter_board.png](art/classes/hunter_board.png) |
| Bard | [bard_board.png](art/classes/bard_board.png) |
| Rogue | [rogue_board.png](art/classes/rogue_board.png) |
| Monk | [monk_board.png](art/classes/monk_board.png) |

## Open questions for Matt

1. **Promotion trigger**: floor-count (e.g. floor 3 of 5), a promo prop on special floors, or
   show-runner-gated (Gravemark promotes on style, Velocorp on KPIs)? Concept assumes floor 3.
2. **Can a player refuse?** Concept says yes (stay base); the downside cards make refusing a real choice.
3. **Co-op**: each player promotes independently (already co-op-ready: the build is per-player).
4. **Mage rename**: Pyromancer becomes the Mage base with Pyromancer as its fire subclass — confirm
   the rename doesn't confuse existing saves (the class id would change; saves store the id).

## Build status (2026-12-15)

Built: the promotion flow and the nine subclasses of the three existing bases (Bard, Rogue and Monk are
a separate pass). Decisions (made for Matt):

- **Mage naming**: the base class id stays `pyromancer` (saves store it) but its display name is **Mage**.
  The fire subclass is `pyromancer_fire`, shown as "Pyromancer".
- **Trigger**: once per contestant, at the stairs of floor `ceil(season_floors / 2)` (5 floors: after floor 3;
  8: after floor 4), never on the finale's floor (`Promotion.offer_floor` / `Promotion.due`). A broadcast-look
  `CardPicker` shows the three subclass cards (bonus, downside in warning colour, new skills) and "Stay <base>".
  Refusing is final for the run (`promotion_declined`, saved). Each human promotes independently, one picker at
  a time; bots sign the first subclass.
- **Data**: `ClassDefinition.promotes_from`, `fantasy_text`, `downside_text`; modifiers carry bonus and downside and
  add to the base's; the subclass `skill_pool` extends the base pool (`CharacterBuild.skill_pool()`); its
  `starting_skill` is taught on promotion; its growth replaces the base's (retroactive, floor of level - 1);
  `CharacterBuild.promoted_from` is saved (old saves load). `klass` becomes the subclass; loot affinity and Guild
  Halls go by `base_class_id()`. The skill tree hangs the subclass skills under the base's row.
- **Retirement**: a promoted retiree is worth one extra star and opens its base class's Guild Hall.
- New stat `mana_on_kill` (Necromancer), read in `RunDirector._on_entity_died`; the hit-status builder now also
  carries `slow`/`slow_time` and `root_time` on nova/lob/projectile hits.

As built (bonus / downside; two new skills each):

| Subclass | Bonus | Downside | Skills |
|---|---|---|---|
| Pyromancer (Mage) | mana/s +0.5 | max health -10% | Ignite (lob, burn), Scorched Earth (big fire zone) |
| Geomancer (Mage) | armor +5, fire resistance +15% | move speed -8% | Stone Spikes (a row of spikes that roots), Quake (three growing shocks) |
| Necromancer (Mage) | max mana +20, mana per kill +4 | shop discount -10%, armor -2 | Raise Dead (ghouls, from corpses when there are any), Cost of Death (slowing nova that bursts corpses and pays mana) |
| Berserker (Fighter) | damage +10%, attack speed +4% | armor -3, max health -5% | Bloodletting (bleed nova that heals), Last Stand (damage buff) |
| Gladiator (Fighter) | max health +10%, damage +10%, armor +2 | shop discount -10% | Spotlight (buff that cows nearby enemies), Grand Finale (huge slow strike) |
| Duelist (Fighter) | crit chance +6 points, attack speed +8% | max health -15% | Riposte (parry and answer), Nimble Step (lunge dash, cheaper per body) |
| Sniper (Hunter) | damage +10%, crit chance +8 points | move speed -5%, attack speed -10% | Headshot (piercing shot, executes), Dead Eye (crit buff) |
| Beastmaster (Hunter) | max health +10%, cooldown recovery +15% | damage -10% | Panda Army (2-3 raccoons), Alpha Panda (one big one) |
| Poacher (Hunter) | gold find +15%, crit chance +5 points | shop discount -15% | Venom Vial (poison lob, leaves a pool), Toxic Quiver (coats every arrow for a while) |

Since the player attack review (2026-12-22) every subclass has its own main attack and dodge, the parry, the
execute and the corpses below exist, and `AGENTS.md` "New player attack" lists the tricks. As first built:

Simplified against the concept table (no mechanic existed; the nearest one was used): Berserker's lifesteal and
reduced healing, Last Stand's "below 30% health" condition (it works at any health), Gladiator's hype and
finisher bonuses (Spotlight cows enemies instead of taunting), Duelist's riposte parry window (a quick thrust),
Sniper's execute mark and vision bonus and "no ammo drops" (Dead Eye is a crit window), Beastmaster's ally taunt
and damage/leash bonuses, Poacher's longer status durations and slow immunity, Geomancer's slow immunity,
Necromancer's corpse requirement, ally cap and charisma growth (the downside is prices and armor), Pyromancer's
"Ignite on burning targets" (a lob that ignites). Subclasses keep the base's weapon signature and dodge. The
paper balance check (`dev.gd -- balance`) lands subclasses at 90-120% of their base kit.

### The Bard, Rogue and Monk subclasses (built 2026-12-15)

Same machinery as above, data only (`data/classes/<id>.tres`, `data/skills/<id>.tres`); every base now has exactly
three subclasses (`test_promotion` checks it, and that a base with none is skipped: `Promotion.due` is false, a bot
signs nothing). Kit DPS sits at 90-115% of the base (`dev.gd -- balance`).

| Subclass | Bonus | Downside | Skills |
|---|---|---|---|
| Warcaller (Bard) | cooldown recovery +12%, max mana +10 | damage -8% | Battle Hymn (party buff: damage, move speed), Encore (shoving nova) |
| Dissident (Bard) | damage +8%, mana/s +0.4 | gold find -20%, shop discount -10% | Dissonance (stun nova), Blackout (heavy slow zone) |
| Lorekeeper (Bard) | gold find +25%, max mana +15 | damage -10% | Field Notes (remote view eye), Footnote (thrown book) |
| Shadow (Rogue) | crit chance +6 points, crit damage +20% | max health -12% | Shadow Step (dash with ambush), Vanish (hunters lose track via `vanish_radius`/`blind_time`, speed and crit buff) |
| Cutpurse (Rogue) | gold find +30%, damage +6% | shop discount -10%, armor -2 | Pickpocket (bleeding lunge), Midas Touch (shoving nova) |
| Acrobat (Rogue) | move speed +15%, cooldown recovery +15%, damage +5% | armor -3 | Wall Run (move and attack speed buff), Roll Through (rolling dash) |
| Iron Body (Monk) | armor +4, max health +10%, damage +6% | move speed -8% | Stone Stance, Body Slam |
| Drunken Master (Monk) | damage +4%, crit chance +4 points | armor -3, max health -5% | Tipsy Fist, Liquid Courage (fire lob) |
| Pressure Point (Monk) | crit chance +7 points, attack speed +8% | max health -12% | Nerve Strike, Pressure Wave |

Simplified (no mechanic, nearest one used): Warcaller's encore cooldown reset on finishers (Encore is a short-cooldown nova)
and its party aura (a timed party buff); Dissident's fear, silence and hype/unseen bonuses (stun nova, slow zone; the
downside is gold and prices, since there is no hype stat); Lorekeeper's minimap room reveal and affix identify
(Field Notes is the existing remote-view eye; loot quality became gold find) and "charisma growth 0"; Shadow's
stealth duration, "ambush +50%" and the light-sensitivity downside (crit stats and a health downside; Shadow Step's
ambush multiplier is a skill param); Cutpurse's gold on hit and the XP downside (there is no XP stat: price and armor
instead); Acrobat's wall_run (a speed buff) and "dodge cooldown" (general cooldown recovery).

### Top skills (built 2026-12-30)

Matt asked for more skills at higher levels. Every base class got one or two and every subclass one, 27 in all. In the
campaign they open at levels 11 to 15 (`SkillGate`); every older skill keeps the level it had. Each works its own way.

| Class | Its own | Its subclasses |
|---|---|---|
| Fighter | Whirlwind (spin while walking), Final Notice (finishes the badly hurt; a kill makes it ready again) | Berserker: Too Angry to Die (can't die for 5 s); Gladiator: Step Right Up (hauls everyone to your feet); Duelist: The Last Word (four thrusts and a big fifth) |
| Hunter | Arrow Rain, Trick Shot (bounces off walls towards somebody) | Sniper: The Long Goodbye (one arrow through the whole room); Poacher: Side Effects (all the poison and bleeding at once); Beastmaster: Stampede (seven raccoons in a line) |
| Mage | Arcane Storm (ten stars that pick targets), Singularity (pulls everyone in, then bursts) | Pyromancer: Meteor; Geomancer: Rockslide (nine stunning boulders); Necromancer: Group Burial (one big ghoul made of every body nearby) |
| Rogue | Exit Wound (dash through them, bleed) | Acrobat: Death Drop (leap and stunning landing, twice); Shadow: Roll Call (five stabs from behind, one after another); Cutpurse: Golden Handshake (throws $15 at them) |
| Monk | The Bell (falls on them) | Drunken Master: Last Orders (six burning bottles); Iron Body: Hit Me (hurts whoever hits you); Pressure Point: Acupuncture (nine needles, two pressure points each) |
| Bard | Wall of Sound (seven notes abreast) | Warcaller: War Drums (a blow every second for 10 s); Dissident: Pirate Radio (a speaker that hits and stuns); Lorekeeper: Unabridged (twelve pages that find people) |
