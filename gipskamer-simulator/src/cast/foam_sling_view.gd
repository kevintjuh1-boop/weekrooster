class_name FoamSlingView
extends SlingView
## Blauwe schuimband om de nek met een lus om de pols en een lus bij de elleboog. De speler legt beide uiteinden zelf om de arm;
## het uiteinde slaat rond en plakt op zichzelf terug. Punt 0 = elleboog, punt 1 = pols.

const WIDTH: float = 0.055
const THICK: float = 0.0042
const N: int = 72
const CROSS: int = 5
var hull: BodyHull
var path: PackedVector3Array = PackedVector3Array()
var wrap: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _nape: Vector3
var _arm_hull: Quaternion      ## stand van de bovenarm waarbij de botsvorm is gemaakt
var _arm_last: Quaternion
static var _mat: ShaderMaterial

static func foam_material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new(); _mat.shader = load("res://src/cast/sling.gdshader") as Shader
		for p: Array in [["weave", load("res://assets/textures/stof/neopreen.png")], ["tile", 0.05], ["hem", 0.0055], ["trim_col", Color(0.02, 0.08, 0.27)], ["thread", Color(0.55, 0.72, 0.95)], ["crease", 0.10], ["through", 0.0], ["col", Color(0.045, 0.20, 0.58)], ["width_m", WIDTH], ["bump", 1.1]]: _mat.set_shader_parameter(p[0], p[1])
	return _mat

func attach(a: PatientActor, id: StringName, tied: bool = true) -> void:
	actor = a; aid = id; a.skeleton.add_child(self); material_override = foam_material(); gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC; hull = BodyHull.build(a); _arm_hull = _arm_q(); _arm_last = _arm_hull
	for i: int in 2:
		attached[i] = tied; wrap[i] = 1.0 if tied else 0.0; corner[i] = target_point(i) if tied else free_point(i)
	_reset_path()
	for k: int in 40: _relax()
	_rebuild()

func _t(i: int) -> float:
	var p: LimbProfile = actor.state.profile; return p.t_base + 0.034 if i == 0 else p.t_wrist - 0.012

func target_point(i: int) -> Vector3:
	var p: LimbProfile = actor.state.profile; return actor.limb_xf() * p.axis_point(_t(i))

func free_point(i: int) -> Vector3:
	var s: float = _side(); return _surface(actor.pose.pos("neck01") + Vector3(s * (0.062 if i == 0 else -0.062), -0.24, 0.14), 0.012)

func _surface(p: Vector3, gap: float) -> Vector3:
	var x: Transform3D = _moved(); return x * hull.push(x.affine_inverse() * p, gap)

## De romp beweegt mee met de borst (ademen, lopen, draaien).
func _moved() -> Transform3D:
	return actor.skeleton.get_bone_global_pose(hull.bone) * hull.at.affine_inverse()

func release_corner(i: int) -> bool:
	if corner[i].distance_to(target_point(i)) < 0.12:
		attached[i] = true; _settle = 3.0; corner_attached.emit(i); return true
	return false

## Waar de band boven de arm samenkomt: in het verlengde van de trekrichting.
func _join(i: int) -> Vector3:
	var c: Vector3 = target_point(i); var ax: Vector3 = _limb_axis(); var d: Vector3 = neck_point(i) + Vector3(0, 0, 0.09) - c; d = (d - ax * d.dot(ax) * 0.75).normalized()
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
	_nape = actor.pose.pos("neck01") + Vector3(0, 0.030, -0.12); path.resize(N)
	var key: Array[Vector3] = [_end(0), neck_point(0), _nape, neck_point(1), _end(1)]
	for k: int in N:
		var f: float = float(k) / (N - 1) * 4.0; var i: int = mini(int(f), 3); path[k] = _surface(key[i].lerp(key[i + 1], f - i), 0.004)

## Strak getrokken band over het lichaam: verkorten en telkens op het oppervlak terugleggen.
func _relax() -> void:
	var x: Transform3D = _moved(); var inv: Transform3D = x.affine_inverse(); var side: Array[int] = [N / 4, N * 3 / 4]
	var top: float = actor.pose.pos("neck01").y + 0.050; path[0] = _end(0); path[N - 1] = _end(1)
	var q: PackedVector3Array = path.duplicate()
	for k: int in range(1, N - 1):
		var p: Vector3 = path[k].lerp((path[k - 1] + path[k + 1]) * 0.5, 0.85)
		if absi(k - N / 2) < 6: p.y = lerpf(p.y, _nape.y, 0.10)   # rust breed in de nek, zonder knik
		for s: int in 2:
			if absi(k - side[s]) < 2: p = p.lerp(neck_point(s), 0.12)
		p = x * hull.push(inv * p, 0.0035)
		if p.y > top: p.y = top; p = x * hull.push(inv * p, 0.0035); p.y = minf(p.y, top)   # blijft onder in de nek, kruipt niet omhoog
		q[k] = p
	path = q

