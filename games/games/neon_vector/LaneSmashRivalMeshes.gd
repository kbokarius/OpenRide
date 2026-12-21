extends RefCounted
## Bake three original silhouettes once. UV and UV2 encode the movable parts,
## pivots and ranges used by rival.gdshader on each instance.

const FLAT: int = 0
const ROUND: int = 1
const SMOOTH: int = 2

const CH_BODY: int = 0
const CH_SWING_X: int = 1
const CH_SWING_Z: int = 2
const CH_WHEEL: int = 4
const CH_HEAD: int = 5
const CH_EYE: int = 6
const CH_ANT: int = 7
const CH_JAB: int = 8
const CH_LEG: int = 9
const CH_FLAME: int = 10
const CH_GLOW: int = 11

const C_GOLD: Color = Color(1.0, 0.7, 0.1)
const C_AMBER: Color = Color(1.0, 0.46, 0.04)
const C_PALE: Color = Color(1.0, 0.88, 0.46)
const C_DARK: Color = Color(0.1, 0.09, 0.14)
const C_TRIM: Color = Color(0.23, 0.21, 0.31)
const C_MINT: Color = Color(0.25, 1.0, 0.55)
const C_PINK: Color = Color(1.0, 0.25, 0.7)
const C_VIOLET: Color = Color(0.72, 0.42, 1.0)
const C_WHITE: Color = Color(1.0, 1.0, 1.0)

var _bv: Array[Vector3] = []
var _bn: Array[Vector3] = []
var _bc: Array[Color] = []
var _bu: Array[Vector2] = []
var _bu2: Array[Vector2] = []
var _xf: Transform3D = Transform3D.IDENTITY
var _col: Color = Color(1.0, 1.0, 1.0, 0.25)
var _uv: Vector2 = Vector2(4.0, 0.0)
var _uv2: Vector2 = Vector2.ZERO


func build() -> Array[ArrayMesh]:
	return [_build_scout(), _build_brawler(), _build_scavenger()]


func _begin() -> void:
	_bv.clear()
	_bn.clear()
	_bc.clear()
	_bu.clear()
	_bu2.clear()
	_xf = Transform3D.IDENTITY
	_part(CH_BODY, Vector3.ZERO, 0.0)
	_paint(C_GOLD, 0.8)


func _commit() -> ArrayMesh:
	var arrays: Array = []
	for i: int in int(Mesh.ARRAY_MAX):
		arrays.append(null)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(_bv)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(_bn)
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(_bc)
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(_bu)
	arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array(_bu2)
	var result: ArrayMesh = ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_bv.clear()
	_bn.clear()
	_bc.clear()
	_bu.clear()
	_bu2.clear()
	return result


# Animation channel, pivot (model space) and channel parameter for following primitives.
func _part(chan: int, pivot: Vector3, prm: float) -> void:
	_uv = Vector2(float(chan) * 8.0 + pivot.x + 4.0, pivot.y)
	_uv2 = Vector2(pivot.z, prm)


# Albedo plus gloss (0..1) or, when glow > 0, emissive strength (0..1).
func _paint(c: Color, gloss: float, glow: float = 0.0) -> void:
	var packed: float = 0.49 * clampf(gloss, 0.0, 1.0)
	if glow > 0.0:
		packed = 0.5 + 0.5 * clampf(glow, 0.0, 1.0)
	_col = Color(c.r, c.g, c.b, packed)


# Local frame for following primitives; mirror = -1 reflects it across the YZ plane.
func _place(origin: Vector3, b: Basis = Basis.IDENTITY, mirror: float = 1.0) -> void:
	var flip: Basis = Basis(Vector3(mirror, 0.0, 0.0), Vector3.UP, Vector3.BACK)
	_xf = Transform3D(flip, Vector3.ZERO) * Transform3D(b, origin)


# Local frame whose +Y runs from a to b; returns the distance.
func _aim(a: Vector3, b: Vector3, mirror: float = 1.0) -> float:
	var y: Vector3 = b - a
	var dist: float = y.length()
	y /= dist
	var ref: Vector3 = Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT
	var x: Vector3 = y.cross(ref).normalized()
	var z: Vector3 = x.cross(y)
	_place(a, Basis(x, y, z), mirror)
	return dist


static func _rx(deg: float) -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(deg))


static func _ry(deg: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(deg))


