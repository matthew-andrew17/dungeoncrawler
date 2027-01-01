# Story and tone guide

Read this before writing any story, season, cast, bark or flavour text. It collects Matt's notes from the
December 2026 playtests. Where it disagrees with an older doc, this guide wins. The voice rules in
[GAME_DESIGN.md](GAME_DESIGN.md) §6 still apply.

## Tone
- **Keep the "it's a show" commentary low.** The game is set on a game show, but the writing shouldn't keep
  saying so. Lines about ratings, cameras, viewers, episodes, the edit or ad breaks should be rare seasoning,
  not the joke in every line. Example of what to avoid: a finisher callout that reads "RATINGS GOLD!".
- **Stories are played straight.** Each show's storyline is a normal, silly or satirical take on its TV format
  (a reality competition, a gothic mystery, a game show, a nature documentary). It is not a story about making
  the show. Characters and documents never refer to themselves as performers, scenes, takes or episodes.
- **The one exception is Velocorp season 1** (*Hostile Takeover*). Its meta premise (Velocorp buying the dungeon
  it films in) is allowed. Don't add more meta seasons.
- **The central thread is played straight too** (the campaign, *Last Call*, [CAMPAIGN.md](CAMPAIGN.md)): a real adventure
  in Marrowfield, the county above the Dungeon, with real places and people. It never refers to the shows, series,
  seasons or the game's own loops.
- **Silly beats self-aware.** Make the in-world situation funny (a curse that comes with a gravy boat) instead of
  winking at the audience ("one last performance").
- Satire punches at systems, corporations and media, never at real groups of people.
- **The heart comes first** (Matt, 2026-12-30: satire "shouldn't get in the way of emotional heart / core"). The satire
  lives at the meta level (the shows as a business, the Lot, the System AI's paperwork), not in the scene. Inside the
  story the people mean what they say. See "Heart" below.

## Voices
- **The System AI** runs the dungeon. It is sarcastic, bureaucratic and indifferent to the show. It writes world
  text, item descriptions, achievements and tips. It does **not** speak in stories: see "The System AI in stories".
- **The show-runner** (Chad for Velocorp, Viktor Gravemark for Gravemark) tells the story and cheers you on. Even
  the show-runner should talk mostly about the action and the plot, and only now and then about the show.
- **Story documents** (the prop found on each floor) are written by the characters inside the story. They never
  mention the show, the contestant as a contestant, cameras or audiences.

## The System AI in stories
Matt's note (2026-12-30): the AI intruded in the stories too much. They "should take place without it, and you get its
flavor from item text and other descriptions".
- **Seasons: never.** It isn't in the cast and has no line in any dialogue, npc or step (the validator refuses one). If
  a scene needs a reply, somebody in the scene gives it. If a `use` step has nothing worth saying, leave it silent.
- **Where its voice goes:** a quest item's `about` (one or two dry sentences on the item's card, 110 characters),
  item descriptions, the bestiary, notebook, achievements, tips and the Lot's signs and windows. Its floor remark waits until a floor's
  opening scene is over.
- **The Tavern and the back room: never.** That is where the campaign's story starts. The barman and the regulars talk to
  each other, and Dr. Vask's recording by the Vat explains the Engine (the `lot` scenario checks it).
- **The campaign is its story, told slowly**, the way Planet's is in *Alpha Centauri*: silence, then signs, then a voice.
  Through the Prologue and Act 1 it says nothing, and its barks are off. In Act 2 there are signs (barns set down without a tile
  out of place, a cow that somebody has fed), then a few plain words on Floor 31 and at the Pumping Station, then it
  asks for help. When it does speak it isn't joking. In Act 3 it asks to hear the city's names, and at the very end it says what burning
  the charter would do. Act 4 can let it say more, a little at a time;
  `test_the_dungeon_only_speaks_where_the_story_has_it_speak` counts the lines so that none slips in by habit.

## Heart
- **Every season is about something a person wants** that isn't the plot: to be known by name (Chad), to be told (Gordon), to
  be asked (Mavis), to say hello to your mother (Edmund). Know what it is before writing the jokes.
