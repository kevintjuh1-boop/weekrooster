class_name CastMeshGenerator
extends RefCounted
## Bouwt per laag een ArrayMesh uit de diktekaart. Alleen gewijzigde rijen/kolommen worden herrekend.

class LayerMesh extends RefCounted:
	var mesh: ArrayMesh = ArrayMesh.new()
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()   ## x = rek in de lengte (hiel: slagen waaieren uit)
	var colors: PackedColorArray = PackedColorArray()
	var outer: PackedFloat32Array = PackedFloat32Array()   ## buitenstraal (m) van deze laag

static var _cache: Dictionary = {}

## Links en rechts zijn elkaars spiegelbeeld: de draairichting van de driehoeken moet dan om, anders telt de röntgenfoto het gips negatief.
static func _indices(nt: int, na: int, flip: bool) -> PackedInt32Array:
	var key: Vector3i = Vector3i(nt, na, int(flip))
	if _cache.has(key):
		return _cache[key]
	var _index: PackedInt32Array = PackedInt32Array()
	var w: int = na + 1
	for i: int in nt - 1:
		for j: int in na:
			var a: int = i * w + j
			_index.append_array(PackedInt32Array([a, a + 1, a + w, a + 1, a + w + 1, a + w]) if flip else PackedInt32Array([a, a + w, a + 1, a + 1, a + w, a + w + 1]))
	_cache[key] = _index; return _index

static func create(p: LimbProfile) -> LayerMesh:
	var m: LayerMesh = LayerMesh.new()
	var n: int = p.nt * (p.na + 1)
	m.verts.resize(n); m.normals.resize(n); m.uvs.resize(n); m.uv2.resize(n); m.uv2.fill(Vector2.ONE); m.colors.resize(n); m.outer.resize(p.nt * p.na)
	for i: int in p.nt:   # rijen die nog niet berekend zijn liggen alvast op de huid; anders steekt er even een punt uit
		var base: Vector3 = p.row_base(i)
		for j: int in p.na + 1: m.verts[i * (p.na + 1) + j] = base + p.row_dir(i, TAU * j / p.na) * p.radius[i * p.na + j % p.na]
	return m

## inner = buitenstraal van de laag eronder (of de huid). cs = lagensysteem, li = laagindex.
static func update(p: LimbProfile, cs: CastState, li: int, inner: PackedFloat32Array, m: LayerMesh, i0: int, i1: int, j0: int = 0, j1: int = -1, span: PackedFloat32Array = PackedFloat32Array(), smoothed: bool = false, raw_in: PackedFloat32Array = PackedFloat32Array()) -> void:
	var l: CastState.Layer = cs.layers[li]
	var d: MaterialDefinition = GameDatabase.material(l.material)
	var rigid: bool = d.stiffness > 0.0
	var na: int = p.na; var w: int = na + 1
	if j1 < 0:
		j0 = 0; j1 = na - 1
	i0 = clampi(i0, 0, p.nt - 1); i1 = clampi(i1, 0, p.nt - 1)
	var cut_col: int = -1
	if (rigid or l.fold) and cs.split_gap_mm > 0.0:
		cut_col = main_cut_column(p, cs)
	var src_in: PackedFloat32Array = raw_in if not raw_in.is_empty() else inner
	if l.fold and not smoothed: inner = _smooth_inner(p, inner)
	var ang: float = TAU / na
	var wet: float = 1.0 if d.cure_minutes > 0.0 else 0.0   # hoe nat het nu is, regelt de shader (uniform wetness)
	for i: int in range(i0, i1 + 1):
		var base: Vector3 = p.row_base(i)
		for jj: int in range(j0, j1 + 1):
			var j: int = posmod(jj, na); var c: int = i * na + j
			var th: float = l.thickness[c]
			var raw: float = th
			if th > 0.0 and l.lap_t[c] > -0.9:   # de vorm is vloeiend; de slagranden tekent de shader exact op de bandrand
				var sum: float = th; var cnt: float = 1.0
				for o: int in [-9, -6, -3, 3, 6, 9]:
					var x: float = l.thickness[clampi(i + o, 0, p.nt - 1) * na + j]
					if x > 0.0: sum += x; cnt += 1.0
				for o: int in [-3, 3]:
					var x: float = l.thickness[i * na + posmod(j + o, na)]
					if x > 0.0: sum += x; cnt += 1.0
				th = sum / cnt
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
			if l.fold and th > 0.0: r = lerpf(r, src_in[c] - 0.0011, l.tension[c])   # onder de gipsrand door
			m.outer[c] = maxf(src_in[c], r) if l.fold else rin if th <= 0.0 else r
			var v: Vector3 = base + p.row_dir(i, a) * (r if th > 0.0 else src_in[c] - 0.0016 if l.fold else rin + 0.0002)
			var col: Color = Color(minf(raw / 8.0, 1.0), l.tension[c], wet, cs.finger_dents[c] if rigid else 0.0)
			var k: int = i * w + j
			m.verts[k] = v; m.colors[k] = col; m.uvs[k] = Vector2(float(j) / na, p.row_t(i))
			if j == 0:
				m.verts[k + na] = v; m.colors[k + na] = col; m.uvs[k + na] = Vector2(1.0, p.row_t(i))
	# normalen uit centrale differenties
	for i: int in range(maxi(0, i0 - 1), mini(p.nt - 1, i1 + 1) + 1):
		for jj: int in range(j0 - 1, j1 + 2):
			var j: int = posmod(jj, na); var k: int = i * w + j
			var da: Vector3 = m.verts[i * w + (j + 1) % na] - m.verts[i * w + posmod(j - 1, na)]
			var dt: Vector3 = m.verts[mini(i + 1, p.nt - 1) * w + j] - m.verts[maxi(i - 1, 0) * w + j]
			var n: Vector3 = da.cross(dt)
			n = n.normalized() if n.length_squared() > 1e-14 else p.row_dir(i, ang * j)
			if p.leg or p.long:
				var st: Vector2 = Vector2(clampf(dt.length() / (p.row_t(mini(i + 1, p.nt - 1)) - p.row_t(maxi(i - 1, 0))), 0.3, 3.5), 1.0); m.uv2[k] = st
				if j == 0: m.uv2[k + na] = st
			if n.dot(p.row_dir(i, ang * j)) < 0.0:
				n = -n
			m.normals[k] = n
			if j == 0:
				m.normals[k + na] = n

