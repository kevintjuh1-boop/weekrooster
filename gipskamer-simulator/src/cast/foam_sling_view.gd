class_name FoamSlingView
extends SlingView
## Donkerblauwe gewatteerde band: van de pols over de andere schouder, schuin over de rug en langs de flank naar de elleboog. De speler legt beide uiteinden zelf om de arm;
## het uiteinde slaat rond en plakt op zichzelf terug. Punt 0 = elleboog, punt 1 = pols.

const WIDTH: float = 0.058
const THICK: float = 0.0050
const N: int = 72
const CROSS: int = 9
var hull: BodyHull
var path: PackedVector3Array = PackedVector3Array()
var wrap: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _nape: Vector3
var _arm_hull: Quaternion      ## stand van de bovenarm waarbij de botsvorm is gemaakt
var _arm_last: Quaternion
static var _mat: ShaderMaterial

static func foam_material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new(); _mat.shader = load("res://src/cast/foam_band.gdshader") as Shader; _mat.set_shader_parameter("weave", load("res://assets/textures/stof/fleece.png"))
	return _mat

func attach(a: PatientActor, id: StringName, tied: bool = true) -> void:
	actor = a; aid = id; a.skeleton.add_child(self); material_override = foam_material(); gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC; a.arm_out = 0.50; a.set_arm(a.arm_pose, a._arm_t >= 1.0); hull = BodyHull.build(a, true, "", _lean()); _arm_hull = _arm_q(); _arm_last = _arm_hull; _measure_arm()
	for i: int in 2:
		attached[i] = tied; wrap[i] = 1.0 if tied else 0.0; corner[i] = target_point(i) if tied else free_point(i)
	_reset_path()
	for k: int in 40: _relax()
	_rebuild()

func _t(i: int) -> float:
	var p: LimbProfile = actor.state.profile; return p.t_base + 0.052 if i == 0 else p.t_wrist - 0.012

func target_point(i: int) -> Vector3:
	var p: LimbProfile = actor.state.profile; return actor.limb_xf() * p.axis_point(_t(i))

func free_point(i: int) -> Vector3:
	var s: float = _side(); return _surface(actor.pose.pos("neck01") + _lean() * (Vector3(s * 0.02, -0.44, 0.16) if i == 0 else Vector3(-s * 0.095, -0.24, 0.14)), 0.012)

## Waar de band langs de flank naar achteren verdwijnt, tussen arm en romp.
func _flank() -> Vector3:
	var n: Vector3 = actor.pose.pos("neck01"); var e: Vector3 = actor.limb_xf() * actor.state.profile.joint_point(); var b: Basis = _lean(); return _surface(n + b * Vector3(_side() * 0.15, clampf((b.inverse() * (e - n)).y + 0.02, -0.46, -0.20), -0.035), 0.004)

func _toward(i: int) -> Vector3: return _flank() if i == 0 else neck_point(1) + _lean() * Vector3(0, 0, 0.09)

const AT: Array[float] = [0.0, 0.17, 0.40, 0.60, 0.70, 1.0]    ## plaats van de vaste punten langs de band

func _keys() -> Array[Vector3]:
	var n: Vector3 = actor.pose.pos("neck01"); var s: float = _side(); return [_end(0), _flank(), n + _lean() * Vector3(s * 0.04, -0.14, -0.16), _nape, neck_point(1), _end(1)]

func _surface(p: Vector3, gap: float) -> Vector3:
	var x: Transform3D = _moved(); return x * hull.push(x.affine_inverse() * p, gap)

## De romp beweegt mee met de borst (ademen, lopen, draaien).
func _moved() -> Transform3D:
	return actor.skeleton.get_bone_global_pose(hull.bone) * hull.at.affine_inverse()

func release_corner(i: int, aimed: bool = false) -> bool:
	if aimed or corner[i].distance_to(target_point(i)) < 0.12:
		attached[i] = true; _settle = 3.0; corner_attached.emit(i); return true
	return false

## Waar de band boven de arm samenkomt: in het verlengde van de trekrichting.
## Bij de elleboog komt de band aan de lichaamszijde van de onderarm uit de lus.
func _inward() -> Vector3:
	var ax: Vector3 = _limb_axis(); var d: Vector3 = _moved() * hull.center - target_point(0); var ln: Vector3 = _lean().y; d -= ln * d.dot(ln); return d.slide(ax).normalized()

