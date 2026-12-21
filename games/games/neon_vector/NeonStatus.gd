class_name NeonStatus
extends VBoxContainer
## The game's top-centre widget; shared HUD keeps metrics, score and End Ride.

var rules: NeonRules
var heading: Label
var target: Label
var power_row: HBoxContainer
var power_value: Label
var detail: Label
var meter: ProgressBar
var _event_id := ""
var _event_active := false
var _last_refresh_second := -1
var _last_resistance := -INF
var _meter_target := 0.0
var _power_points := PointRollup.new()
var _power_event_id := ""
var _show_power_points := false
var _look: GameTheme = LaneSmashMenuTheme.shared()
var _backing: StyleBoxFlat


func _init() -> void:
	custom_minimum_size = Vector2(740, 176)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	# Top padding inside the backing (a container has none of its own).
	var inset := Control.new()
	inset.custom_minimum_size = Vector2(0, 6)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(inset)
	heading = _look.label("TARGET LANE", 34, GameTheme.MUTED)
	target = _look.label("Turn resistance to steer", 44)
	var tabular := LaneSmashMenuTheme.shared().tabular_font()
	target.add_theme_font_override("font", tabular)
	detail = _look.label("Follow the marked lane.", 34, GameTheme.MUTED)
	for label in [heading, target, detail]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(label)
	power_row = HBoxContainer.new()
	power_row.alignment = BoxContainer.ALIGNMENT_CENTER
	power_row.add_theme_constant_override("separation", 12)
	power_row.add_child(_look.label("PEDAL FASTER ·", 44))
	power_value = _look.label("0", 44)
	power_value.add_theme_font_override("font", tabular)
	power_value.custom_minimum_size.x = 155
	power_value.clip_text = true
	power_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	power_row.add_child(power_value)
	power_row.add_child(_look.label("points", 44))
	add_child(power_row)
	move_child(power_row, target.get_index() + 1)
	power_row.hide()
	meter = ProgressBar.new()
	meter.custom_minimum_size = Vector2(620, 12)
	meter.max_value = 200
	meter.step = 0
	meter.show_percentage = false
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color("25304a")
	background.set_corner_radius_all(6)
	var fill := background.duplicate() as StyleBoxFlat
	fill.bg_color = NeonTrack.CHARGE
	meter.add_theme_stylebox_override("background", background)
	meter.add_theme_stylebox_override("fill", fill)
	add_child(meter)
	meter.visible = false


## A glass backing exactly the size of the block, so its edges line up with the ride and clock
## panels beside it and instructions stay readable over the brightest part of the sky.
func _draw() -> void:
	if _backing == null:
		_backing = LaneSmashMenuTheme.shared()._shape(Color(LaneSmashMenuTheme.SURFACE, 0.72), Color(LaneSmashMenuTheme.ACCENT, 0.28), 1)
	draw_style_box(_backing, Rect2(Vector2.ZERO, size))


## The backing's edge colour, which the ride pulses with the music.
func set_edge(color: Color) -> void:
	if _backing == null or _backing.border_color.is_equal_approx(color): return
	_backing.border_color = color
	queue_redraw()


