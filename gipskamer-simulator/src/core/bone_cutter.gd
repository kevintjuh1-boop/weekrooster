class_name BoneCutter
extends RefCounted
## Breekt een gaaf botmodel in stukken langs een grillig breukvlak. Plek, richting en vorm komen uit FractureDefinition,
## dus dezelfde patient krijgt altijd dezelfde breuk en geen twee patienten precies dezelfde.
## Het breukvlak is een hoogteveld h(y,z) dwars op de botas: bij x < h zit de elleboog-/kniekant, daarboven het losse stuk.

class Piece extends RefCounted:
	var mesh: ArrayMesh
	var moves: bool = false                    ## hoort bij het losse uiteinde
	var extra: Transform3D = Transform3D.IDENTITY   ## eigen kleine verschuiving van dit stukje

class Soup extends RefCounted:                 ## losse driehoeken: 0 = bot, 1 = breukvlak
	var v: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var n: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]

const GAP: float = 0.00035                     ## ruimte in de breuklijn (m), zodat hij op de foto te zien is
static var _cache: Dictionary = {}
static var _order: PackedStringArray = PackedStringArray()

## Alle gebroken botten van deze patient: naam van het gave bot -> stukken.
static func pieces(model: StringName, meshes: Dictionary, p: LimbProfile, d: FractureDefinition) -> Dictionary:
	if d.kind != "breuk" or d.shape == "": return {}
	var key: String = "%s/%s/%s/%.3f/%.2f/%.2f/%s%s%s%s/%d/%s" % [model, d.site, d.shape, d.level, d.slope, d.slope_dir, d.both, d.tip, d.forward, d.intra_articular, d.cut_seed, d.extra]
	if _cache.has(key): return _cache[key]
	var r: Dictionary = {}; var shaft: bool = d.site == &"schacht"; var ax: Vector3 = p.fracture_axes["axis"]; var x0: float = p.fracture_center.dot(ax)
	if InjurySites.has(d.site):
		_site(r, meshes, p, d, d.site, d.shape)
		if d.extra != &"": _site(r, meshes, p, d, d.extra, "dwars")
		_keep(key, r); return r
	var main: String = ("tibia" if p.leg else "radius_gaaf" if d.both else "ulna") if shaft else "fibula_gaaf" if p.leg else "radius_gaaf"
	if meshes.has(main): r[main] = _break(meshes[main], p, d, x0, d.shape, d.cut_seed)
	if shaft and d.both:   # het tweede bot breekt een stukje hoger of lager, met een eigen vlak
		var other: String = "fibula_gaaf" if p.leg else "ulna"; var off: float = SimUtil.noise(d.cut_seed, "tweede") * (0.05 if p.leg else 0.012)
		if meshes.has(other): r[other] = _break(meshes[other], p, d, x0 + off, "schuin" if d.shape in ["spiraal", "wig"] else d.shape, d.cut_seed + 17)
	if d.tip and not shaft:
		var side: String = "tibia" if p.leg else "ulna"
		if meshes.has(side): r[side] = _tip(meshes[side], p, d)
	if d.extra != &"": _site(r, meshes, p, d, d.extra, "dwars")
	_keep(key, r); return r

static func _keep(key: String, r: Dictionary) -> void:
	_cache[key] = r; _order.append(key)
	if _order.size() > 10: _cache.erase(_order[0]); _order.remove_at(0)

## Breuk in een los botje of bij elleboog of knie. Een tweede breuk (extra) blijft op zijn plek staan.
static func _site(r: Dictionary, meshes: Dictionary, p: LimbProfile, d: FractureDefinition, site: StringName, shape: String) -> void:
	var n: String = InjurySites.ALL[site]["bot"]
	if not meshes.has(n) or r.has(n): return
	var f: InjurySites.Frame = InjurySites.frame(p, site); var t: Array[Piece] = _break(meshes[n], p, d, f.center.dot(f.axes["axis"]), shape, d.cut_seed + (0 if site == d.site else 31), f.axes)
	if site != d.site:
		for x: Piece in t: x.moves = false
	r[n] = t