func _join(i: int) -> Vector3:
	if i == 0:
		var pr: LimbProfile = actor.state.profile; var m: Vector3 = _inward(); var l: Vector3 = pr.to_limb(actor.limb_xf().affine_inverse() * (target_point(0) + m * 0.03)); var t: float = _t(0) + 0.006
		return actor.limb_xf() * (pr.axis_point(t) + pr.dir(l.y, t) * (actor.cast_view.outer_radius(t, l.y) + THICK * 0.5 + 0.001))
	var c: Vector3 = target_point(i); var ax: Vector3 = _limb_axis(); var d: Vector3 = _toward(i) - c; d = (d - ax * d.dot(ax) * 0.45).normalized()
	return _surface(c + d * (_radius(i) + 0.036), 0.010)

func _limb_axis() -> Vector3:
	return (actor.limb_xf().basis * actor.state.profile.axis).normalized()

func _radius(i: int) -> float:
	var r: float = 0.0
	for k: int in 8: r += actor.cast_view.outer_radius(_t(i), TAU * k / 8.0) / 8.0
	return r

func _end(i: int) -> Vector3:
	return corner[i].lerp(_join(i), smoothstep(0.0, 0.35, wrap[i])) if attached[i] else corner[i]

func _reset_path() -> void:
	_nape = _nape_now(); path.resize(N); var key: Array[Vector3] = _keys()
	for k: int in N:
		var f: float = float(k) / (N - 1); var i: int = 0
		while i < 4 and f > AT[i + 1]: i += 1
		path[k] = _surface(key[i].lerp(key[i + 1], (f - AT[i]) / (AT[i + 1] - AT[i])), 0.004)

func _nape_now() -> Vector3: return actor.pose.pos("neck01") + _lean() * Vector3(-_side() * 0.035, 0.012, -0.10)

## Strak getrokken band over het lichaam: verkorten en telkens op het oppervlak terugleggen.
func _relax() -> void:
	var x: Transform3D = _moved(); var inv: Transform3D = x.affine_inverse(); var pin: Array[int] = [int(AT[1] * (N - 1)), int(AT[3] * (N - 1)), int(AT[4] * (N - 1))]; var at_: Array[Vector3] = [_flank(), _nape, neck_point(1)]; var pull: Array[float] = [0.30, 0.05, 0.12]
	var ln: Vector3 = _lean().y; var top: float = actor.pose.pos("neck01").dot(ln) + 0.050; path[0] = _end(0); path[N - 1] = _end(1)
	var q: PackedVector3Array = path.duplicate()
	for k: int in range(1, N - 1):
		var p: Vector3 = path[k].lerp((path[k - 1] + path[k + 1]) * 0.5, 0.85)
		for s: int in 3:
			if absi(k - pin[s]) < 2: p = p.lerp(at_[s], pull[s])
		if k < pin[0] and attached[0]: p = path[0].lerp(at_[0], float(k) / pin[0])   # recht van de lus naar de flank, schuift zo niet heen en weer
		p = x * hull.push(inv * p, 0.0035)
		if k < N * 2 / 5 or k > N * 4 / 5: p = _clear(p, THICK, k > 14 and k < N / 2)
		if p.dot(ln) > top: p -= ln * (p.dot(ln) - top); p = x * hull.push(inv * p, 0.0035); p -= ln * maxf(0.0, p.dot(ln) - top)   # blijft onder in de nek, kruipt niet omhoog
		q[k] = p
	if attached[0]:
		for it: int in 4:
			var m: PackedVector3Array = q.duplicate()
			for k: int in range(1, pin[0] + 3): m[k] = (q[k - 1] + q[k] * 2.0 + q[k + 1]) * 0.25
			q = m
	path = q

func _arm_q() -> Quaternion:
	return (_moved().basis.inverse() * actor.skeleton.get_bone_global_pose(actor.pose.b("upperarm01." + actor.state.profile.side)).basis).get_rotation_quaternion()

func _rebase(x: Transform3D) -> void:
	super(x); path = x * path

