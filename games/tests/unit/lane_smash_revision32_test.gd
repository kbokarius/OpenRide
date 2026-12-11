extends GdUnitTestSuite

func _ride(rpm: float, watts: int, tier := "challenging", step := 50, wrong_lane := false, id := "ls_10_03", version := 20) -> Dictionary:
	var course := NeonCourse.for_difficulty(NeonCourse.load_course(id), tier)
	course.courseVersion = version
	course.barrages = []
	var rules := NeonRules.new()
	assert_array(rules.configure(course, tier, 150)).is_empty()
	var index := 0
	while rules.events[index].type != "burst": index += 1
	var event: Dictionary = rules.events[index]
	while rules.road_time_ms() <= int(event.endMs) + 20 and rules.elapsed_ms < 300000:
		var t := rules.elapsed_ms
		var lane := int(rules.current_event().get("laneIndex", 0))
		if wrong_lane and rules.road_time_ms() >= int(event.startMs) - 1000: lane = (int(event.laneIndex) + 1) % 6
		rules.push_sample({"t": t, "seq": t + 1, "cadence": rpm, "power": watts, "resistance": NeonRules.band_center(lane, tier)})
		rules.advance(t + step)
	return {"rules": rules, "event": event, "state": rules.event_states[index]}

func test_below_threshold_earns_nothing_and_old_rides_keep_old_scoring() -> void:
	var below := _ride(90, 149)
	assert_int(int(below.state.scoreUnits)).is_zero()
	assert_int(int(below.state.baseUnits)).is_zero()
	var old := preload("res://tests/fixtures/catalog_v15.gd").load_track("ls_10_01")
	var rules := NeonRules.new()
	assert_array(rules.configure(old, "challenging", 150)).is_empty()
	assert_int(rules.scoring_version).is_equal(16)

func test_exact_threshold_and_three_hundred_percent_pay_proportionally() -> void:
	var baseline := _ride(90, 150)
	var double := _ride(90, 300)
	var triple := _ride(90, 450)
	for pair: Array in [[baseline, 100.0], [double, 200.0], [triple, 300.0]]:
		var r: NeonRules = pair[0].rules
		assert_float(r.burst_percentage(pair[0].event, pair[0].state)).is_equal_approx(pair[1], 0.00001)
		assert_bool(r.burst_readout(pair[0].event, pair[0].state).unlocked).is_true()
		assert_int(int(pair[0].state.baseUnits)).is_equal(int(pair[0].state.possibleBaseUnits))
	assert_int(int(double.state.scoreUnits)).is_equal(int(baseline.state.scoreUnits) * 2)
	assert_int(int(triple.state.scoreUnits)).is_equal(int(baseline.state.scoreUnits) * 3)
	assert_int(int(_ride(90, 149, "challenging", 50, false, "ls_10_03", 19).state.scoreUnits)).is_greater(0)

func test_speed_wrong_lane_length_and_kid_calibration() -> void:
	var slow := _ride(45, 150)
	assert_int(int(slow.state.scoreUnits)).is_zero()
	var fast := _ride(120, 300)
	assert_float(fast.rules.burst_percentage(fast.event, fast.state)).is_equal_approx(266.666666, 0.0001)
	assert_int(int(_ride(120, 600, "challenging", 50, true).state.scoreUnits)).is_zero()
	for id in ["ls_10_01", "ls_10_02", "ls_10_03", "ls_15_03", "ls_20_03", "ls_30_03"]:
		var r := _ride(90, 150, "challenging", 50, false, id)
		assert_float(r.rules.burst_percentage(r.event, r.state)).override_failure_message(id).is_equal_approx(100.0, 0.00001)
		assert_int(int(r.state.scoreUnits)).is_greater(0)
	var kid := _ride(45, 15, "kid")
	assert_float(kid.rules.burst_percentage(kid.event, kid.state)).is_equal_approx(100.0, 0.00001)
	assert_int(int(_ride(45, 14, "kid").state.scoreUnits)).is_zero()
	var kid_hard := _ride(60, 34, "kid")
	assert_float(kid_hard.rules.burst_percentage(kid_hard.event, kid_hard.state)).is_between(300.0, 303.0)