static func _soup(m: Mesh) -> Soup:
	var s: Soup = Soup.new(); var a: Array = m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	s.v[0].resize(ix.size()); s.n[0].resize(ix.size())
	for i: int in ix.size(): s.v[0][i] = v[ix[i]]; s.n[0][i] = n[ix[i]]
	return s

static func _mesh(s: Soup) -> ArrayMesh:
	var m: ArrayMesh = ArrayMesh.new()
	for k: int in 2:
		if s.v[k].is_empty(): continue
		var a: Array = []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = s.v[k]; a[Mesh.ARRAY_NORMAL] = s.n[k]; m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

static func _piece(s: Soup, moves: bool, extra: Transform3D = Transform3D.IDENTITY) -> Piece:
	var p: Piece = Piece.new(); p.mesh = _mesh(s); p.moves = moves; p.extra = extra; return p

## Midden en straal van het bot rond hoogte x.
static func _middle(s: Soup, ax: Vector3, x: float) -> Vector4:
	var lo: Vector3 = Vector3.INF; var c: Vector3 = Vector3.ZERO; var k: int = 0; var w: float = 0.004
	while k < 12 and w < 0.03:
		c = Vector3.ZERO; k = 0; w *= 1.6
		for q: Vector3 in s.v[0]:
			if absf(q.dot(ax) - x) < w: c += q; k += 1
	c /= maxi(1, k); var r: float = 0.0
	for q: Vector3 in s.v[0]:
		if absf(q.dot(ax) - x) < w: var e: Vector3 = q - c; r = maxf(r, (e - ax * e.dot(ax)).length())
	lo = c + ax * (x - c.dot(ax)); return Vector4(lo.x, lo.y, lo.z, maxf(r, 0.002))

## Fijne rafels van het breukvlak (m).
static func _rough(y: float, z: float, s: int, amp: float) -> float:
	var a: float = float(s % 97) * 0.37; var b: float = float(s % 53) * 0.61
	return amp * (0.5 * sin(y * 900.0 + a) * cos(z * 760.0 + b) + 0.32 * sin((y + z) * 1900.0 + b) + 0.22 * sin((y * 0.7 - z) * 3300.0 + a))