static func _rz(deg: float) -> Basis:
	return Basis(Vector3.BACK, deg_to_rad(deg))


func _vtx(p: Vector3, n: Vector3) -> void:
	_bv.append(p)
	_bn.append(n)
	_bc.append(_col)
	_bu.append(_uv)
	_bu2.append(_uv2)


# Emits a triangle, flipping it if needed so the front face (clockwise) matches the normals.
func _tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var g: Vector3 = (b - a).cross(c - a)
	if g.length_squared() < 1.0e-12:
		return
	_vtx(a, na)
	if g.dot(na + nb + nc) > 0.0:
		_vtx(c, nc)
		_vtx(b, nb)
	else:
		_vtx(b, nb)
		_vtx(c, nc)


# Flat-shaded quad (or triangle when two corners coincide) facing the hint direction.
func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3) -> void:
	var n: Vector3 = (c - a).cross(d - b)
	if n.length_squared() < 1.0e-12:
		n = hint
	if n.dot(hint) < 0.0:
		n = -n
	n = n.normalized()
	_tri(a, b, c, n, n, n)
	_tri(a, c, d, n, n, n)


func _loft_hint(prof: Array[float], ia: int, ib: int, dir: Vector2, rx: float, rz: float) -> Vector3:
	var dr: float = prof[ib * 2] - prof[ia * 2]
	var dy: float = prof[ib * 2 + 1] - prof[ia * 2 + 1]
	return _xf.basis * Vector3(dy * dir.x * rz, -dr * rx * rz, dy * dir.y * rx)


func _loft_normal(grid: Array[Vector3], prof: Array[float], cs: Array[Vector2], sides: int,
		i: int, j: int, ia: int, ib: int, rx: float, rz: float) -> Vector3:
	var hint: Vector3 = _loft_hint(prof, ia, ib, cs[j], rx, rz)
	var tj: Vector3 = grid[i * sides + (j + 1) % sides] - grid[i * sides + (j + sides - 1) % sides]
	var ti: Vector3 = grid[ib * sides + j] - grid[ia * sides + j]
	var n: Vector3 = tj.cross(ti)
	if n.length_squared() < 1.0e-10:
		n = hint
	elif n.dot(hint) < 0.0:
		n = -n
	if n.length_squared() < 1.0e-14:
		return (_xf.basis * Vector3.UP).normalized()
	return n.normalized()


func _cap(grid: Array[Vector3], start: int, sides: int, center: Vector3, hint: Vector3) -> void:
	for j: int in sides:
		var a: Vector3 = grid[start + j]
		var b: Vector3 = grid[start + (j + 1) % sides]
		_face(center, a, b, b, hint)


# Revolved / lofted solid around local +Y.
# prof = [radius0, y0, radius1, y1, ...] listed so the outside is on the right when walking it
# (bottom to top for a convex shape). rx / rz scale the cross-section, sq > 2 squares it
# (superellipse), turn rotates it, caps: bit 0 = start, bit 1 = end.
func _loft(prof: Array[float], sides: int, mode: int, rx: float, rz: float,
		sq: float = 2.0, turn: float = 0.0, caps: int = 3) -> void:
	var rings: int = prof.size() >> 1
	var cs: Array[Vector2] = []
	for j: int in sides:
		var ang: float = TAU * float(j) / float(sides) + turn
		var cx: float = cos(ang)
		var sx: float = sin(ang)
		if sq != 2.0:
			cx = signf(cx) * pow(absf(cx), 2.0 / sq)
			sx = signf(sx) * pow(absf(sx), 2.0 / sq)
		cs.append(Vector2(cx, sx))
	var grid: Array[Vector3] = []
	for i: int in rings:
		var radius: float = prof[i * 2]
		for j: int in sides:
			grid.append(_xf * Vector3(cs[j].x * radius * rx, prof[i * 2 + 1], cs[j].y * radius * rz))
	for i: int in rings - 1:
		var lo_a: int = i
		var hi_b: int = i + 1
		if mode == SMOOTH:
			lo_a = maxi(i - 1, 0)
			hi_b = mini(i + 2, rings - 1)
		for j: int in sides:
			var j1: int = (j + 1) % sides
			var a: Vector3 = grid[i * sides + j]
			var b: Vector3 = grid[i * sides + j1]
			var c: Vector3 = grid[(i + 1) * sides + j1]
			var d: Vector3 = grid[(i + 1) * sides + j]
			if mode == FLAT:
				_face(a, b, c, d, _loft_hint(prof, i, i + 1, (cs[j] + cs[j1]) * 0.5, rx, rz))
			else:
				var na: Vector3 = _loft_normal(grid, prof, cs, sides, i, j, lo_a, i + 1, rx, rz)
				var nb: Vector3 = _loft_normal(grid, prof, cs, sides, i, j1, lo_a, i + 1, rx, rz)
				var nc: Vector3 = _loft_normal(grid, prof, cs, sides, i + 1, j1, i, hi_b, rx, rz)
				var nd: Vector3 = _loft_normal(grid, prof, cs, sides, i + 1, j, i, hi_b, rx, rz)
				_tri(a, b, c, na, nb, nc)
				_tri(a, c, d, na, nc, nd)
	if (caps & 1) != 0 and prof[0] > 0.0001:
		_cap(grid, 0, sides, _xf * Vector3(0.0, prof[1], 0.0), _xf.basis * Vector3.DOWN)
	if (caps & 2) != 0 and prof[rings * 2 - 2] > 0.0001:
		_cap(grid, (rings - 1) * sides, sides, _xf * Vector3(0.0, prof[rings * 2 - 1], 0.0), _xf.basis * Vector3.UP)