func _step(delta: float) -> void:
	var q: Quaternion = _arm_q(); var still: bool = q.angle_to(_arm_last) < 0.002; _arm_last = q
	if still and q.angle_to(_arm_hull) > 0.03:   # arm hangt weer stil in een andere stand: botsvorm van mouw en schouder vernieuwen
		hull = BodyHull.build(actor, true, "", _lean()); _arm_hull = _arm_q(); _settle = 1.0
		if not (attached[0] and attached[1]): _reset_path()   # een omgelegde band schuift vanuit zijn huidige plek verder
		for k: int in 40: _relax()
	for i: int in 2:
		if attached[i] and wrap[i] < 1.0: wrap[i] = minf(1.0, wrap[i] + delta / 0.9); _settle = maxf(_settle, 0.5)
	_nape = _nape_now()
	for i: int in 2:
		if attached[i]: corner[i] = target_point(i)
	for k: int in 3: _relax()
	_rebuild()

func _rebuild() -> void:
	var c: PackedVector3Array = PackedVector3Array(); var nn: PackedVector3Array = PackedVector3Array(); var ww: PackedVector3Array = PackedVector3Array(); var tint: PackedFloat32Array = PackedFloat32Array(); var free: PackedByteArray = PackedByteArray()
	var x: Transform3D = _moved(); var inv: Transform3D = x.affine_inverse(); var ax: Vector3 = _limb_axis()
	# richting van de band: vlak op het lichaam, onderaan geleidelijk gedraaid naar de lengterichting van de arm
	var body_n: PackedVector3Array = PackedVector3Array(); body_n.resize(N)
	for k: int in N:
		var r: Dictionary = hull.outer(inv * path[k]); body_n[k] = (x.basis * (r["normal"] as Vector3)).normalized() if not r.is_empty() else (path[k] - x * hull.center).normalized()
		if body_n[k].dot(path[k] - x * hull.center) < 0.0: body_n[k] = -body_n[k]
		if k < 16: body_n[k] = body_n[k].lerp(-_inward(), smoothstep(16.0, 5.0, k) * smoothstep(0.0, 0.4, wrap[0])).normalized()
	for it: int in 26:
		var s: PackedVector3Array = body_n.duplicate()
		for k: int in range(1, N - 1): s[k] = (body_n[k - 1] + body_n[k] * 2.0 + body_n[k + 1]).normalized()
		body_n = s
	var strap_n: PackedVector3Array = PackedVector3Array(); var strap_w: PackedVector3Array = PackedVector3Array(); strap_n.resize(N); strap_w.resize(N)
	for k: int in N:
		var tg: Vector3 = (path[mini(k + 1, N - 1)] - path[maxi(k - 1, 0)]).normalized(); var w: Vector3 = tg.cross(body_n[k]).normalized(); var e: int = 0 if k < N / 2 else 1
		var near: float = smoothstep(16.0, 0.0, float(N - 1 - k)) * smoothstep(0.0, 0.4, wrap[1]); var a2: Vector3 = ax if ax.dot(w) > 0.0 else -ax
		w = w.lerp(a2, near); w = (w - tg * w.dot(tg)).normalized(); strap_w[k] = w; strap_n[k] = w.cross(tg).normalized()
	for it: int in 8:
		var sw: PackedVector3Array = strap_w.duplicate()
		for k: int in range(1, N - 1): sw[k] = (strap_w[k - 1] + strap_w[k] * 2.0 + strap_w[k + 1]).normalized()
		strap_w = sw
	_sn = strap_n; _sw = strap_w; _keep = [0, 0]
	_cuff(x, inv)
	for k: int in N: c.append(path[k]); nn.append(strap_n[k]); ww.append(strap_w[k]); tint.append(1.0); free.append(0)
	_ring(1, false, c, nn, ww, tint, free, strap_n[N - 1], strap_w[N - 1])
	mesh = _sweep(c, nn, ww, tint, free, x, inv); _lips()

## De arm als hindernis: onderarm met verband uit de gemeten straal, bovenarm als buis met gemeten dikte per stukje.
const RINGS: int = 9
var _arm_r: PackedFloat32Array = PackedFloat32Array()

func _measure_arm() -> void:
	var s: String = actor.state.profile.side; var a: Vector3 = actor.pose.pos("upperarm01." + s); var b: Vector3 = actor.pose.pos("lowerarm01." + s); var d: Vector3 = b - a; var L2: float = d.length_squared(); _arm_r.resize(RINGS); _arm_r.fill(0.03)
	for v: Vector3 in BodyHull.build(actor, false, s).faces:
		var t: float = (v - a).dot(d) / L2
		if t < 0.30 or t > 1.12: continue
		var r: float = (v - a - d * t).length(); var i: int = clampi(int(roundf(t / 1.12 * (RINGS - 1))), 0, RINGS - 1)
		if r < 0.095: _arm_r[i] = maxf(_arm_r[i], r)

