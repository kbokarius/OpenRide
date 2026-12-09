extends GdUnitTestSuite

const BASE_COUNTS := {10: 6, 15: 10, 20: 13, 30: 20}
const MULTIPLIERS := [1, 2, 4]

func test_all_named_and_random_tracks_have_three_honest_burst_levels() -> void:
	for minutes: int in LaneSmashCatalog.LENGTHS:
		var ids: Array = LaneSmashCatalog.tracks(minutes).map(func(row): return row.id)
		for seed_value in range(1, 65): ids.append(LaneSmashCatalog.random_id(minutes, seed_value * 9187))
		ids.append(LaneSmashCatalog.random_id(minutes, 2147483646))
		var counts := [0, 0, 0]
		for index in ids.size():
			var course := NeonCourse.load_course(ids[index])
			assert_array(NeonCourse.validate(course)).override_failure_message(ids[index]).is_empty()
			var level := index % 3 if index < 25 else int(course.seed) % 3
			assert_int(int(course.get("powerBurstLevel", -1))).override_failure_message(ids[index]).is_equal(level)
			var expected: int = BASE_COUNTS[minutes] * MULTIPLIERS[level]
			assert_int(course.events.filter(func(e): return e.type == "burst").size()).is_equal(expected)
			assert_int(int(course.get("powerBurstCount", -1))).is_equal(expected)
			assert_str(NeonCourse.fingerprint(course)).is_equal(NeonCourse.fingerprint(NeonCourse.load_course(ids[index])))
			var previous := {}
			for event: Dictionary in course.events:
				var length := int(event.endMs) - int(event.startMs)
				if event.type == "burst": assert_int(length).is_between(5000, 7000)
				else: assert_int(length).is_greater_equal(10000)
				if not previous.is_empty():
					var jump := absi(int(event.laneIndex) - int(previous.laneIndex))
					assert_int(jump).is_less_equal(3)
					assert_int(int(event.startMs) - int(previous.endMs)).is_greater_equal(2000 if jump == 0 else LaneSmashCatalog.transition_gap(jump))
				previous = event
			assert_int(int(course.durationMs) - int(previous.endMs)).is_between(0, 59999)
			if index < 25:
				counts[level] += 1
				var row: Dictionary = LaneSmashCatalog.tracks(minutes)[index]
				assert_int(int(row.get("powerBurstCount", -1))).is_equal(expected)
				assert_int(int(row.get("powerBurstLevel", -1))).is_equal(level)
		assert_array(counts).is_equal([9, 8, 8])

func test_burst_metadata_and_expanded_groups_cannot_bypass_validation() -> void:
	for change in ["missing_level", "bad_level", "bad_count", "legacy_limits"]:
		var course := NeonCourse.load_course("ls_15_03")
		match change:
			"missing_level": course.erase("powerBurstLevel")
			"bad_level": course.powerBurstLevel = 3
			"bad_count": course.powerBurstCount = 999
			"legacy_limits": course.courseVersion = 18
		assert_array(NeonCourse.validate(course)).override_failure_message(change).is_not_empty()