func _arm_q() -> Quaternion:
	return (_moved().basis.inverse() * actor.skeleton.get_bone_global_pose(actor.pose.b("upperarm01." + actor.state.profile.side)).basis).get_rotation_quaternion()

func _rebase(x: Transform3D) -> void:
	super(x); path = x * path

func _step(delta: float) -> void:
	var q: Quaternion = _arm_q(); var still: bool = q.angle_to(_arm_last) < 0.002; _arm_last = q
	if still and q.angle_to(_arm_hull) > 0.03:   # arm hangt weer stil in een andere stand: botsvorm van mouw en schouder vernieuwen
		hull = BodyHull.build(actor); _arm_hull = _arm_q(); _reset_path(); _settle = 1.0
		for k: int in 40: _relax()
	for i: int in 2:
		if attached[i] and wrap[i] < 1.0: wrap[i] = minf(1.0, wrap[i] + delta / 0.9); _settle = maxf(_settle, 0.5)
	_nape = actor.pose.pos("neck01") + Vector3(0, 0.030, -0.12)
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
	for it: int in 26:
		var s: PackedVector3Array = body_n.duplicate()
		for k: int in range(1, N - 1): s[k] = (body_n[k - 1] + body_n[k] * 2.0 + body_n[k + 1]).normalized()
		body_n = s
	var strap_n: PackedVector3Array = PackedVector3Array(); var strap_w: PackedVector3Array = PackedVector3Array(); strap_n.resize(N); strap_w.resize(N)
	for k: int in N:
		var tg: Vector3 = (path[mini(k + 1, N - 1)] - path[maxi(k - 1, 0)]).normalized(); var w: Vector3 = tg.cross(body_n[k]).normalized(); var e: int = 0 if k < N / 2 else 1
		var near: float = smoothstep(16.0, 0.0, float(k if e == 0 else N - 1 - k)) * smoothstep(0.0, 0.4, wrap[e]); var a2: Vector3 = ax if ax.dot(w) > 0.0 else -ax
		w = w.lerp(a2, near); w = (w - tg * w.dot(tg)).normalized(); strap_w[k] = w; strap_n[k] = w.cross(tg).normalized()
	for it: int in 8:
		var sw: PackedVector3Array = strap_w.duplicate()
		for k: int in range(1, N - 1): sw[k] = (strap_w[k - 1] + strap_w[k] * 2.0 + strap_w[k + 1]).normalized()
		strap_w = sw
	_ring(0, true, c, nn, ww, tint, free, strap_n[0], strap_w[0])
	for k: int in N: c.append(path[k]); nn.append(strap_n[k]); ww.append(strap_w[k]); tint.append(1.0); free.append(0)
	_ring(1, false, c, nn, ww, tint, free, strap_n[N - 1], strap_w[N - 1])
	_sweep(c, nn, ww, tint, free, x, inv)

