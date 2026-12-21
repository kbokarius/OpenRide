class_name LaneSmashChase
extends RefCounted
## The attack clock owns all motion, even through a rapid dive, a late pass or a seek.
## A camera-relative pursuit keeps the rider in view on loops. Only the landing point
## is in road space. Origin is at the robot's feet until it rolls into the dive.

const CHASE_MS: int = LaneSmashBarrage.WARNING_MS - LaneSmashBarrage.CHARGE_MS
const DIVE_MS: int = 850  # Plunge window before a scheduled impact.
const EXIT_MS: int = 900  # Fall-behind time after an early pass.
const TAIL_MS: int = 110  # Shrink and fade into the impact FX.
const SIZE: float = 1.15  # Base scale for readability on small screens.


static func pose(shot: Dictionary, now_ms: int, camera: Transform3D, lane: int, target: Vector3, reduced_motion: bool, bike: Vector3) -> Dictionary:
	# Timeline: approach (lock) -> chase (fire) -> plunge -> impact tail, or fall behind on a pass.
	var lock: int = shot.get("lockMs", 0)
	var fire: int = shot.get("fireMs", lock + LaneSmashBarrage.CHARGE_MS)
	var impact: int = shot.get("impactMs", fire + CHASE_MS)
	var rapid: bool = shot.get("rapid", false) == true
	var passed: bool = shot.get("resolved", false) == true and str(shot.get("outcome", "")) == "passed"
	var resolved_at: int = impact
	if passed:
		resolved_at = shot.get("resolvedMs", impact)
		passed = now_ms >= resolved_at
	if now_ms <= lock or now_ms >= (resolved_at + EXIT_MS if passed else impact + TAIL_MS):
		return {}
	var rapid_start: int = impact  # A rapid (wrong lane) dive starts at rapidMs instead.
	if rapid:
		rapid_start = shot.get("rapidMs", fire)
	var dive_start: int = (fire + CHASE_MS if rapid else impact) - DIVE_MS  # Scheduled plunge start.
	var clock: int = resolved_at if passed else now_ms  # A pass freezes dive progress.
	var motion: float = 0.0 if reduced_motion else 1.0
	var age: float = float(now_ms - lock) * 0.001
	var enter: float = clampf(float(now_ms - lock) / float(maxi(fire - lock, 1)), 0.0, 1.0)
	var away: float = (1.0 - enter) * (1.0 - enter) * (1.0 - enter)  # 1 below frame -> 0 in formation.
	var hot: float = smoothstep(0.0, 0.7, float(now_ms - fire) * 0.001)  # Lunges switch on at fire.
	var press: float = smoothstep(0.0, float(maxi(dive_start - fire, 1)), float(now_ms - fire))  # Closing in.
	var normal_phase: float = clampf(float(clock - dive_start) / float(DIVE_MS), 0.0, 1.0)
	var rapid_phase: float = clampf(float(clock - rapid_start) / float(maxi(impact - rapid_start, 1)), 0.0, 1.0)
	var exit_phase: float = clampf(float(now_ms - resolved_at) / float(EXIT_MS), 0.0, 1.0) if passed else 0.0
	var fall: float = exit_phase * exit_phase
	var dive := lerpf(normal_phase * normal_phase * normal_phase, 1.0, rapid_phase * rapid_phase) * (1.0 - fall)
	var tail: float = 0.0 if passed else clampf(float(now_ms - impact) / float(TAIL_MS), 0.0, 1.0)

	# The flank stays opposite the announced lane and its gauge even when the rider steers.
	var ordinal: int = 1 if str(shot.get("shotId", "")).ends_with("-1") else 0
	var slot: int = shot.get("slot", 0)
	var variant: int = posmod(str(shot.sectionId).hash() + ordinal, 3)
	var side: float = -1.0 if lane >= 3 else 1.0
	var tier: float = float(posmod(slot, 3))
	var row: float = 1.0 if posmod(slot, 6) >= 3 else 0.0
	var phase: float = float(posmod(slot, 6)) * 1.9 + float(ordinal) * 3.1
	var speed: float = 1.2 - 0.2 * float(variant)  # Scout zips, jet takes long sweeps.
	var reach: float = 0.85
	var beat: float = maxf(sin(age * 2.3 * speed + phase), 0.0)
	var lunge: float = beat * beat * beat * hot * motion  # Smooth periodic snap at the rider.
	var windup: float = motion * sin(PI * normal_phase) * sin(PI * normal_phase)  # Rear up before the plunge.
	var gone: float = (away + fall) * (0.4 + 0.6 * motion)  # Shared enter/exit path below the frame.
	var sway_a: float = age * 1.7 * speed + phase * 1.3
	var wide := 0.60 + 0.04 * tier - 0.09 * press - 0.075 * lunge + 0.15 * gone
	var lift := -0.17 + 0.041 * tier + 0.024 * row + 0.05 * press + 0.09 * windup
	lift += motion * 0.035 * sin(age * 3.3 * speed + phase) - 0.78 * gone
	var ahead := -3.5 + 1.6 * press - 1.3 * row + 2.4 * lunge - 1.2 * windup - 6.0 * gone

	# Keep the face clear of the top controls and the lower lane dock.
	var axes := camera.basis.orthonormalized()
	var relative := bike - camera.origin
	var depth := maxf(ahead - relative.dot(axes.z), 5.0)
	var x := relative.dot(axes.x) * 0.13 + side * wide * depth + motion * reach * sin(sway_a)
	x = side * clampf(side * x, 0.39 * depth, 0.77 * depth)
	var chase_at := camera.origin + axes.x * x + axes.y * lift * depth - axes.z * depth

	# Pose: three-quarter face between rider and camera, speed lean, corkscrew plunge, cartwheel exit.
	var plunge: float = motion * dive
	var tilt: float = side * (0.6 * plunge + 0.22 * lunge + 2.4 * motion * fall) - motion * 0.2 * cos(sway_a)
	var lean: float = -0.08 - 0.20 * lunge - 0.85 * plunge + motion * (fall - 0.35 * away)
	var yaw: float = -atan2(x, depth) - side * (0.28 + motion * 0.12 * sin(age * 1.3 + phase) - TAU * plunge)
	var rot: Basis = axes * Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, lean) * Basis(Vector3.UP, yaw)
	var scale: float = SIZE * (1.0 + 0.1 * lunge) * (1.0 - 0.65 * tail)
	var size: Vector3 = Vector3(scale * (1.0 - 0.12 * plunge), scale * (1.0 + 0.25 * plunge), scale * (1.0 - 0.12 * plunge))
	var origin: Vector3 = chase_at.lerp(target, dive) - rot.y * (1.5 * plunge)  # Body centre lands on target.
	var fade_in: float = clampf(float(now_ms - lock) / (250.0 + 350.0 * (1.0 - motion)), 0.0, 1.0)
	var alpha: float = fade_in * (1.0 - smoothstep(0.5 * motion, 1.0, exit_phase)) * (1.0 - tail)
	return {"at": Transform3D(rot * Basis.from_scale(size), origin), "alpha": alpha, "variant": variant}
