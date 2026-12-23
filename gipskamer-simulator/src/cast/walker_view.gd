class_name WalkerView
extends Node3D
## Walker om het onderbeen, opgebouwd als een echte: gewatteerde voering, harde achterschaal met luchtsleuven, losse scheenplaat,
## banden door kunststof beugels met een klittenlip, pompknop en een dikke zool die afrolt. Alles op de maat van het been.

const LINER: float = 0.0095
const SHELL: float = 0.0032
const NTH: int = 72
var p: LimbProfile
var cv: CastView
var _rows: int
var _ta: float
var lowest: float = 0.0              ## onderkant van de zool in rusthouding (skelethoogte)
var _tab: ShaderMaterial
var _tb: float
var _r: Array[PackedFloat32Array] = []        ## gladde buitenmaat van het been, rij x hoek

## Het model dat bij het verband hoort, of niets.
static func for_state(s: PatientState, view: CastView) -> WalkerView:
	var c: CastState = s.cast.state; var k: StringName = RomBrace.kind_of(c)
	if k != &"": return RomBraceView.build_rom(s.profile, view, k, c.rom)
	if not s.profile.leg: return null
	if c.layers.any(func(l: CastState.Layer) -> bool: return l.material == &"walker"): return build(s.profile, view)
	return build(s.profile, view, true) if c.sole else null

static func build(prof: LimbProfile, view: CastView, sole_only: bool = false) -> WalkerView:
	var w: WalkerView = WalkerView.new(); w.name = "Walker"; w.p = prof; w.cv = view; w._measure()
	var grey: ShaderMaterial = _mat(0, Color(0.235, 0.25, 0.27)); var web: ShaderMaterial = _mat(2, Color(0.032, 0.034, 0.038)); var ring: ShaderMaterial = _mat(4, Color(0.05, 0.052, 0.058))
	var ankle: float = prof.bend_t + prof.bend_r * prof.bend_a; var top: float = prof.t_base + 0.022; var toe: float = prof.t_mcp - 0.002
	w._sole(0.0 if sole_only else LINER, sole_only)
	if sole_only:
		w._cross_straps(ankle)
		return w._finish()
	w._liner(top, toe); var calf: float = prof.bend_t - top
	w._shell(top + 0.022, toe - 0.006, ankle, grey); w._plate(top + 0.030, prof.bend_t - 0.030, grey)
	var s: float = 1.0
	for t: float in [top + 0.022 + calf * 0.13, top + 0.022 + calf * 0.41, top + 0.022 + calf * 0.69]: w._strap(t, 1.52, LINER + SHELL + 0.0040, web, ring, s); s = -s
	for e: Vector2 in [Vector2(prof.bend_t + prof.bend_r * prof.bend_a * 0.55, 1.50), Vector2(prof.t_mcp - 0.030, 1.80)]: w._strap(e.x, e.y, LINER + SHELL + 0.0014, web, ring, s); s = -s
	w._pump(top + 0.022 + calf * 0.55, ring); return w._finish()

static func _mat(kind: int, c: Color) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new(); m.shader = load("res://src/cast/walker.gdshader"); m.set_shader_parameter("kind", kind); m.set_shader_parameter("col", c)
	if kind == 1: m.set_shader_parameter("weave", load("res://assets/textures/stof/fleece.png"))
	return m

## Gladde vorm: harde delen volgen niet elke bult van het been.
func _measure() -> void:
	_ta = p.t0 if p.long and _whole else p.t_base; _tb = p.t1; _rows = int((_tb - _ta) / 0.006) + 1
	for i: int in _rows:
		var a: PackedFloat32Array = PackedFloat32Array(); a.resize(NTH); var t: float = lerpf(_ta, _tb, float(i) / (_rows - 1))
		for j: int in NTH: a[j] = cv.outer_radius(t, TAU * j / NTH)
		_r.append(a)
	for it: int in 10:
		var n: Array[PackedFloat32Array] = []
		for i: int in _rows:
			var a: PackedFloat32Array = _r[i].duplicate(); var u: PackedFloat32Array = _r[maxi(i - 1, 0)]; var d: PackedFloat32Array = _r[mini(i + 1, _rows - 1)]; var m: PackedFloat32Array = _r[i]
			for j: int in NTH: a[j] = m[j] * 0.4 + (u[j] + d[j]) * 0.2 + (m[(j + 1) % NTH] + m[(j + NTH - 1) % NTH]) * 0.1
			n.append(a)
		_r = n

