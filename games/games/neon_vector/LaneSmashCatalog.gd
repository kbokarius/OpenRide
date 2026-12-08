class_name LaneSmashCatalog
extends RefCounted
## Generator v13 retains seeded work/recovery cycles and uses cadence-scaled bombs.
## Course v16 selects scoring 15; older snapshots retain their fixed or adaptive paces.
const LENGTHS := [10, 15, 20, 30]
const NAMES := ["Nightfall", "Vector Run", "Cold Circuit", "Apex Protocol", "Iron Horizon", "Deep Current", "Solar Array", "Black Meridian", "Velocity", "Carbon Ridge", "Arc Reactor", "Zero Gravity", "Afterburn", "Steel Pulse", "Blue Shift", "Outer Ring", "Ion Storm", "Altitude", "Dark Matter", "Redline", "Titan", "Slipstream", "Overdrive", "Summit Relay", "Event Horizon"]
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
		list.append({"id": "ls_%d_%02d" % [minutes, i + 1], "title": NAMES[i], "description": "%s · %s" % [PATTERNS[i % 5], NeonWorlds.world(THEMES[i % 8]).title], "theme": THEMES[i % 8], "background": BACKGROUNDS[(i / 3) % 4]})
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
	var work_lanes := _balanced_work_order(seed_value, duration)
	var begin := WARMUP_ROAD_MS
	var order_state := seed_value
	for cycle in range(work_lanes.size() - 1):
		var lane: int = work_lanes[cycle]
		var next_lane: int = work_lanes[cycle + 1]
		var recovery_lane := maxi(1, maxi(lane - 3, next_lane - 3))
		var burst_length := _burst_length(cycle)
		# Equal cycle budgets across seeds; vary ordering and lane, not workload volume.
		order_state = (order_state * 48271) % 2147483647
		var kinds: Array = ["cruise", "hold"] if order_state % 2 == 0 else ["hold", "cruise"]
		if cycle % 3 == 1: kinds = ["hold", "burst"]
		elif cycle % 3 == 2: kinds.append("burst")
		var work_length := 20000 if cycle % 3 == 0 else (10000 + burst_length if cycle % 3 == 1 else 20000 + burst_length)
		var opening := 9000  # equal budget; at least the required 6/7.5/9 s allowance
		var work_end := begin + opening + work_length + (kinds.size() - 1) * GAP_MIN_MS
		var end := work_end + 9000 + RECOVERY_MS
		if end > duration: break  # keep complete cycles; active-time cooldown fills the tail
		phases.append({"name": "Work", "role": "work", "startMs": begin, "endMs": work_end})
		var at := begin + opening
		for part in kinds.size():
			var kind: String = kinds[part]
			var length := burst_length if kind == "burst" else 10000
			_add_section(events, "c%03d-%d" % [cycle, part], kind, at, length, lane, "work", cycle)
			at += length + GAP_MIN_MS
		phases.append({"name": "Recovery", "role": "recovery", "startMs": work_end, "endMs": end})
		_add_section(events, "c%03d-recovery" % cycle, "cruise", work_end + 9000, RECOVERY_MS, recovery_lane, "recovery", cycle)
		begin = end
	if begin < duration:
		phases.append({"name": "Cool down", "role": "cooldown", "startMs": begin, "endMs": duration})
	return {"schemaVersion": 1, "courseVersion": 16, "generatorVersion": 13, "courseId": id,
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


## Bound variation in total resistance exposure without flattening seeded lane order.
## All candidates obey the same transition rules; select within 1% of a common budget.
static func _balanced_work_order(seed_value: int, duration: int) -> Array[int]:
	var lengths: Array[int] = []
	var at := WARMUP_ROAD_MS
	var cycle := 0
	while at < duration:
		var length := 20000 if cycle % 3 == 0 else (10000 + _burst_length(cycle) if cycle % 3 == 1 else 20000 + _burst_length(cycle))
		var span := 18000 + RECOVERY_MS + length + (4000 if cycle % 3 == 2 else 2000)
		if at + span > duration: break
		lengths.append(length)
		at += span
		cycle += 1
	var work_sum := 0
	for length: int in lengths: work_sum += length
	var target := work_sum * 3.5 + lengths.size() * RECOVERY_MS * 1.5
	var best: Array[int] = []
	var error := INF
	for attempt in 64:
		var candidate := _candidate_order((seed_value + attempt * 104729) % 2147483646 + 1, lengths.size() + 1)
		var budget := 0
		for i in lengths.size():
			budget += lengths[i] * candidate[i] + RECOVERY_MS * maxi(1, maxi(candidate[i] - 3, candidate[i + 1] - 3))
		var difference := absf(budget - target)
		if difference < error:
			best = candidate
			error = difference
		if error <= target * 0.01: break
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
static func validate_workout(events: Array) -> Array[String]:
	var errors: Array[String] = []
	var count := 0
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
			if count == 1: lane = int(event.laneIndex)
			if int(event.laneIndex) != lane or lane not in range(2, 6) or count > 3 or length < (5000 if event.type == "burst" else 10000):
				errors.append("Invalid work group")
		elif role == "recovery":
			if count not in [2, 3] or int(event.laneIndex) not in [1, 2] or int(event.laneIndex) >= lane or event.type != "cruise" or length < RECOVERY_MS:
				errors.append("Work needs one full easier recovery")
			count = 0
			cycle += 1
		else:
			errors.append("Missing workout role")
	if events.size() < 5 or count != 0: errors.append("Incomplete work/recovery cycle")
	return errors