- **Plant it small and pay it off once.** The Intern takes the tea up in episode 1, and Lady Hollowmere finds out who
  brought it in the finale. One plain sentence does it. Don't explain the feeling afterwards.
- **Never undercut it.** No joke straight after a sincere line, and no onlooker to deflate it. The joke can come first.
- **Funny people are still people.** A villain gets one line that says why. Suffering isn't the punchline.
- An optional find may deepen it, but the finale can't depend on one.

## Story structure
- **Show logic must make sense.** Velocorp is the production company, so nothing can take Velocorp over. Ask
  who owns what and who wants what before writing a conflict.
- **Exposition.** Every season has a short `blurb` (the logline) and a `premise` of two or three sentences. The
  premise says who everyone is, what they want and why you're there. Never leave a name unexplained; the note
  that started this rule was "What is Paragon?".
- **The cast.** Every cast member has:
  - a `role` that says who they are to the story, e.g. "Dungeon Management: Head Office"
  - a `line` that explains them, not just a joke
  - a portrait of their own, painted for them (`art/portrait_art.py`; a boss's is under its `sprite` id). Example: Chad
    should look like a corporate bro. It shows a silhouette nobody else has, their place in the story behind them and
    one feeling. Nobody borrows a face, and somebody who changes gets a second one (Edmund out of hiding, Lady Hollowmere
    as a ghost).
  "You" is the player's own face: their species, body, hat and colours.
- **The story follows the levels.** Each chapter names its `set` (the biome of that floor) and an `objective`
  in plain words ("Infiltrate the Sewers and find..."). The validator checks the sets against the floor order.
  The narrative must explain the route, for example why you start in the Sewers and climb to the head office.
  Floors are split evenly between an org's sets, so check which floor is on which set before writing.
- **One beat per floor.** When a floor starts, the show-runner advances the plot once: the chapter's intro
  plus its goal. Finding the floor's story prop plays the reaction and teases the next floor (the
  `cliffhanger`). Don't add extra recaps or banners on top.
- **Boss and finale.** The last chapter sets up the season's boss, and the `finale` line pays the story off
  when the boss dies.
- **Every boss is in the story.** Each set ends with its boss, so a mid-season boss (Hollowmere's Curator on
  floor 3) needs a reason to be there in that chapter, and its fall gets a short `boss_dialogue` (only on a
  mid-season boss floor; the validator checks). Matt's Deck note (2026-12-10) "story telling is unclear" came
  from a season whose bosses contradicted it: the Curator died on floor 3 and the next floors talked about
  him winding down. Check the sets' `boss` before writing, and close every named thread in the finale.

## Quests (slow shows)
Matt's note (2026-12-12): **up the storytelling.** On a slow, story-led show (Gravemark, and the shows after
it) a chapter should feel like a quest, not a page on the floor: two to four steps, at least one that *uses*
something (a key on a lock, solvent on a portrait) and one that involves a character, with the main steps
opening the way on and characters reacting to what you've done. Never write a later line that assumes a side
step. Velocorp keeps its one memo per floor: a simple story suits a fast show. Plan and Hollowmere rework:
[QUEST_PLAN.md](QUEST_PLAN.md). Steps go in the chapter's `steps` (AGENTS.md "New quest step").

## Natural speech
Matt's note (2026-12-30): the topics are fine, but a lot of the speech is disjointed and jumpy, "a little like AI
speech". Every spoken line was rewritten for this. It applies to dialogue, npc lines, barks, tips and announcer lines
(written documents, labels and boss shouts can stay clipped).
- **Answer the last line.** Each line replies to the one before it. If two lines could swap places, or one could be
  cut without anybody noticing, they aren't talking to each other.
- **Whole, joined-up sentences.** Say how one thought leads to the next (because, so, but, and then) instead of
  setting them side by side. "The well's fed off the river, and it's never been dry, not even in my gran's time", not "Nothing. Not a cupful.
  Never dry."
- **No inventory lines.** "Grave occupancy: zero. Yew: immaculate." is a form, not a voice. Say "There's
  nobody in it, and this was dug from the inside."
