class_name SaveFile
extends RefCounted
## Crash-safe JSON saves, shared by the Profile, RunState, CampaignState and FieldNotes.
##
## A save is written to `<path>.tmp` first and then renamed over the real file, so a crash or power
## loss mid-write leaves the previous save intact instead of a half-written one. If a platform can't
## rename over an existing file, the old file is removed first; `read_json` then falls back to the
## `.tmp` copy, which covers a crash between those two steps.
##
## A save that a newer or older build can't use is never silently thrown away: `quarantine` copies it
## to `<path>.unreadable` before the game starts fresh, so it can still be migrated by hand.

const TMP_SUFFIX := ".tmp"
const QUARANTINE_SUFFIX := ".unreadable"


## Writes `data` as JSON (pretty-printed when `indent` isn't empty). Returns false if it couldn't.
static func write_json(path: String, data: Variant, indent: String = "") -> bool:
	var tmp := path + TMP_SUFFIX
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("SaveFile: can't write %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(data, indent))
	file.close()
	var from := ProjectSettings.globalize_path(tmp)
	var to := ProjectSettings.globalize_path(path)
	if DirAccess.rename_absolute(from, to) == OK:
		return true
	# Some platforms won't rename over an existing file.
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(to)
	if DirAccess.rename_absolute(from, to) != OK:
		push_warning("SaveFile: can't move %s into place" % tmp)
		return false
	return true


## True if there is a save at `path` (or a finished `.tmp` copy waiting to be moved into place).
static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + TMP_SUFFIX)


## The parsed JSON at `path`, or its `.tmp` copy if the real file is missing; null if neither reads.
static func read_json(path: String) -> Variant:
	for p: String in [path, path + TMP_SUFFIX]:
		if not FileAccess.file_exists(p):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(p)) == OK:
			return json.data
		push_warning("SaveFile: %s is unreadable (%s)" % [p, json.get_error_message()])
	return null


## Keeps a copy of a save the game is about to ignore, at `<path>.unreadable` (the latest one wins).
static func quarantine(path: String) -> void:
	var source := path if FileAccess.file_exists(path) else path + TMP_SUFFIX
	if not FileAccess.file_exists(source):
		return
	var file := FileAccess.open(path + QUARANTINE_SUFFIX, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(FileAccess.get_file_as_string(source))
	file.close()
	push_warning("SaveFile: kept a copy of %s at %s" % [source, path + QUARANTINE_SUFFIX])


## Deletes a save and any `.tmp` copy of it.
static func remove(path: String) -> void:
	for p: String in [path, path + TMP_SUFFIX]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