# Polygon in local XY (star-shaped around its centroid) extruded from z0 to z1.
# taper < 1 shrinks the z1 face for a bevelled, armor-plate look.
func _plate(pts: Array[float], z0: float, z1: float, taper: float = 1.0) -> void:
	var count: int = pts.size() >> 1
	var mid: Vector2 = Vector2.ZERO
	for i: int in count:
		mid += Vector2(pts[i * 2], pts[i * 2 + 1])
	mid /= float(count)
	var back: Array[Vector3] = []
	var front: Array[Vector3] = []
	for i: int in count:
		var p: Vector2 = Vector2(pts[i * 2], pts[i * 2 + 1])
		var q: Vector2 = mid + (p - mid) * taper
		back.append(_xf * Vector3(p.x, p.y, z0))
		front.append(_xf * Vector3(q.x, q.y, z1))
	var out: Vector3 = _xf.basis * Vector3(0.0, 0.0, z1 - z0)
	var cb: Vector3 = _xf * Vector3(mid.x, mid.y, z0)
	var cf: Vector3 = _xf * Vector3(mid.x, mid.y, z1)
	for i: int in count:
		var k: int = (i + 1) % count
		_face(cf, front[i], front[k], front[k], out)
		_face(cb, back[i], back[k], back[k], -out)
		var edge: Vector2 = (Vector2(pts[i * 2], pts[i * 2 + 1]) + Vector2(pts[k * 2], pts[k * 2 + 1])) * 0.5 - mid
		_face(back[i], back[k], front[k], front[i], _xf.basis * Vector3(edge.x, edge.y, 0.0))


# Box centered on the local origin with bevelled top/bottom edges;
# chamfer = true also cuts the four vertical edges (8-sided).
func _box(hx: float, hy: float, hz: float, bev: float = 0.04, chamfer: bool = false) -> void:
	var inset: float = 1.0 - bev / minf(hx, hz)
	var prof: Array[float] = [inset, -hy, 1.0, -hy + bev, 1.0, hy - bev, inset, hy]
	if chamfer:
		_loft(prof, 8, FLAT, hx * 1.0133, hz * 1.0133, 12.0, PI * 0.125)
	else:
		_loft(prof, 4, FLAT, hx * 1.41421356, hz * 1.41421356, 2.0, PI * 0.25)


# Smooth ellipsoid centered on the local origin (ry along the local +Y axis).
func _ball(rx: float, ry: float, rz: float, sides: int, rings: int) -> void:
	var prof: Array[float] = []
	for i: int in rings + 1:
		var ang: float = PI * float(i) / float(rings)
		prof.append(sin(ang))
		prof.append(-cos(ang) * ry)
	_loft(prof, sides, SMOOTH, rx, rz, 2.0, 0.0, 0)


# Tapered strut from a to b with rounded ends.
func _limb(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, mirror: float = 1.0) -> void:
	var span: float = _aim(a, b, mirror)
	_loft([r0 * 0.6, 0.0, r0, r0 * 0.6, r1, span - r1 * 0.6, r1 * 0.6, span], sides, ROUND, 1.0, 1.0)