## Lus om de arm plus het stuk dat op de band terugplakt. first: de lus gaat aan de band vooraf (omgekeerde volgorde).
func _ring(i: int, first: bool, c: PackedVector3Array, nn: PackedVector3Array, ww: PackedVector3Array, tint: PackedFloat32Array, free: PackedByteArray, sn: Vector3, sw: Vector3) -> void:
	var g: float = smoothstep(0.12, 1.0, wrap[i])
	if not attached[i] or g <= 0.0: return
	var p: LimbProfile = actor.state.profile; var xf: Transform3D = actor.limb_xf(); var o: Vector3 = target_point(i); var j: Vector3 = path[0] if i == 0 else path[N - 1]; var t: float = _t(i)
	var e1: Vector3 = (xf.basis * p.dorsal).normalized(); var e2: Vector3 = (xf.basis * p.radial).normalized(); var up: Vector3 = j - o; var th: float = atan2(up.dot(e2), up.dot(e1)); var out: Vector3 = (o - _moved() * hull.center); out = Vector3(out.x * 0.2, 0, absf(out.z)).normalized()
	var front: float = 1.0 if (xf.basis * p.dir(th + PI * 0.5)).dot(out) > 0.0 else -1.0; var limb_ax: Vector3 = (xf.basis * p.axis).normalized(); var R: float = _radius(i); var tang: float = acos(clampf(R / up.length(), 0.2, 0.97))
	var pc: PackedVector3Array = PackedVector3Array(); var pn: PackedVector3Array = PackedVector3Array(); var pw: PackedVector3Array = PackedVector3Array(); var pt: PackedFloat32Array = PackedFloat32Array(); var tab: int = 48
	var sgn: float = 1.0 if limb_ax.dot(sw) > 0.0 else -1.0
	for k: int in 45:   # van de lichaamszijde onderlangs naar voren
		var ph: float = lerpf(tang, TAU - tang, k / 44.0); var a: float = th - front * ph; var d: Vector3 = (xf.basis * p.dir(a)).normalized()
		pc.append(xf * (p.axis_point(t) + p.dir(a) * (actor.cast_view.outer_radius(t, a) + 0.0026))); pn.append(d); pw.append(limb_ax * sgn); pt.append(1.0)
	var back: Vector3 = sn if sn.dot(out) > 0.0 else -sn
	for k: int in range(1, 13):   # terug omhoog over de band heen
		var m: int = k * 1; var q: int = m if i == 0 else N - 1 - m; var base: Vector3 = j.lerp(pc[44], 1.0 - k / 4.0) if k < 4 else path[clampi(q - (4 if i == 0 else -4), 0, N - 1)]
		var lift: float = THICK * 1.25 * smoothstep(0.0, 4.0, k); pc.append(base + back * lift); pn.append(back); pw.append(sw if k > 2 else limb_ax * sgn); pt.append(0.72 if k >= 5 else 1.0)
	var keep: int = maxi(2, int(ceilf(g * pc.size())))
	for k: int in keep:
		var z: int = keep - 1 - k if first else k
		c.append(pc[z]); nn.append(pn[z]); ww.append(pw[z]); tint.append(pt[z]); free.append(2 if z >= tab else 1)

## Gesloten band met afgeronde randen langs de middellijn.
func _sweep(c: PackedVector3Array, nn: PackedVector3Array, ww: PackedVector3Array, tint: PackedFloat32Array, free: PackedByteArray, x: Transform3D, inv: Transform3D) -> void:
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
			if free[k] != 1:
				var q: Vector3 = c[k] + ww[k] * f * WIDTH * 0.5; l[k] = (x * hull.push(inv * q, 0.0045 if free[k] == 0 else 0.0045 + THICK * 1.25) - q).limit_length(0.02)
		for it: int in 5:
			var m: PackedVector3Array = l.duplicate()
			for k: int in range(1, c.size() - 1):
				if free[k] != 1: m[k] = (l[k - 1] + l[k] * 2.0 + l[k + 1]) * 0.25
			l = m
		lift.append(l)
	for k: int in c.size():
		if k > 0: len += c[k].distance_to(c[k - 1])
		for s: int in S:
			var top: bool = s < CROSS; var f: float = float(s if top else S - 1 - s) / (CROSS - 1) * 2.0 - 1.0; var edge: float = 1.0 - 0.75 * pow(absf(f), 6.0); var q: Vector3 = c[k] + ww[k] * f * WIDTH * 0.5
			q += lift[s if top else S - 1 - s][k]
			v.append(q + nn[k] * THICK * 0.5 * edge * (1.0 if top else -1.0)); n.append((nn[k] * (1.0 if top else -1.0) + ww[k] * f * pow(absf(f), 4.0) * 0.9).normalized()); uv.append(Vector2(f * WIDTH * 0.5, len)); uv2.append(Vector2(f * 0.5 + 0.5, 0.0)); co.append(Color(tint[k], tint[k], tint[k]))
		if k > 0:
			for s: int in S:
				var a: int = (k - 1) * S + s; var b: int = (k - 1) * S + (s + 1) % S; ix.append_array(PackedInt32Array([a, b, a + S, b, b + S, a + S]))
	for e: int in 2:
		var o: int = 0 if e == 0 else (c.size() - 1) * S
		for s: int in range(1, S - 1): ix.append_array(PackedInt32Array([o, o + s + 1, o + s] if e == 0 else [o, o + s, o + s + 1]))
	var ar: Array = []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = n; ar[Mesh.ARRAY_TEX_UV] = uv; ar[Mesh.ARRAY_TEX_UV2] = uv2; ar[Mesh.ARRAY_COLOR] = co; ar[Mesh.ARRAY_INDEX] = ix
	var st: SurfaceTool = SurfaceTool.new(); st.create_from_arrays(ar); st.generate_tangents(); mesh = st.commit()
