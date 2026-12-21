class_name CastMeshGenerator
extends RefCounted
## Bouwt per laag een ArrayMesh uit de diktekaart. Alleen gewijzigde rijen/kolommen worden herrekend.

class LayerMesh extends RefCounted:
	var mesh: ArrayMesh = ArrayMesh.new()
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	var outer: PackedFloat32Array = PackedFloat32Array()   ## buitenstraal (m) van deze laag

static var _index: PackedInt32Array = PackedInt32Array()

static func _indices(nt: int, na: int) -> PackedInt32Array:
	if _index.size() == (nt - 1) * na * 6:
		return _index
	_index = PackedInt32Array()
	var w: int = na + 1
	for i: int in nt - 1:
		for j: int in na:
			var a: int = i * w + j
			_index.append_array(PackedInt32Array([a, a + w, a + 1, a + 1, a + w, a + w + 1]))
	return _index

static func create(p: LimbProfile) -> LayerMesh:
	var m: LayerMesh = LayerMesh.new()
	var n: int = p.nt * (p.na + 1)
	m.verts.resize(n); m.normals.resize(n); m.uvs.resize(n); m.colors.resize(n); m.outer.resize(p.nt * p.na)
	return m

## inner = buitenstraal van de laag eronder (of de huid). cs = lagensysteem, li = laagindex.
static func update(p: LimbProfile, cs: CastState, li: int, inner: PackedFloat32Array, m: LayerMesh, i0: int, i1: int, j0: int = 0, j1: int = -1, span: PackedFloat32Array = PackedFloat32Array()) -> void:
	var l: CastState.Layer = cs.layers[li]
	var d: MaterialDefinition = GameDatabase.material(l.material)
	var rigid: bool = d.stiffness > 0.0
	var na: int = p.na; var w: int = na + 1
	if j1 < 0:
		j0 = 0; j1 = na - 1
	i0 = clampi(i0, 0, p.nt - 1); i1 = clampi(i1, 0, p.nt - 1)
	var cut_col: int = -1
	if rigid and cs.split_gap_mm > 0.0:
		cut_col = main_cut_column(p, cs)
	var ang: float = TAU / na
	var wet: float = (1.0 - cs.cure) if d.cure_minutes > 0.0 else 0.0
	for i: int in range(i0, i1 + 1):
		var base: Vector3 = p.origin + p.axis * p.row_t(i) + p.dorsal * p.center[i].x + p.radial * p.center[i].y
		for jj: int in range(j0, j1 + 1):
			var j: int = posmod(jj, na); var c: int = i * na + j
			var th: float = l.thickness[c]
			if th > 0.0 and li > 0:   # gladstrijken over directe buren; slagranden blijven zichtbaar
				th = 0.5 * th + 0.125 * (l.thickness[i * na + (j + 1) % na] + l.thickness[i * na + posmod(j - 1, na)] + l.thickness[mini(i + 1, p.nt - 1) * na + j] + l.thickness[maxi(i - 1, 0) * na + j])
			if rigid and cs.cut[c]:
				th = 0.0
			var rin: float = inner[c]
			if span.size() > 0 and l.material != &"tricot":
				rin = maxf(rin, span[c])
			if li > 0:   # verband overbrugt kleine kuilen
				rin = maxf(rin, 0.5 * rin + 0.125 * (inner[i * na + (j + 1) % na] + inner[i * na + posmod(j - 1, na)] + inner[mini(i + 1, p.nt - 1) * na + j] + inner[maxi(i - 1, 0) * na + j]))
			var r: float = rin + th * 0.001 * (1.0 - 0.3 * l.tension[c] if not rigid else 1.0) + cs.mold[c] * (0.001 if rigid else 0.0009)
			if th > 0.0:   # modelleren drukt ook de polstering in; lagen gaan nooit door elkaar
				r = maxf(r, rin + (0.0009 if rigid else 0.0004))
			var a: float = ang * j
			if cut_col >= 0:
				var dd: float = angle_difference(ang * cut_col, a)
				a += signf(dd) * cs.split_gap_mm * 0.0005 / maxf(r, 0.01) * (1.0 - absf(dd) / PI); r += cs.split_gap_mm * 0.001 / TAU * 0.8
			m.outer[c] = rin if th <= 0.0 else r
			var v: Vector3 = base + p.dir(a) * (r if th > 0.0 else rin + 0.0002)
			var col: Color = Color(minf(th / 8.0, 1.0), l.tension[c], wet, cs.finger_dents[c] if rigid else 0.0)
			var k: int = i * w + j
			m.verts[k] = v; m.colors[k] = col; m.uvs[k] = Vector2(j * ang * 0.032, p.row_t(i))
			if j == 0:
				m.verts[k + na] = v; m.colors[k + na] = col; m.uvs[k + na] = Vector2(TAU * 0.032, p.row_t(i))
	# normalen uit centrale differenties
	for i: int in range(maxi(0, i0 - 1), mini(p.nt - 1, i1 + 1) + 1):
		for jj: int in range(j0 - 1, j1 + 2):
			var j: int = posmod(jj, na); var k: int = i * w + j
			var da: Vector3 = m.verts[i * w + (j + 1) % na] - m.verts[i * w + posmod(j - 1, na)]
			var dt: Vector3 = m.verts[mini(i + 1, p.nt - 1) * w + j] - m.verts[maxi(i - 1, 0) * w + j]
			var n: Vector3 = da.cross(dt)
			n = n.normalized() if n.length_squared() > 1e-14 else p.dir(ang * j)
			if n.dot(p.dir(ang * j)) < 0.0:
				n = -n
			m.normals[k] = n
			if j == 0:
				m.normals[k + na] = n

