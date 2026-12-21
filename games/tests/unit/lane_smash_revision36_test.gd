extends GdUnitTestSuite


func _ride(tier: String, rpm: float, legacy := false) -> NeonRules:
	var data := NeonCourse.for_difficulty(NeonCourse.load_course("ls_15_02"), tier)
	if legacy: data.kidModeVersion = 2
	var rules := NeonRules.new()
	assert_array(rules.configure(data, tier, 150)).is_empty()
	for t in range(0, 10000, 100):
		rules.push_sample({"t": t, "seq": t + 1, "cadence": rpm, "power": 15, "resistance": rules.lane_band(0).x})
		rules.advance(t + 100)
	return rules


func test_kid_progress_without_changing_sensor_input_or_adult_pacing() -> void:
	var kid := _ride("kid", 54)
	var previous := _ride("kid", 54, true)
	assert_int(kid.kid_mode_version).is_equal(3)
	assert_float(float(kid.latest.cadence)).is_equal(54.0)
	assert_float(kid.speed_kph).is_equal_approx(67.5 * 60.0 / 140.0, 0.001)
	assert_float(kid.road_distance()).is_equal_approx(previous.road_distance() * 1.25, 0.001)
	assert_str(kid.comparison_key("r")).is_not_equal(previous.comparison_key("r"))
	for tier in ["light", "moderate", "hard", "challenging", "extreme"]:
		assert_float(_ride(tier, 67.5).road_distance()).is_equal_approx(kid.road_distance(), 0.001)
	assert_float(_ride("kid", 0).road_distance()).is_zero()
	for rpm in [112, 140, 200]:
		assert_float(_ride("kid", rpm).speed_kph).is_equal_approx(60.0, 0.001)


func test_kid_bomb_uses_the_same_physical_cadence_for_escape() -> void:
	for legacy in [false, true]:
		var rules := _ride("kid", 45, legacy)
		var barrage := rules.barrage
		barrage.schedule = [{"startMs":12010, "prepareMs":3010, "endMs":47010, "barrageId":"shot", "slots":[0,1], "laneIndex":3}]
		barrage.active = true
		barrage.update(rules)
		var shot := barrage.current_shot()
		var pace := LaneSmashBarrage.pass_cadence(3, "kid")
		var scale := 1.0 if legacy else 1.25
		assert_float(float(shot.requiredAverageRpm)).is_equal(pace)
		assert_float(float(shot.requiredDistanceMeters)).is_equal_approx(11.0 * pace * scale * NeonRules.MAX_SPEED_MPS / 140.0, 0.001)
		assert_float(LaneSmashBarrage.clearance_margin(shot)).is_equal_approx(11.5 * scale, 0.001)


func _at(space: NeonSpace, rules: NeonRules, metres: float, lane: float, delta := 0.05) -> void:
	rules.distance_units = roundi(metres * 1000000.0)
	space.update_view(rules, delta, lane, -1, false, "")


func test_collect_contact_is_once_per_pad_on_all_tiers_and_never_for_a_miss() -> void:
	var space: NeonSpace = auto_free(NeonSpace.new())
	add_child(space)
	space._warming = false
	for tier: String in NeonRules.CURRENT_TIERS:
		var rules := _ride(tier, 54)
		var index := 0
		while rules.events[index].type != "cruise": index += 1
		rules._event_cursor = index
		var event: Dictionary = rules.events[index]
		var lane := float(event.laneIndex)
		var before := space.knockout_count
		var old_score := rules.score_units
		var hit := (int(event.startMs) + 1200) / 1000.0 * NeonRules.MAX_SPEED_MPS
		hit -= (NeonSpace.wheel_contact_reach("cruise") + 0.16) / NeonSpace.STRETCH
		_at(space, rules, hit - 0.25, lane)
		assert_int(space.knockout_count).is_equal(before)
		_at(space, rules, hit + 0.05, lane)
		_at(space, rules, hit + 0.10, lane)
		assert_int(space.knockout_count).is_equal(before + 1)
		_at(space, rules, hit + 9.75, lane + 1)
		_at(space, rules, hit + 10.25, lane + 1)
		assert_int(space.knockout_count).is_equal(before + 1)
		rules._event_cursor += 1
		var finish := int(event.endMs) / 1000.0 * NeonRules.MAX_SPEED_MPS
		_at(space, rules, finish - 0.15, lane)
		_at(space, rules, finish + 0.05, lane)
		assert_int(space.knockout_count).is_equal(before + 2)
		assert_int(rules.score_units).is_equal(old_score)


