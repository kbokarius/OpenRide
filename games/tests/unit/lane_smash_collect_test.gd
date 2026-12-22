extends GdUnitTestSuite


func test_collect_mixes_reactions_once_per_contact_on_every_difficulty() -> void:
	var space: NeonSpace = auto_free(NeonSpace.new())
	add_child(space)
	space._warming = false
	space.rivals.squish_rng.seed = 321
	var contacts: Array[String] = []
	space.target_hit.connect(func(kind: String): contacts.append(kind))
	for tier: String in NeonRules.CURRENT_TIERS:
		var rules := NeonRules.new()
		var data := NeonCourse.for_difficulty(NeonCourse.load_course("ls_15_02"), tier)
		assert_array(rules.configure(data, tier, 150)).is_empty()
		var section := rules.current_event()
		assert_str(section.type).is_equal("cruise")
		var lane := float(section.laneIndex)
		var reach := (NeonSpace.wheel_contact_reach("cruise") + 0.16) / NeonSpace.STRETCH
		var airborne := 0
		contacts.clear()
		for tick in 12:
			var hit := (int(section.startMs) + 600 * tick) * 0.001 * NeonRules.MAX_SPEED_MPS - reach
			# Let the previous animation finish, then cross this pad and repeat the frame.
			rules.distance_units = roundi((hit - 0.2) * 1000000)
			space.update_view(rules, 1.5, lane, -1, false, "")
			rules.distance_units = roundi((hit + 0.1) * 1000000)
			for frame in 2: space.update_view(rules, 0.03, lane, -1, false, "")
			assert_int(space.rivals._flights.size() + space.rivals._squishes.size()).is_equal(1)
			airborne += space.rivals._flights.size()
		assert_int(contacts.count("cruise")).is_equal(12)
		assert_int(airborne).is_between(1, 11)
		assert_int(rules.score_units).is_zero()


func test_squish_stays_on_the_pad_through_a_loop_and_expires_even_at_rest() -> void:
	var rivals: LaneSmashRivals = auto_free(LaneSmashRivals.new())
	add_child(rivals)
	var anchor := Transform3D(Basis.from_euler(Vector3(0.45, 0.2, PI)), Vector3(8, 10, -42))
	for reduced in [false, true]:
		for variant in 3:
			for speed in [0.0, 25.0, 50.0]:
				rivals.begin_frame(0.0, reduced)
				rivals._run_over(anchor, variant, variant, speed)
				var flat := false
				for frame in 60:
					rivals.begin_frame(1.0 / 30, reduced)
					rivals.end_frame()
					if rivals._squishes.is_empty(): break
					var local := anchor.affine_inverse() * rivals.squish_pose(rivals._squishes[0])
					assert_bool(local.is_finite()).is_true()
					assert_float(local.basis.determinant()).is_greater(0.0)
					assert_float(Vector2(local.origin.x, local.origin.z).length()).is_less(0.01)
					assert_float(local.origin.y).is_greater(-0.22)
					if reduced: assert_float(absf(local.basis.x.z)).is_less(0.001)
					if local.basis.y.length() < 0.3 and local.basis.x.length() > 1.0: flat = true
				assert_bool(flat).is_true()
				assert_int(rivals._squishes.size()).is_zero()
				assert_int(rivals._pools[variant].visible_instance_count).is_zero()


func test_reaction_mix_limits_streaks_and_clears_on_rewind() -> void:
	var rivals: LaneSmashRivals = auto_free(LaneSmashRivals.new())
	add_child(rivals)
	rivals.squish_rng.seed = 832
	var squished := [0, 0, 0]
	var streak := 0
	for i in 3000:
		rivals.begin_frame(1.5, false)
		rivals.collect(Transform3D.IDENTITY, i % 3, i, 30.0)
		if rivals._squishes.is_empty():
			streak = mini(streak, 0) - 1
		else:
			squished[i % 3] += 1
			streak = maxi(streak, 0) + 1
		assert_int(streak).is_between(-4, 2)
	for count: int in squished: assert_int(count).is_between(330, 470)
	for i in 12: rivals._run_over(Transform3D.IDENTITY, i % 3, i, 50.0)
	assert_int(rivals._squishes.size()).is_equal(LaneSmashRivals.MAX_SQUISHED)
	rivals.clear()
	assert_array(rivals._squishes).is_empty()
	assert_int(rivals._streak).is_zero()
	for pool in rivals._pools: assert_int(pool.visible_instance_count).is_zero()


func test_no_random_draw_for_misses_ghost_sensor_loss_or_repeated_frames() -> void:
	var space: NeonSpace = auto_free(NeonSpace.new())
	add_child(space)
	space._warming = false
	var rng := space.rivals.squish_rng
	rng.seed = 9
	var rules := NeonRules.new()
	var data := NeonCourse.for_difficulty(NeonCourse.load_course("ls_10_01"), "kid")
	assert_array(rules.configure(data, "kid", 150)).is_empty()
	var event := rules.current_event()
	var lane := int(event.laneIndex)
	var first := int(event.startMs) * 0.001 * NeonRules.MAX_SPEED_MPS
	first -= (NeonSpace.wheel_contact_reach("cruise") + 0.16) / NeonSpace.STRETCH
	for mode in ["miss", "paused", "live"]:
		var visual := lane + 1 if mode == "miss" else lane
		var before := rng.state
		rules.distance_units = roundi((first - 0.2) * 1000000)
		space.update_view(rules, 0.05, visual, lane, true, "")
		if mode == "paused": rules.pause("sensor")
		rules.distance_units = roundi((first + 0.1) * 1000000)
		space.update_view(rules, 0.05, visual, lane, true, "")
		assert_bool(rng.state != before).is_equal(mode == "live")
		var after := rng.state
		space.update_view(rules, 0.05, visual, lane, true, "")
		assert_int(rng.state).is_equal(after)
		if mode == "paused": rules.resume()
	assert_int(space.knockout_count).is_equal(1)
	assert_int(space.slice_count).is_zero()