## De kousboord rolt over de gipsrand heen: eerst verwijden, dan gladstrijken.
static func _smooth_inner(p: LimbProfile, src: PackedFloat32Array) -> PackedFloat32Array:
	var a: PackedFloat32Array = src.duplicate(); var na: int = p.na
	for k: int in 7:
		var q: PackedFloat32Array = a.duplicate()
		for i: int in p.nt:
			for j: int in na:
				var c: int = i * na + j; var u: float = q[mini(i + 1, p.nt - 1) * na + j]; var d: float = q[maxi(i - 1, 0) * na + j]; var l: float = q[i * na + posmod(j - 1, na)]; var r: float = q[i * na + (j + 1) % na]
				a[c] = maxf(q[c], maxf(maxf(u, d), maxf(l, r)) - 0.0006) if k < 2 else 0.4 * q[c] + 0.15 * (u + d + l + r)
	var rise: PackedFloat32Array = PackedFloat32Array(); rise.resize(a.size())   # knokkels en duimplooi steken plaatselijk uit: de zoom glijdt daar vloeiend overheen
	for c: int in a.size(): rise[c] = maxf(0.0, src[c] - 0.0001 - a[c])
	for k: int in 3:
		var q: PackedFloat32Array = rise.duplicate()
		for i: int in p.nt:
			for j: int in na:
				var c: int = i * na + j; rise[c] = maxf(q[c], 0.25 * (q[mini(i + 1, p.nt - 1) * na + j] + q[maxi(i - 1, 0) * na + j] + q[i * na + posmod(j - 1, na)] + q[i * na + (j + 1) % na]))
	for c: int in a.size(): a[c] += rise[c]
	return a

static func commit(p: LimbProfile, m: LayerMesh) -> void:
	var a: Array = []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = m.verts; a[Mesh.ARRAY_NORMAL] = m.normals; a[Mesh.ARRAY_TEX_UV] = m.uvs; a[Mesh.ARRAY_TEX_UV2] = m.uv2; a[Mesh.ARRAY_COLOR] = m.colors; a[Mesh.ARRAY_INDEX] = _indices(p.nt, p.na, p.dorsal.cross(p.radial).dot(p.axis) < 0.0)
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
