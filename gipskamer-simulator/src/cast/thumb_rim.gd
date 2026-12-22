class_name ThumbRim
extends RefCounted
## Omgeslagen kous langs de duimopening: een gladde rol langs het ovaal zelf. Het raster van het gips is daar te grof voor.

const AROUND: int = 73
const SECTION: int = 13
const HALF_W: float = 0.0036
const HALF_H: float = 0.0027          ## de rol ligt om de rand en steekt iets boven het gips uit

## inner = huid met kous en watten, outer = buitenkant van het gips. Geeft false als er rond de duim geen gips zit.
static func build(m: MeshInstance3D, p: LimbProfile, inner: PackedFloat32Array, outer: PackedFloat32Array) -> bool:
	var o: Vector4 = p.thumb_oval
	if o == Vector4.ZERO: return false
	var lo: PackedFloat32Array = PackedFloat32Array(); var hi: PackedFloat32Array = PackedFloat32Array(); var solid: int = 0; var n: int = AROUND - 1
	for k: int in n:
		var a: float = TAU * k / n; var q: Vector2 = _at(o, a, 1.30); lo.append(p.sample(inner, q.x, q.y)); var top: float = 0.0
		for e: float in [1.0, 1.1, 1.2, 1.3]: var w: Vector2 = _at(o, a, e); top = maxf(top, p.sample(outer, w.x, w.y) - (e - 1.0) * 0.003)
		hi.append(top)
		if hi[k] - lo[k] > 0.0012: solid += 1
	if solid < n * 0.6: return false
	for r: int in 6: hi = _soft(hi)
	var c: PackedVector3Array = PackedVector3Array(); var up: PackedVector3Array = PackedVector3Array()
	for k: int in n: var q: Vector2 = _at(o, TAU * k / n, 0.95); up.append(p.dir(q.y, q.x)); c.append(p.axis_point(q.x) + up[k] * (hi[k] + 0.0002))
	roll(m, c, up); return true

## Rol om het einde van de duimkoker: zit half onder de gipsrand en steekt er zacht onder uit.
static func build_end(m: MeshInstance3D, s: SpicaMesh) -> void:
	var c: PackedVector3Array = PackedVector3Array(); var up: PackedVector3Array = PackedVector3Array()
	for j: int in SpicaMesh.COLS - 1: var o: Vector3 = s.end_ring[j] - s.end_center; o = (o - s.end_axis * o.dot(s.end_axis)).normalized(); up.append(o); c.append(s.end_ring[j] - o * 0.0016 + s.end_axis * 0.0014)
	roll(m, c, up)

static func roll(m: MeshInstance3D, c: PackedVector3Array, up: PackedVector3Array) -> void:
	var n: int = c.size(); var v: PackedVector3Array = PackedVector3Array(); var nn: PackedVector3Array = PackedVector3Array(); var uv: PackedVector2Array = PackedVector2Array(); var run: float = 0.0
	for k: int in n + 1:
		var i: int = k % n; var tan: Vector3 = (c[(i + 1) % n] - c[posmod(i - 1, n)]).normalized(); var side: Vector3 = up[i].cross(tan).normalized(); var u: Vector3 = tan.cross(side).normalized()
		for j: int in SECTION:
			var b: float = -TAU * j / (SECTION - 1); var s: float = sin(b); var w: float = cos(b)
			v.append(c[i] + side * w * HALF_W + u * s * HALF_H); nn.append((side * w / HALF_W + u * s / HALF_H).normalized()); uv.append(Vector2(run / 0.25, float(j) / (SECTION - 1) * 0.018))
		run += c[i].distance_to(c[(i + 1) % n])
	RollView._fill(m, v, nn, uv, SECTION, n + 1, 0.3)

static func _at(o: Vector4, a: float, k: float) -> Vector2: return Vector2(o.x + o.z * k * cos(a), o.y + o.w * k * sin(a))

static func _soft(q: PackedFloat32Array) -> PackedFloat32Array:
	var r: PackedFloat32Array = q.duplicate(); var n: int = q.size()
	for i: int in n: r[i] = 0.4 * q[i] + 0.3 * (q[(i + 1) % n] + q[posmod(i - 1, n)])
	return r
