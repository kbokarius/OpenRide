class_name LaneSmashCatalog
extends RefCounted
## Generator v16 staggers Standard, Boosted and Supercharged burst densities.
## Course v19 keeps scoring 16; saved snapshots retain their original layout.
const LENGTHS := [10, 15, 20, 30]
const NAMES := ["Nightfall", "Vector Run", "Cold Circuit", "Apex Protocol", "Iron Horizon", "Deep Current", "Solar Array", "Black Meridian", "Velocity", "Carbon Ridge", "Arc Reactor", "Zero Gravity", "Afterburn", "Steel Pulse", "Blue Shift", "Outer Ring", "Ion Storm", "Altitude", "Dark Matter", "Redline", "Titan", "Slipstream", "Overdrive", "Summit Relay", "Event Horizon"]
const BURST_MULTIPLIERS := [1, 2, 4]
const BURST_LEVELS := ["Standard", "Boosted", "Supercharged"]
const BASE_BURST_COUNTS := {10: 6, 15: 10, 20: 13, 30: 20}
const PATTERNS := ["Rolling", "Cadence", "Power", "Climbing", "Mixed"]
const BACKGROUNDS := ["orbital", "citadel", "asteroid", "reactor"]
const THEMES := ["arctic", "cobalt", "copper", "titanium", "petrol", "amber", "ember", "glacier"]
## Work targets step down every two lanes; warm-up uses an easier spin.
const WORK_CADENCE := [85, 85, 70, 70, 55, 55]
const CADENCE_RANGE_RPM := 20
const EASY_CADENCE := 75
## Road time is measured at the speed cap: these cannot be ridden in less than ten seconds.
const HOLD_MS := 10000
const COLLECT_MS := 10000
const BURST_MS := 6000
const EXTRA_BURST_MS := 5000
const GAP_MIN_MS := 2000
const GAP_MAX_MS := 9000
const LANE_GAP_MIN_MS := 6000
const BLOCK_MS := 31000
const WARMUP_ROAD_MS := 29000
const RECOVERY_MS := 15000
## Each wave visits all work lanes, avoiding 3↔6 so a genuinely lower recovery lane
## can connect both work blocks without ever requesting a jump over three lanes.
const WORK_ORDERS := [[2, 3, 5, 4], [2, 4, 5, 3], [3, 2, 4, 5], [3, 5, 4, 2],
	[4, 2, 3, 5], [4, 5, 3, 2], [5, 3, 2, 4], [5, 4, 2, 3]]

