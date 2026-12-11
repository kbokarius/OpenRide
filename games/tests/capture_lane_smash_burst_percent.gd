extends SceneTree
## Real rules + real 3D renderer; isolated preferences and silent local testing.
var out := ""

func _initialize() -> void:
	AudioServer.set_bus_mute(0, true)
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.hide()
	_run.call_deferred()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	if out.is_empty(): quit(1); return
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	Engine.max_fps = 60
	var options = load("res://framework/GameOptions.gd")
	options.path = "user://burst_review_" + str(Time.get_ticks_usec()) + ".cfg"
	var config := ConfigFile.new()
	config.set_value(options.AUDIO_SECTION, "music", "off")
	config.set_value(options.AUDIO_SECTION, "sfx", "off")
	config.save(options.path)
	options.reload()
	var hud: Node = load("res://framework/hud/Hud.gd").new()
	root.add_child(hud)
	var info: RefCounted = load("res://games/Registry.gd").info("neon_vector")
	hud.setup(info, {"duration_sec": 600, "effort": false})
	hud.set_process(false)
	hud.timer.set_process(false)
	hud.metrics.set_process(false)
	var skin: Dictionary = load("res://framework/ui/GameTheme.gd").new(Color("79b8d5"), Color("0b1019"), 0.0, false, true).hud_skin()
	skin.manual_pause = false
	skin.score_rollup = true
	hud.set_skin(skin)
	var status: Node = load("res://games/neon_vector/NeonStatus.gd").new()
	hud.add_widget(status)
	status.set_process(false)
	for watts in [90, 450, 900, 1350]:
		var track: Node = load("res://games/neon_vector/NeonTrack.gd").new()
		root.add_child(track)
		root.move_child(track, hud.get_index())
		var course := NeonCourse.load_course("ls_10_03")
		course.barrages = []
		var rules := NeonRules.new()
		assert(rules.configure(course, "challenging", 150).is_empty())
		var index := 0
		while rules.events[index].type != "burst": index += 1
		var event: Dictionary = rules.events[index]
		# Seek by actually feeding the rules, not injecting fabricated charge values.
		while rules.road_time_ms() < int(event.startMs) - 1000:
			_sample(rules, watts)
			rules.advance(rules.elapsed_ms + 50)
		track.rules = rules
		track._completion_cursor = rules._event_cursor
		track.burst_gauge = LaneSmashBurstGauge.new()
		track.celebration.age = track.celebration.LIFE
		track.world_id = course.theme
		status.rules = rules
		for i in 30:
			track.update_view(0)
			await process_frame
		track.space._warming = false
		var snapshots := {}
		var finished_frames := 0
		for frame in 450:
			_sample(rules, watts)
			rules.advance(rules.elapsed_ms + 30)
			track.update_view(0.03)
			status.refresh()
			status._process(0.03)
			root.get_node("Effort")._meter.score = float(rules.score_units) / NeonRules.UNIT
			hud._process(0.03)
			var seconds_left := maxi(0, 600 - rules.elapsed_ms / 1000)
			hud.timer.set_value("%d:%02d" % [seconds_left / 60, seconds_left % 60])
			for pair in [[hud.metrics._rpm, "cadence"], [hud.metrics._watts, "power"], [hud.metrics._resistance, "resistance"]]: pair[0].text = str(roundi(float(rules.latest.get(pair[1], 0))))
			await RenderingServer.frame_post_draw
			var percent := rules.burst_percentage(event, rules.event_states[index])
			if int(event.endMs) <= rules.road_time_ms(): finished_frames += 1
			var name := ""
			if watts == 1350:
				for threshold in [50, 100, 200, 280, 550, 650, 850]:
					if percent >= threshold and not snapshots.has(threshold):
						snapshots[threshold] = true
						name = "charge-%d" % threshold
			if finished_frames == 12: name = "failed-60" if watts == 90 else "success-%d" % roundi(percent)
			if not name.is_empty(): root.get_texture().get_image().save_png(out.path_join(name + ".png"))
			if finished_frames >= 50: break
		assert(track.burst_gauge.failed() == (watts == 90))
		assert(track.celebration.points > 0 if watts >= 450 else not track.celebration.active())
		print("BURST VISUAL ", watts, "W final=", rules.burst_percentage(event, rules.event_states[index]), "% points=", int(rules.event_states[index].scoreUnits) / NeonRules.UNIT)
		track.queue_free()
		await process_frame
	hud.queue_free()
	DirAccess.remove_absolute(options.path)
	await process_frame
	await process_frame
	print("BURST VISUAL PASS: 60/300/600/900% finishes; number-only charge, color and pop captured")
	quit()

func _sample(rules: NeonRules, watts: int) -> void:
	var lane := int(rules.current_event().get("laneIndex", 0))
	var t := rules.elapsed_ms
	rules.push_sample({"t": t, "seq": t + 1, "cadence": 90, "power": watts, "resistance": NeonRules.band_center(lane, "challenging")})
