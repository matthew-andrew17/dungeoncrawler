extends TestCase
## SaveFile: crash-safe JSON writes shared by every save (profile, run, campaign, field notes).

const PATH := "user://test_save_file.json"


func _clean() -> void:
	SaveFile.remove(PATH)
	if FileAccess.file_exists(PATH + SaveFile.QUARANTINE_SUFFIX):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + SaveFile.QUARANTINE_SUFFIX))


func test_writes_replace_the_old_save_and_leave_no_temp_file() -> void:
	_clean()
	assert_true(SaveFile.write_json(PATH, {"a": 1}))
	assert_true(SaveFile.write_json(PATH, {"a": 2}, "\t"), "writing over an existing save")
	assert_false(FileAccess.file_exists(PATH + SaveFile.TMP_SUFFIX), "the temp file is moved into place")
	var data: Variant = SaveFile.read_json(PATH)
	assert_true(data is Dictionary and int(data.a) == 2)
	_clean()


func test_a_crash_before_the_rename_is_recovered_from_the_temp_copy() -> void:
	_clean()
	var file := FileAccess.open(PATH + SaveFile.TMP_SUFFIX, FileAccess.WRITE)
	file.store_string(JSON.stringify({"a": 3}))
	file.close()
	assert_true(SaveFile.exists(PATH))
	var data: Variant = SaveFile.read_json(PATH)
	assert_true(data is Dictionary and int(data.a) == 3)
	SaveFile.remove(PATH)
	assert_false(SaveFile.exists(PATH), "remove deletes the temp copy too")


func test_unreadable_saves_are_kept_aside() -> void:
	_clean()
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{ half a save")
	file.close()
	assert_true(SaveFile.read_json(PATH) == null)
	SaveFile.quarantine(PATH)
	assert_eq(FileAccess.get_file_as_string(PATH + SaveFile.QUARANTINE_SUFFIX), "{ half a save")
	_clean()


func test_run_and_campaign_saves_reject_only_versions_they_cannot_read() -> void:
	assert_true(RunState.migrate({"version": RunState.VERSION}).size() > 0)
	assert_true(RunState.migrate({"version": RunState.VERSION + 1}).is_empty())
	assert_true(CampaignState.migrate({"version": CampaignState.VERSION}).size() > 0)
	assert_true(CampaignState.migrate({"version": CampaignState.VERSION + 1}).is_empty())
