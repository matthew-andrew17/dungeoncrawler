# House rules

What Matt has asked for that has to stay true as the game grows, and what checks each one. The checks read whole folders,
so new content is covered without registering it. `test_house_rules` fails if a check named here disappears.

- **A new lasting rule from Matt gets a row here and a check in the same change.** Try the check on the old mistake: put it
  back and see it fail.
- Where only a person can judge, the row says "By eye" and what to look at. That is a real answer, not a gap to hide.
- The reasons and the long version are in [STORY_GUIDE.md](STORY_GUIDE.md) and [GAME_DESIGN.md](GAME_DESIGN.md) §12.

## Story and voices
| Rule | Since | Check |
|---|---|---|
| The System AI has no line in any season, ticket or Tavern talk. In the campaign it speaks only where Acts 2 and 3 say so. | 2026-12-30 | `test_house_rules::test_the_system_ai_speaks_only_where_the_story_has_it_speak`, `test_story::test_the_system_ai_never_speaks_in_a_season`, `scenario lot` |
| Stories and their documents don't talk about the show (Velocorp season 1 is the exception). | 2026-12-08 | `test_house_rules::test_stories_dont_talk_about_the_show` |
| People speak in whole sentences: no form-filling, no three fragments in a row. | 2026-12-30 | `test_house_rules::test_people_talk_in_whole_sentences`. By eye: whether each line answers the last one. |
| The heart comes first: no joke straight after a sincere line. | 2026-12-30 | By eye: read each exchange aloud. |
| Every name is explained by the premise, and the story follows the floors. | 2026-12-08 | `test_story::test_every_story_file_is_valid` |
| Every set ends with its boss. | 2026-12-07 | `test_story::test_every_set_ends_with_its_boss_and_has_one_guild_hall` |
| Exits go up or down the way the story's places lie. | 2026-12-07 | `test_story::test_exits_follow_the_sets_elevation` |
| Everybody who speaks has a painted portrait of their own, with their place in the story behind them. | 2026-12-31 | `test_portraits::test_everybody_who_speaks_has_a_portrait_of_their_own`, `test_portraits::test_no_two_portraits_are_the_same_picture`, `test_portraits::test_everybody_met_on_the_map_has_a_costume_of_their_own`. By eye: whether it is beautiful. |
| Seasons take from 20 minutes to an hour, in a range of lengths. | 2026-12-30 | `test_show_shop::test_seasons_come_in_a_range_of_lengths`; `dev.gd -- playtest` measures it |

## Fights
| Rule | Since | Check |
|---|---|---|
| Every boss fights its own way: its own signature and moves, and its own floor. | 2026-12-22 | `test_boss_signatures::test_every_boss_fights_its_own_way`, `test_boss_moves::test_no_two_bosses_share_a_move`, `test_boss_moves::test_every_boss_has_a_floor`, `scenario bosses` |
| No two mobs of a set attack the same way. | 2026-12-22 | `test_mob_attacks::test_no_two_mobs_of_a_set_attack_the_same_way` |
| Every class's main attack works and looks its own way, and no class has the same skill twice. | 2026-12-22 | `test_player_attacks::test_every_main_attack_works_its_own_way`, `test_player_attacks::test_no_class_has_the_same_skill_twice`, `test_attack_looks::test_every_main_attack_looks_its_own` |
| Painted attack warnings go away when they are switched off. Boss signatures keep theirs: the picture is the attack. | 2026-12-29 | `test_house_rules::test_painted_warnings_can_be_switched_off` |
| Hard hits knock enemies about, by the power of the attack. | 2026-12-29 | `test_stagger::test_power_decides_who_reels` |
| Every set has a moving trap of its own from floor 2. | 2026-12-16 | `test_quest::test_every_set_gets_moving_hazards_from_floor_two` |
| Changes don't make the game easier. | 2026-12-22 | By eye: `dev.gd -- playtest` with the same seeds before and after. |