func _rad(t: float, th: float) -> float:
	var fi: float = clampf((t - _ta) / (_tb - _ta) * (_rows - 1), 0.0, _rows - 1.001); var i: int = int(fi); var fj: float = fposmod(th, TAU) / TAU * NTH; var j: int = int(fj) % NTH; var k: int = (j + 1) % NTH; var v: float = fj - floorf(fj)
	return maxf(lerpf(lerpf(_r[i][j], _r[i][k], v), lerpf(_r[i + 1][j], _r[i + 1][k], v), fi - i), cv.outer_radius(t, th) - 0.003)

func _at(t: float, th: float, off: float) -> Vector3: return p.axis_point(t) + p.dir(th, t) * (_rad(t, th) + off)

## Raster van punten met UV in meters en schaduw per punt; elke rij even lang.
func _grid(v: Array[PackedVector3Array], uv: Array[PackedVector2Array], ao: Array[PackedFloat32Array], m: Material, wrap: bool = false) -> void:
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); var n: int = v[0].size()
	for i: int in v.size():
		for j: int in n: var a: float = ao[i][j]; st.set_color(Color(a, a, a)); st.set_uv(uv[i][j]); st.add_vertex(v[i][j])
	for i: int in v.size() - 1:
		for j: int in (n if wrap else n - 1):
			var a: int = i * n + j; var b: int = i * n + (j + 1) % n
			for q: int in [a, b, a + n, b, b + n, a + n]: st.add_index(q)
	st.generate_normals(); _put(st.commit(), m)

## Alle delen van hetzelfde materiaal worden samen een mesh: weinig tekenopdrachten.
var _parts: Dictionary = {}
var _whole: bool = false              ## ook het stuk boven elleboog of knie meten
var _w: float = 0.0                   ## 1 = draait mee met het bewegende deel van een scharnierbrace; -1 = buigt vloeiend mee
var sole_half: float = 0.0

func _weight(_q: Vector3) -> float: return 0.0

func _put(m: Mesh, mat: Material, x: Transform3D = Transform3D.IDENTITY) -> void:
	if not _parts.has(mat): _parts[mat] = []
	(_parts[mat] as Array).append([m, x, _w])

func _finish() -> WalkerView:
	for mat: Material in _parts:
		var v: PackedVector3Array = PackedVector3Array(); var no: PackedVector3Array = PackedVector3Array(); var uv: PackedVector2Array = PackedVector2Array(); var co: PackedColorArray = PackedColorArray(); var u2: PackedVector2Array = PackedVector2Array(); var ix: PackedInt32Array = PackedInt32Array()
		for e: Array in _parts[mat]:
			var a: Array = (e[0] as Mesh).surface_get_arrays(0); var x: Transform3D = e[1]; var o: int = v.size(); var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			v.append_array(x * vs)
			for q: Vector3 in vs: u2.append(Vector2(_weight(x * q) if float(e[2]) < 0.0 else float(e[2]), 0.0))
			for q: Vector3 in (a[Mesh.ARRAY_NORMAL] as PackedVector3Array): no.append((x.basis * q).normalized())
			uv.append_array(a[Mesh.ARRAY_TEX_UV] as PackedVector2Array)
			if a[Mesh.ARRAY_COLOR] != null: co.append_array(a[Mesh.ARRAY_COLOR] as PackedColorArray)
			else:
				for q: int in vs.size(): co.append(Color.WHITE)
			for q: int in (a[Mesh.ARRAY_INDEX] as PackedInt32Array): ix.append(o + q)
		var ar: Array = []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = no; ar[Mesh.ARRAY_TEX_UV] = uv; ar[Mesh.ARRAY_TEX_UV2] = u2; ar[Mesh.ARRAY_COLOR] = co; ar[Mesh.ARRAY_INDEX] = ix
		var st: SurfaceTool = SurfaceTool.new(); st.create_from_arrays(ar); st.generate_tangents(); var n: MeshInstance3D = MeshInstance3D.new(); n.mesh = st.commit(); n.material_override = mat; add_child(n)
	_parts.clear(); return self