# Variant 0: rolling segmented beetle scout (gold shell bands, mint eyes, gear wheels).

func _build_scout() -> ArrayMesh:
	_begin()
	var core: Vector3 = Vector3(0.0, 1.42, 0.0)
	var axle_y: float = 0.74
	# Chassis and dark inner body that shows between the shell bands.
	_paint(C_DARK, 0.5)
	_place(Vector3(0.0, axle_y, 0.0))
	_box(1.0, 0.2, 0.42, 0.06, true)
	_place(core, _rx(90.0))
	_ball(0.88, 1.2, 0.82, 12, 6)
	# Overlapping shell bands, each with a forward-facing lip, flexing like an accordion.
	var edges: Array[float] = [-1.22, -0.62, -0.02, 0.56, 1.02]
	for k: int in 4:
		var zb: float = edges[k]
		var zf: float = edges[k + 1]
		var zm: float = (zb + zf) * 0.5
		var rb: float = sqrt(1.0 - pow(zb / 1.42, 2.0))
		var rm: float = sqrt(1.0 - pow(zm / 1.42, 2.0))
		var rf: float = sqrt(1.0 - pow(zf / 1.42, 2.0))
		_part(CH_SWING_X, core + Vector3(0.0, 0.0, zm * 0.5), 0.03 + 0.012 * float(3 - k))
		_place(core, _rx(90.0))
		_paint(C_GOLD if (k & 1) == 0 else C_AMBER, 0.85)
		_loft([rb * 0.95, zb, rm * 1.03, zm, rf * 1.07, zf], 12, SMOOTH, 0.98, 0.92, 2.5, 0.0, 0)
		if k == 2:
			_paint(C_MINT, 1.0, 0.9)
		else:
			_paint(C_PALE, 0.9)
		_loft([rf * 1.07, zf, rf * 0.84, zf + 0.02], 12, ROUND, 0.98, 0.92, 2.5, 0.0, 0)
		if k < 3:
			# Glowing spine stud.
			_paint(C_MINT, 1.0, 1.0)
			_place(Vector3(0.0, core.y + 0.92 * rm, zm))
			_loft([0.14, 0.0, 0.11, 0.07, 0.0, 0.1], 6, SMOOTH, 1.0, 1.0, 2.0, 0.0, 0)
	for m: float in [-1.0, 1.0]:
		# Gear wheel.
		_part(CH_WHEEL, Vector3(1.2 * m, axle_y, 0.0), 1.0 / 0.72)
		_place(Vector3(1.2, axle_y, 0.0), _rz(-90.0), m)
		var wheel: Transform3D = _xf
		_paint(C_DARK, 0.35)
		_loft([0.5, -0.2, 0.66, -0.14, 0.66, 0.14, 0.5, 0.2], 12, ROUND, 1.0, 1.0)
		_paint(C_GOLD, 0.9)
		_loft([0.42, 0.18, 0.4, 0.26, 0.2, 0.3], 8, FLAT, 1.0, 1.0, 2.0, 0.0, 2)
		for i: int in 6:
			_xf = wheel * Transform3D(Basis(Vector3.UP, TAU * float(i) / 6.0), Vector3.ZERO) \
					* Transform3D(Basis.IDENTITY, Vector3(0.68, 0.0, 0.0))
			_paint(C_PALE if (i & 1) == 0 else C_AMBER, 0.8)
			_box(0.07, 0.21, 0.12, 0.03)
		_xf = wheel * Transform3D(Basis.IDENTITY, Vector3(0.24, 0.29, 0.0))
		_paint(C_MINT, 1.0, 1.0)
		_loft([0.1, 0.0, 0.08, 0.04, 0.0, 0.055], 6, SMOOTH, 1.0, 1.0, 2.0, 0.0, 0)
	# Head: dark face dome, gold brow visor, goggle eyes, springy antennae, chomping mandibles.
	var head: Vector3 = Vector3(0.0, 1.2, 1.0)
	_part(CH_HEAD, head, 0.0)
	_paint(C_DARK, 0.9)
	_place(Vector3(0.0, 1.18, 1.14))
	_ball(0.64, 0.5, 0.44, 10, 5)
	_paint(C_GOLD, 0.85)
	_place(Vector3(0.0, 1.52, 1.3), _rx(-32.0))
	_plate([-0.66, 0.0, 0.66, 0.0, 0.5, 0.22, -0.5, 0.22], 0.0, 0.13, 0.9)
	for m: float in [-1.0, 1.0]:
		var eye: Vector3 = Vector3(0.3, 1.24, 1.5)
		_part(CH_HEAD, head, 0.0)
		_place(eye, _rx(68.0), m)
		_paint(C_GOLD, 0.9)
		_loft([0.3, -0.06, 0.3, 0.02, 0.24, 0.05], 10, ROUND, 1.0, 1.0, 2.0, 0.0, 0)
		_part(CH_EYE, Vector3(eye.x * m, eye.y, eye.z), 0.0)
		_paint(C_MINT, 1.0, 1.0)
		_loft([0.24, 0.0, 0.21, 0.07, 0.11, 0.12, 0.0, 0.135], 10, SMOOTH, 1.0, 1.0, 2.0, 0.0, 0)
		_paint(C_WHITE, 1.0, 1.0)
		_xf = _xf * Transform3D(Basis.IDENTITY, Vector3(-0.07, 0.125, -0.08))
		_loft([0.075, 0.0, 0.05, 0.02, 0.0, 0.027], 6, SMOOTH, 1.0, 1.0, 2.0, 0.0, 0)
		var root: Vector3 = Vector3(0.34, 1.6, 1.22)
		var tip: Vector3 = Vector3(0.78, 2.72, 1.42)
		_part(CH_ANT, Vector3(root.x * m, root.y, root.z), 0.3)
		_paint(C_TRIM, 0.6)
		var span: float = _aim(root, tip, m)
		_loft([0.065, 0.0, 0.035, span], 5, ROUND, 1.0, 1.0)
		_paint(C_MINT, 1.0, 1.0)
		_place(tip, Basis.IDENTITY, m)
		_ball(0.14, 0.14, 0.14, 8, 4)
		_part(CH_SWING_Z, Vector3(0.2 * m, 0.95, 1.45), 0.3 * m)
		_paint(C_AMBER, 0.85)
		_place(Vector3(0.2, 0.95, 1.42), _rx(-20.0), m)
		_plate([0.0, 0.0, 0.34, 0.02, 0.26, -0.3, 0.06, -0.24], 0.0, 0.12, 0.85)
	return _commit()