func _attack(tier: String) -> NeonRules:
	var rules := _ride(tier, 54)
	rules.barrage.schedule = [{"startMs":12010, "prepareMs":3010, "endMs":47010, "barrageId":"shot", "slots":[0,1], "laneIndex":3}]
	rules.barrage.active = true
	rules.barrage.update(rules)
	rules.elapsed_ms += NeonRules.TICK
	rules.selected_lane = 3
	rules.score_units = 5000 * NeonRules.UNIT
	return rules


func test_both_kid_chases_keep_scoring_rapid_strikes_and_one_feedback_per_outcome() -> void:
	var space: NeonSpace = auto_free(NeonSpace.new())
	add_child(space)
	space._warming = false
	for outcome in ["passed", "hit", "held_back", "rapid"]:
		var rules := _attack("kid")
		var lane := 2 if outcome == "rapid" else 3
		var rpm := 65.0 if outcome == "passed" else (15.0 if outcome == "held_back" else 38.0)
		var paid := 0
		var seen := {}
		var start := rules.elapsed_ms
		var initial := rules.road_distance()
		space.update_view(rules, 0.05, lane, -1, false, "")
		while rules.elapsed_ms < start + 30000:
			var t := rules.elapsed_ms
			rules.push_sample({"t":t, "seq":t+1, "cadence":rpm, "power":15, "resistance":rules.lane_band(lane).x})
			rules.advance(t + 100)
			var shot := rules.barrage.current_shot()
			if shot.is_empty(): continue
			var age := rules.elapsed_ms - int(shot.lockMs)
			if age != 1500 and age != 2200 and not (bool(shot.resolved) and not seen.has(shot.shotId)): continue
			space.update_view(rules, 0.1, lane, -1, false, "")
			var view := space.barrage_view
			assert_bool(view.attacker.visible).is_false()
			assert_int(view._orb.multimesh.visible_instance_count).is_zero()
			assert_bool(LaneSmashBarrageGauge.read(rules).get("chase", false)).is_true()
			if not shot.resolved:
				assert_bool(view._zone.visible).is_true()
				assert_int(view._trail.multimesh.visible_instance_count).is_greater(0)
				continue
			seen[shot.shotId] = true
			assert_str(shot.outcome).is_equal("hit" if outcome == "rapid" else outcome)
			assert_int(shot.points).is_equal(3600 if outcome == "passed" else (0 if outcome == "held_back" else -1800))
			if outcome == "rapid": assert_int(shot.impactMs - shot.fireMs).is_equal(450)
			var feedback := view.take_feedback()
			assert_int(int(feedback.get("points", -123))).is_equal(int(shot.points))
			space.update_view(rules, 0.0, lane, -1, false, "")
			assert_dict(view.take_feedback()).is_empty()
			paid += int(shot.points)
		assert_int(seen.size()).is_equal(2)
		assert_int(rules.score_units).is_equal((5000 + paid) * NeonRules.UNIT)
		assert_float(rules.road_distance()).is_greater(initial)
		space.update_view(rules, 0.05, lane, -1, false, "")
		assert_int(space.barrage_view._trail.multimesh.visible_instance_count).is_zero()


func test_adult_attack_keeps_shooter_and_projectile() -> void:
	var space: NeonSpace = auto_free(NeonSpace.new())
	add_child(space)
	space._warming = false
	for tier in ["light", "moderate", "hard", "challenging", "extreme"]:
		var rules := _attack(tier)
		rules.elapsed_ms += 1500
		space.update_view(rules, 0.1, 3, -1, false, "")
		assert_bool(space.barrage_view.attacker.visible).is_true()
		assert_int(space.barrage_view._orb.multimesh.visible_instance_count).is_equal(1)
		assert_bool(LaneSmashBarrageGauge.read(rules).get("chase", false)).is_false()


