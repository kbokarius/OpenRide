extends GdUnitTestSuite


func _space() -> NeonSpace:
	var space: NeonSpace = auto_free(NeonSpace.new())
	add_child(space)
	space._warming = false
	return space


func _hold(tier := "challenging") -> NeonRules:
	var rules := NeonRules.new()
	var data := NeonCourse.for_difficulty(NeonCourse.load_course("ls_15_02"), tier)
	assert_array(rules.configure(data, tier, 150)).is_empty()
	while rules.current_event().type != "hold": rules._event_cursor += 1
	var event := rules.current_event()
	rules.selected_lane = event.laneIndex
	rules.settled_lane = event.laneIndex
	rules.latest = {"cadence": event.cadenceMin, "resistance": rules.lane_center(event.laneIndex)}
	rules.speed_kph = 30.0
	return rules


func _contact(event: Dictionary, tick := 2) -> float:
	var anchor := (int(event.startMs) + 600 * tick) * 0.001 * NeonRules.MAX_SPEED_MPS
	return anchor - (NeonSpace.wheel_contact_reach("hold") + 0.6325) / NeonSpace.STRETCH


func _at(space: NeonSpace, rules: NeonRules, distance: float, lane: float, dt := 0.033) -> void:
	rules.distance_units = roundi(distance * 1000000)
	space.update_view(rules, dt, lane, -1, false, "")


func test_a_charger_is_cut_once_at_the_front_wheel_without_extra_points() -> void:
	var space := _space()
	var contacts: Array[String] = []
	space.target_hit.connect(func(kind: String): contacts.append(kind))
	for tier: String in NeonRules.CURRENT_TIERS:
		var rules := _hold(tier)
		var event := rules.current_event()
		var hit := _contact(event)
		var before := space.slice_count
		contacts.clear()
		_at(space, rules, hit - 0.2, event.laneIndex)
		_at(space, rules, hit + 0.1, event.laneIndex)
		_at(space, rules, hit + 0.1, event.laneIndex)
		assert_array(contacts).is_equal(["hold"])
		assert_int(space.slice_count).is_equal(before + 1)
		assert_int(space.knockout_count).is_zero()
		assert_int(rules.score_units).is_zero()


func test_band_edges_work_but_misses_never_slice_or_add_a_penalty() -> void:
	var space := _space()
	for tier in ["kid", "challenging"]:
		var rules := _hold(tier)
		var event := rules.current_event()
		var lane := int(event.laneIndex)
		var hit := _contact(event)
		var mid := (float(event.cadenceMin) + float(event.cadenceMax)) * 0.5
		for rpm in [0, event.cadenceMin - 1, event.cadenceMin, mid, event.cadenceMax, event.cadenceMax + 1]:
			rules.latest.cadence = rpm
			rules.score_units = 1000 * NeonRules.UNIT
			var valid := float(rpm) >= float(event.cadenceMin) and float(rpm) <= float(event.cadenceMax)
			var before := space.slice_count
			_at(space, rules, hit - 0.15, lane)
			_at(space, rules, hit + 0.15, lane)
			assert_int(space.slice_count - before).is_equal(int(valid))
			assert_int(space.rivals._exits.size()).is_equal(1)
			assert_bool(space.rivals._exits[0].cut).is_equal(valid)
			assert_int(rules.score_units).is_equal(1000 * NeonRules.UNIT)
			assert_int(rules.penalty_units).is_zero()
		rules.latest.cadence = mid
		for settled in [-1, lane + 1, lane]:
			rules.settled_lane = settled
			var visual := lane + 1 if settled == lane else lane
			var before := space.slice_count
			_at(space, rules, hit - 0.1, visual)
			space.ghost_distance = hit
			rules.distance_units = roundi((hit + 0.1) * 1000000)
			space.update_view(rules, 0.03, visual, lane, true, "")
			assert_int(space.slice_count).is_equal(before)
			# Steering back in after the enemy passed cannot turn the miss into a kill.
			rules.settled_lane = lane
			_at(space, rules, hit + 0.15, lane)
			assert_int(space.slice_count).is_equal(before)


func test_only_alternating_arrows_charge_and_finish_belongs_to_its_own_section() -> void:
	for total in range(2, 50):
		assert_bool(NeonSpace.has_charger(0, total)).is_false()
		assert_bool(NeonSpace.has_charger(total - 1, total)).is_true()
		for i in range(2, total):
			assert_bool(NeonSpace.has_charger(i, total)).is_not_equal(NeonSpace.has_charger(i - 1, total))
	var space := _space()
	var rules := _hold()
	var event := rules.current_event()
	var finish := int(event.endMs) * 0.001 * NeonRules.MAX_SPEED_MPS
	var lane := float(event.laneIndex)
	_at(space, rules, finish - 0.4, lane)
	rules._event_cursor += 1
	_at(space, rules, finish + 0.1, lane)
	assert_int(space.slice_count).is_equal(1)
	_at(space, rules, finish + 0.2, lane)
	assert_int(space.slice_count).is_equal(1)
	_at(space, rules, finish + 2, lane, 1.0)
	assert_array(space.rivals._exits).is_empty()