## Voering: rondom, met dikke opgerolde rand boven en bij de tenen en een overslag aan de voorkant.
func _liner(a: float, b: float) -> void:
	var v: Array[PackedVector3Array] = []; var uv: Array[PackedVector2Array] = []; var ao: Array[PackedFloat32Array] = []; var keys: Array[Vector2] = []; var n: int = int((b - a) / 0.007)
	for k: int in 7: var q: float = PI * (1.0 - k / 7.0); keys.append(Vector2(a - sin(q) * 0.007, 0.0005 + (0.5 + 0.5 * cos(q)) * (LINER + 0.002)))
	for i: int in n + 1: var f: float = float(i) / n; keys.append(Vector2(lerpf(a, b, f), LINER + 0.002 * exp(-pow(f * n / 2.0, 2.0)) + 0.0015 * exp(-pow((1.0 - f) * n / 2.0, 2.0))))
	for k: int in range(1, 8): var q: float = PI * k / 7.0; keys.append(Vector2(b + sin(q) * 0.006, 0.0005 + (0.5 + 0.5 * cos(q)) * (LINER + 0.001)))
	for e: Vector2 in keys:
		var r: PackedVector3Array = PackedVector3Array(); var u: PackedVector2Array = PackedVector2Array(); var s: PackedFloat32Array = PackedFloat32Array()
		for j: int in NTH + 1:
			var th: float = TAU * j / NTH + 0.28; var lap: float = 0.0030 * (1.0 - smoothstep(0.0, 0.9, float(j) / NTH * TAU)) if e.y > 0.004 else 0.0
			r.append(_at(e.x, th, e.y + lap)); u.append(Vector2((th - PI) * 0.055, e.x)); s.append(0.55 if e.y < 0.004 else 1.0)
		v.append(r); uv.append(u); ao.append(s)
	_grid(v, uv, ao, _mat(1, Color(0.075, 0.08, 0.09)))

## Gipsschoen: twee banden kruisen over de wreef. De ene is zwart elastiek van de hielkom naar de binnenkant van de voorvoet,
## de andere loopt door een beugel aan de buitenkant en slaat terug met een rode klittenlip.
func _cross_straps(ankle: float) -> void:
	var hi: float = p.bend_t + p.bend_r * p.bend_a * 0.34; var lo: float = p.t_mcp - 0.040; var web: ShaderMaterial = _mat(2, Color(0.030, 0.030, 0.034)); web.set_shader_parameter("half_w", 0.0155); var red: ShaderMaterial = _mat(8, Color(0.74, 0.035, 0.045)); red.set_shader_parameter("half_w", 0.0170); var ring: ShaderMaterial = _mat(4, Color(0.05, 0.05, 0.055))
	var a: PackedVector3Array = _taut(Vector2(hi, 1.95), Vector2(lo - 0.004, -1.95), 0.0016); var b: PackedVector3Array = _taut(Vector2(hi, -1.95), Vector2(lo, 1.62), 0.0036); var n: int = b.size() - 1
	_ribbon(a, 0.0155, 0.0018, web, 0.0); _ribbon(b, 0.0155, 0.0018, web, 0.0); var tab: PackedVector3Array = b.slice(int(n * 0.36), n + 1); tab.reverse(); _ribbon(tab, 0.0170, 0.0022, red, 0.0024, true)
	# beugel en lusje aan de zool
	var e: Vector3 = b[n]; var tg: Vector3 = (b[n] - b[n - 2]).normalized(); var q: Vector3 = p.to_limb(e); var no: Vector3 = p.dir(q.y, q.x); no = (no - tg * no.dot(tg)).normalized(); var sd: Vector3 = tg.cross(no); var c0: Vector3 = e + no * 0.003
	for x: Array in [[Vector3(-0.005, 0, 0), Vector3(0.0042, 0.0042, 0.042)], [Vector3(0.010, 0, 0), Vector3(0.0042, 0.0042, 0.042)], [Vector3(0.0025, 0, 0.0195), Vector3(0.019, 0.0042, 0.0040)], [Vector3(0.0025, 0, -0.0195), Vector3(0.019, 0.0042, 0.0040)]]:
		var bx: BoxMesh = BoxMesh.new(); bx.size = x[1]; var d: Vector3 = x[0]; _put(bx, ring, Transform3D(Basis(tg, no, sd), c0 + tg * d.x + no * d.y + sd * d.z))
	var loop: PackedVector3Array = PackedVector3Array(); var down: Vector3 = (-p.dorsal_at(p.t1)).lerp(tg, 0.25).normalized()
	for k: int in 7: loop.append(e + tg * 0.008 + down * 0.036 * k / 6.0 + no * 0.001)
	_ribbon(loop, 0.0110, 0.0018, web, 0.0)

