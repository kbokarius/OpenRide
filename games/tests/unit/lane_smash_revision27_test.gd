extends GdUnitTestSuite

func _locked(rpm: float, tier := "hard", lane := 2) -> NeonRules:
	var rules := NeonRules.new()
	# Pin the released build-35 contract; current pace behaviour has its own suite.
	var course := preload("res://tests/fixtures/catalog_v14.gd").load_track("ls_10_01")
	course.courseVersion = 15
	course.generatorVersion = 12
	assert_array(rules.configure(NeonCourse.for_difficulty(course, tier), tier, 150)).is_empty()
	rules.elapsed_ms = 57990
	rules.distance_units = 1000 * 1000000
	rules.latest = {"cadence": rpm, "power": 150, "resistance": rules.lane_center(lane)}
	rules.selected_lane = lane
	rules.barrage.schedule = [{"barrageId": "fixed", "prepareMs": 51000, "startMs": 60000, "endMs": 95000, "laneIndex": lane, "slots": [0, 1]}]
	rules.barrage.active = true
	rules.barrage.section = rules.barrage.schedule[0].duplicate(true)
	for i in 199: rules.barrage._cadence.append(rpm)
	rules.barrage._cadence_sum = rpm * 199
	rules.barrage.update(rules)
	rules.elapsed_ms = 58000
	return rules

func test_bomb_distance_and_deadline_do_not_depend_on_entry_speed() -> void:
	var expected := -1.0
	for rpm in [0.0, 30.0, 70.0, 90.0, 140.0]:
		var rules := _locked(rpm)
		var shot: Dictionary = rules.barrage.shots[0]
		if expected < 0: expected = float(shot.targetMeters)
		assert_float(float(shot.targetMeters)).is_equal_approx(expected, 0.00001)
		assert_int(shot.impactMs - shot.lockMs).is_equal(11000)
		assert_str(str(shot.get("paceMode", ""))).is_equal("fixed_distance")

func test_every_track_and_seed_has_one_easier_recovery_after_two_or_three_work_sections() -> void:
	for minutes in LaneSmashCatalog.LENGTHS:
		var ids: Array = LaneSmashCatalog.tracks(minutes).map(func(row): return row.id)
		for seed_value in [1, 7, 9187, 2147483646]: ids.append(LaneSmashCatalog.random_id(minutes, seed_value))
		for id: String in ids:
			# This suite pins the released two/three-section work groups.
			# New burst-density layouts are covered by the current catalog suite.
			var course := preload("res://tests/fixtures/catalog_v14.gd").load_track(id)
			course.courseVersion = 15
			course.generatorVersion = 12
			assert_array(NeonCourse.validate(course)).is_empty()
			var works := 0
			var last_lane := -1
			var recoveries := 0
			for event: Dictionary in course.events:
				var role := str(event.get("role", ""))
				if role == "warmup": continue
				if role == "work":
					works += 1
					assert_int(works).is_less_equal(3)
					last_lane = int(event.laneIndex)
				elif role == "recovery":
					assert_int(works).is_between(2, 3)
					assert_int(event.laneIndex).is_less(last_lane)
					assert_int(event.laneIndex).is_between(1, 2)
					assert_int(event.endMs - event.startMs).is_greater_equal(15000)
					assert_str(event.type).is_equal("cruise")
					works = 0
					recoveries += 1
			assert_int(recoveries).override_failure_message(id + " missing recovery").is_greater(0)


func _ride_shot(rules: NeonRules, rpm: float, until := 69000, lane := -1, frame_ms := 50) -> void:
	var next_sample := rules.elapsed_ms
	var clock := rules.elapsed_ms
	while clock < until:
		var end := mini(clock + frame_ms, until)
		clock = end
		while next_sample < end:
			rules.push_sample({"t": next_sample, "seq": next_sample + 1, "cadence": rpm, "power": 150,
				"resistance": rules.lane_center(rules.barrage.target_lane() if lane < 0 else lane)})
			next_sample += 50
		rules.advance(end)


func test_fixed_distances_are_lane_based_and_kid_has_half_the_requirement() -> void:
	for lane in range(2, 6):
		var adult := _locked(80, "extreme", lane)
		var kid := _locked(40, "kid", lane)
		var a: Dictionary = adult.barrage.shots[0]
		var k: Dictionary = kid.barrage.shots[0]
		var pace := 90.0 if lane < 4 else 75.0
		assert_float(float(a.requiredAverageRpm)).is_equal(pace)
		assert_float(float(k.requiredDistanceMeters) * 2).is_equal_approx(float(a.requiredDistanceMeters), 0.0001)
		assert_float(float(k.halfLength) * 2).is_equal(float(a.halfLength))
		assert_float(float(a.targetMeters) + LaneSmashBarrage.clearance_margin(a) - 1000).is_equal_approx(float(a.requiredDistanceMeters), 0.0001)
		for tier: String in NeonRules.CURRENT_TIERS:
			if tier != "kid": assert_float(float(_locked(20, tier, lane).barrage.shots[0].targetMeters)).is_equal(float(a.targetMeters))


