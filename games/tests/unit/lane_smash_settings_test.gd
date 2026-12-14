extends GdUnitTestSuite

var _old_path := ""
var _audio: Dictionary


func before_test() -> void:
	_old_path = GameOptions.path
	_audio = {"music": AudioDirector.user_music_enabled, "sfx": AudioDirector.user_sfx_enabled}
	GameOptions.path = "user://settings_test_" + NeonRecords.new_id() + ".cfg"
	GameOptions.reload()


func after_test() -> void:
	if FileAccess.file_exists(GameOptions.path): DirAccess.remove_absolute(GameOptions.path)
	GameOptions.path = _old_path
	GameOptions.reload()
	AudioDirector.set_user_audio(_audio.music, _audio.sfx)


func test_upgrade_restores_ghost_and_defaults_once_for_existing_riders() -> void:
	var info := GameRegistry.info("neon_vector")
	var old := ConfigFile.new()
	for rider in ["1", "2", "guest"]:
		old.set_value(rider + "/neon_vector", "ghost", "off")
		old.set_value(rider + "/neon_vector", "motion", "reduced")
		old.set_value(rider + "/neon_vector", "graphics", "performance")
		old.set_value(rider + "/neon_vector", "music", "off")
	old.set_value(GameOptions.AUDIO_SECTION, "music", "off")
	old.set_value(GameOptions.AUDIO_SECTION, "sfx", "off")
	old.set_value(GameOptions.GRAPHICS_SECTION, GameOptions.GRAPHICS_KEY, "performance")
	old.set_value("1/other", "ghost", "off")
	assert_int(old.save(GameOptions.path)).is_equal(OK)
	assert_str(GameOptions.get_value(info, "ghost", "1")).is_equal("off")
	assert_int(GameOptions.restore_lane_smash_defaults_once()).is_equal(OK)
	assert_str(GameOptions.get_value(info, "ghost", "1")).is_equal("on")
	GameOptions.reload()
	for rider in ["1", "2", "guest", "new"]:
		for key in ["ghost", "music", "sfx"]:
			assert_str(GameOptions.get_value(info, key, rider)).is_equal("on")
		assert_str(GameOptions.get_value(info, "motion", rider)).is_equal("full")
		assert_str(GameOptions.get_value(info, "graphics", rider)).is_equal("auto")
	assert_str(GameOptions.graphics_tier("high")).is_equal("high")
	var saved := ConfigFile.new()
	assert_int(saved.load(GameOptions.path)).is_equal(OK)
	assert_str(saved.get_value("1/other", "ghost")).is_equal("off")
	_check_later_preferences(info)


func test_fresh_install_records_the_reset_before_any_preference_is_changed() -> void:
	assert_int(GameOptions.restore_lane_smash_defaults_once()).is_equal(OK)
	_check_later_preferences(GameRegistry.info("neon_vector"))


func _check_later_preferences(info: GameInfo) -> void:
	assert_bool(GameOptions.set_value(info, "ghost", "off", "1")).is_true()
	assert_bool(GameOptions.set_value(info, "motion", "reduced", "1")).is_true()
	assert_bool(GameOptions.set_value(info, "graphics", "high", "1")).is_true()
	assert_bool(GameOptions.set_value(info, "music", "off", "1")).is_true()
	assert_bool(GameOptions.set_value(info, "sfx", "off", "1")).is_true()
	GameOptions.set_graphics_tier("balanced")
	GameOptions.reload()
	assert_int(GameOptions.restore_lane_smash_defaults_once()).is_equal(OK)
	assert_str(GameOptions.get_value(info, "ghost", "1")).is_equal("off")
	assert_str(GameOptions.get_value(info, "ghost", "2")).is_equal("on")
	assert_str(GameOptions.get_value(info, "motion", "1")).is_equal("reduced")
	assert_str(GameOptions.get_value(info, "graphics", "1")).is_equal("high")
	assert_dict(GameOptions.audio_values()).is_equal({"music": false, "sfx": false})
	assert_str(GameOptions.graphics_tier("high")).is_equal("balanced")
