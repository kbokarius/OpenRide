class_name LaneSmashRivals
extends Node3D
## One baked mesh per silhouette. Impacts move through the road frame at contact.
const MAX_FLYING := 4
# Per silhouette: lateral throw, apex height, turns, lifetime.
const KNOCKOUT := [Vector4(11, 7.5, 2.4, 0.68), Vector4(4.5, 2.6, 0.8, 0.95), Vector4(7, 5, 3, 0.8)]
const MAX_SQUISHED := 4
# Per silhouette: flat width, flat length, spring-back between the wheels, settling spin in turns.
const SQUISH := [Vector4(1.3, 1.08, 0.08, 0.05), Vector4(1.18, 1.3, 0.2, 0.0), Vector4(1.22, 1.22, 0.12, 0.4)]
const FLAT := 0.08 # Squashed height as a fraction of standing height.
const ROAD_Y := -0.19 # Pads sit 0.22 above the road. Rest just clear of it.
# Pedal Speed shares the same robots. Values between idle (0) and flying (1)
# select the mint suit and which part to keep in rival.gdshader.
const CHARGING := 0.5
const UPPER := 0.75
const LOWER := 0.25
const MAX_EXITS := 3
const LOOP_S := 12.0
const RIVAL_SHADER := preload("res://games/neon_vector/rival.gdshader")
const MESHES := preload("res://games/neon_vector/LaneSmashRivalMeshes.gd")

## Visual only. Picks flight or squish once per contact. Seed it for repeatable tests.
var squish_rng := RandomNumberGenerator.new()
var _mats: Array[ShaderMaterial] = []
var _pools: Array[MultiMesh] = []
var _used := PackedInt32Array([0, 0, 0])
var _flights: Array[Dictionary] = []
var _squishes: Array[Dictionary] = []
var _exits: Array[Dictionary] = []
var _streak := 0 # Squishes in a row when positive, flights in a row when negative.
var _time := 0.0
var _reduced := false


func _ready() -> void:
	var meshes := MESHES.new().build()
	# x bob height, y sway, z pitch, w squash
	var body: Array[Vector4] = [
		Vector4(0.1, 0.03, 0.09, 0.03),
		Vector4(0.13, 0.05, 0.0, 0.05),
		Vector4(0.05, 0.05, 0.03, 0.02),
	]
	# integer cycles per LOOP_S: x bob (even), y limbs (even), z skitter, w look-around
	var rate: Array[Vector4] = [
		Vector4(12.0, 6.0, 24.0, 4.0),
		Vector4(18.0, 12.0, 24.0, 3.0),
		Vector4(18.0, 12.0, 48.0, 5.0),
	]
	# xyz head pivot (must match the builders), w look amplitude
	var head: Array[Vector4] = [
		Vector4(0.0, 1.2, 1.0, 0.14),
		Vector4(0.0, 2.3, 0.1, 0.32),
		Vector4(0.0, 2.42, 1.0, 0.5),
	]
	var roll: Array[float] = [0.28, 0.0, 0.0]
	for i in 3:
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = RIVAL_SHADER
		mat.set_shader_parameter(&"u_body", body[i])
		mat.set_shader_parameter(&"u_rate", rate[i])
		mat.set_shader_parameter(&"u_head", head[i])
		mat.set_shader_parameter(&"u_roll", roll[i])
		mat.set_shader_parameter(&"u_phase", 0.0)
		mat.set_shader_parameter(&"u_motion", 1.0)
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = meshes[i]
		mm.instance_count = 8 + MAX_FLYING + MAX_SQUISHED + 2 * MAX_EXITS
		mm.visible_instance_count = 0
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mmi.extra_cull_margin = 6.0
		add_child(mmi)
		_pools.append(mm)
		_mats.append(mat)


func clear() -> void:
	_flights.clear()
	_squishes.clear()
	_exits.clear()
	_streak = 0
	_used.fill(0)
	end_frame()


func begin_frame(delta: float, reduced_motion: bool) -> void:
	_time = fposmod(_time + delta, LOOP_S)
	for mat in _mats:
		mat.set_shader_parameter(&"u_phase", _time / LOOP_S)
		if _reduced != reduced_motion:
			mat.set_shader_parameter(&"u_motion", 0.0 if reduced_motion else 1.0)
	_reduced = reduced_motion
	_used.fill(0)
	for i in range(_flights.size() - 1, -1, -1):
		var body := _flights[i]
		body.age += delta
		if body.age >= body.life: _flights.remove_at(i)
		else: _throw(body)
	for i in range(_squishes.size() - 1, -1, -1):
		var body := _squishes[i]
		body.age += delta
		if body.age >= body.life: _squishes.remove_at(i)
		else: _squish(body)
	for i in range(_exits.size() - 1, -1, -1):
		var body := _exits[i]
		body.age += delta
		if body.age >= body.life: _exits.remove_at(i)
		else: _draw_exit(body)


