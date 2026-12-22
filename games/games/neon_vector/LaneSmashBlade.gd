class_name LaneSmashBlade
extends Node3D
## Mint energy crescent ahead of the front wheel, plus stateless split-half poses for sliced robots.

const HALF_SPAN: float = 2.15
const SEGS: int = 28
const MINT: Color = Color(0.05, 1.0, 0.55)
const HOT: Color = Color(0.94, 1.0, 0.97)

static var _baked: ArrayMesh
var _blade: MeshInstance3D = MeshInstance3D.new()
var _mat: ShaderMaterial
var _level: float = 0.0
var _sweet: float = 0.0
var _flash: float = 0.0
var _clock: float = 0.0


func _init() -> void:
	_mat = LaneSmashLook.emissive(true, 1.5)
	_mat.set_shader_parameter(&"soft", 0.0)
	if _baked == null:
		_baked = _bake()
	_blade.mesh = _baked
	_blade.material_override = _mat
	_blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blade.position = Vector3(0.0, 1.55, -2.7)  # pivot: cut height at the contact line
	add_child(_blade)
	visible = false


func update_view(bike: Transform3D, delta: float, active: bool, sweet: bool, reduced: bool) -> void:
	transform = bike
	var dt: float = clampf(delta, 0.0, 0.1)
	_level = move_toward(_level, 1.0 if active else 0.0, dt * (16.0 if active else 9.0))
	_sweet = move_toward(_sweet, 1.0 if sweet and active else 0.0, dt * 5.0)
	_flash = maxf(_flash - dt * (2.6 if reduced else 4.2), 0.0)
	_clock = fmod(_clock + dt * 4.0, TAU)
	visible = _level > 0.003
	if not visible:
		return
	var shown: float = _level * (2.0 - _level)
	var hit: float = _flash * _flash
	var breathe: float = 0.0 if reduced else 0.07 * sin(_clock) * (0.35 + 0.65 * _sweet)
	_mat.set_shader_parameter(&"energy", shown * (1.5 + 0.85 * _sweet + breathe + hit * (0.7 if reduced else 1.7)))
	_blade.scale = Vector3.ONE if reduced else Vector3(lerpf(0.3, 1.0, shown) * (1.0 + 0.08 * hit), 1.0 + 0.45 * hit + 0.18 * _sweet, 1.0 + 0.05 * hit)


func strike() -> void:
	_flash = 1.0 if _flash < 0.2 else maxf(_flash, 0.6)  # chained hits top up instead of strobing


func clear() -> void:
	_level = 0.0
	_sweet = 0.0
	_flash = 0.0
	visible = false


static func _bake() -> ArrayMesh:
	# Per span station, rows are (up * taper, back * taper, chord fraction) around the hot leading edge.
	# Rows 0-3: flat crescent (front feather, hot edge, mint core, trailing fade).
	# Rows 4-7: upright crest (top, glow, hot edge, under-glow) so it reads from a low rear chase camera.
	var rows: Array[Vector3] = [Vector3(0.0, -0.22, 0.0), Vector3.ZERO, Vector3(0.0, 0.0, 0.16), Vector3(0.0, 0.0, 1.0),
		Vector3(0.6, 0.2, 0.0), Vector3(0.1, 0.03, 0.0), Vector3.ZERO, Vector3(-0.24, 0.08, 0.0)]
	var tints: Array[Color] = [Color(MINT, 0.0), HOT, Color(MINT, 0.85), Color(MINT, 0.0),
		Color(MINT, 0.0), Color(MINT, 0.8), HOT, Color(MINT, 0.0)]
	var n: int = rows.size()
	var quad: PackedInt32Array = PackedInt32Array([0, n, 1, 1, n, n + 1])
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2(0.5, 0.5))
	for i: int in range(SEGS + 1):
		var u: float = float(i) / float(SEGS) * 2.0 - 1.0
		var taper: float = pow(maxf(1.0 - u * u, 0.0), 0.45)
		for j: int in range(n):
			var r: Vector3 = rows[j]
			st.set_color(tints[j])
			# Upturned swept tips remain visible over the flat mint arrows.
			st.add_vertex(Vector3(HALF_SPAN * u, r.x * taper + 0.56 * u * u,
					1.65 * u * u + r.y * taper + r.z * 0.55 * (1.0 - u * u)))
	for i: int in range(SEGS):
		for j: int in range(n - 1):
			if j != 3:  # no bridge between the flat crescent and the crest
				for o: int in quad:
					st.add_index(i * n + j + o)
	return st.commit()


## Pose for one clipped half; t is 0..1 over its life. Stateless; returns exactly `at` when t <= 0.
static func split_pose(at: Transform3D, variant: int, seed_value: int, upper: bool, speed_mps: float, t: float, reduced: bool) -> Transform3D:
	var k: float = clampf(t, 0.0, 1.0)
	if k <= 0.0:
		return at
	var side: float = 1.0 if (seed_value & 1) == 0 else -1.0
	var e: float = k * (2.0 - k)  # fast break-away that settles into the fade
	var fall: float = k * k * (3.0 - 2.0 * k)  # weighty, accelerating topple
	# Metres in the actor's upright frame (x right, y up, -z ahead). Default = reduced: a gentle slide apart.
	var move: Vector3 = Vector3(side * (0.6 if upper else -0.6), (0.35 + 0.15 * float(clampi(variant, 0, 2))) if upper else 0.0, -0.4) * e
	var spin: Vector3 = Vector3.ZERO  # pitch, yaw, roll in radians
	if not reduced and variant == 1:  # brawler: torso slides off the cut and topples, legs keel over the other way
		move = Vector3(side * 2.3 * e, -0.4 * fall, -0.4 * e) if upper else Vector3(-side * 1.5, 0.0, -1.0) * e
		spin = Vector3(0.0, side * 0.5 * e, -side * 1.35 * fall) if upper else Vector3(0.0, 0.0, side * 1.5 * fall)
	elif not reduced and variant == 2:  # flier: top rockets up in a flat spin, belly barrel-rolls out wide
		move = Vector3(side * 1.4, 4.4, -1.2) * e if upper else Vector3(-side * 3.4, 0.6, -2.6) * e
		spin = Vector3(0.45 * e, side * 9.0 * k, 0.0) if upper else Vector3(0.0, 0.0, side * TAU * k)
	elif not reduced:  # beetle: shell flips end over end, wheeled chassis hops and fishtails away
		move = Vector3(side * 1.3, 2.6, -0.9) * e if upper else Vector3(-side * 2.4 * e, 0.3 * sin(PI * k), -1.7 * e)
		spin = Vector3(5.6 * k, 0.0, side * 0.5 * k) if upper else Vector3(0.0, -side * 2.6 * e, 0.0)
	if not upper:  # a rolled lower half (3 wide, 1.35 tall) keeps its lowest corner on the road
		move.y += 1.5 * absf(sin(spin.z)) - 0.675 * (1.0 - absf(cos(spin.z)))
	var frame: Basis = at.basis.orthonormalized()
	var turn: Basis = frame * Basis.from_euler(spin) * frame.transposed()
	var pivot: Vector3 = at * Vector3(0.0, 2.175 if upper else 0.675, 0.0)  # centre of each half
	var carry: float = 0.96 * clampf(speed_mps, 0.0, 50.0) * k * (0.3 if reduced else 0.64)
	var drift: Vector3 = move * at.basis.y.length() + Vector3(0.0, 0.0, -carry)
	return Transform3D(turn * at.basis, pivot + turn * (at.origin - pivot) + frame * drift)