# Variant 1: stocky brawler (angular gold armor, pink visor, enormous punch gauntlets).

func _build_brawler() -> ArrayMesh:
	_begin()
	for m: float in [-1.0, 1.0]:
		# Boots, toe caps, stubby legs and knee plates.
		_paint(C_DARK, 0.5)
		_place(Vector3(0.5, 0.2, 0.1), Basis.IDENTITY, m)
		_box(0.36, 0.2, 0.5, 0.06, true)
		_paint(C_GOLD, 0.9)
		_place(Vector3(0.5, 0.2, 0.56), Basis.IDENTITY, m)
		_box(0.3, 0.17, 0.14, 0.05)
		_paint(C_TRIM, 0.5)
		_place(Vector3(0.5, 0.0, 0.0), Basis.IDENTITY, m)
		_loft([0.24, 0.36, 0.27, 0.7, 0.22, 1.0], 6, ROUND, 1.0, 1.0)
		_paint(C_AMBER, 0.85)
		_place(Vector3(0.5, 0.7, 0.25), _rx(10.0), m)
		_box(0.2, 0.16, 0.06, 0.03)
		# Shoulder pauldrons with angular crests.
		_paint(C_GOLD, 0.9)
		_place(Vector3(1.0, 2.16, 0.0), _rz(-16.0), m)
		_box(0.44, 0.27, 0.5, 0.08, true)
		_paint(C_AMBER, 0.85)
		_place(Vector3(0.86, 2.4, 0.0), _rz(-16.0), m)
		_plate([-0.2, 0.0, 0.5, 0.0, 0.56, 0.3, 0.2, 0.16], -0.3, 0.3, 0.75)
		# Exhaust stacks behind the shoulders.
		_paint(C_TRIM, 0.6)
		_place(Vector3(0.46, 0.0, -0.5), _rx(-8.0), m)
		_loft([0.15, 1.9, 0.15, 2.78, 0.11, 2.8], 6, ROUND, 1.0, 1.0, 2.0, 0.0, 0)
		_paint(C_AMBER, 1.0, 0.8)
		_loft([0.11, 2.8, 0.13, 2.9, 0.0, 2.9], 6, ROUND, 1.0, 1.0, 2.0, 0.0, 0)
	# Pelvis and glowing belt buckle.
	_paint(C_DARK, 0.6)
	_place(Vector3(0.0, 1.04, 0.0))
	_box(0.74, 0.2, 0.44, 0.07, true)
	_part(CH_GLOW, Vector3(0.0, 1.04, 0.44), 0.0)
	_paint(C_PINK, 1.0, 1.0)
	_place(Vector3(0.0, 1.04, 0.43), _rx(90.0))
	_loft([0.17, 0.0, 0.17, 0.05, 0.1, 0.08], 6, FLAT, 1.0, 1.0, 2.0, 0.0, 2)
	# Wedge torso: narrow waist, huge chest.
	_part(CH_BODY, Vector3.ZERO, 0.0)
	_paint(C_GOLD, 0.9)
	_place(Vector3.ZERO)
	_loft([0.56, 1.14, 0.62, 1.22, 1.0, 1.95, 1.0, 2.14, 0.8, 2.32], 8, FLAT, 1.08, 0.7, 12.0, PI * 0.125)
	# Chest plate with a pulsing power core.
	_paint(C_AMBER, 0.9)
	_place(Vector3(0.0, 1.27, 0.46), _rx(19.6))
	_plate([-0.4, 0.0, 0.4, 0.0, 0.74, 0.5, 0.52, 0.74, -0.52, 0.74, -0.74, 0.5], 0.0, 0.09, 0.88)
	var chest: Transform3D = _xf * Transform3D(_rx(90.0), Vector3(0.0, 0.42, 0.08))
	_xf = chest
	_paint(C_PALE, 0.95)
	_loft([0.29, 0.0, 0.29, 0.05, 0.2, 0.07], 6, FLAT, 1.0, 1.0, 2.0, 0.0, 0)
	_part(CH_GLOW, Vector3(0.0, 1.65, 0.7), 0.0)
	_paint(C_PINK, 1.0, 1.0)
	_loft([0.2, 0.05, 0.12, 0.1, 0.0, 0.1], 6, FLAT, 1.0, 1.0, 2.0, 0.0, 0)
	# Helmet sunk between the shoulders, brow wedge, crest fin and angry-cute eye slits.
	var head: Vector3 = Vector3(0.0, 2.3, 0.1)
	_part(CH_HEAD, head, 0.0)
	_paint(C_DARK, 0.85)
	_place(Vector3(0.0, 0.0, 0.1))
	_loft([0.86, 2.26, 1.0, 2.42, 1.0, 2.62, 0.66, 2.8], 8, FLAT, 0.44, 0.42, 12.0, PI * 0.125)
	_paint(C_GOLD, 0.9)
	_place(Vector3(0.0, 2.64, 0.42), _rx(-28.0))
	_plate([-0.48, 0.0, 0.48, 0.0, 0.3, 0.17, -0.3, 0.17], 0.0, 0.14, 0.85)
	_paint(C_AMBER, 0.85)
	_place(Vector3(0.0, 2.76, 0.08), _ry(90.0))
	_plate([-0.3, 0.0, 0.42, 0.0, 0.5, 0.2, 0.08, 0.3], -0.06, 0.06, 0.8)
	for m: float in [-1.0, 1.0]:
		_part(CH_EYE, Vector3(0.19 * m, 2.52, 0.52), 0.6)
		_paint(C_PINK, 1.0, 1.0)
		_place(Vector3(0.0, 2.52, 0.5), Basis.IDENTITY, m)
		_plate([0.05, -0.08, 0.34, -0.05, 0.34, 0.11, 0.05, 0.02], 0.0, 0.08, 0.9)
		_paint(C_WHITE, 1.0, 1.0)
		_plate([0.22, 0.0, 0.3, 0.0, 0.3, 0.07, 0.22, 0.05], 0.07, 0.1)
		# Arm: upper arm, giant gauntlet, cuff, trim band, knuckle bar and glowing studs.
		_part(CH_JAB, Vector3(1.1 * m, 1.95, 0.0), 0.9 * m)
		_paint(C_TRIM, 0.5)
		_place(Vector3(1.1, 0.0, 0.08), Basis.IDENTITY, m)
		_loft([0.2, 1.4, 0.25, 1.75, 0.2, 2.0], 8, ROUND, 1.0, 1.0)
		_paint(C_GOLD, 0.95)
		_place(Vector3(1.08, 0.98, 0.3), Basis.IDENTITY, m)
		_box(0.43, 0.5, 0.52, 0.1, true)
		_paint(C_PALE, 0.95)
		_place(Vector3(1.08, 1.14, 0.3), Basis.IDENTITY, m)
		_box(0.445, 0.07, 0.535, 0.02, true)
		_paint(C_DARK, 0.6)
		_place(Vector3(1.08, 1.5, 0.3), Basis.IDENTITY, m)
		_box(0.37, 0.1, 0.45, 0.04, true)
		_paint(C_AMBER, 0.9)
		_place(Vector3(1.08, 0.74, 0.84), Basis.IDENTITY, m)
		_box(0.4, 0.2, 0.09, 0.05)
		_paint(C_PINK, 1.0, 1.0)
		for i: int in 3:
			_place(Vector3(1.08 + 0.26 * float(i - 1), 0.74, 0.92), _rx(90.0), m)
			_loft([0.1, 0.0, 0.08, 0.05, 0.0, 0.07], 6, SMOOTH, 1.0, 1.0, 2.0, 0.0, 0)
	return _commit()


