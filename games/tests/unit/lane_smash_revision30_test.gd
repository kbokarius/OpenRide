extends GdUnitTestSuite

const CURRENT := preload("res://tests/fixtures/catalog_v15.gd")
const OLD := preload("res://tests/fixtures/catalog_v14.gd")
const BURSTS := {10: 12, 15: 20, 20: 26, 30: 40}


func test_every_track_has_exactly_double_the_bursts_with_full_sections_and_safe_transitions() -> void:
	for minutes: int in LaneSmashCatalog.LENGTHS:
		var ids: Array = LaneSmashCatalog.tracks(minutes).map(func(row): return row.id)
		for seed_value in range(1, 65): ids.append(LaneSmashCatalog.random_id(minutes, seed_value * 9187))
		ids.append(LaneSmashCatalog.random_id(minutes, 2147483646))
		for id: String in ids:
			var old := OLD.load_track(id)
			var course := CURRENT.load_track(id)
			assert_array(NeonCourse.validate(course)).override_failure_message(id).is_empty()
			var bursts: Array = course.events.filter(func(e): return e.type == "burst")
			assert_int(bursts.size()).override_failure_message(id).is_equal(BURSTS[minutes])
			assert_int(bursts.size()).is_equal(old.events.filter(func(e): return e.type == "burst").size() * 2)
			assert_int(course.durationMs).is_equal(old.durationMs)
			assert_array(course.events.slice(0, 2)).is_equal(old.events.slice(0, 2))
			var previous := {}
			for event: Dictionary in course.events:
				var length := int(event.endMs) - int(event.startMs)
				if event.type == "burst":
					assert_int(length).is_between(5000, 7000)
					assert_str(event.role).is_equal("work")
					assert_int(event.laneIndex).is_between(2, 5)
				else: assert_int(length).is_greater_equal(10000)
				if not previous.is_empty():
					var jump := absi(int(event.laneIndex) - int(previous.laneIndex))
					assert_int(jump).is_less_equal(3)
					assert_int(int(event.startMs) - int(previous.endMs)).is_greater_equal(2000 if jump == 0 else LaneSmashCatalog.transition_gap(jump))
				previous = event
			assert_int(int(course.durationMs) - int(previous.endMs)).is_less(60000)


func test_new_layout_is_seeded_balanced_and_uses_unchanged_bomb_and_scoring_rules() -> void:
	for minutes: int in LaneSmashCatalog.LENGTHS:
		var budgets: Array[float] = []
		for row: Dictionary in LaneSmashCatalog.tracks(minutes):
			var course := CURRENT.load_track(row.id)
			assert_str(NeonCourse.fingerprint(course)).is_equal(NeonCourse.fingerprint(CURRENT.load_track(row.id)))
			assert_str(NeonCourse.fingerprint(course)).is_not_equal(NeonCourse.fingerprint(OLD.load_track(row.id)))
			assert_int(course.courseVersion).is_equal(18)
			assert_int(course.generatorVersion).is_equal(15)
			var budget := 0.0
			for event: Dictionary in course.events:
				if event.role == "warmup": continue
				budget += (int(event.endMs) - int(event.startMs)) * int(event.laneIndex)
			budgets.append(budget)
			var rules := NeonRules.new()
			assert_array(rules.configure(course, "challenging", 150)).is_empty()
			assert_int(rules.scoring_version).is_equal(16)
			assert_float(LaneSmashBarrage.pass_cadence(2, "challenging", rules.scoring_version)).is_equal(85.0)
			assert_float(LaneSmashBarrage.pass_cadence(5, "kid", rules.scoring_version)).is_equal(35.0)
		assert_float(budgets.max() / budgets.min()).override_failure_message(str(minutes) + "m exposure spread").is_less(1.025)


func test_saved_build36_layout_keeps_its_fingerprint_and_can_still_be_played() -> void:
	var course := OLD.load_track("ls_20_01")
	var fingerprint := NeonCourse.fingerprint(course)
	var rules := NeonRules.new()
	assert_array(rules.configure(course, "challenging", 150)).is_empty()
	assert_int(rules.scoring_version).is_equal(16)
	assert_int(rules.events.filter(func(e): return e.type == "burst").size()).is_equal(13)
	assert_str(NeonCourse.fingerprint(rules.course)).is_equal(fingerprint)


func test_burst_pairs_keep_clear_separation_and_cannot_bypass_recovery_limits() -> void:
	for change in ["old_version", "too_close", "third_burst"]:
		var course := CURRENT.load_track("ls_10_01")
		var group: Array = course.events.filter(func(e): return e.get("cycleIndex", -1) == 1 and e.role == "work")
		match change:
			"old_version": course.courseVersion = 17
			"too_close":
				var bursts: Array = group.filter(func(e): return e.type == "burst")
				var length := int(bursts[1].endMs) - int(bursts[1].startMs)
				bursts[1].startMs = bursts[0].endMs + 1000
				bursts[1].endMs = bursts[1].startMs + length
			"third_burst":
				var ordinary: Dictionary = group.filter(func(e): return e.type != "burst")[0]
				ordinary.type = "burst"
				ordinary.endMs = ordinary.startMs + 5000
		course.hazards = LaneSmashHazards.generate_guarded(course.events)
		assert_array(NeonCourse.validate(course)).override_failure_message(change).is_not_empty()