func _clear(p: Vector3, gap: float, arm_too: bool = false) -> Vector3:
	var pr: LimbProfile = actor.state.profile; var s: String = pr.side; var a: Vector3 = actor.pose.pos("upperarm01." + s); var b: Vector3 = actor.pose.pos("lowerarm01." + s); var d: Vector3 = b - a; var t: float = (p - a).dot(d) / d.length_squared()
	if t > 0.30 and t < 1.10 and (arm_too or pr.to_limb(actor.limb_xf().affine_inverse() * p).x < pr.t_base + 0.006):
		var f: float = t / 1.12 * (RINGS - 1); var i: int = mini(int(f), RINGS - 2); var R: float = lerpf(_arm_r[i], _arm_r[i + 1], f - i) + gap; var o: Vector3 = p - a - d * t
		if o.length() < R:   # naar de kant van de romp eruit, tussen arm en lichaam door
			var u: Vector3 = d.normalized(); var m: Vector3 = Vector3(-_side(), 0, 0); m = (m - u * m.dot(u)).normalized(); var h: float = o.dot(m); p += m * (-h + sqrt(maxf(0.0, h * h - o.length_squared() + R * R)))
	var xf: Transform3D = actor.limb_xf(); var q: Vector3 = xf.affine_inverse() * p; var l: Vector3 = pr.to_limb(q)
	if l.x > pr.t_base - 0.012 and l.x < pr.t1:
		var need: float = gap
		for e: float in [-0.006, 0.0, 0.006]: need = maxf(need, actor.cast_view.outer_radius(clampf(l.x + e, pr.t0, pr.t1), l.y) + gap)
		if l.z < need: p = xf * (pr.axis_point(clampf(l.x, pr.t0, pr.t1)) + pr.dir(l.y, l.x) * need + pr.axis_at(l.x) * minf(0.0, l.x - pr.t0))
	return p

## Doorsnede van de band: bovenkant, zijkant (kaal schuim), onderkant, zijkant.
static var SECTION: Array = _section()
var _face: Array[PackedVector3Array] = []     ## boven- en onderkant, per rij CROSS punten
var _nn: PackedVector3Array
var _sn: PackedVector3Array
var _sw: PackedVector3Array
var _keep: Array[int] = [0, 0]

static func _section() -> Array:
	var r: Array = []
	for s: int in CROSS: r.append([float(s) / (CROSS - 1) * 2.0 - 1.0, 1.0, false])
	r.append([1.0, 1.0, true]); r.append([1.0, -1.0, true])
	for s: int in CROSS: r.append([1.0 - float(s) / (CROSS - 1) * 2.0, -1.0, false])
	r.append([-1.0, -1.0, true]); r.append([-1.0, 1.0, true]); return r

## Lichtblauwe klittenlip die het teruggeslagen uiteinde op de band vastzet; hij ligt op het echte oppervlak van de band.
var _lip: MeshInstance3D
static var _lip_mat: ShaderMaterial