func place(at: Transform3D, variant: int, alpha: float, phase := 0.0) -> void:
	# Use the pad identity, so camera motion never changes the animation phase.
	_draw(at, variant, alpha, 0.0, fposmod(phase * 0.618034, 1.0), 0.0)


func charge(at: Transform3D, style: int, alpha: float) -> void:
	_draw(at, style % 3, alpha, 0.0, fposmod(style * 0.618034, 1.0), CHARGING)


func finish_charge(at: Transform3D, style: int, speed: float, cut: bool) -> void:
	if _exits.size() >= MAX_EXITS: _exits.pop_front()
	var body := {"at": at, "style": style, "speed": speed, "cut": cut, "age": 0.0,
			"life": 0.30 if _reduced else 0.64}
	_exits.append(body)
	_draw_exit(body)


func _draw_exit(body: Dictionary) -> void:
	var t := float(body.age) / float(body.life)
	var style := int(body.style)
	var at: Transform3D = body.at
	if not body.cut:
		# A miss veers away intact. It never adds a gunfire hit or another penalty.
		var dodge := t * (2.0 - t) * (0.18 if _reduced else 1.0)
		var side := -1.0 if style % 2 else 1.0
		var p := Vector3(side * 2.0 * dodge, 7.5 * dodge, float(body.age) * 4.0)
		charge(at * Transform3D(Basis(Vector3.BACK, -side * 0.7 * dodge), p),
				style, 1.0 - smoothstep(0.14, 0.65, t))
		return
	var flash := (0.16 if _reduced else 0.58) * (1.0 - smoothstep(0.0, 0.18, t))
	for half_index in 2:
		var upper := half_index == 1
		var part := LaneSmashBlade.split_pose(at, style % 3, style, upper, body.speed, t, _reduced)
		_draw(part, style % 3, 1.0 - smoothstep(0.7, 1.0, t), flash,
				fposmod(style * 0.618034, 1.0), UPPER if upper else LOWER)


func hit(at: Transform3D, variant: int, seed_value: int, speed_mps: float) -> void:
	if _flights.size() >= MAX_FLYING: _flights.pop_front()
	# Each group of three pads features all three robots. Stagger the two
	# reactions independently of direction, so both can launch either way.
	var group := floori(seed_value / 3.0)
	var alternate := ((group ^ (group >> 1)) & 1) != 0
	var body := {"at": at, "variant": variant, "side": 1 if seed_value % 2 else -1,
		"alternate": alternate, "speed": speed_mps, "age": 0.0,
		"life": 0.36 if _reduced else KNOCKOUT[variant].w}
	_flights.append(body)
	_throw(body)


func collect(at: Transform3D, variant: int, seed_value: int, speed_mps: float) -> void:
	# About 40% squishes. The streak bias caps runs at two squishes or four flights.
	var squish := squish_rng.randf() < 0.3 - 0.2 * _streak
	_streak = maxi(_streak, 0) + 1 if squish else mini(_streak, 0) - 1
	if not squish:
		hit(at, variant, seed_value, speed_mps)
		return
	_run_over(at, variant, seed_value, speed_mps)


func _run_over(at: Transform3D, variant: int, seed_value: int, speed_mps: float) -> void:
	if _squishes.size() >= MAX_SQUISHED: _squishes.pop_front()
	# The rear axle trails the anchor by 4 m. The clamp keeps a slow rider from stretching the timing.
	var rear := 4.0 / clampf(speed_mps, 8.0, 50.0)
	var body := {"at": at, "variant": variant, "side": 1.0 if seed_value % 2 else -1.0,
		"phase": fposmod(seed_value * 0.618034, 1.0), "rear": rear, "age": 0.0, "life": rear + 0.5}
	_squishes.append(body)
	_squish(body)


func _squish(body: Dictionary) -> void:
	var age := float(body.age)
	# A soft blink at contact and a fainter one under the rear wheel.
	var flash := 0.25 * exp(-age / 0.05) + 0.12 * exp(-pow((age - float(body.rear)) / 0.03, 2.0))
	_draw(squish_pose(body), body.variant, 1.0 - smoothstep(0.7, 1.0, age / float(body.life)),
			flash * (0.4 if _reduced else 1.0), body.phase, 0.0)


func squish_pose(body: Dictionary) -> Transform3D:
	var profile: Vector4 = SQUISH[body.variant]
	var age := float(body.age)
	var rear := float(body.rear)
	var lively := 0.0 if _reduced else 1.0
	# Contact already shows it part crushed, so the flattening reads at any frame rate.
	var press_s := maxf(0.4 * rear, 0.06)
	var down := 1.0 - 0.7 * pow(1.0 - minf(age / press_s, 1.0), 2.0)
	# It springs back between the wheels, then the rear wheel flattens it again and it quivers.
	var gap := clampf((age - press_s) / (rear - press_s), 0.0, 1.0)
	var pressed := down * (1.0 - lively * profile.z * sin(PI * gap * gap))
	var after := maxf(age - rear, 0.0)
	var quiver := lively * exp(-10.0 * after) * sin(36.0 * after)
	var spread := 1.0 + 0.06 * quiver
	var size := Vector3(lerpf(1.0, profile.x, pressed) * spread,
			lerpf(1.0, FLAT, pressed) * (1.0 - 0.3 * quiver), lerpf(1.0, profile.y, pressed) * spread)
	var yaw := float(body.side) * lively * profile.w * TAU * (1.0 - exp(-7.0 * age))
	# Only the origin's height moves, so the body stays pinned to its road point.
	return body.at * Transform3D(Basis(Vector3.UP, yaw).scaled(size), Vector3(0.0, ROAD_Y * down, 0.0))