static func commit(p: LimbProfile, m: LayerMesh) -> void:
	var a: Array = []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = m.verts; a[Mesh.ARRAY_NORMAL] = m.normals; a[Mesh.ARRAY_TEX_UV] = m.uvs; a[Mesh.ARRAY_COLOR] = m.colors; a[Mesh.ARRAY_INDEX] = _indices(p.nt, p.na)
	m.mesh.clear_surfaces(); m.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)

static func main_cut_column(p: LimbProfile, cs: CastState) -> int:
	var best: int = -1; var n: int = 0
	for j: int in p.na:
		var k: int = 0
		for i: int in p.nt:
			k += cs.cut[i * p.na + j]
		if k > n:
			n = k; best = j
	return best

## Verband onder spanning overbrugt holtes: per doorsnede de convexe omhulling van de huid, in de lengte gladgestreken.
static func span_radius(p: LimbProfile, skin: PackedFloat32Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = skin.duplicate(); var na: int = p.na
	for i: int in p.nt:
		var pts: PackedVector2Array = PackedVector2Array()
		for j: int in na:
			pts.append(Vector2.from_angle(TAU * j / na) * skin[i * na + j])
		var hull: PackedVector2Array = Geometry2D.convex_hull(pts)
		for j: int in na:
			var d: Vector2 = Vector2.from_angle(TAU * j / na)
			for k: int in hull.size() - 1:
				var h: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, d * 0.2, hull[k], hull[k + 1])
				if h != null:
					out[i * na + j] = lerpf(skin[i * na + j], (h as Vector2).length(), 0.92); break
	for pass_i: int in 4:
		var src: PackedFloat32Array = out.duplicate()
		for i: int in range(1, p.nt - 1):
			for j: int in na:
				out[i * na + j] = maxf(skin[i * na + j], 0.25 * src[(i - 1) * na + j] + 0.5 * src[i * na + j] + 0.25 * src[(i + 1) * na + j])
	return out

static func skin_radius(p: LimbProfile, edema: float) -> PackedFloat32Array:
	var r: PackedFloat32Array = p.radius.duplicate()
	for i: int in p.nt:
		for j: int in p.na:
			r[i * p.na + j] += p.swell[i] * edema + 0.0006
	return r