func refresh() -> void:
	if rules == null:
		return
	if not rules.pause_reason.is_empty():
		_last_refresh_second = -1
		_show_power_points = false
		target.show()
		power_row.hide()
		detail.visible = true
		heading.text = "RIDE INTERRUPTED"
		target.text = {"sensor": "Waiting for fresh bike data", "pedalling": "Pedalling stopped", "stall": "Waiting for the display to recover"}.get(rules.pause_reason, "Ready when you are")
		detail.text = "Course time and points are frozen"
		return
	if rules.barrage.active:
		_show_power_points = false
		target.show()
		power_row.hide()
		_refresh_barrage()
		return
	if rules.barrage.completing_section:
		_show_power_points = false
		target.show()
		power_row.hide()
		meter.hide()
		heading.text = "SECTION COMPLETE"
		target.text = "STAY IN THIS LANE"
		detail.text = "Robot chase next" if rules.tier == "kid" else "Incoming fire next"
		detail.show()
		_last_refresh_second = -1
		return
	var event := rules.current_event()
	var event_id := str(event.get("eventId", ""))
	var second := rules.elapsed_ms / 1000
	var is_active := not event.is_empty() and rules.road_time_ms() >= int(event.startMs)
	var res := float(rules.latest.get("resistance", rules.lane_band(0).x))
	if second == _last_refresh_second and event_id == _event_id and is_active == _event_active and res == _last_resistance: return
	_show_power_points = false
	target.show()
	power_row.hide()
	_event_id = event_id
	_event_active = is_active
	_last_refresh_second = second
	_last_resistance = res
	meter.visible = false
	var rpm := float(rules.latest.get("cadence", 0))
	if rules.selected_lane < 0 and not rules.latest.is_empty():
		heading.text = "OUTSIDE THE COURSE RANGE"
		target.text = "Increase resistance to %d" % rules.lane_band(0).x if res < rules.lane_band(0).x else "Lower resistance to %d" % rules.lane_band(5).y
		detail.text = "Points resume inside a lane"
		return
	if event.is_empty():
		heading.text = "FINISHING"
		target.text = "Easy pedals to the finish"
		detail.text = "Stay inside your resistance range"
		return
	var band := rules.lane_band(int(event.laneIndex))
	var ahead := maxi(0, int(event.startMs) - rules.road_time_ms())
	var state: Dictionary = rules.event_states[rules._event_cursor]
	var active := ahead == 0
	var prefix := "NOW" if active else "UP NEXT"
	var choices := NeonCourse.choices(event)
	var selected: int = int(state.choice)
	if choices.size() > 1 and selected < 0:
		var b := rules.lane_band(int(choices[1].laneIndex))
		heading.text = "%s · CHOOSE YOUR LINE" % prefix
		target.text = "%d–%d  or  %d–%d resistance" % [band.x, band.y, b.x, b.y]
		detail.text = "Flow lane  /  Surge lane +25% points"
		return
	if selected >= 0:
		band = rules.lane_band(int(choices[selected].laneIndex))
	# Guidance follows the received position now; the scoring settle timer must not
	# tell a rider already inside the target band to turn the knob out of it again.
	var direction := "INCREASE RESISTANCE" if res < band.x else ("LOWER RESISTANCE" if res > band.y else "STAY IN THIS LANE")
	heading.text = "%s · %s" % [prefix, {"cruise": "COLLECT", "hold": "PEDAL SPEED", "burst": "POWER BURST"}.get(event.type, str(event.type).to_upper())]
	if event.get("role", "") == "recovery":
		heading.text = "%s · RECOVERY" % prefix
		target.text = "EASY PEDALLING" if active and direction == "STAY IN THIS LANE" else direction
		detail.text = "Comfortable pace · collect points"
		return
	if active and event.type == "hold":
		target.text = "%d–%d rpm · %s" % [event.cadenceMin, event.cadenceMax, "PEDAL FASTER" if rpm < event.cadenceMin else ("PEDAL SLOWER" if rpm > event.cadenceMax else "KEEP THIS SPEED")]
	elif active and event.type == "burst" and rules.scoring_version >= 17:
		target.text = "PEDAL FASTER" if direction == "STAY IN THIS LANE" else direction
	elif active and event.type == "burst":
		var joules := rules.burst_reward_joules(state)
		if _power_event_id != event_id:
			_power_event_id = event_id
			_power_points.reset()
		_power_points.aim(int(state.scoreUnits) / NeonRules.UNIT)
		_show_power_points = true
		target.hide()
		power_row.show()
		_update_power_text(_power_points.advance(0))
		meter.visible = true
		meter.max_value = 100
		_meter_target = minf(100, joules / (rules.reference_power * (int(event.endMs) - int(event.startMs)) / 1000.0) * 100)
	elif active and event.type == "charge":
		var percent := int(state.chargeIntegral) / float(int(event.endMs) - int(event.startMs)) / NeonRules.UNIT * 100
		target.text = "PEDAL SLOWER" if rpm > 120 else "CHARGE %d%% · %.0f / %.0f W" % [percent, rules.reference_power * 0.6, rules.reference_power]
		meter.visible = true
		meter.max_value = 200
		_meter_target = percent
	else:
		target.text = direction
	# Lane numbers/ranges are already shown in the dock; don't repeat them here.
	var fire := rules.gunfire()
	if active and event.type == "burst" and rules.scoring_version >= 17:
		detail.text = "Reach 100% to earn points · keep pushing for more"
	elif active and event.type == "hold" and not fire.is_empty():
		# Cadence sections are strafed: say plainly whether the rider is in the gap or in the fire.
		if bool(fire.exposed):
			detail.text = "Taking fire · −%d a hit" % NeonRules.GUN_HIT_POINTS
		elif rules.scoring_version >= 8:
			# From scoring 8 the middle of the range pays a little more: say where it is.
			var sweet := NeonRules.sweet_spot(event)
			detail.text = "Under fire · %d–%d rpm pays +%d%%" % [ceili(sweet.x), floori(sweet.y), NeonRules.SWEET_BONUS_PERCENT]
		else:
			detail.text = "Under fire · hold this pace"
	else:
		detail.text = "Pedal to earn points" if rpm < 20 and active else ""
		if not active:
			detail.text = "Starts in %.0f ft" % (ahead / 1000.0 * rules.road_speed_scale() * 3.28084) if rules.distance_based else "Starts in %.1f s" % (ahead / 1000.0)
	detail.visible = not detail.text.is_empty()