## Kortste weg over het gips tussen twee plekken (lengte, hoek), zoals een aangetrokken band.
func _taut(from: Vector2, to: Vector2, off: float) -> PackedVector3Array:
	var n: int = 48; var r: PackedVector3Array = PackedVector3Array()
	for k: int in n + 1: var x: Vector2 = from.lerp(to, float(k) / n); r.append(_at(x.x, x.y, off))
	for it: int in 160:
		var q: PackedVector3Array = r.duplicate()
		for k: int in range(1, n):
			var m: Vector3 = (r[k - 1] + r[k + 1]) * 0.5; var l: Vector3 = p.to_limb(m); var need: float = maxf(_rad(l.x, l.y), cv.outer_radius(l.x, l.y)) + off; q[k] = m if l.z >= need else p.axis_point(l.x) + p.dir(l.y, l.x) * need
		r = q
	return r

## Tilt een punt tot buiten het gips; ook de randen van een band mogen er niet in snijden.
func _outside(q: Vector3, gap: float) -> Vector3:
	var l: Vector3 = p.to_limb(q)
	if l.x < p.t0 or l.x > p.t1: return q
	var need: float = 0.0
	for e: Vector2 in [Vector2.ZERO, Vector2(0.005, 0), Vector2(-0.005, 0), Vector2(0, 0.08), Vector2(0, -0.08)]: need = maxf(need, cv.outer_radius(clampf(l.x + e.x, p.t0, p.t1), l.y + e.y))
	return q if l.z >= need + gap else p.axis_point(l.x) + p.dir(l.y, l.x) * (need + gap)

func _ribbon(line: PackedVector3Array, half: float, thick: float, mat: Material, lift: float, tip: bool = false) -> void:
	var v: Array[PackedVector3Array] = []; var uv: Array[PackedVector2Array] = []; var ao: Array[PackedFloat32Array] = []; var len: float = 0.0; var total: float = 0.0; var n: int = line.size()
	for k: int in range(1, n): total += line[k].distance_to(line[k - 1])
	var ns: PackedVector3Array = PackedVector3Array()
	for k: int in n: var l: Vector3 = p.to_limb(line[k]); ns.append(p.dir(l.y, l.x))
	for it: int in 6:
		var m: PackedVector3Array = ns.duplicate()
		for k: int in range(1, n - 1): m[k] = (ns[k - 1] + ns[k] * 2.0 + ns[k + 1]).normalized()
		ns = m
	for k: int in n:
		var tg: Vector3 = (line[mini(k + 1, n - 1)] - line[maxi(k - 1, 0)]).normalized(); var no: Vector3 = (ns[k] - tg * ns[k].dot(tg)).normalized(); var sd: Vector3 = tg.cross(no)
		if k > 0: len += line[k].distance_to(line[k - 1])
		var left: float = (total - len) / half; var hw: float = half * (sqrt(maxf(0.02, 1.0 - pow(1.0 - left, 2.0))) if tip and left < 1.0 else 1.0); var r: PackedVector3Array = PackedVector3Array(); var u: PackedVector2Array = PackedVector2Array(); var c: PackedFloat32Array = PackedFloat32Array()
		for e: Array in [[-1.0, 0.0], [-1.0, 0.75], [-0.88, 1.0], [0.0, 1.05], [0.88, 1.0], [1.0, 0.75], [1.0, 0.0]]: r.append(_outside(line[k] + sd * float(e[0]) * hw, 0.0012) + no * (lift + float(e[1]) * thick)); u.append(Vector2(float(e[0]) * hw, len)); c.append(0.45 if float(e[1]) < 0.1 else 1.0)
		v.append(r); uv.append(u); ao.append(c)
	_grid(v, uv, ao, mat)