static func tracks(minutes: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if minutes not in LENGTHS:
		return list
	for i in 25:
		list.append({"id": "ls_%d_%02d" % [minutes, i + 1], "title": NAMES[i], "description": "%s · %s" % [PATTERNS[i % 5], NeonWorlds.world(THEMES[i % 8]).title], "theme": THEMES[i % 8], "background": BACKGROUNDS[(i / 3) % 4], "powerBurstLevel": i % 3, "powerBurstCount": burst_count(minutes, i % 3)})
	return list

static func random_id(minutes: int, seed_value: int) -> String:
	return "ls_r_%d_%d" % [minutes, clampi(seed_value, 1, 2147483646)]

static func load_track(id: String) -> Dictionary:
	var parts := id.split("_")
	if parts.size() == 3 and parts[0] == "ls" and parts[1].is_valid_int() and parts[2].is_valid_int():
		var minutes := int(parts[1])
		var index := int(parts[2]) - 1
		if minutes in LENGTHS and index in range(25) and id == "ls_%d_%02d" % [minutes, index + 1]:
			return generate(minutes, 104729 * (index + 1) + minutes * 1543, index, id)
	if parts.size() == 4 and parts[0] == "ls" and parts[1] == "r" and parts[2].is_valid_int() and parts[3].is_valid_int():
		var minutes := int(parts[2])
		var seed_value := int(parts[3])
		if minutes in LENGTHS and (seed_value >= 1 and seed_value <= 2147483646) and id == random_id(minutes, seed_value):
			return generate(minutes, seed_value, seed_value % 25, id, true)
	return {}

static func generate(minutes: int, seed_value: int, index: int, id: String, random_track := false) -> Dictionary:
	var events: Array = []
	var phases: Array = []
	var duration := minutes * 60000
	_add_section(events, "b000-0", "cruise", 3000, 10000, 0, "warmup", -1)
	_add_section(events, "b001-0", "hold", 19000, 10000, 1, "warmup", -1)
	phases.append({"name": "Warm up", "role": "warmup", "startMs": 0, "endMs": WARMUP_ROAD_MS})
	var level := seed_value % 3 if random_track else index % 3
	var plan := _work_plan(minutes, level)
	var work_lanes := _balanced_work_order(seed_value, plan)
	var begin := WARMUP_ROAD_MS
	var order_state := seed_value
	for cycle in plan.size():
		var lane: int = work_lanes[cycle]
		var next_lane: int = work_lanes[cycle + 1]
		var recovery_lane := maxi(1, maxi(lane - 3, next_lane - 3))
		# Equal cycle budgets across seeds; vary ordering and lane, not workload volume.
		order_state = (order_state * 48271) % 2147483647
		var kinds: Array = plan[cycle].kinds.duplicate()
		var lengths: Array = plan[cycle].lengths.duplicate()
		if order_state % 2 != 0:
			var first: String = kinds[0]
			kinds[0] = kinds[1]
			kinds[1] = first
			var first_length: int = lengths[0]
			lengths[0] = lengths[1]
			lengths[1] = first_length
		var work_length := _sum_lengths(lengths)
		var opening := 9000  # equal budget; at least the required 6/7.5/9 s allowance
		var work_end := begin + opening + work_length + (kinds.size() - 1) * GAP_MIN_MS
		var end := work_end + 9000 + RECOVERY_MS
		if end > duration: break  # keep complete cycles; active-time cooldown fills the tail
		phases.append({"name": "Work", "role": "work", "startMs": begin, "endMs": work_end})
		var at := begin + opening
		for part in kinds.size():
			var kind: String = kinds[part]
			var length: int = lengths[part]
			_add_section(events, "c%03d-%d" % [cycle, part], kind, at, length, lane, "work", cycle)
			at += length + GAP_MIN_MS
		phases.append({"name": "Recovery", "role": "recovery", "startMs": work_end, "endMs": end})
		_add_section(events, "c%03d-recovery" % cycle, "cruise", work_end + 9000, RECOVERY_MS, recovery_lane, "recovery", cycle)
		begin = end
	if begin < duration:
		phases.append({"name": "Cool down", "role": "cooldown", "startMs": begin, "endMs": duration})
	return {"schemaVersion": 1, "courseVersion": 19, "generatorVersion": 16,
		"powerBurstLevel": level, "powerBurstCount": burst_count(minutes, level), "courseId": id,
		"title": "Random / %06d" % (seed_value % 1000000) if random_track else NAMES[index],
		"family": "random" if random_track else "catalog", "durationMs": minutes * 60000,
		"theme": THEMES[(seed_value / 97) % 8] if random_track else THEMES[index % 8],
		"background": BACKGROUNDS[(seed_value / 193) % 4] if random_track else BACKGROUNDS[(index / 3) % 4],
		"presentation": LaneSmashPath.generate(seed_value, minutes * 1000 + 300),
		"hazards": LaneSmashHazards.generate_guarded(events),
		"barrages": LaneSmashBarrage.generate(minutes * 60000, seed_value, true),
		"distanceBased": true, "maxSpeedKph": 60, "maxCadenceRpm": 140, "roadLengthMeters": minutes * 1000 + 300, "seed": seed_value, "description": PATTERNS[index % 5], "phases": phases, "events": events}


static func _burst_length(cycle: int) -> int:
	return 5000 + ((cycle / 3 + cycle) % 3) * 1000


static func burst_count(minutes: int, level: int) -> int:
	return int(BASE_BURST_COUNTS.get(minutes, 0)) * int(BURST_MULTIPLIERS[clampi(level, 0, 2)])


## Counts describe the complete authored road. Distance, timed bombs and cooldown
## determine how much of that road a rider reaches before the ride timer expires.
static func burst_summary(data: Dictionary) -> String:
	var count := int(data.get("powerBurstCount", -1))
	if count < 0: count = data.get("events", []).filter(func(e): return e.type == "burst").size()
	var level := int(data.get("powerBurstLevel", -1))
	if level not in range(3): return "%d Power Bursts · saved track" % count
	return "%d Power Bursts · %s %d×" % [count, BURST_LEVELS[level], BURST_MULTIPLIERS[level]]


static func _sum_lengths(lengths: Array) -> int:
	var total := 0
	for length: int in lengths: total += length
	return total


## Equal time/mix budgets within a duration and density; only seeded order/lane vary.
## Standard restores v14 counts; Boosted retains v15 counts. Supercharged adds full
## bursts in the same lane, keeping a regular section and full recovery in every group.
static func _work_plan(minutes: int, level: int) -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	var duration := minutes * 60000
	if level == 2:
		var count := burst_count(minutes, level)
		var groups := count / 3
		# Base: 29s warmup, 9s entry + 9s exit + 15s recovery + 10s regular per
		# group, plus each 5s burst and its 2s separator. Distribute spare whole
		# seconds across bursts (5–7s) and leave a 20s authored cooldown tail.
		var base := WARMUP_ROAD_MS + groups * 43000 + count * 7000
		var extra_seconds := clampi((duration - base - 20000) / 1000, 0, count * 2)
		var four_burst_groups := count - groups * 3
		var variable_bursts := (groups - four_burst_groups) * 3
		var ordinal := 0
		for cycle in groups:
			var kinds: Array = ["hold" if cycle % 2 == 0 else "cruise"]
			var lengths: Array[int] = [10000]
			var bursts := ((cycle + 1) * count) / groups - (cycle * count) / groups
			for part in bursts:
				kinds.append("burst")
				var extra := 0
				if bursts == 3:
					extra = ((ordinal + 1) * extra_seconds) / variable_bursts - (ordinal * extra_seconds) / variable_bursts
					ordinal += 1
				lengths.append(5000 + extra * 1000)
			plan.append({"kinds": kinds, "lengths": lengths})
		return plan
	var at := WARMUP_ROAD_MS
	var cycle := 0
	while at < duration:
		var kinds: Array = ["cruise", "hold"]
		if cycle % 3 == 1: kinds = ["hold", "burst"] if level == 0 else ["hold", "burst", "burst"]
		elif cycle % 3 == 2: kinds = ["cruise", "hold", "burst"] if level == 0 else ["burst", "cruise", "burst"]
		var lengths: Array[int] = []
		for part in kinds.size():
			lengths.append((_burst_length(cycle) if level == 0 or part == 2 else EXTRA_BURST_MS) if kinds[part] == "burst" else 10000)
		var span := 18000 + RECOVERY_MS + _sum_lengths(lengths) + (kinds.size() - 1) * GAP_MIN_MS
		if at + span > duration: break
		plan.append({"kinds": kinds, "lengths": lengths})
		at += span
		cycle += 1
	return plan


## Bound variation in total resistance exposure without flattening seeded lane order.
## Balance resistance exposure and cadence demand together across seeded lane orders.
static func _balanced_work_order(seed_value: int, plan: Array[Dictionary]) -> Array[int]:
	var lengths: Array[int] = []
	var hold_lengths: Array[int] = []
	for group: Dictionary in plan:
		lengths.append(_sum_lengths(group.lengths))
		hold_lengths.append(HOLD_MS if "hold" in group.kinds else 0)
	var work_sum := 0
	for length: int in lengths: work_sum += length
	var target := work_sum * 3.5 + lengths.size() * RECOVERY_MS * 1.5
	var cadence_target := 0.0
	for hold_length: int in hold_lengths:
		cadence_target += hold_length * ((float(WORK_CADENCE[2]) + WORK_CADENCE[4]) / 2.0 + CADENCE_RANGE_RPM / 2.0)
	var best: Array[int] = []
	var error := INF
	for attempt in 128:
		var candidate := _candidate_order((seed_value + attempt * 104729) % 2147483646 + 1, lengths.size() + 1)
		var budget := 0
		var cadence_budget := 0.0
		for i in lengths.size():
			budget += lengths[i] * candidate[i] + RECOVERY_MS * maxi(1, maxi(candidate[i] - 3, candidate[i + 1] - 3))
			cadence_budget += hold_lengths[i] * (WORK_CADENCE[candidate[i]] + CADENCE_RANGE_RPM / 2.0)
		var difference := maxf(absf(budget - target) / (target * 0.01), absf(cadence_budget - cadence_target) / (cadence_target * 0.015))
		if difference < error:
			best = candidate
			error = difference
		if error <= 1.0: break
	return best


static func _candidate_order(seed_value: int, count: int) -> Array[int]:
	var result: Array[int] = []
	var state := seed_value
	var previous := 1  # final warm-up lane
	while result.size() < count:
		var choices: Array = WORK_ORDERS.filter(func(order): return int(order[0]) != previous and absi(int(order[0]) - previous) <= (3 if result.is_empty() else 2))
		state = (state * 48271) % 2147483647
		var order: Array = choices[state % choices.size()]
		for lane: int in order: result.append(lane)
		previous = result[-1]
	return result


static func _add_section(events: Array, id: String, kind: String, start: int, length: int, lane: int, role: String, cycle: int) -> void:
	var event := {"eventId": id, "type": kind, "startMs": start, "endMs": start + length, "laneIndex": lane, "role": role, "cycleIndex": cycle}
	if kind == "hold":
		event.cadenceMin = EASY_CADENCE if role == "warmup" else WORK_CADENCE[lane]
		event.cadenceMax = int(event.cadenceMin) + CADENCE_RANGE_RPM
	events.append(event)


static func transition_gap(lanes: int) -> int:
	# At the speed cap these are actual seconds; every slower rider has longer.
	return 6000 if lanes <= 1 else (7500 if lanes == 2 else 9000)


## Validate the saved authoring contract, independently of runtime attack replacement.
static func validate_workout(events: Array, level := 1) -> Array[String]:
	var errors: Array[String] = []
	var count := 0
	var bursts := 0
	var lane := -1
	var cycle := 0
	for index in events.size():
		var event: Dictionary = events[index]
		var role := str(event.get("role", ""))
		var length := int(event.endMs) - int(event.startMs)
		if index < 2:
			if role != "warmup" or int(event.laneIndex) != index or length < 10000:
				errors.append("Invalid warm-up section")
			continue
		if not NeonCourse._integer(event.get("cycleIndex")) or int(event.get("cycleIndex", -1)) != cycle:
			errors.append("Invalid workout cycle")
		if role == "work":
			count += 1
			if event.type == "burst": bursts += 1
			if bursts > (4 if level == 2 else 2 if level == 1 else 1): errors.append("Too many power bursts in work group")
			if count == 1: lane = int(event.laneIndex)
			if int(event.laneIndex) != lane or lane not in range(2, 6) or count > (5 if level == 2 else 3) or length < (5000 if event.type == "burst" else 10000):
				errors.append("Invalid work group")
		elif role == "recovery":
			if count < 2 or count > (5 if level == 2 else 3) or count == bursts or int(event.laneIndex) not in [1, 2] or int(event.laneIndex) >= lane or event.type != "cruise" or length < RECOVERY_MS:
				errors.append("Work needs one full easier recovery")
			count = 0
			bursts = 0
			cycle += 1
		else:
			errors.append("Missing workout role")
	if events.size() < 5 or count != 0: errors.append("Incomplete work/recovery cycle")
	return errors