func _throw(body: Dictionary) -> void:
	var t := float(body.age) / float(body.life)
	var flash := (1.0 - smoothstep(0.0, 0.15, t)) * (0.20 if _reduced else 0.75)
	_draw(flight_pose(body, t), body.variant, 1.0 - smoothstep(0.70, 1.0, t), flash,
			fposmod(float(body.age) * 3.0, 1.0), 0.0 if _reduced else 1.0)


func flight_pose(body: Dictionary, t: float) -> Transform3D:
	var sign_x := float(body.side)
	var profile: Vector4 = KNOCKOUT[body.variant]
	var launch := 1.0 - (1.0 - t) * (1.0 - t)
	var force := 0.6 + 0.4 * clampf(float(body.speed) / 50.0, 0.0, 1.0)
	var arc := 4.0 * t * (1.0 - t)
	var age := t * float(body.life)
	var p := Vector3(sign_x * profile.x * launch * force, 1.45 + profile.y * arc * force + t,
		-age * (float(body.speed) * 0.9 + 4.0))
	var spin := Basis.IDENTITY
	var stretch := Vector3.ONE
	if _reduced:
		p = Vector3(sign_x * t, 1.45 + 1.8 * t, -age * float(body.speed))
		spin = Basis(Vector3.BACK, -sign_x * 0.12 * TAU * launch)
	elif not body.alternate:
		match body.variant:
			0: # Beetle cartwheel.
				spin = Basis(Vector3.BACK, -sign_x * profile.z * TAU * launch)
			1: # Heavy forward tumble.
				spin = Basis(Vector3.RIGHT, -profile.z * TAU * launch)
			2: # The scavenger spirals around the arc as its jets spin it out of the lane.
				p += Vector3(sign_x * sin(TAU * 2.0 * t), cos(TAU * 2.0 * t), 0) * arc * 0.85
				spin = Basis(Vector3(0, 0.25, -sign_x).normalized(), profile.z * TAU * launch)
	else:
		match body.variant:
			0: # Helicopter spin, wobbling about a vertical axis.
				p.x *= 0.65
				p.y += 1.3 * arc * force
				spin = Basis(Vector3.BACK, 0.4 * sin(t * 9.0)) * Basis(Vector3.UP, sign_x * TAU * 3.0 * launch)
			1: # Bounce once on the way out. Land upright on the first rotation.
				var hop := t / 0.36 if t < 0.36 else (t - 0.36) / 0.64
				var press := 0.36 * exp(-pow((t - 0.36) / 0.055, 2.0))
				stretch = Vector3(1.0 + press * 0.5, 1.0 - press, 1.0 + press * 0.5)
				p.y = 1.45 * stretch.y + (8.0 if t < 0.36 else 14.0) * hop * (1.0 - hop) * force
				spin = Basis(Vector3.RIGHT, TAU * hop)
			2: # Briefly compress, then rocket up, spinning like a top.
				var rise := maxf(t - 0.09, 0.0) / 0.91
				var tall := 1.0 - 0.38 * smoothstep(0.0, 0.09, t) + 0.6 * smoothstep(0.09, 0.19, t) - 0.22 * smoothstep(0.19, 0.4, t)
				stretch = Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))
				p.x *= 0.55
				p.y = 1.45 * tall + 11.0 * rise * (2.0 - rise) * force
				spin = Basis(Vector3.RIGHT, 0.25 * sin(rise * 14.0)) * Basis(Vector3.UP, sign_x * TAU * 4.0 * rise)
	var squash := 1.0 - smoothstep(0.0, 0.15, t)
	var scale := 1.0 - 0.6 * smoothstep(0.70, 1.0, t)
	var size := Vector3(1.0 + 0.3 * squash, 1.0, 1.0 - 0.45 * squash) * stretch * scale
	var model := Transform3D(spin.scaled(size), p).translated_local(Vector3.DOWN * 1.45)
	return body.at * model


func _draw(at: Transform3D, index: int, alpha: float, flash: float, phase: float, knock: float) -> void:
	var n := _used[index]
	var pool := _pools[index]
	if n >= pool.instance_count or alpha <= 0.001: return
	pool.set_instance_transform(n, at)
	pool.set_instance_color(n, Color.WHITE)
	pool.set_instance_custom_data(n, Color(phase, alpha, flash, knock))
	_used[index] += 1


func end_frame() -> void:
	for i in _pools.size(): _pools[i].visible_instance_count = _used[i]