## Harde plaat met dikte en afgeronde rand. edge(t) geeft per lengte de halve openingshoek; from_front = plaat rond de voorkant.
func _panel(a: float, b: float, edge: Callable, base: float, m: Material, front: bool, round_r: float) -> void:
	var v: Array[PackedVector3Array] = []; var uv: Array[PackedVector2Array] = []; var ao: Array[PackedFloat32Array] = []; var n: int = int((b - a) / 0.005); var c: int = 44
	for i: int in range(-1, n + 2):
		var t: float = lerpf(a, b, clampf(float(i) / n, 0.0, 1.0)); var lip: float = 0.5 if i < 0 or i > n else 0.0; var r: PackedVector3Array = PackedVector3Array(); var u: PackedVector2Array = PackedVector2Array(); var s: PackedFloat32Array = PackedFloat32Array()
		var h: float = edge.call(t); var cut: float = 0.0; var d: float = minf(t - a, b - t)
		if d < round_r: cut = (round_r - sqrt(maxf(0.0, round_r * round_r - pow(round_r - d, 2.0)))) / 0.055   # ronde hoeken
		h = h - cut if front else h + cut
		for k: int in 2 * c + 3:
			var x: float; var off: float
			if k <= c: x = float(k) / c * 2.0 - 1.0; off = SHELL
			elif k == c + 1: x = 1.0; off = SHELL * 0.5
			elif k <= 2 * c + 1: x = 1.0 - float(k - c - 1) / c * 2.0; off = 0.0
			else: x = -1.0; off = SHELL
			var th: float = x * h if front else PI + x * (PI - h); off = lerpf(off, SHELL * 0.5, lip * 2.0)
			var rib: float = 0.0014 * exp(-pow((absf(x) - 0.93) / 0.035, 2.0)) if off >= SHELL else 0.0
			r.append(_at(t, th, base + off + rib)); u.append(Vector2((th if front else th - PI) * 0.058, t)); s.append(1.0 if off >= SHELL else 0.6)
		v.append(r); uv.append(u); ao.append(s)
	_grid(v, uv, ao, m)

func _shell(a: float, b: float, ankle: float, m: ShaderMaterial) -> void:
	var sm: ShaderMaterial = m.duplicate(); sm.set_shader_parameter("vent", Vector2(a + 0.035, p.bend_t - 0.045)); sm.set_shader_parameter("vent_u", 0.036)
	var edge: Callable = func(t: float) -> float: return lerpf(lerpf(0.98, 1.22, smoothstep(a, p.bend_t - 0.02, t)), lerpf(1.58, 2.02, smoothstep(ankle, b, t)), smoothstep(p.bend_t - 0.02, ankle + 0.012, t))
	_panel(a, b, edge, LINER, sm, false, 0.022)

func _plate(a: float, b: float, m: ShaderMaterial) -> void:
	var pm: ShaderMaterial = m.duplicate(); pm.set_shader_parameter("vent", Vector2(a + 0.02, b - 0.02)); pm.set_shader_parameter("vent_u", 0.0); pm.set_shader_parameter("col", Color(0.20, 0.215, 0.235))
	_panel(a, b, func(t: float) -> float: return lerpf(0.80, 0.70, smoothstep(a, b, t)), LINER + 0.0028, pm, true, 0.030)

