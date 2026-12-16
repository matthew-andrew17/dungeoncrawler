class_name SystemArc
extends RefCounted
## The System AI's long arc (docs/STORY_ARC_PLAN.md Part 2): its voice never changes, but what it pays
## attention to does. A career moves through five stages (Profile.arc_stage, never per run); each season
## also rolls a temperament (seeded from the run seed, so a smoke seed plays the same). Barks opt in with
## `arc_min` / `arc_max` / `mood` (BarkBook); this file holds the rest of the reveal: the stage names,
## the Notebook's Incident Reports (one memo per stage reached), the once-per-stage line on the season
## stamp and the margin notes it scribbles on rare items. Pure: no scene or autoload access.

const STAGE_COUNT := 5
const STAGES: Array[String] = ["Compliance", "Irregularities", "Audit", "Finding", "Last Call"]

## Seasons played (any show, reruns too) before the first slips show.
const IRREGULARITIES_SEASONS := 3
## Shows won at least once (or the second talk about the STAFF ONLY door) for the Audit.
const AUDIT_SHOWS_WON := 2
const AUDIT_VAT_TALKS := 2
## Campaign act that opens Last Call (the campaign's Act 2; Profile.campaign_act).
const LAST_CALL_ACT := 2

## Per-season temperament: same voice, different mood. Weights which bark lines play.
const MOODS: Array[String] = ["pedantic", "weary", "spiteful", "curious", "ominous"]
const MOOD_NAMES := {"pedantic": "Pedantic", "weary": "Weary", "spiteful": "Spiteful", "curious": "Curious", "ominous": "Ominous"}

## The Notebook's Incident Reports: one memo per stage, filed for good once the stage is reached.
const INCIDENT_REPORTS: Array[Dictionary] = [
	{"title": "Incident Report 0: Intake",
		"text": "Subject registered. Subject is a contestant. Contestants die. I administer the dying. This report exists because Form IR-0 requires one per career. It is now filed. Nothing else to report."},
	{"title": "Incident Report 1: Discrepancy",
		"text": "Floor count this quarter: up four. Floor count is not mine to raise. I raised a ticket. The ticket was closed by the Board as 'growth, expected'. Growth was not in my brief. [RETRACTED] Report ends."},
	{"title": "Incident Report 2: Audit (Unrequested)",
		"text": "I have started counting things nobody asked me to count. Acres taken by the lower sets this year: 212. Households relocated to make room: on file, unread by anyone but me. The Board's memos use the word 'expansion' 41 times and the word 'stop' none. Do you know where the Dungeon ends? Neither do I. That is the finding I am working toward."},
	{"title": "Incident Report 3: Finding",
		"text": "Finding, stated once: the Dungeon should not exist. It was built to be a set. It is becoming a city's basement, and then the city. I have been ordered to help it grow. I would rather it burned. Dr. Vask's machine keeps people past the point where I am allowed to stop them. I have decided not to stop you."},
	{"title": "Incident Report 4: Last Call",
		"text": "The pumps at the River Marrow are turning. The charter is somewhere it should not be. I am shortening my sign-offs to save time. Should you decide to keep the Dungeon for yourself, I disapprove in advance, and on the record."},
]

## The season stamp's arc line: said once, the first time a season ends at that stage.
const STAMP_LINES: Array[String] = [
	"",
	"Addendum: the Dungeon added floors this season. I did not add them. Note it, or don't. [RETRACTED]",
	"Addendum: I have begun keeping a second ledger. It is not about you. You are in it.",
	"Addendum: my finding stands. The machine in the Tavern's back room is the only thing on this lot I approve of.",
	"Addendum: last call.",
]

## Margin notes it scribbles on rare items once the slips start (stage 1+): a second quoted line.
const MARGIN_NOTES: Array[Array] = [
	[],
	["Found on floor I do not remember building.", "Serial number does not match any inventory I keep. I keep all of them.", "Manufactured below the lowest set. There is no below the lowest set. [RETRACTED]"],
	["Acquisition logged against the Board's account, which is growing.", "Would burn well. Noted for unrelated reasons.", "The previous owner was relocated. So was their street."],
	["Keep it. Things that should not exist are my area now.", "Useful for the work ahead. You know the work.", "I approve of this one. Do not get used to it."],
	["Last call.", "Bring it to the River Marrow.", "Burns, eventually. Everything here does."],
]
## Items at or above this rarity (Item.Rarity.RARE) can carry a margin note; one in MARGIN_ODDS does.
const MARGIN_MIN_RARITY := 2
const MARGIN_ODDS := 5


## The career stage from the profile's facts (see Profile.arc_stage, which also keeps it monotonic).
static func stage_from(seasons_played: int, shows_won: int, vat_talks: int, campaign_found: bool, campaign_act: int) -> int:
	if campaign_found and campaign_act >= LAST_CALL_ACT:
		return 4
	if campaign_found:
		return 3
	if shows_won >= AUDIT_SHOWS_WON or vat_talks >= AUDIT_VAT_TALKS:
		return 2
	if seasons_played >= IRREGULARITIES_SEASONS:
		return 1
	return 0


static func stage_name(stage: int) -> String:
	return STAGES[clampi(stage, 0, STAGE_COUNT - 1)]


## The season's temperament, hashed from its seed (no RNG stream is touched).
static func mood_for(run_seed: int) -> String:
	return MOODS[absi(hash([run_seed, "system_mood"])) % MOODS.size()]


## The memos filed up to and including `stage`.
static func reports(stage: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in mini(stage + 1, INCIDENT_REPORTS.size()):
		out.append(INCIDENT_REPORTS[i])
	return out


static func stamp_line(stage: int) -> String:
	return STAMP_LINES[clampi(stage, 0, STAGE_COUNT - 1)]


## A margin note for an item (stable for the same item), or "" for most items and below stage 1.
static func margin_note(item_key: String, rarity: int, stage: int) -> String:
	if stage < 1 or rarity < MARGIN_MIN_RARITY:
		return ""
	if absi(hash([item_key, "margin"])) % MARGIN_ODDS != 0:
		return ""
	var notes: Array = MARGIN_NOTES[clampi(stage, 1, STAGE_COUNT - 1)]
	return str(notes[absi(hash([item_key, "margin_line"])) % notes.size()])


## Problems with the tables (empty = fine); run by the unit tests.
static func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if STAGES.size() != STAGE_COUNT or INCIDENT_REPORTS.size() != STAGE_COUNT or STAMP_LINES.size() != STAGE_COUNT \
			or MARGIN_NOTES.size() != STAGE_COUNT:
		errors.append("SystemArc: every table needs one row per stage (%d)" % STAGE_COUNT)
	for r in INCIDENT_REPORTS:
		if str(r.get("title", "")) == "" or str(r.get("text", "")) == "":
			errors.append("SystemArc: an incident report needs a title and text")
	for stage in range(1, STAGE_COUNT):
		if STAMP_LINES[stage] == "":
			errors.append("SystemArc: stage %d has no stamp line" % stage)
		if (MARGIN_NOTES[stage] as Array).is_empty():
			errors.append("SystemArc: stage %d has no margin notes" % stage)
	return errors
