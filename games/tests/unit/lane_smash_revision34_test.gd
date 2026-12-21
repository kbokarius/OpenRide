extends GdUnitTestSuite

const KID_BANDS := [Vector2i(7,10), Vector2i(11,13), Vector2i(14,17), Vector2i(18,20), Vector2i(21,24), Vector2i(25,27)]

func _old_kid(data: Dictionary) -> Dictionary:
	var old := data.duplicate(true)
	old.kidCadencePercent = 50
	for e: Dictionary in old.events:
		if e.type == "hold":
			e.cadenceMin = roundi(float(e.cadenceMin) * 0.5)
			e.cadenceMax = roundi(float(e.cadenceMax) * 0.5)
	return old

func _ride(tier: String, watts: int, rpm: float, legacy := false) -> Dictionary:
	var data := NeonCourse.load_course("ls_10_03")
	data = _old_kid(data) if legacy else NeonCourse.for_difficulty(data, tier)
	data.barrages = []
	var rules := NeonRules.new()
	assert_array(rules.configure(data, tier, 150)).is_empty()
	var index := 0
	while rules.events[index].type != "burst": index += 1
	var event: Dictionary = rules.events[index]
	while rules.road_time_ms() <= int(event.endMs) + 20 and rules.elapsed_ms < 300000:
		var t := rules.elapsed_ms
		var lane := int(rules.current_event().get("laneIndex", 0))
		var resistance: int = int((KID_BANDS[lane].x + KID_BANDS[lane].y) / 2) if tier == "kid" and not legacy else (NeonRules.band_center(lane, tier) if tier != "kid" else [1,5,8,12,15,19][lane])
		rules.push_sample({"t": t, "seq": t+1, "cadence": rpm, "power": watts, "resistance": resistance})
		rules.advance(t + 50)
	return {"rules": rules, "event": event, "state": rules.event_states[index]}

func test_new_kid_starts_at_seven_and_keeps_half_width_lanes() -> void:
	var rules := NeonRules.new()
	assert_array(rules.configure(NeonCourse.for_difficulty(NeonCourse.load_course("ls_10_01"), "kid"), "kid", 150)).is_empty()
	assert_int(rules.scoring_version).is_equal(18)
	for lane in 6:
		assert_vector(NeonRules.band(lane, "kid")).is_equal(KID_BANDS[lane])
		for resistance in range(KID_BANDS[lane].x, KID_BANDS[lane].y + 1):
			assert_int(NeonRules.lane_for(resistance, "kid")).is_equal(lane)
	for resistance in [0,6,28,100,10.5]: assert_int(NeonRules.lane_for(resistance, "kid")).is_equal(-1)

func test_kid_bursts_pay_challenging_points_at_equal_percentage() -> void:
	var adult := _ride("challenging", 150, 90)
	var kid := _ride("kid", 15, 45)
	var triple := _ride("kid", 45, 45)
	var below := _ride("kid", 14, 45)
	assert_float(kid.rules.burst_percentage(kid.event, kid.state)).is_equal_approx(100, 0.00001)
	assert_int(int(kid.state.scoreUnits)).is_equal(int(adult.state.scoreUnits))
	assert_int(int(kid.state.scoreUnits) / NeonRules.UNIT).is_equal(5040)
	assert_int(int(triple.state.scoreUnits)).is_equal(int(adult.state.scoreUnits) * 3)
	assert_int(int(below.state.scoreUnits)).is_zero()
	# A points-only increase must not reweight the Kid star calculation.
	var old := _ride("kid", 15, 45, true)
	assert_int(int(kid.state.baseUnits)).is_equal(int(old.state.baseUnits))
	assert_int(int(kid.state.possibleBaseUnits)).is_equal(int(old.state.possibleBaseUnits))
	assert_int(int(old.state.scoreUnits) / NeonRules.UNIT).is_equal(252)
	assert_int(old.rules.scoring_version).is_equal(17)