- **One joke per exchange, and let it land.** Set it up in ordinary speech and stop. No second punchline after it.
- **Patterns to avoid:** three clipped fragments in a row ("Cold. Dark. Quiet."), "That isn't X; it's Y", "Not a
  desk. Not a stapler.", repeating a word as its own sentence for effect, and a one-word sting at the end.
- **Say who and what.** The player hears each line once, in the middle of a game. Name the person or the thing
  before joking about it, and put directions ("in the cowshed, across the yard") in plain words.
- **Exceptions are characters.** The Curator ticks and the Dock Master runs out of breath. Give a clipped voice to
  one character on purpose, never to everybody.
- **Read the exchange aloud** before saving it. If you wouldn't say it to somebody in the room, rewrite it.

## Dialogue (the plot beats)
Matt's note (2026-12-08): the story read as one long voice line on the ON AIR banner, and it wasn't snarky
enough. Plot beats now **stop the action** and play in a dialogue box: the speaker pops up with a portrait,
their name and a speech bubble, and the player presses to continue (`StoryDialogue`). Three moments do this:
the floor start (`dialogue`), finding the floor's story prop (`found_dialogue`) and the boss falling on the
last floor (`finale_dialogue`).
- **An exchange, not a monologue.** Two to four lines (five at most), each one or two sentences, 200 characters
  max. The host (the show-runner) sets the scene; someone else in the story answers back. Don't make the player read a
  speech.
- **Funny and in character.** The exchange needs a joke, not every line in it. Most lines just say something the
  other person can answer, in the speaker's own voice:
  - Chad: loud, upbeat, says "champ", never reads anything, takes credit.
  - Viktor Gravemark: hushed, pretentious, finds everything profound.
  - The villains talk back: the Regional Manager is petty, the VP of Synergy is smug, Lady Hollowmere is
    imperious and very cross about being alive.
- **Speakers come from the cast.** `speaker` is a cast `name`, never the System AI, so the dialogue box can
  show their portrait. The season's `host` is the show-runner's cast name; the host stands on the left and
  everyone else on the right. The validator checks every speaker and line length.
- **The beat still moves the plot once.** The floor exchange says where you are and why; the GOAL (the
  chapter's `objective`) shows above it, so lines don't need to repeat it. The found exchange reacts to the
  document and ends with the tease of the next floor.
- Keep `intro`, `found` and `cliffhanger` too: they are the same beats as one line, used on the ON AIR banner
  in bot and smoke runs (which never stop for dialogue) and as fallbacks.

## Seasons and reruns
- Seasons are persistent per show. Winning season N opens season N+1.
- A new season means a new story, or the next part of the existing one. It is never the same story renumbered.
- A won season can air again as a rerun. It is labelled "Season 1: Title (Rerun 2)" and never "Season 2".
  Reruns tell the same story, harder and better paid (more XP, Residuals and Fame).
- Players pick the season and the rerun separately, at the Stage Door and on the title screen.
- Seasons come in different lengths on purpose, from about 20 minutes to about an hour (Matt, 2026-12-30). Decide a new
  season's `minutes` in its outline: the length sets how many chapters and quest steps there is room for.

## Checklist for a content run
1. Read this guide and the show's entry in GAME_DESIGN §3 (what the show satirises).
2. Write the `premise`, the cast with roles, lines and portraits, then one chapter per floor. Each chapter has
   its `set`, `objective`, `intro`, a prop document, `found`, and a `cliffhanger` on every floor but the last.
   Then write the `dialogue` and `found_dialogue` exchanges for every chapter and the `finale_dialogue`.
   A set-boss floor before the finale needs its `boss_dialogue` too (the validator checks both).
   Dialogue must hold in either order when a floor has no quest: the prop can be found before or after the boss.
3. Read every exchange aloud against "Natural speech". Then follow every named thing to the end: who has it now, does the reader already know this, and does the finale
   close it? Is there a line that is only there to be sincere, and does anything step on it? Reread every line against the Tone section. Cut show self-reference, especially in documents.
4. Run `dev.gd -- test` (`test_story.gd` validates sets, objectives, portraits and the cast). Then look at
   the premiere (`--premiere`), the dialogue box (`--dialogue`) and the Quests and Cast tabs (`--open=show_quests` / `show_cast`).