func _lips() -> void:
	if _lip == null:
		if _lip_mat == null: _lip_mat = ShaderMaterial.new(); _lip_mat.shader = load("res://src/cast/hook_tab.gdshader")
		_lip = MeshInstance3D.new(); _lip.material_override = _lip_mat; add_child(_lip)
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); var o: int = 0; var out: Vector3 = target_point(0).lerp(target_point(1), 0.5) - _moved() * hull.center; out = Vector3(out.x * 0.2, 0, absf(out.z)).normalized()
	for i: int in [1]:   # alleen aan de voorkant zichtbaar
		if not attached[i] or wrap[i] < 0.98: continue
		var rows: Array[PackedVector3Array] = []; var ns: PackedVector3Array = PackedVector3Array(); var first: bool = true; var ref: Vector3 = Vector3.ZERO
		for k: int in [8, 9, 10, 11, 12, -9, -10, -11, -12, -13]:   # eerst het uiteinde, dan de band eronder
			var id: int = (_keep[0] - 45 - k if i == 0 else _keep[0] + N + 44 + k) if k > 0 else (_keep[0] - k if i == 0 else _keep[0] + N - 1 + k)
			var up: bool = _nn[id].dot(out) > 0.0; var row: PackedVector3Array = (_face[0 if up else 1] as PackedVector3Array).slice(id * CROSS, id * CROSS + CROSS)
			if not up: row.reverse()   # onderkant loopt andersom
			var w: Vector3 = row[CROSS - 1] - row[0]
			if first: ref = w; first = false
			elif w.dot(ref) < 0.0: row.reverse()
			rows.append(row); ns.append(_nn[id] if up else -_nn[id])
		var at: PackedFloat32Array = PackedFloat32Array([0.0])
		for k: int in range(1, rows.size()): at.append(at[k - 1] + rows[k][CROSS / 2].distance_to(rows[k - 1][CROSS / 2]))
		var L: float = 0.104; var mid: float = at[4] + 0.006
		for a: int in 25:
			var d: float = clampf(mid + (a / 24.0 - 0.5) * L, 0.0, at[-1] - 0.0001); var k: int = 0
			while k < at.size() - 2 and at[k + 1] < d: k += 1
			var g: float = (d - at[k]) / maxf(1e-5, at[k + 1] - at[k]); var nr: Vector3 = ns[k].lerp(ns[k + 1], g).normalized()
			for b: int in CROSS: st.set_uv(Vector2(b / float(CROSS - 1), a / 24.0)); st.set_normal(nr); st.add_vertex(rows[k][b].lerp(rows[k + 1][b], g) + nr * 0.0032)
		for a: int in 24:
			for b: int in CROSS - 1:
				var z: int = o + a * CROSS + b
				for q: int in [z, z + 1, z + CROSS, z + 1, z + CROSS + 1, z + CROSS]: st.add_index(q)
		o += 25 * CROSS
	_lip.visible = o > 0
	if o > 0: _lip.mesh = st.commit()

## Lus bij de elleboog: een vlakke slag om de onderarm die over het begin van de band heen ligt; het uiteinde eindigt uit het zicht aan de lichaamszijde.
var _loop: MeshInstance3D

func _cuff(x: Transform3D, inv: Transform3D) -> void:
	if _loop == null: _loop = MeshInstance3D.new(); _loop.material_override = foam_material(); add_child(_loop)
	var g: float = smoothstep(0.12, 1.0, wrap[0]); _loop.visible = attached[0] and g > 0.03
	if not _loop.visible: return
	var p: LimbProfile = actor.state.profile; var xf: Transform3D = actor.limb_xf(); var ax: Vector3 = _limb_axis(); var m: Vector3 = _inward(); var a0: float = p.to_limb(xf.affine_inverse() * (target_point(0) + m * 0.03)).y; var t: float = _t(0)
	var sg: float = 1.0 if (xf.basis * p.dir(a0 + PI * 0.5, t)).y < 0.0 else -1.0; var n: int = maxi(3, int(64.0 * g))
	var c: PackedVector3Array = PackedVector3Array(); var nn: PackedVector3Array = PackedVector3Array(); var ww: PackedVector3Array = PackedVector3Array(); var tint: PackedFloat32Array = PackedFloat32Array(); var free: PackedByteArray = PackedByteArray()
	for k: int in n:
		var ph: float = -0.35 + (TAU + 0.55) * k / 63.0; var a: float = a0 + sg * ph; var rad: float = 0.0
		for e: float in [-0.024, -0.012, 0.0, 0.012, 0.024]: rad = maxf(rad, actor.cast_view.outer_radius(clampf(t + e, p.t0, p.t1), a))
		var over: float = smoothstep(0.75, 0.35, absf(angle_difference(0.0, ph))) * THICK * 1.25 + smoothstep(TAU - 0.9, TAU - 0.4, ph) * THICK * 1.15
		c.append(xf * (p.axis_point(t) + p.dir(a, t) * (rad + THICK * 0.5 + 0.001 + over))); nn.append((xf.basis * p.dir(a, t)).normalized()); ww.append(ax); tint.append(1.0); free.append(1)
	_loop.mesh = _sweep(c, nn, ww, tint, free, x, inv)