func test_accumulation_is_frame_independent_and_has_no_three_hundred_cap() -> void:
	var expected := _ride(110, 380, "challenging", 10)
	for step in [20, 50, 100]:
		var actual := _ride(110, 380, "challenging", step)
		assert_dict(actual.state).is_equal(expected.state)
	var over := _ride(140, 600)
	assert_float(over.rules.burst_percentage(over.event, over.state)).is_greater(600.0)

func test_gauge_counts_smoothly_colors_up_and_only_success_pops() -> void:
	var gauge := LaneSmashBurstGauge.new()
	var box := Rect2(64, 340, 1792, 560)
	var bike := Vector2(950, 800)
	var live := {"eventId": "one", "percent": 50.0, "points": 0, "unlocked": false, "active": true, "inLane": true, "completed": false}
	gauge.update(0, live, bike, box)
	live.percent = 99.9
	gauge.update(0.05, live, bike, box)
	assert_float(gauge.shown_percent).is_between(50.1, 99.89)
	assert_int(gauge.displayed_percent()).is_less(100)
	gauge.complete(live)
	gauge.update(0.3, {}, bike, box)
	assert_bool(gauge.failed()).is_true()
	assert_int(gauge.displayed_percent()).is_equal(99)
	assert_float(gauge.pop_scale()).is_equal(1.0)
	gauge.update(2.0, {}, bike, box)
	live = {"eventId": "two", "percent": 280.0, "points": 5000, "unlocked": true, "active": true, "inLane": true, "completed": false}
	gauge.update(0, live, bike, box)
	live.percent = 300.0
	gauge.complete(live)
	gauge.update(0.3, {}, bike, box)
	assert_int(gauge.displayed_percent()).is_equal(300)
	assert_bool(gauge.failed()).is_false()
	assert_float(gauge.pop_scale()).is_greater(1.0)
	assert_float(gauge.pop_scale(true)).is_equal(1.0)
	assert_bool(LaneSmashBurstGauge.color_for(100).is_equal_approx(LaneSmashBurstGauge.color_for(300))).is_false()
	for x in [80, 300, 800, 1100, 1550, 1830]:
		gauge.update(0, live, Vector2(x, 800), box)
		assert_bool(box.encloses(Rect2(gauge.centre - gauge.SIZE * 0.5, gauge.SIZE))).is_true()

func test_final_contact_scores_before_cooldown_and_stops_cannot_build_charge() -> void:
	var course := NeonCourse.load_course("ls_10_03")
	course.barrages = []
	var rules := NeonRules.new()
	assert_array(rules.configure(course, "challenging", 150)).is_empty()
	var index := 0
	while rules.events[index].type != "burst": index += 1
	var event: Dictionary = rules.events[index]
	while rules.road_time_ms() < int(event.startMs) + 1000:
		var t := rules.elapsed_ms
		rules.push_sample({"t": t, "seq": t + 1, "cadence": 90, "power": 150, "resistance": NeonRules.band_center(int(rules.current_event().laneIndex), rules.tier)})
		rules.advance(t + 50)
	var before: Dictionary = rules.event_states[index].duplicate(true)
	for i in 100:
		var t := rules.elapsed_ms
		rules.push_sample({"t": t, "seq": t + 1, "cadence": 0, "power": 150, "resistance": NeonRules.band_center(int(event.laneIndex), rules.tier)})
		rules.advance(t + 50)
	assert_dict(rules.event_states[index]).is_equal(before)
	# Bring the final-minute boundary into this active burst. It must finish fully
	# before the runtime cooldown replaces later sections.
	rules.course.durationMs = rules.elapsed_ms + 60000
	while not rules.cooldown:
		var t := rules.elapsed_ms
		rules.push_sample({"t": t, "seq": t + 1, "cadence": 90, "power": 150, "resistance": NeonRules.band_center(int(event.laneIndex), rules.tier)})
		rules.advance(t + 10)
	assert_float(rules.burst_percentage(event, rules.event_states[index])).is_equal_approx(100.0, 0.00001)
	assert_bool(rules.burst_readout(event, rules.event_states[index]).unlocked).is_true()
