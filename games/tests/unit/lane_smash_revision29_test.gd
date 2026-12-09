extends GdUnitTestSuite


func _lock(course: Dictionary, tier: String, lane: int, entry_rpm := 0.0) -> NeonRules:
	var rules := NeonRules.new()
	assert_array(rules.configure(NeonCourse.for_difficulty(course, tier), tier, 150)).is_empty()
	rules.elapsed_ms = 57990
	rules.distance_units = 1000 * 1000000
	rules.latest = {"cadence": entry_rpm, "power": 150, "resistance": NeonRules.band_center(lane, tier)}
	rules.selected_lane = lane
	rules.barrage.schedule = [{"barrageId": "lane-pace", "prepareMs": 51000, "startMs": 60000, "endMs": 95000, "laneIndex": lane, "slots": [0, 1]}]
	rules.barrage.active = true
	rules.barrage.section = rules.barrage.schedule[0].duplicate(true)
	rules.barrage.update(rules)
	rules.elapsed_ms = 58000
	return rules


func test_every_named_and_random_course_uses_the_work_cadence_proportion() -> void:
	for minutes in LaneSmashCatalog.LENGTHS:
		var ids: Array = LaneSmashCatalog.tracks(minutes).map(func(row): return row.id)
		for seed_value in [7, 101, 9187, 2147483646]: ids.append(LaneSmashCatalog.random_id(minutes, seed_value))
		for id: String in ids:
			var course := preload("res://tests/fixtures/catalog_v14.gd").load_track(id)
			var cadence_targets := {}
			for event: Dictionary in course.events:
				if event.type == "hold" and event.get("role", "") == "work":
					cadence_targets[int(event.laneIndex)] = lerpf(float(event.cadenceMin), float(event.cadenceMax), 0.75)
			for tier in ["challenging", "kid"]:
				for lane in range(2, 6):
					var rules := _lock(course, tier, lane)
					var shot: Dictionary = rules.barrage.current_shot()
					var expected := (85.0 if lane < 4 else 70.0) * (0.5 if tier == "kid" else 1.0)
					assert_float(float(shot.requiredAverageRpm)).override_failure_message(id + " / " + tier + " lane " + str(lane + 1)).is_equal(expected)
					assert_float(float(shot.requiredAverageRpm)).is_equal(float(cadence_targets[lane]) * (0.5 if tier == "kid" else 1.0))
					assert_int(shot.impactMs - shot.lockMs).is_equal(11000)


func test_same_pace_passes_a_heavy_lane_but_not_a_lighter_lane() -> void:
	var course := preload("res://tests/fixtures/catalog_v14.gd").load_track("ls_20_01")
	for tier: String in NeonRules.CURRENT_TIERS:
		for lane in [2, 3, 4, 5]:
			var rules := _lock(course, tier, lane)
			rules.score_units = 10000 * NeonRules.UNIT
			var rpm := 37.5 if tier == "kid" else 75.0
			for time in range(58000, 69000, 50):
				rules.push_sample({"t": time, "seq": time + 1, "cadence": rpm, "power": 150, "resistance": NeonRules.band_center(lane, tier)})
				rules.advance(time + 50)
			var shot: Dictionary = rules.barrage.current_shot()
			assert_str(shot.outcome).is_equal("passed" if lane >= 4 else "hit")
			assert_int(shot.points).is_equal(3600 if lane >= 4 else -1800)
			if lane >= 4: assert_int(shot.resolvedMs).is_less(int(shot.impactMs))


func test_entry_speed_does_not_change_distance_and_gauge_uses_the_locked_requirement() -> void:
	var course := preload("res://tests/fixtures/catalog_v14.gd").load_track("ls_15_05")
	for tier in ["extreme", "kid"]:
		for lane in range(2, 6):
			var distance := -1.0
			for rpm in [0.0, 30.0, 80.0, 140.0]:
				var rules := _lock(course, tier, lane, rpm)
				var shot: Dictionary = rules.barrage.current_shot()
				if distance < 0: distance = float(shot.targetMeters)
				assert_float(float(shot.targetMeters)).is_equal(distance)
				var text := "42.5+ rpm average" if lane < 4 else "35.0+ rpm average"
				if tier != "kid": text = "85.0+ rpm average" if lane < 4 else "70.0+ rpm average"
				assert_str(LaneSmashBarrageGauge.read(rules).detail).is_equal(text)
				assert_bool(shot.has("baselineRpm")).is_false()


func test_build35_replays_retain_their_original_fixed_paces_and_identity() -> void:
	var current := preload("res://tests/fixtures/catalog_v14.gd").load_track("ls_20_01")
	var saved := current.duplicate(true)
	saved.courseVersion = 15
	saved.generatorVersion = 12
	var fingerprint := NeonCourse.fingerprint(saved)
	assert_str(NeonCourse.fingerprint(current)).is_not_equal(fingerprint)
	for tier in ["challenging", "kid"]:
		for lane in range(2, 6):
			var rules := _lock(saved, tier, lane)
			assert_int(rules.scoring_version).is_equal(14)
			assert_float(float(rules.barrage.current_shot().requiredAverageRpm)).is_equal((90.0 if lane < 4 else 75.0) * (0.5 if tier == "kid" else 1.0))
	assert_str(NeonCourse.fingerprint(saved)).is_equal(fingerprint)


func test_saved_midpoint_rules_remain_replayable_without_reinterpreting_scores() -> void:
	var current := preload("res://tests/fixtures/catalog_v14.gd").load_track("ls_20_01")
	assert_int(current.courseVersion).is_equal(17)
	assert_int(current.generatorVersion).is_equal(14)
	var saved := current.duplicate(true)
	saved.courseVersion = 16
	saved.generatorVersion = 13
	assert_str(NeonCourse.fingerprint(current)).is_not_equal(NeonCourse.fingerprint(saved))
	for tier in ["challenging", "kid"]:
		for lane in range(2, 6):
			var old := _lock(saved, tier, lane)
			assert_int(old.scoring_version).is_equal(15)
			assert_float(float(old.barrage.current_shot().requiredAverageRpm)).is_equal((80.0 if lane < 4 else 65.0) * (0.5 if tier == "kid" else 1.0))
			var updated := _lock(current, tier, lane)
			assert_int(updated.scoring_version).is_equal(16)
