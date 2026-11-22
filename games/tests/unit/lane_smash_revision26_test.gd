extends GdUnitTestSuite

func _rules(version := 14) -> NeonRules:
	var course := NeonCourse.load_course("ls_10_01")
	course.courseVersion = version
	course.hazards = []
	var rules := NeonRules.new()
	assert_array(rules.configure(course, "hard", 150)).is_empty()
	return rules


func _shot(version: int, meters: float) -> NeonRules:
	var rules := _rules(version)
	rules.elapsed_ms = 69990
	rules.distance_units = roundi(meters * 1000000)
	rules.score_units = 10000 * NeonRules.UNIT
	rules.latest = {"cadence": 90, "power": 200, "resistance": NeonRules.band_center(2, "hard")}
	rules.selected_lane = 2
	rules.barrage.schedule = [{"barrageId": "test", "prepareMs": 51000, "startMs": 60000, "endMs": 95000, "laneIndex": 2, "slots": [0, 1]}]
	rules.barrage.active = true
	rules.barrage.section = rules.barrage.schedule[0].duplicate(true)
	rules.barrage._next_shot = 2
	rules.barrage.shots = [{"shotId": "test-1", "sectionId": "test", "fireMs": 60000,
		"impactMs": 70000, "fireRiderMeters": 0.0, "targetMeters": 100.0,
		"resolved": false, "hit": false, "points": 0}]
	rules.barrage.update(rules)
	return rules


func test_pass_reward_doubles_without_changing_penalties_or_held_back_reward() -> void:
	var passed := _shot(14, 130)
	assert_int(passed.barrage.shots[0].points).is_equal(3600)
	assert_int(passed.score_units).is_equal(13600 * NeonRules.UNIT)
	assert_int(_shot(14, 100).barrage.shots[0].points).is_equal(-1800)
	assert_int(_shot(14, 0).barrage.shots[0].points).is_zero()
	assert_int(_shot(13, 130).barrage.shots[0].points).is_equal(1800)
	var score := passed.score_units
	passed.barrage.update(passed)
	assert_int(passed.score_units).is_equal(score)


func test_cooldown_keeps_the_announced_cadence_section_and_its_full_geometry() -> void:
	var rules := _rules()
	rules.barrage.schedule = []
	rules.elapsed_ms = 540000
	rules.distance_units = 8000 * 1000000
	rules._event_cursor = 0
	var promised := {"eventId": "promised", "type": "hold", "laneIndex": 5,
		"startMs": 485000, "endMs": 495000, "cadenceMin": 55, "cadenceMax": 75}
	rules.events = [promised.duplicate(true)]
	rules.event_states.resize(1)
	rules.event_states[0].eventId = "promised"
	rules.last_target_lane = 5
	var original_state := rules.event_states[0].duplicate(true)
	rules._begin_cooldown()
	assert_dict(rules.current_event()).is_equal(promised)
	assert_dict(rules.event_states[0]).is_equal(original_state)
	assert_int(rules.events[1].laneIndex).is_equal(2)
	assert_int(rules.events[1].startMs).is_greater_equal(504000)


func test_only_committed_section_is_drawn_and_no_ordinary_preview_during_bombs() -> void:
	var rules := _rules()
	assert_int(rules.render_event_limit()).is_equal(1)
	rules._event_cursor = 3
	assert_int(rules.render_event_limit()).is_equal(4)
	rules.barrage.active = true
	assert_int(rules.render_event_limit()).is_zero()
	rules.barrage.active = false
	assert_int(rules.render_event_limit()).is_equal(4)
	assert_int(_rules(13).render_event_limit()).is_greater(1)


func test_lane_settle_is_one_sensor_interval_and_legacy_timing_is_preserved() -> void:
	for version in [13, 14]:
		var rules := _rules(version)
		rules.push_sample({"t": 0, "seq": 1, "cadence": 80, "power": 150, "resistance": 42})
		rules.advance(110)
		assert_int(rules.settled_lane).is_equal(2 if version == 14 else -1)
		rules.advance(160)
		assert_int(rules.settled_lane).is_equal(2)


func test_real_numeric_font_has_equal_digit_advances_in_every_live_readout() -> void:
	var look := LaneSmashMenuTheme.shared()
	var hud: Hud = auto_free(Hud.new())
	hud.set_skin(load("res://games/neon_vector/NeonVector.gd").hud_skin())
	var fonts: Array[Font] = [look.tabular_font(), look.caps_font()]
	for label: Label in hud.metrics.values + [hud.timer._value, hud.score._value]:
		fonts.append(label.get_theme_font("font"))
	for font: Font in fonts:
		for size in [30, 44, 60, 72]:
			var width := font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			for digit in "123456789":
				assert_float(font.get_string_size(digit, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x).is_equal_approx(width, 0.01)
			assert_float(font.get_string_size("11:11", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x).is_equal_approx(font.get_string_size("88:88", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, 0.01)


# End of suite.