func _process(delta: float) -> void:
	meter.value = lerpf(meter.value, _meter_target, 1.0 - exp(-delta * 9))
	if _show_power_points:
		var event := rules.current_event()
		if event.get("eventId", "") == _power_event_id and not rules.barrage.active and rules.pause_reason.is_empty():
			_power_points.aim(int(rules.event_states[rules._event_cursor].scoreUnits) / NeonRules.UNIT)
		_update_power_text(_power_points.advance(delta))

func _update_power_text(points: int) -> void:
	var text := str(points)
	if power_value.text != text: power_value.text = text

func show_notice(title: String, instruction: String, explanation: String) -> void:
	_show_power_points = false
	_last_refresh_second = -1
	power_row.hide()
	meter.hide()
	target.show()
	detail.show()
	heading.text = title
	target.text = instruction
	detail.text = explanation

func _refresh_barrage() -> void:
	var shot := rules.barrage.current_shot()
	# Both displays change on the same countdown tick or pace transition.
	var gauge := LaneSmashBarrageGauge.read(rules)
	if gauge.is_empty(): return
	var lane := rules.barrage.target_lane()
	var key := "%s/%s/%s/%s" % [gauge.id, gauge.state, gauge.prompt, rules.selected_lane == lane]
	var second := int(gauge.seconds)
	if key == _event_id and second == _last_refresh_second: return
	_event_id = key
	_last_refresh_second = second
	meter.visible = false
	var chase := rules.tier == "kid"
	heading.text = "ROBOT CHASE" if chase else "INCOMING FIRE"
	detail.visible = true
	var preparing := rules.elapsed_ms < int(rules.barrage.section.startMs)
	if shot.is_empty() or (preparing and rules.scoring_version < 14):
		target.text = "MOVE TO THE HIGHLIGHTED LANE"
		if rules.selected_lane == lane:
			target.text = "GET READY TO OUTRUN THE BOMB" if rules.scoring_version >= 14 else "GET READY TO CHANGE PACE"
			if chase: target.text = "GET READY TO OUTRUN THE ROBOT"
		var zone := "chase" if chase else "bomb zone"
		detail.text = "Lane %d · %s in %d s" % [lane + 1, zone, second] if rules.scoring_version >= 9 else "Use lane 1 for the attack"
		return
	if shot.get("rapid", false) and not bool(shot.resolved):
		target.text = "WRONG LANE · ROBOT CLOSING IN" if chase else "WRONG LANE · INCOMING BOMB"
		detail.text = "Stay in the highlighted lane for the next chase" if chase else "Stay in the highlighted lane for the next shot"
		return
	if bool(shot.resolved):
		target.text = "KEEP PEDALLING"
		detail.text = ("Next robot shortly" if chase else "Next shot shortly") if rules.barrage._next_shot < 2 else "Returning to the track"
		return
	var prompt := str(gauge.prompt)
	var safe := prompt == "KEEP THIS PACE"
	target.text = prompt if safe else "%s · %d rpm" % [prompt, shot.targetRpm]
	detail.text = "%d s · %s" % [second, "Hold your pace to evade" if safe else ("Pass the red zone" if shot.direction == "faster" else "Stay behind the red zone")]