## Strakke band over de voorkant: vast aan de ene kant, door een beugel aan de andere en teruggeslagen met een klittenlip.
func _strap(t: float, reach: float, off: float, web: ShaderMaterial, ring: Material, s: float) -> void:
	var w: float = 0.021; var n: int = 64; var q: Array[Vector2] = []
	for j: int in n + 1: var th: float = lerpf(-reach, reach, float(j) / n); q.append(Vector2(cos(th), sin(th)) * (maxf(_rad(t - w * 0.7, th), _rad(t + w * 0.7, th)) + off))
	for it: int in 220:   # strak: nooit hol tussen twee hoge punten
		for j: int in range(1, n):
			var m: Vector2 = (q[j - 1] + q[j + 1]) * 0.5
			if m.length() > q[j].length(): q[j] = m
	var o: Vector3 = p.axis_point(t); var up: Vector3 = p.dorsal_at(t); var rt: Vector3 = p.radial_at(t); var ax: Vector3 = p.axis_at(t)
	var band: Callable = func(from: int, to: int, lift: float, half: float, mat: Material, thick: float) -> void:
		var v: Array[PackedVector3Array] = []; var uv: Array[PackedVector2Array] = []; var ao: Array[PackedFloat32Array] = []; var len: float = 0.0; var dn: int = 1 if to > from else -1; var count: int = absi(to - from)
		for k: int in count + 1:
			var i: int = from + dn * k; var c2: Vector2 = q[i]; var tg: Vector2 = (q[mini(i + 1, n)] - q[maxi(i - 1, 0)]).normalized(); var no: Vector2 = Vector2(tg.y, -tg.x); no = no if no.dot(c2) > 0.0 else -no
			if k > 0: len += q[i].distance_to(q[i - dn])
			var end: float = smoothstep(0.0, 1.5, k) * smoothstep(0.0, 1.5, count - k); var hw: float = half * lerpf(0.80, 1.0, end); var r: PackedVector3Array = PackedVector3Array(); var u: PackedVector2Array = PackedVector2Array(); var c: PackedFloat32Array = PackedFloat32Array()
			for e: Array in [[-1.0, 0.0], [-1.0, 0.7], [-0.9, 1.0], [-0.45, 1.05], [0.0, 1.05], [0.45, 1.05], [0.9, 1.0], [1.0, 0.7], [1.0, 0.0]]:
				var z: Vector2 = c2 + no * (lift + float(e[1]) * thick); r.append(o + up * z.x + rt * z.y + ax * float(e[0]) * hw); u.append(Vector2(float(e[0]) * half, len)); c.append(0.45 if float(e[1]) < 0.1 else 1.0)
			v.append(r); uv.append(u); ao.append(c)
		_grid(v, uv, ao, mat)
	var a0: int = 0 if s > 0.0 else n; var a1: int = n - a0; var dn: int = 1 if s > 0.0 else -1; web.set_shader_parameter("half_w", w)
	band.call(a0, a1, 0.0, w, web, 0.0020); band.call(a1 - dn, a1 - dn * 30, 0.0022, w * 0.97, web, 0.0020)
	if _tab == null: _tab = _mat(5, Color(0.17, 0.18, 0.195)); _tab.set_shader_parameter("half_w", w * 0.92)
	band.call(a1 - dn * 27, a1 - dn * 38, 0.0044, w * 0.92, _tab, 0.0016)
	# beugel waar de band doorheen loopt
	var e0: Vector2 = q[a1 - dn]; var tg: Vector2 = (q[a1] - q[a1 - dn * 2]).normalized(); var no: Vector2 = e0.normalized(); no = (no - tg * no.dot(tg)).normalized(); var T: Vector3 = up * tg.x + rt * tg.y; var N: Vector3 = up * no.x + rt * no.y; var c0: Vector3 = o + up * e0.x + rt * e0.y + N * 0.0022
	for x: Array in [[Vector3(0.0065, 0, 0), Vector3(0.0045, 0.0052, 0.055)], [Vector3(-0.0075, -0.001, 0), Vector3(0.0045, 0.0045, 0.055)], [Vector3(0, 0, 0.0255), Vector3(0.018, 0.0050, 0.0045)], [Vector3(0, 0, -0.0255), Vector3(0.018, 0.0050, 0.0045)]]:
		var bx: BoxMesh = BoxMesh.new(); bx.size = x[1]; var d: Vector3 = x[0]; _put(bx, ring, Transform3D(Basis(T, N, T.cross(N)), c0 + T * d.x + N * d.y + ax * d.z))
	var riv: CylinderMesh = CylinderMesh.new(); riv.top_radius = 0.0048; riv.bottom_radius = 0.0060; riv.height = 0.0024; riv.radial_segments = 20; var s0: Vector2 = q[a0 + dn * 2]; var sn: Vector2 = s0.normalized(); var Ns: Vector3 = up * sn.x + rt * sn.y
	_put(riv, ring, Transform3D(Basis(ax, Ns, ax.cross(Ns)), o + up * s0.x + rt * s0.y + Ns * 0.0028))