func test_skips_attacks_and_sensor_interruptions_cannot_award_phantom_contacts() -> void:
	var space := _space()
	for cause in ["skipped", "closed", "attack", "sensor", "seek"]:
		var rules := _hold()
		var event := rules.current_event()
		var lane := int(event.laneIndex)
		var hit := _contact(event)
		_at(space, rules, hit - 0.2, lane)
		match cause:
			"skipped", "closed": rules.event_states[rules._event_cursor][cause] = true
			"attack": rules.barrage.active = true
			"sensor": rules.pause("sensor")
			"seek": _at(space, rules, hit - 7, lane)
		_at(space, rules, hit + 0.1, lane)
		assert_int(space.slice_count).is_zero()
		assert_array(space.rivals._exits).is_empty()


func test_blade_only_arms_on_a_live_target_and_releases_on_sensor_loss() -> void:
	var space := _space()
	var rules := _hold("kid")
	var event := rules.current_event()
	var lane := float(event.laneIndex)
	var start := int(event.startMs) * 0.001 * NeonRules.MAX_SPEED_MPS
	_at(space, rules, start - 0.5, lane)
	assert_bool(space.blade.visible).is_false()
	_at(space, rules, start + 0.1, lane)
	assert_bool(space.blade.visible).is_true()
	assert_float(space.blade._sweet).is_zero()
	rules.latest.cadence = event.cadenceMin + 5
	_at(space, rules, start + 0.5, lane)
	assert_float(space.blade._sweet).is_greater(0.0)
	rules.latest.cadence = 0
	for i in 6: _at(space, rules, start + 0.5, lane)
	assert_bool(space.blade.visible).is_false()
	rules.latest.cadence = event.cadenceMax
	_at(space, rules, start + 0.6, lane)
	assert_bool(space.blade.visible).is_true()
	rules.pause("sensor")
	_at(space, rules, start + 0.6, lane)
	assert_bool(space.blade.visible).is_false()


func test_rendering_both_sections_leaves_scores_penalties_and_ghost_trace_equal() -> void:
	var space := _space()
	for tier in ["kid", "extreme"]:
		var shown := NeonRules.new()
		var control := NeonRules.new()
		var data := NeonCourse.for_difficulty(NeonCourse.load_course("ls_10_01"), tier)
		for rules in [shown, control]:
			assert_array(rules.configure(data, tier, 150)).is_empty()
		var before := space.slice_count
		var hits := space.knockout_count
		var finish := int(shown.events[1].endMs)
		while shown.road_time_ms() < finish and shown.elapsed_ms < 100000:
			var t := shown.elapsed_ms
			var event := shown.current_event()
			var lane := int(event.laneIndex)
			var rpm := 100
			if event.type == "hold":
				var offset := shown.road_time_ms() - int(event.startMs)
				rpm = int(event.cadenceMax) + 6 if offset >= 3000 and offset < 4500 else int(event.cadenceMin)
			var sample := {"t":t, "seq":t+1, "cadence":rpm, "power":100, "resistance":shown.lane_center(lane)}
			for rules in [shown, control]:
				rules.push_sample(sample)
				rules.advance(t + 100)
			space.update_view(shown, 0.1, lane, lane, true, "")
		assert_int(space.slice_count).is_greater(before)
		assert_int(space.knockout_count).is_greater(hits)
		assert_int(shown.gun_hits).is_greater(0)
		assert_dict(shown.result()).is_equal(control.result())
		assert_array(shown.ghost_trace).is_equal(control.ghost_trace)


func test_split_parts_separate_through_bank_and_inversion_without_pool_growth() -> void:
	var rivals: LaneSmashRivals = auto_free(LaneSmashRivals.new())
	add_child(rivals)
	var children := rivals.get_child_count()
	var at := Transform3D(Basis.from_euler(Vector3(-0.5, 1.2, PI)), Vector3(33, 2, 70))
	for reduced in [false, true]:
		for speed in [0.0, 26.0, 50.0]:
			for style in 6:
				for frame in 31:
					var t := frame / 30.0
					var top := LaneSmashBlade.split_pose(at, style % 3, style, true, speed, t, reduced)
					var base := LaneSmashBlade.split_pose(at, style % 3, style, false, speed, t, reduced)
					assert_bool(top.is_finite() and base.is_finite()).is_true()
					if frame == 0: assert_bool(top.is_equal_approx(at) and base.is_equal_approx(at)).is_true()
					if frame == 10: assert_bool(top.is_equal_approx(base)).is_false()
		for i in 24:
			rivals.begin_frame(0.01, reduced)
			rivals.finish_charge(at, i, 50.0, i % 3 != 0)
			rivals.end_frame()
			assert_int(rivals._exits.size()).is_less_equal(LaneSmashRivals.MAX_EXITS)
		rivals.clear()
		assert_int(rivals.get_child_count()).is_equal(children)
		assert_array(rivals._exits).is_empty()
		for pool in rivals._pools: assert_int(pool.visible_instance_count).is_zero()