func test_chase_geometry_stays_finite_in_turns_and_handles_late_escapes() -> void:
	var camera := Transform3D(Basis.from_euler(Vector3(1.2, -0.6, PI)), Vector3(310, -20, -1700))
	var landing := camera * Vector3(-4, -6, -18)
	var shot := _attack("kid").barrage.current_shot().duplicate(true)
	var lock := int(shot.lockMs)
	var end := int(shot.impactMs)
	for reduced in [false, true]:
		for lane in range(2, 6):
			for t in [lock + 100, lock + 1950, lock + 6800, end - 900, end - 1]:
				var state := LaneSmashChase.pose(shot, t, camera, lane, landing, reduced, camera * Vector3(3, -6, -18))
				var at: Transform3D = state.at
				assert_bool(at.is_finite()).is_true()
				assert_float(float(state.alpha)).is_between(0.0, 1.0)
				assert_float((camera.affine_inverse() * at.origin).z).is_less(-1.0)
			assert_dict(LaneSmashChase.pose(shot, end + 110, camera, lane, landing, reduced, camera * Vector3(3, -6, -18))).is_empty()
	var t := end - 400
	var initial: Transform3D = LaneSmashChase.pose(shot, t, camera, 3, landing, false, camera * Vector3(3, -6, -18)).at
	var rapid := shot.duplicate(true)
	rapid.merge({"rapid":true, "rapidMs":t, "impactMs":t+350}, true)
	var redirected: Transform3D = LaneSmashChase.pose(rapid, t, camera, 3, landing, false, camera * Vector3(3, -6, -18)).at
	assert_float(initial.origin.distance_to(redirected.origin)).is_less(0.001)
	var escaped := shot.duplicate(true)
	escaped.merge({"resolved":true, "resolvedMs":t, "outcome":"passed"}, true)
	var passing: Transform3D = LaneSmashChase.pose(escaped, t, camera, 3, landing, false, camera * Vector3(3, -6, -18)).at
	assert_float(initial.origin.distance_to(passing.origin)).is_less(0.001)
	assert_dict(LaneSmashChase.pose(escaped, t + 1000, camera, 3, landing, false, camera * Vector3(3, -6, -18))).is_empty()


func test_chase_countdown_matches_the_gauge_even_between_whole_ride_seconds() -> void:
	var rules := _attack("kid")
	var status: NeonStatus = auto_free(NeonStatus.new())
	status.rules = rules
	add_child(status)
	status.set_process(false)
	for t in [11000, 11010, 12470, 16990, 17000, 17010]:
		rules.elapsed_ms = t
		status.refresh()
		var gauge := LaneSmashBarrageGauge.read(rules)
		assert_str(status.heading.text).is_equal("ROBOT CHASE")
		assert_str(status.detail.text).starts_with("%d s" % int(gauge.seconds))
	# A real-time pace change need not coincide with a whole countdown tick.
	for speed in [60.0, 0.0]:
		rules.speed_kph = speed
		status.refresh()
		assert_str(status.target.text).starts_with(LaneSmashBarrageGauge.read(rules).prompt)


func test_rivals_reuse_meshes_and_retire_on_timeout_or_rewind() -> void:
	var rivals: LaneSmashRivals = auto_free(LaneSmashRivals.new())
	add_child(rivals)
	var children := rivals.get_child_count()
	for reduced in [false, true]:
		for i in 60:
			rivals.begin_frame(0.05, reduced)
			for index in 7: rivals.place(Transform3D.IDENTITY, index % 3, 1.0)
			rivals.hit(Transform3D.IDENTITY, i % 3, i, 50.0)
			rivals.end_frame()
		assert_int(rivals.get_child_count()).is_equal(children)
		for i in 28:
			rivals.begin_frame(0.05, reduced)
			rivals.end_frame()
		for node in rivals.get_children():
			if node is MultiMeshInstance3D: assert_int(node.multimesh.visible_instance_count).is_zero()
		rivals.begin_frame(0, reduced)
		rivals.hit(Transform3D.IDENTITY, 0, 0, 0.0)
		rivals.end_frame()
		rivals.clear()
		for node in rivals.get_children():
			if node is MultiMeshInstance3D: assert_int(node.multimesh.visible_instance_count).is_zero()


func test_cadence_and_burst_markers_never_spawn_collect_knockouts() -> void:
	var space: NeonSpace = auto_free(NeonSpace.new())
	add_child(space)
	space._warming = false
	var rules := _ride("kid", 45)
	for kind in ["hold", "burst"]:
		var index := 0
		while rules.events[index].type != kind: index += 1
		rules._event_cursor = index
		var event: Dictionary = rules.events[index]
		var lane := float(event.laneIndex)
		var at := (int(event.startMs) + 1200) / 1000.0 * NeonRules.MAX_SPEED_MPS
		for step in range(-12, 3):
			_at(space, rules, at + step * 0.125, lane)
		assert_int(space.knockout_count).is_zero()