static func _break(mesh: Mesh, p: LimbProfile, d: FractureDefinition, x0: float, shape: String, s: int, axes: Dictionary = {}) -> Array[Piece]:
	if axes.is_empty(): axes = p.fracture_axes
	var ax: Vector3 = axes["axis"]; var u: Vector3 = axes["dorsal"]; u = (u - ax * u.dot(ax)).normalized(); var w: Vector3 = ax.cross(u).normalized(); var sp: Soup = _soup(mesh)
	var m: Vector4 = _middle(sp, ax, x0); var c: Vector3 = Vector3(m.x, m.y, m.z); var r0: float = m.w; var phi: float = d.slope_dir + (0.6 if s != d.cut_seed else 0.0); var cy: float = cos(phi); var cz: float = sin(phi); var tn: float = tan(deg_to_rad(d.slope)); var amp: float = minf(0.0007, r0 * 0.09)
	var h: Callable = func(y: float, z: float) -> float: return _rough(y, z, s, amp)
	var reach: float = 0.002
	match shape:
		"schuin":
			h = func(y: float, z: float) -> float: return tn * (y * cy + z * cz) + _rough(y, z, s, amp)
			reach += tn * r0 * 1.3
		"spiraal":
			var ln: float = tn * r0 * 2.2; reach += ln * 0.55
			h = func(y: float, z: float) -> float:
				var q: float = fposmod((atan2(z, y) - phi) / TAU, 1.0); return ln * ((q / 0.82 if q < 0.82 else (1.0 - q) / 0.18) - 0.5) * minf(1.0, sqrt(y * y + z * z) / (r0 * 0.6)) + _rough(y, z, s, amp)
		"wig":
			h = func(y: float, z: float) -> float: return -tn * maxf(0.0, y * cy + z * cz + r0 * 0.15) + _rough(y, z, s, amp)
			reach += tn * r0 * 1.4
	var two: Array[Soup] = _cut(sp, c, ax, u, w, h, reach); var out: Array[Piece] = [_piece(two[0], false)]; var far: Soup = two[1]
	if shape == "wig":
		var h2: Callable = func(y: float, z: float) -> float:
			var k: float = y * cy + z * cz + r0 * 0.15; return (tn * k if k > 0.0 else -0.0009) + _rough(y, z, s, amp)
		var b: Array[Soup] = _cut(far, c, ax, u, w, h2, reach); far = b[1]; var push: Vector3 = (u * cy + w * cz) * (0.0010 + 0.0006 * SimUtil.noise(s, "wig"))
		out.append(_piece(b[0], true, Transform3D(Basis((ax.cross(push)).normalized(), 0.05), Vector3.ZERO)))
		var q0: Vector3 = c + (u * cy + w * cz) * r0; out[-1].extra.origin = q0 - out[-1].extra.basis * q0 + push
	if d.intra_articular and mesh != null and d.site == &"" and s == d.cut_seed:   # losse helft loopt door tot in het gewricht
		var rv: Vector3 = p.fracture_axes["radial"]; rv = (rv - ax * rv.dot(ax)).normalized(); var e: Vector3 = c + rv * r0 * (0.15 + 0.25 * SimUtil.noise(s, "gewricht")); var y2: Vector3 = ax; var z2: Vector3 = rv.cross(y2).normalized()
		var g: Callable = func(y: float, z: float) -> float: return _rough(y, z, s + 5, amp) + 0.10 * y
		var t: Array[Soup] = _cut(far, e, rv, y2, z2, g, 0.012); out.append(_piece(t[0], true)); out.append(_piece(t[1], true, Transform3D(Basis(), -ax * 0.0013 + rv * 0.0005)))
	else: out.append(_piece(far, true))
	return out

## Afgescheurd puntje: het uitsteeksel van de ellepijp, of de binnenenkel.
static func _tip(mesh: Mesh, p: LimbProfile, d: FractureDefinition) -> Array[Piece]:
	var ax: Vector3 = p.fracture_axes["axis"]; var u: Vector3 = p.fracture_axes["dorsal"]; u = (u - ax * u.dot(ax)).normalized(); var w: Vector3 = ax.cross(u).normalized(); var sp: Soup = _soup(mesh); var top: float = -INF; var at: Vector3 = Vector3.ZERO; var amp: float = 0.0004
	for q: Vector3 in sp.v[0]:
		if q.dot(ax) > top: top = q.dot(ax); at = q
	var len: float = (0.0125 if p.leg else 0.0045) * (1.0 + 0.25 * SimUtil.noise(d.cut_seed, "punt")); var c: Vector3 = at - ax * len
	var t: Array[Soup] = _cut(sp, c, ax, u, w, func(y: float, z: float) -> float: return _rough(y, z, d.cut_seed + 3, amp) + (0.35 * y if p.leg else 0.0), 0.02)
	return [_piece(t[0], false), _piece(t[1], true, Transform3D(Basis(), ax * 0.0011))] as Array[Piece]