func test_all_new_kid_tracks_use_readable_cadence_and_leave_adults_unchanged() -> void:
	for minutes in LaneSmashCatalog.LENGTHS:
		var ids: Array = LaneSmashCatalog.tracks(minutes).map(func(row): return row.id)
		for seed_value in [1,77,104729,2147483646]: ids.append(LaneSmashCatalog.random_id(minutes, seed_value))
		for id: String in ids:
			var data := NeonCourse.load_course(id)
			var hash_before := NeonCourse.fingerprint(data)
			var kid := NeonCourse.for_difficulty(data, "kid")
			assert_array(NeonCourse.validate(kid)).override_failure_message(id).is_empty()
			assert_int(int(kid.get("kidModeVersion", 0))).is_equal(3)
			assert_dict(NeonCourse.for_difficulty(kid, "kid")).is_equal(kid)
			for i in data.events.size():
				var e: Dictionary = kid.events[i]
				if e.type == "hold":
					var low := 40 if e.get("role", "") == "warmup" else 50 if int(e.laneIndex) < 2 else 45 if int(e.laneIndex) < 4 else 40
					assert_vector(Vector2i(e.cadenceMin,e.cadenceMax)).is_equal(Vector2i(low,low+10))
				else: assert_dict(e).is_equal(data.events[i])
			for tier in ["light", "moderate", "hard", "challenging", "extreme"]:
				var adult := NeonCourse.for_difficulty(data, tier)
				assert_str(NeonCourse.fingerprint(adult)).is_equal(hash_before)
				assert_dict(adult).is_equal(data)

func test_legacy_kid_snapshots_keep_original_targets_and_resistance() -> void:
	var old := _old_kid(NeonCourse.load_course("ls_20_01"))
	var hash_before := NeonCourse.fingerprint(old)
	assert_dict(NeonCourse.for_difficulty(old, "kid")).is_equal(old)
	var rules := NeonRules.new()
	assert_array(rules.configure(JSON.parse_string(JSON.stringify(old)), "kid", 150)).is_empty()
	assert_str(NeonCourse.fingerprint(rules.course)).is_equal(hash_before)
	assert_array(rules.result().laneBands).is_equal([[0,3],[4,6],[7,10],[11,13],[14,17],[18,20]])
	assert_int(rules.scoring_version).is_equal(17)

func test_kid_hud_guidance_and_replay_benchmarks_use_the_saved_bands() -> void:
	var data := NeonCourse.load_course("ls_10_01")
	var current := NeonRules.new()
	assert_array(current.configure(NeonCourse.for_difficulty(data, "kid"), "kid", 150)).is_empty()
	var status: NeonStatus = auto_free(NeonStatus.new())
	status.rules = current
	add_child(status)
	status.set_process(false)
	for row in [[0, "Increase resistance to 7"], [28, "Lower resistance to 27"]]:
		var t := current.elapsed_ms
		current.push_sample({"t": t, "seq": t+1, "cadence": 45, "power": 15, "resistance": row[0]})
		current.advance(t + 200)
		status.refresh()
		assert_str(status.target.text).is_equal(row[1])
	var old := NeonRules.new()
	assert_array(old.configure(_old_kid(data), "kid", 150)).is_empty()
	var summary := NeonRecords.benchmark({"attemptId":"old", "riderId":"r", "comparisonKey":old.comparison_key("r"), "course":old.course, "result":old.result()})
	assert_bool(NeonBenchmark.matches(summary, current, "r")).is_false()
	assert_bool(NeonBenchmark.matches(summary, old, "r")).is_true()
	var replay := NeonRules.new()
	assert_array(replay.configure(JSON.parse_string(JSON.stringify(current.course)), "kid", 150)).is_empty()
	assert_str(replay.comparison_key("r")).is_equal(current.comparison_key("r"))
	assert_array(replay.result().laneBands).is_equal([[7,10],[11,13],[14,17],[18,20],[21,24],[25,27]])
	for tier in ["light", "moderate", "hard", "challenging", "extreme"]:
		var adult := NeonRules.new()
		assert_array(adult.configure(data, tier, 150)).is_empty()
		assert_int(adult.scoring_version).is_equal(17)
		var start: int = {"light":15, "moderate":20, "hard":25, "challenging":30, "extreme":35}[tier]
		for lane in 6: assert_vector(adult.lane_band(lane)).is_equal(Vector2i(start+7*lane, start+7*lane+6))

func test_malformed_kid_profiles_cannot_silently_change_saved_rules() -> void:
	for value in [1, 4, 2.5, "2"]:
		var course := NeonCourse.load_course("ls_10_01")
		course.kidModeVersion = value
		assert_array(NeonCourse.validate(course)).is_not_empty()
	var mixed := NeonCourse.for_difficulty(NeonCourse.load_course("ls_10_01"), "kid")
	mixed.kidCadencePercent = 50
	assert_array(NeonCourse.validate(mixed)).is_not_empty()