func test_sensor_interruption_freezes_kid_chase_and_a_late_lane_change_redirects_once() -> void:
	var rules := _attack("kid")
	var shot := rules.barrage.current_shot()
	var lock := int(shot.lockMs)
	for t in range(lock, lock + 8500, 100):
		rules.push_sample({"t":t, "seq":t+1, "cadence":42, "power":15, "resistance":rules.lane_center(3)})
		rules.advance(t+100)
	assert_bool(shot.resolved).is_false()
	assert_bool(shot.has("rapid")).is_false()
	var before := shot.duplicate(true)
	rules.pause("sensor")
	rules.advance(lock + 20000)
	assert_int(rules.elapsed_ms).is_equal(lock + 8500)
	assert_dict(shot).is_equal(before)
	assert_dict(LaneSmashBarrageGauge.read(rules)).is_empty()
	rules.resume()
	for t in range(lock + 8500, lock + 9500, 50):
		rules.push_sample({"t":t, "seq":t+1, "cadence":42, "power":15, "resistance":rules.lane_center(2 if t == lock+8500 else 3)})
		rules.advance(t+50)
	assert_int(shot.rapidLaneIndex).is_equal(2)
	assert_str(shot.outcome).is_equal("hit")
	assert_int(shot.points).is_equal(-1800)
	assert_int(rules.score_units).is_equal(3200 * NeonRules.UNIT)


func test_different_monsters_have_different_meshes_flights_and_both_launch_directions() -> void:
	var rivals: LaneSmashRivals = auto_free(LaneSmashRivals.new())
	add_child(rivals)
	var meshes := {}
	var shapes := {}
	var rotations: Array[Basis] = []
	var heights: Array[float] = []
	var lifetimes := {}
	for variant in 3:
		var mesh: Mesh = rivals._pools[variant].mesh
		meshes[mesh.get_instance_id()] = true
		shapes[mesh.get_aabb().size] = true
		var directions := {}
		for seed_value in range(variant, 24, 3):
			rivals.clear()
			rivals.begin_frame(0.0, false)
			rivals.hit(Transform3D.IDENTITY, variant, seed_value, 35.0)
			var body := rivals._flights[0]
			lifetimes[body.life] = true
			var pose := rivals.flight_pose(body, 0.5)
			var centre := pose * (Vector3.UP * 1.45)
			assert_bool(pose.is_finite()).is_true()
			directions[signf(centre.x)] = true
			if seed_value == variant:
				rotations.append(pose.basis.orthonormalized())
				heights.append(centre.y)
		assert_bool(directions.has(1.0) and directions.has(-1.0)).is_true()
	assert_int(meshes.size()).is_equal(3)
	assert_int(shapes.size()).is_equal(3)
	assert_int(lifetimes.size()).is_equal(3)
	assert_float(heights[0]).is_greater(heights[2])
	assert_float(heights[2]).is_greater(heights[1])
	for i in 3:
		assert_bool(rotations[i].is_equal_approx(rotations[(i + 1) % 3])).is_false()


func test_each_monster_has_two_distinct_knockouts_in_both_directions() -> void:
	var rivals: LaneSmashRivals = auto_free(LaneSmashRivals.new())
	add_child(rivals)
	for variant in 3:
		var poses := {}
		# Use the same sequence as twelve consecutive Collect markers.
		for seed_value in range(variant, 12, 3):
			rivals.clear()
			rivals.begin_frame(0, false)
			rivals.hit(Transform3D.IDENTITY, variant, seed_value, 35.0)
			var body := rivals._flights[0]
			var mid := rivals.flight_pose(body, 0.42)
			if poses.has(body.side):
				var first: Transform3D = poses[body.side]
				assert_bool(mid.basis.is_equal_approx(first.basis)).is_false()
				var pivot := Vector3.UP * 1.45
				assert_bool(is_equal_approx((mid * pivot).y, (first * pivot).y)).is_false()
			poses[body.side] = mid
			for frame in 31:
				var pose := rivals.flight_pose(body, frame / 30.0)
				assert_bool(pose.is_finite()).is_true()
				assert_float(pose.basis.determinant()).is_greater(0.0)
		assert_int(poses.size()).is_equal(2)