## Snijdt langs x = h(y, z). Geeft [kant x < h, kant x >= h], beide gesloten met een breukvlak.
static func _cut(s: Soup, c: Vector3, ax: Vector3, u: Vector3, w: Vector3, h: Callable, reach: float) -> Array[Soup]:
	var out: Array[Soup] = [Soup.new(), Soup.new()]; var ea: PackedVector3Array = PackedVector3Array(); var eb: PackedVector3Array = PackedVector3Array()   # randen, gezien vanaf kant 0
	for k: int in 2:
		var v: PackedVector3Array = s.v[k]; var n: PackedVector3Array = s.n[k]; var g: PackedFloat32Array = PackedFloat32Array(); g.resize(v.size())
		for i: int in v.size():
			var q: Vector3 = v[i] - c; var x: float = q.dot(ax); g[i] = x if absf(x) > reach else x - float(h.call(q.dot(u), q.dot(w)))
		for i: int in range(0, v.size(), 3):
			var a: bool = g[i] >= 0.0; var b: bool = g[i + 1] >= 0.0; var e: bool = g[i + 2] >= 0.0
			if a == b and b == e:
				var o: Soup = out[1 if a else 0]
				for j: int in 3: o.v[k].append(v[i + j]); o.n[k].append(n[i + j])
				continue
			var l: int = 0 if b == e else 1 if a == e else 2; var i0: int = i + l; var i1: int = i + (l + 1) % 3; var i2: int = i + (l + 2) % 3
			var k1: float = g[i0] / (g[i0] - g[i1]); var k2: float = g[i0] / (g[i0] - g[i2]); var p1: Vector3 = v[i0].lerp(v[i1], k1); var p2: Vector3 = v[i0].lerp(v[i2], k2); var n1: Vector3 = n[i0].lerp(n[i1], k1); var n2: Vector3 = n[i0].lerp(n[i2], k2)
			var side: int = 1 if g[i0] >= 0.0 else 0; var lo: Soup = out[side]; var hi: Soup = out[1 - side]; var g1: Vector3 = ax * GAP if side == 1 else Vector3.ZERO; var g2: Vector3 = ax * GAP - g1
			lo.v[k].append_array(PackedVector3Array([v[i0], p1 + g1, p2 + g1])); lo.n[k].append_array(PackedVector3Array([n[i0], n1, n2]))
			hi.v[k].append_array(PackedVector3Array([p1 + g2, v[i1], v[i2], p1 + g2, v[i2], p2 + g2])); hi.n[k].append_array(PackedVector3Array([n1, n[i1], n[i2], n1, n[i2], n2]))
			if side == 0: ea.append(p2); eb.append(p1)
			else: ea.append(p1); eb.append(p2)
	if ea.is_empty(): return out
	# breukvlak: ringen van de rand naar het midden, die het hoogteveld volgen
	var m: Vector3 = Vector3.ZERO
	for q: Vector3 in ea: m += q
	m = m / ea.size() - c; var my: float = m.dot(u); var mz: float = m.dot(w); var rings: int = 4
	var pt: Callable = func(q: Vector3, k: float) -> Vector3:
		if k >= 1.0: return q
		var y: float = lerpf(my, (q - c).dot(u), k); var z: float = lerpf(mz, (q - c).dot(w), k); return c + ax * float(h.call(y, z)) + u * y + w * z
	for i: int in ea.size():
		var a0: Vector3 = ea[i]; var b0: Vector3 = eb[i]
		for r: int in range(rings - 1, -1, -1):
			var kk: float = float(r) / rings; var a1: Vector3 = pt.call(ea[i], kk); var b1: Vector3 = pt.call(eb[i], kk)
			_face(out, a0, b0, b1, ax)
			if r > 0: _face(out, a0, b1, a1, ax)
			a0 = a1; b0 = b1
	return out

static func _face(out: Array[Soup], a: Vector3, b: Vector3, c: Vector3, ax: Vector3) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized(); var g: Vector3 = ax * GAP
	out[0].v[1].append_array(PackedVector3Array([a, b, c])); out[1].v[1].append_array(PackedVector3Array([b + g, a + g, c + g]))
	for i: int in 3: out[0].n[1].append(n); out[1].n[1].append(-n)

## Inhoud van een gesloten vorm (m3); voor de tests.
static func volume(m: Mesh) -> float:
	var f: PackedVector3Array = m.get_faces(); var v: float = 0.0; var o: Vector3 = f[0]
	for i: int in range(0, f.size(), 3): v += (f[i] - o).dot((f[i + 1] - o).cross(f[i + 2] - o))
	return absf(v) / 6.0