## Things to find, wear and buy
| Rule | Since | Check |
|---|---|---|
| Every quest item has its own picture, not a key. | 2026-12-28 | `test_quest::test_every_quest_item_has_its_own_picture` |
| Every set has one weapon for each base class. | 2026-12-30 | `test_biome_weapons::test_every_set_has_one_for_every_class` |
| Healing drops from the first floor. | 2026-12-29 | `test_potion_drops::test_never_a_long_wait` |
| Every sponsor has a finisher of its own. | 2026-12-07 | `test_show::test_every_patron_has_their_own_finisher_and_taste` |
| Every show sells something of its own. | 2026-12-30 | `test_show_shop::test_every_show_sells_something_of_its_own` |

## Places
| Rule | Since | Check |
|---|---|---|
| A quest comes before its level boss, and stays on this side of the gates. | 2026-12-16 | `test_quest::test_no_quest_step_hides_behind_the_boss_gates`, `test_campaign_map::test_level_bosses_wait_for_the_quest` |
| A puzzle's order can be read where it stands; the clue stays on screen and the map never gives it away. | 2026-12-31 | `test_quest::test_a_clue_stays_with_its_puzzle`, `scenario campaign` |
| When you die, your body stays where you fell with your gear on it, the map shows it, and you can always get it back. | 2026-12-31 | `scenario campaign`, `test_campaign_state::test_a_body_waits_only_where_there_is_one` |
| Continuity Pods stand only in hubs. | 2026-12-27 | `test_campaign_map::test_only_hubs_have_pods` |
| Outdoor levels are big, open and divided into a few large named regions. | 2026-12-29 | `test_campaign_map::test_levels_are_big_and_have_a_quest_in_stages`, `test_campaign_map::test_outdoor_levels_are_divided_into_large_regions` |
| No part of a campaign map is unused: the story goes to every named place and near every bit of ground. What it doesn't need is cut, or another part grows into it. | 2026-12-31 | `test_campaign_map::test_every_part_of_a_map_is_used` |
| Gates and exits stand in a wall, built of what the place is built of, with the road or the floor leading up to them: never in the middle of nowhere. | 2027-01-01 | `test_campaign_map::test_gates_and_exits_stand_in_a_wall`, `test_campaign_map::test_every_set_has_its_own_gates`, `test_floor_generator::test_exits_stand_in_a_back_wall` |
| The campaign is going to about fifteen hours: six acts of eight levels. A save is never sent back for a level added behind it. | 2027-01-01 | `test_campaign_state::test_a_level_added_behind_you_doesnt_hold_the_story` |
| Street lamps stand where somebody would have put them: along a street or a quay, never in the road or bunched up. | 2026-12-31 | `test_campaign_map::test_street_lamps_stand_in_order` |
| A bigger floor pays no more levels. | 2026-12-30 | `test_show_shop::test_a_bigger_floor_pays_no_more_levels` |
| No two sets share a room, and rooms look like what they are. | 2026-12-22 | `test_dressing::test_no_two_sets_share_a_room`, `test_dressing::test_every_set_has_themes_and_dressed_rooms` |

## Screens
| Rule | Since | Check |
|---|---|---|
| Every window fits the screen and works at the largest text size. | 2026-12-04 | `scenario menus_large`, `scenario show_large`, `scenario title_large`, `scenario lot_large`, `scenario campaign_large` |
| Everything works with a mouse, a keyboard and a controller. | 2026-12-04 | `scenario menus`, `scenario title`. By eye: anything new on the Steam Deck. |
| The game doesn't stutter or freeze. | 2026-12-31 | `test_tour::test_the_tour_goes_everywhere`; `dev.gd -- tour` fails on a freeze. By eye: a real graphics card. |

## Us
| Rule | Since | Check |
|---|---|---|
| GitHub runs every suite there is. | 2026-12-18 | `test_house_rules::test_github_runs_every_suite` |
| Nothing new goes untested. | 2026-12-31 | `test_tour::test_the_tour_goes_everywhere`; `dev.gd -- rollcall` |