## Lus om de arm plus het stuk dat op de band terugplakt. first: de lus gaat aan de band vooraf (omgekeerde volgorde).
func _ring(i: int, first: bool, c: PackedVector3Array, nn: PackedVector3Array, ww: PackedVector3Array, tint: PackedFloat32Array, free: PackedByteArray, sn: Vector3, sw: Vector3) -> void:
	var g: float = smoothstep(0.12, 1.0, wrap[i])
	if not attached[i] or g <= 0.0: return
	var p: LimbProfile = actor.state.profile; var xf: Transform3D = actor.limb_xf(); var o: Vector3 = target_point(i); var j: Vector3 = path[0] if i == 0 else path[N - 1]; var t: float = _t(i)
	var e1: Vector3 = (xf.basis * p.dorsal).normalized(); var e2: Vector3 = (xf.basis * p.radial).normalized(); var up: Vector3 = j - o; var th: float = atan2(up.dot(e2), up.dot(e1)); var out: Vector3 = (o - _moved() * hull.center); out = Vector3(out.x * 0.2, 0, absf(out.z)).normalized() if i == 1 else Vector3(out.x, 0, out.z).normalized()
	var front: float = 1.0 if (xf.basis * p.dir(th + PI * 0.5)).dot(out) > 0.0 else -1.0; var limb_ax: Vector3 = (xf.basis * p.axis).normalized(); var R: float = _radius(i); var tang: float = acos(clampf(R / up.length(), 0.2, 0.97))
	var pc: PackedVector3Array = PackedVector3Array(); var pn: PackedVector3Array = PackedVector3Array(); var pw: PackedVector3Array = PackedVector3Array(); var pt: PackedFloat32Array = PackedFloat32Array(); var tab: int = 48
	var sgn: float = 1.0 if limb_ax.dot(sw) > 0.0 else -1.0; var slope: float = clampf(up.dot(limb_ax) / maxf(0.01, up.slide(limb_ax).length()), -0.30 if i == 0 else -0.65, 0.30 if i == 0 else 0.65)   # de lus staat scheef in de trekrichting, zonder knik
	for k: int in 45:   # van de lichaamszijde onderlangs naar voren
		var ph: float = lerpf(tang, TAU - tang, k / 44.0); var a: float = th - front * ph; var d: Vector3 = (xf.basis * p.dir(a)).normalized()
		var tk: float = clampf(t + slope * R * cos(ph), p.t0 + 0.004, p.t1 - 0.004); var dt: Vector3 = (d.cross(limb_ax) - limb_ax * slope * sin(ph)).normalized()
		pc.append(xf * (p.axis_point(tk) + p.dir(a) * (actor.cast_view.outer_radius(tk, a) + THICK * 0.5 + 0.0006))); pn.append(d); pw.append((limb_ax - dt * limb_ax.dot(dt)).normalized() * sgn); pt.append(1.0)
	var back: Vector3 = sn if sn.dot(out) > 0.0 else -sn
	for k: int in range(1, 13 if i == 1 else 4):   # terug omhoog over de band heen; bij de elleboog sluit de lus gewoon
		var m: int = k * 1; var q: int = m if i == 0 else N - 1 - m; var base: Vector3 = j.lerp(pc[44], 1.0 - k / 4.0) if k < 4 else path[clampi(q - (4 if i == 0 else -4), 0, N - 1)]
		var lift: float = THICK * 1.25 * smoothstep(0.0, 4.0, k); pc.append(base + back * lift); var at: int = clampi(q - (4 if i == 0 else -4), 0, N - 1); var bn: Vector3 = _sn[at] if _sn[at].dot(out) > 0.0 else -_sn[at]; pn.append(back.lerp(bn, smoothstep(2.0, 6.0, k)).normalized()); pw.append(sw.lerp(_sw[at], smoothstep(3.0, 6.0, k)) if k > 2 else (limb_ax * sgn).lerp(sw, k / 3.0)); pt.append(0.93 if k >= 5 else 1.0)
	var keep: int = maxi(2, int(ceilf(g * pc.size()))); _keep[i] = keep
	for k: int in keep:
		var z: int = keep - 1 - k if first else k
		c.append(pc[z]); nn.append(pn[z]); ww.append(pw[z]); tint.append(pt[z]); free.append(2 if z >= tab and i == 1 else 1)