func test_pass_hit_and_hold_back_depend_on_distance_and_award_only_once() -> void:
	for tier in ["hard", "kid"]:
		for lane in [2, 5]:
			for outcome in ["passed", "hit", "held_back"]:
				var rules := _locked(0, tier, lane)
				rules.score_units = 10000 * NeonRules.UNIT
				var shot: Dictionary = rules.barrage.shots[0]
				var rpm := float(shot.requiredAverageRpm) + 10 if outcome == "passed" else (float(shot.requiredAverageRpm) - 5 if outcome == "hit" else 0.0)
				_ride_shot(rules, rpm)
				assert_str(shot.outcome).is_equal(outcome)
				assert_int(shot.points).is_equal(3600 if outcome == "passed" else (-1800 if outcome == "hit" else 0))
				if outcome == "passed": assert_int(shot.resolvedMs).is_less(int(shot.impactMs))
				var score := rules.score_units
				_ride_shot(rules, 0, 70000)
				assert_int(rules.score_units).is_equal(score)


func test_fixed_target_pause_wrong_lane_and_frame_independence() -> void:
	var snapshots: Array = []
	for frame_ms in [8, 17, 33, 100]:
		var rules := _locked(0)
		_ride_shot(rules, 100, 63000, -1, frame_ms)
		var locked := rules.barrage.shots[0].duplicate(true)
		var distance := rules.distance_units
		rules.pause("sensor")
		rules.advance(120000)
		assert_int(rules.elapsed_ms).is_equal(63000)
		assert_int(rules.distance_units).is_equal(distance)
		assert_dict(rules.barrage.shots[0]).is_equal(locked)
		rules.resume()
		_ride_shot(rules, 100, 69000, -1, frame_ms)
		snapshots.append(rules.barrage.shots[0].duplicate(true))
	for snapshot: Dictionary in snapshots: assert_dict(snapshot).is_equal(snapshots[0])
	var wrong := _locked(100)
	_ride_shot(wrong, 140, 61000, 0)
	assert_bool(wrong.barrage.shots[0].rapid).is_true()
	assert_bool(wrong.barrage.shots[0].hit).is_true()
	assert_int(wrong.barrage.shots[0].points).is_less_equal(0)


func test_saved_revision26_keeps_adaptive_targets_and_identity() -> void:
	var course: Dictionary = preload("res://tests/fixtures/catalog_v11.gd").load_track("ls_10_01")
	var rules := NeonRules.new()
	assert_array(rules.configure(course, "hard", 150)).is_empty()
	assert_int(rules.scoring_version).is_equal(13)
	assert_array(course.events.filter(func(e): return e.get("role", "") == "recovery")).is_empty()
	var fingerprint := NeonCourse.fingerprint(course)
	for time in range(0, 120000, 50):
		rules.push_sample({"t": time, "seq": time+1, "cadence": 90, "power": 150, "resistance": NeonRules.band_center(LaneSmashSteering.target_for(rules), "hard")})
		rules.advance(time+50)
	assert_array(rules.barrage.shots).is_not_empty()
	assert_bool(rules.barrage.shots[0].has("baselineRpm")).is_true()
	assert_bool(rules.barrage.shots[0].has("paceMode")).is_false()
	assert_str(NeonCourse.fingerprint(rules.course)).is_equal(fingerprint)


func test_malformed_work_recovery_metadata_is_rejected() -> void:
	for change in ["missing", "too_short", "not_easier", "four_work", "wrong_cycle"]:
		var course := NeonCourse.load_course("ls_10_01")
		var recovery: Dictionary = course.events.filter(func(e): return e.get("role", "") == "recovery")[0]
		match change:
			"missing": recovery.erase("role")
			"too_short": recovery.endMs = int(recovery.startMs) + 10000
			"not_easier": recovery.laneIndex = 5
			"four_work": recovery.role = "work"
			"wrong_cycle": recovery.cycleIndex = 99
		course.hazards = []
		assert_array(NeonCourse.validate(course)).override_failure_message(change).is_not_empty()


func test_late_attacks_cancel_even_when_their_delayed_start_is_after_the_finish() -> void:
	var rules := _locked(80)
	rules.barrage.active = false
	rules.barrage.section = {}
	rules.barrage.schedule = [{"barrageId": "late", "prepareMs": 691000, "startMs": 700000, "endMs": 735000, "laneIndex": 2, "slots": [0, 1]}]
	rules.elapsed_ms = 540000
	rules.cooldown = true
	rules.barrage.update(rules)
	assert_bool(rules.barrage.active).is_false()
	assert_bool(rules.barrage.schedule[0].cancelled).is_true()
	assert_int(rules.barrage.cursor).is_equal(1)


func test_fixed_gauge_and_top_prompt_agree_from_lock_and_show_recovery_as_easy() -> void:
	var rules := _locked(0, "kid", 5)
	var shot: Dictionary = rules.barrage.shots[0]
	var gauge := LaneSmashBarrageGauge.read(rules)
	assert_str(gauge.prompt).is_equal("PEDAL FASTER")
	assert_str(gauge.detail).is_equal("37.5+ rpm average")
	assert_float(float(gauge.safeEdge)).is_equal(11.5)
	var status: NeonStatus = auto_free(NeonStatus.new())
	status.rules = rules
	add_child(status)
	status.set_process(false)
	status.refresh()
	assert_str(status.target.text).contains("PEDAL FASTER")
	rules.barrage.active = false
	rules.events = [{"eventId": "recovery", "role": "recovery", "type": "cruise", "startMs": 0, "endMs": 15000, "laneIndex": 2}]
	rules._event_cursor = 0
	rules.distance_units = 0
	rules.latest.resistance = rules.lane_center(2)
	rules.selected_lane = 2
	status.refresh()
	assert_str(status.heading.text).is_equal("NOW · RECOVERY")
	assert_str(status.target.text).is_equal("EASY PEDALLING")


# End of suite.
