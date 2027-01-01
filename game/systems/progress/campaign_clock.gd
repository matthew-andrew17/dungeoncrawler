class_name CampaignClock
extends Node
## Keeps how long each campaign map takes the person playing it (CampaignState.times, saved with the campaign): talking,
## menus and the shop included, because that is how long an evening is. Nobody at the controls stops it (IDLE). Only for
## the Journal and the run notes: nothing in the game depends on it.

## Seconds without a key, a click or a stick moving before the clock stops waiting for you.
const IDLE := 120.0
## A longer gap than this between two frames is a hitch or a laptop lid, not play.
const LONGEST_FRAME := 1.0

var _campaign: CampaignState
var _last := 0
var _touched := 0


func setup(campaign: CampaignState) -> CampaignClock:
	_campaign = campaign
	return self


func _ready() -> void:
	name = "CampaignClock"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last = Time.get_ticks_usec()
	_touched = _last


func _input(_event: InputEvent) -> void:
	_touched = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	tally(_campaign, (now - _last) / 1000000.0, (now - _touched) / 1000000.0)
	_last = now


## Counts `seconds` on the map the party is on, unless nobody has touched anything for too long.
static func tally(campaign: CampaignState, seconds: float, untouched: float) -> void:
	if untouched < IDLE and seconds < LONGEST_FRAME:
		var key := String(campaign.map_id)
		campaign.times[key] = float(campaign.times.get(key, 0.0)) + seconds


## All the time a campaign has taken so far.
static func total(times: Dictionary) -> float:
	var out := 0.0
	for key: String in times:
		out += float(times[key])
	return out


## "12 min", or "1 h 05 min"; "" for under a minute.
static func words(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	if minutes < 1:
		return ""
	return "%d min" % minutes if minutes < 60 else "%d h %02d min" % [minutes / 60, minutes % 60]