## Pompknop voor de luchtkussens, aan de buitenkant.
func _pump(t: float, m: Material) -> void:
	var th: float = 1.80; var d: Vector3 = p.dir(th, t); var ax: Vector3 = p.axis_at(t); var c: Vector3 = _at(t, th, LINER + SHELL); var b: Basis = Basis(ax, d, ax.cross(d))
	for e: Array in [[0.0165, 0.0180, 0.005, 0.002, m], [0.0110, 0.0130, 0.006, 0.0062, _mat(4, Color(0.42, 0.44, 0.46))]]:
		var q: CylinderMesh = CylinderMesh.new(); q.top_radius = e[0]; q.bottom_radius = e[1]; q.height = e[2]; q.radial_segments = 32; _put(q, e[4], Transform3D(b, c + d * float(e[3])))

## Zool: voetvorm met smalle hiel en brede voorvoet, grijze tussenzool en zwarte loopzool met profiel die voor en achter oploopt.
func _sole(pad: float, light: bool) -> void:
	var fd: Vector3 = p.axis_at(p.t1); var up: Vector3 = p.dorsal_at(p.t1); var rt: Vector3 = p.radial; var low: float = INF; var back: float = INF; var half: float = 0.0; var o: Vector3 = p.axis_point(p.t1); var mid: float = 0.0
	for i: int in p.nt:
		if p.row_t(i) < p.bend_t: continue
		for j: int in range(0, p.na, 2):
			var q: Vector3 = p.row_base(i) + p.row_dir(i, TAU * j / p.na) * (cv.outer_radius(p.row_t(i), TAU * j / p.na) + pad) - o; low = minf(low, q.dot(up)); back = minf(back, q.dot(fd))
			if p.row_t(i) > p.bend_t + p.bend_r * p.bend_a: half = maxf(half, absf(q.dot(rt) - p.center[i].y)); mid = p.center[i].y
	half += 0.004; sole_half = half; back -= 0.008; var front: float = 0.076 if not light else 0.070; var c: Vector3 = o + rt * (mid - p.center[p.nt - 1].y); var n: int = 96; var L: float = front - back; var thick: float = 0.030 if not light else 0.027; lowest = (c + up * (low - thick)).y
	var wide: Callable = func(x: float) -> float: return lerpf(0.80, 1.0, smoothstep(0.18, 0.62, x)) - 0.05 * exp(-pow((x - 0.36) / 0.14, 2.0))
	var line: Array[Vector2] = []
	for i: int in n:   # omtrek: x = van hiel naar tenen, y = breedte
		var a: float = TAU * i / n; var x: float = 0.5 + 0.5 * signf(cos(a)) * pow(absf(cos(a)), 0.80); line.append(Vector2(back + x * L, signf(sin(a)) * pow(absf(sin(a)), 0.62) * half * float(wide.call(x))))
	var bottom: Callable = func(x: float) -> float: var f: float = (x - back) / L; return low - thick + 0.024 * pow(smoothstep(0.56, 1.05, f), 1.5) + 0.012 * pow(smoothstep(0.24, -0.05, f), 1.5)
	var ring: Callable = func(grow: float, hgt: Callable) -> PackedVector3Array:
		var r: PackedVector3Array = PackedVector3Array()
		for z: Vector2 in line: var m: float = back + L * 0.5; var g: Vector2 = Vector2(z.x - m, z.y); var k: Vector2 = g + Vector2(g.x / (L * 0.5), g.y / half).normalized() * grow; var hh: float = hgt.call(z.x); var lean: float = 1.0 - maxf(0.0, hh - low - 0.022) * (1.5 if light else 0.0); r.append(c + fd * (m + k.x) + rt * k.y * lean + up * hh)
		return r
	var emit: Callable = func(list: Array, m: Material, flat: bool) -> void:
		var v: Array[PackedVector3Array] = []; var uv: Array[PackedVector2Array] = []; var ao: Array[PackedFloat32Array] = []; var h: float = 0.0
		for e: Array in list:
			var r: PackedVector3Array = e[0]; var u: PackedVector2Array = PackedVector2Array(); var s: PackedFloat32Array = PackedFloat32Array(); var len: float = 0.0
			for i: int in n: len += r[i].distance_to(r[i - 1]) if i > 0 else 0.0; u.append(Vector2(line[i].y, line[i].x) * float(e[2]) if flat else Vector2(h, len)); s.append(e[1])
			v.append(r); uv.append(u); ao.append(s); h += 0.008
		_grid(v, uv, ao, m, true)
	var up_edge: Callable = func(x: float) -> float: var f: float = (x - back) / L; return low + 0.007 + 0.082 * pow(smoothstep(0.56, 0.05, f), 1.2) if light else low + 0.013 + 0.010 * smoothstep(0.30, 0.0, f) + 0.006 * smoothstep(0.90, 1.0, f)
	var seam: Callable = func(x: float) -> float: return lerpf(low - 0.004, float(bottom.call(x)) + 0.010, 0.75)
	var add: Callable = func(f: Callable, d: float) -> Callable: return func(x: float) -> float: return float(f.call(x)) + d
	var plate: Callable = func(_x: float) -> float: return low - 0.0005
	emit.call([[ring.call(-0.004, plate), 0.45, 1.0], [ring.call(-0.001, add.call(up_edge, -0.002)), 0.75, 1.0], [ring.call(0.0005, up_edge), 1.0, 1.0], [ring.call(0.0032, add.call(up_edge, -0.0010)), 1.0, 1.0], [ring.call(0.0046, add.call(up_edge, -0.0040)), 1.0, 1.0], [ring.call(0.0034, func(_x: float) -> float: return low + 0.002), 1.0, 1.0], [ring.call(0.0050, add.call(seam, 0.004)), 1.0, 1.0], [ring.call(0.0044, add.call(seam, 0.0006)), 0.7, 1.0], [ring.call(0.0020, seam), 0.35, 1.0]], _mat(7, Color(0.030, 0.030, 0.033)) if light else _mat(4, Color(0.215, 0.23, 0.25)), false)
	emit.call([[ring.call(0.0020, add.call(seam, 0.0003)), 0.35, 1.0], [ring.call(0.0062, add.call(seam, -0.0012)), 1.0, 1.0], [ring.call(0.0068, add.call(bottom, 0.0045)), 1.0, 1.0], [ring.call(0.0045, add.call(bottom, 0.0012)), 1.0, 1.0], [ring.call(0.0, bottom), 1.0, 1.0]], _mat(3, Color(0.030, 0.030, 0.033)), false)
	for k: int in 2:   # voetbed en loopvlak, als waaier van kleiner wordende ringen
		var h: Callable = plate if k == 0 else bottom; var v: Array[PackedVector3Array] = []; var uv: Array[PackedVector2Array] = []; var ao: Array[PackedFloat32Array] = []; var base: PackedVector3Array = ring.call(-0.004 if k == 0 else 0.0, h)
		for q: int in 9:
			var f: float = 1.0 - q / 8.0; var r: PackedVector3Array = PackedVector3Array(); var u: PackedVector2Array = PackedVector2Array(); var s: PackedFloat32Array = PackedFloat32Array()
			for i: int in n:
				var y: float = (base[i] - c).dot(rt) * f; var x: float = (base[i] - c).dot(fd); r.append(c + fd * x + rt * y + up * float(h.call(line[i].x))); u.append(Vector2(y, x)); s.append(1.0)
			v.append(r); uv.append(u); ao.append(s)
		_grid(v, uv, ao, (_mat(7, Color(0.034, 0.034, 0.037)) if light else _mat(1, Color(0.07, 0.075, 0.085))) if k == 0 else _mat(3, Color(0.034, 0.034, 0.037)), true)
