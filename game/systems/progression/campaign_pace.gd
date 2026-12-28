class_name CampaignPace
extends RefCounted
## How fast a campaign character levels (pure; unit tested). Every campaign map has a level band
## (CampaignMap.level_min / level_max). XP counts in full below the band's top, and fades fast from there, so
## clearing a big map brings you to about its top level however many enemies stand on it, and going back to an
## early map is no way to outgrow the next one. Seasons and hubs have no band: XP is XP.
## Playtest 2026-12-28 (Matt): "Whole thing progresses too quickly".

## Share of the XP that counts at the band's top level, one above it, and beyond that.
const AT_TOP := 0.5
const ONE_ABOVE := 0.15
const BEYOND := 0.05
## No band: everything counts.
const NO_BAND := Vector2i.ZERO

## The band of the map being played (main.gd sets it with every scene).
static var band := NO_BAND


static func band_of(map: CampaignMap) -> Vector2i:
	if map == null or CampaignState.is_hub(map.id):
		return NO_BAND
	return Vector2i(map.level_min, map.level_max)


## The share of XP that counts for someone of `level` in band `p_band`.
static func share(level: int, p_band: Vector2i) -> float:
	if p_band == NO_BAND or level < p_band.y:
		return 1.0
	match level - p_band.y:
		0: return AT_TOP
		1: return ONE_ABOVE
	return BEYOND


## What `amount` raw XP is worth to `experience` in `p_band`: worked out level by level, so one big reward
## can't jump past the fade. A fraction: the caller carries what doesn't make a whole point.
static func worth(experience: Experience, amount: float, p_band: Vector2i) -> float:
	if p_band == NO_BAND:
		return amount
	var level := experience.level
	var into := float(experience.into_level)
	var left := amount
	var out := 0.0
	while left > 0.0:
		var s := share(level, p_band)
		var need := experience.curve.xp_to_next(level) - into
		if level >= experience.curve.max_level or left * s < need:
			return out + left * s
		out += need
		left -= need / s
		level += 1
		into = 0.0
	return out