# Variant 2: lanky twin-fin jet scavenger (spider legs, bug eyes, violet jets).

func _build_scavenger() -> ArrayMesh:
	_begin()
	# Slim fuselage: dark belly, gold upper hull, amber nose, glowing spine strip.
	_paint(C_DARK, 0.6)
	_place(Vector3(0.0, 1.52, 0.0), _rx(90.0))
	_loft([0.0, -0.92, 0.3, -0.8, 0.42, -0.2, 0.36, 0.4, 0.0, 0.8], 8, SMOOTH, 1.0, 0.6, 2.6, 0.0, 0)
	_paint(C_GOLD, 0.92)
	_place(Vector3(0.0, 1.66, 0.0), _rx(90.0))
	_loft([0.0, -1.0, 0.32, -0.88, 0.48, -0.25, 0.42, 0.4, 0.2, 0.86, 0.0, 0.96], 8, SMOOTH, 1.0, 0.56, 2.6, 0.0, 0)
	_paint(C_AMBER, 0.9)
	_loft([0.23, 0.82, 0.13, 1.0, 0.0, 1.07], 8, SMOOTH, 1.0, 0.56, 2.6, 0.0, 0)
	_part(CH_GLOW, Vector3(0.0, 1.93, 0.0), 0.0)
	_paint(C_VIOLET, 1.0, 1.0)
	_place(Vector3(0.0, 1.93, -0.12))
	_box(0.05, 0.03, 0.42, 0.01)
	# Neck.
	_part(CH_BODY, Vector3.ZERO, 0.0)
	_paint(C_TRIM, 0.6)
	_limb(Vector3(0.0, 1.8, 0.62), Vector3(0.0, 2.44, 1.0), 0.11, 0.09, 6)
	# Wedge head.
	var head: Vector3 = Vector3(0.0, 2.42, 1.0)
	_part(CH_HEAD, head, 0.0)
	_paint(C_GOLD, 0.92)
	_place(Vector3(0.0, 2.56, 1.06), _rx(72.0))
	_loft([0.0, -0.34, 0.3, -0.2, 0.38, 0.08, 0.24, 0.3, 0.0, 0.36], 6, FLAT, 1.3, 0.8, 2.0, 0.0, 0)
	for m: float in [-1.0, 1.0]:
		# Wide-set bug eyes.
		var eye: Vector3 = Vector3(0.27, 2.66, 1.3)
		_part(CH_HEAD, head, 0.0)
		_place(eye, _ry(18.0) * _rx(66.0), m)
		_paint(C_DARK, 0.8)
		_loft([0.27, -0.1, 0.27, 0.02, 0.21, 0.05], 8, ROUND, 1.0, 1.0, 2.0, 0.0, 0)
		_part(CH_EYE, Vector3(eye.x * m, eye.y, eye.z), 0.35)
		_paint(C_VIOLET, 1.0, 1.0)
		_loft([0.21, 0.02, 0.19, 0.09, 0.1, 0.15, 0.0, 0.17], 8, SMOOTH, 1.0, 1.0, 2.0, 0.0, 0)
		_paint(C_WHITE, 1.0, 1.0)
		_xf = _xf * Transform3D(Basis.IDENTITY, Vector3(-0.06, 0.155, -0.07))
		_loft([0.07, 0.0, 0.045, 0.02, 0.0, 0.027], 6, SMOOTH, 1.0, 1.0, 2.0, 0.0, 0)
		# Dangling scavenger pincers.
		var wrist: Vector3 = Vector3(0.3, 1.08, 1.12)
		_part(CH_SWING_X, Vector3(0.2 * m, 1.5, 0.72), 0.4 * m)
		_paint(C_TRIM, 0.6)
		_limb(Vector3(0.2, 1.5, 0.72), wrist, 0.07, 0.055, 5, m)
		_paint(C_AMBER, 0.9)
		_limb(wrist, Vector3(0.2, 0.8, 1.34), 0.07, 0.01, 4, m)
		_limb(wrist, Vector3(0.44, 0.84, 1.3), 0.07, 0.01, 4, m)
		# Tall swept twin fins with dark leading edges, violet stripes and tip lights.
		var fin_root: Vector3 = Vector3(0.26, 1.86, -0.4)
		_part(CH_SWING_Z, Vector3(fin_root.x * m, fin_root.y, fin_root.z), 0.09 * m)
		_place(fin_root, _rz(-24.0) * _ry(90.0), m)
		_paint(C_GOLD, 0.92)
		_plate([-0.4, 0.0, 0.45, 0.0, 0.86, 1.22, 0.56, 1.38], -0.05, 0.05, 0.92)
		_paint(C_DARK, 0.7)
		_plate([-0.44, -0.02, -0.26, 0.0, 0.6, 1.4, 0.52, 1.42], -0.075, 0.075)
		_paint(C_VIOLET, 1.0, 0.85)
		_plate([0.02, 0.55, 0.62, 0.55, 0.68, 0.75, 0.14, 0.75], -0.062, 0.062)
		_paint(C_VIOLET, 1.0, 1.0)
		_xf = _xf * Transform3D(Basis.IDENTITY, Vector3(0.72, 1.33, 0.0))
		_ball(0.1, 0.1, 0.1, 6, 3)
		# Jet nacelles with flickering two-tone flames.
		var jet_a: Vector3 = Vector3(0.56, 1.72, -0.2)
		var jet_b: Vector3 = Vector3(0.56, 1.2, -0.62)
		_part(CH_BODY, Vector3.ZERO, 0.0)
		_paint(C_GOLD, 0.9)
		var jet_len: float = _aim(jet_a, jet_b, m)
		_loft([0.12, 0.0, 0.21, 0.1, 0.21, jet_len - 0.12, 0.17, jet_len], 8, ROUND, 1.0, 1.0)
		_paint(C_DARK, 0.7)
		_loft([0.24, jet_len - 0.2, 0.24, jet_len - 0.08, 0.19, jet_len + 0.03], 8, ROUND, 1.0, 1.0)
		_part(CH_FLAME, Vector3(jet_b.x * m, jet_b.y, jet_b.z), 0.5)
		_paint(C_WHITE, 1.0, 1.0)
		_loft([0.16, jet_len, 0.13, jet_len + 0.22], 6, ROUND, 1.0, 1.0, 2.0, 0.0, 0)
		_paint(C_VIOLET, 1.0, 0.95)
		_loft([0.13, jet_len + 0.22, 0.0, jet_len + 0.75], 6, ROUND, 1.0, 1.0, 2.0, 0.0, 0)
		# Two spider legs per side: high gold knees, amber claw feet, diagonal skitter gait.
		for f: float in [-1.0, 1.0]:
			var hip: Vector3 = Vector3(0.36, 1.62, 0.42 * f)
			var knee: Vector3 = Vector3(0.98, 2.08, 0.72 * f)
			var foot: Vector3 = Vector3(1.3, 0.0, 0.98 * f)
			var shin: Vector3 = knee.lerp(foot, 0.72)
			_part(CH_LEG, Vector3(hip.x * m, hip.y, hip.z), 0.32 * m * f)
			_paint(C_TRIM, 0.6)
			_limb(hip, knee, 0.11, 0.09, 5, m)
			_limb(knee, shin, 0.09, 0.065, 5, m)
			_paint(C_AMBER, 0.9)
			_limb(shin, foot, 0.1, 0.012, 5, m)
			_paint(C_GOLD, 0.9)
			_place(knee, Basis.IDENTITY, m)
			_ball(0.17, 0.17, 0.17, 6, 4)
	return _commit()