## Gesloten band met afgeronde randen langs de middellijn.
func _sweep(c: PackedVector3Array, nn: PackedVector3Array, ww: PackedVector3Array, tint: PackedFloat32Array, free: PackedByteArray, x: Transform3D, inv: Transform3D) -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array(); var n: PackedVector3Array = PackedVector3Array(); var uv: PackedVector2Array = PackedVector2Array(); var uv2: PackedVector2Array = PackedVector2Array(); var co: PackedColorArray = PackedColorArray(); var ix: PackedInt32Array = PackedInt32Array(); var len: float = 0.0; var S: int = CROSS * 2
	for k: int in range(1, c.size()):   # normaal en breedte niet laten omklappen
		if ww[k].dot(ww[k - 1]) < 0.0: ww[k] = -ww[k]
		if nn[k].dot(nn[k - 1]) < 0.0: nn[k] = -nn[k]
	for it: int in 3:
		var a: PackedVector3Array = nn.duplicate(); var b: PackedVector3Array = ww.duplicate()
		for k: int in range(1, c.size() - 1): a[k] = (nn[k - 1] + nn[k] * 2.0 + nn[k + 1]).normalized(); b[k] = (ww[k - 1] + ww[k] * 2.0 + ww[k + 1]).normalized()
		nn = a; ww = b
	# verschuiving om boven het lichaam te blijven, begrensd en langs de band gladgestreken
	var lift: Array[PackedVector3Array] = []
	for s: int in CROSS:
		var l: PackedVector3Array = PackedVector3Array(); l.resize(c.size()); var f: float = float(s) / (CROSS - 1) * 2.0 - 1.0
		for k: int in c.size():
			if free[k] == 1: var r: Vector3 = c[k] + ww[k] * f * WIDTH * 0.5; l[k] = _clear(r, THICK * 0.5 + 0.0010) - r
			else:
				var q: Vector3 = c[k] + ww[k] * f * WIDTH * 0.5; l[k] = (x * hull.push(inv * q, 0.0045 if free[k] == 0 else 0.0045 + THICK * 1.25) - q).limit_length(0.02)
		for it: int in 5:
			var m: PackedVector3Array = l.duplicate()
			for k: int in range(1, c.size() - 1):
				m[k] = (l[k - 1] + l[k] * 2.0 + l[k + 1]) * 0.25
			l = m
		lift.append(l)
	var near: PackedByteArray = PackedByteArray(); near.resize(c.size()); var lm: Vector3 = target_point(0); var lw: Vector3 = target_point(1)
	for k: int in c.size(): near[k] = 1 if minf(c[k].distance_to(lm), c[k].distance_to(lw)) < 0.24 else 0
	S = CROSS * 2 + 4; _face = [PackedVector3Array(), PackedVector3Array()]
	for k: int in c.size():
		if k > 0: len += c[k].distance_to(c[k - 1])
		for e: Array in SECTION:   # [plaats over de breedte, boven/onder, zijkant]
			var f: float = e[0]; var up: float = e[1]; var cut: bool = e[2]; var q: Vector3 = c[k] + ww[k] * f * WIDTH * 0.5 + lift[int(roundf((f * 0.5 + 0.5) * (CROSS - 1)))][k]
			if near[k]: q = _clear(q, THICK * 0.5 + (0.0010 if free[k] != 2 else 0.0010 + THICK))
			q += nn[k] * THICK * 0.5 * up * (1.0 if not cut and absf(f) < 0.99 else 0.80); v.append(q); n.append((ww[k] * f + nn[k] * up * 0.35).normalized() if cut else (nn[k] * up + ww[k] * f * pow(absf(f), 5.0) * 0.8).normalized())
			uv.append(Vector2(f * WIDTH * 0.5 if not cut else up * THICK * 0.5, len)); uv2.append(Vector2(1.0 if cut else 0.0, f * 0.5 + 0.5)); co.append(Color(tint[k], tint[k], tint[k]))
			if not cut: _face[0 if up > 0.0 else 1].append(q)
		if k > 0:
			for s: int in S:
				var a: int = (k - 1) * S + s; var b: int = (k - 1) * S + (s + 1) % S; ix.append_array(PackedInt32Array([a, b, a + S, b, b + S, a + S]))
	for e: int in 2:
		var o: int = 0 if e == 0 else (c.size() - 1) * S
		for s: int in range(1, S - 1): ix.append_array(PackedInt32Array([o, o + s + 1, o + s] if e == 0 else [o, o + s, o + s + 1]))
	_nn = nn
	var ar: Array = []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = n; ar[Mesh.ARRAY_TEX_UV] = uv; ar[Mesh.ARRAY_TEX_UV2] = uv2; ar[Mesh.ARRAY_COLOR] = co; ar[Mesh.ARRAY_INDEX] = ix
	var st: SurfaceTool = SurfaceTool.new(); st.create_from_arrays(ar); st.generate_tangents(); return st.commit()

func _exit_tree() -> void:
	if is_instance_valid(actor): actor.arm_out = 0.25
