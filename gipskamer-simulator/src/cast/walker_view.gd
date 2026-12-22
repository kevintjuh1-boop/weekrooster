class_name WalkerView
extends Node3D
## Walker om het onderbeen: ronde zool, zijstangen en klittenbanden, gebouwd op de maat van het been.

static func build(p: LimbProfile, cv: CastView, sole_only: bool = false) -> WalkerView:
	var w: WalkerView = WalkerView.new(); w.name = "Walker"
	var shell: StandardMaterial3D = StandardMaterial3D.new(); shell.albedo_color = Color(0.20, 0.21, 0.23); shell.roughness = 0.42
	var rub: StandardMaterial3D = StandardMaterial3D.new(); rub.albedo_color = Color(0.045, 0.045, 0.05); rub.roughness = 0.9
	var web: StandardMaterial3D = StandardMaterial3D.new(); web.albedo_color = Color(0.09, 0.095, 0.105); web.roughness = 0.95
	var fd: Vector3 = p.axis_at(p.t1); var up: Vector3 = p.dorsal_at(p.t1); var rt: Vector3 = p.radial
	# maten van de voet: diepste punt van de zool, achterkant van de hiel, breedte
	var low: float = INF; var back: float = INF; var half: float = 0.0; var o: Vector3 = p.axis_point(p.t1); var mid: float = 0.0
	for i: int in p.nt:
		if p.row_t(i) < p.bend_t: continue
		for j: int in range(0, p.na, 2):
			var q: Vector3 = p.row_base(i) + p.row_dir(i, TAU * j / p.na) * cv.outer_radius(p.row_t(i), TAU * j / p.na) - o
			low = minf(low, q.dot(up)); back = minf(back, q.dot(fd))
			if p.row_t(i) > p.bend_t + p.bend_r * p.bend_a: half = maxf(half, absf(q.dot(rt) - p.center[i].y)); mid = p.center[i].y
	half += 0.008; back -= 0.012; var front: float = 0.085; var c: Vector3 = o + rt * (mid - p.center[p.nt - 1].y)
	if sole_only: shell.albedo_color = Color(0.10, 0.13, 0.18); half -= 0.003; front -= 0.012
	w._sole(c, fd, up, rt, back, front, half, low, shell, rub)
	if sole_only:
		for t: float in [p.bend_t + p.bend_r * p.bend_a + 0.004, p.t_mcp - 0.045]: w._strap(p, cv, t, web)
		return w
	for s: float in [0.5, 1.5]: w._strut(p, cv, PI * s, c + up * (low - 0.006), up, shell)
	for t: float in [p.t_wrist * 0.27, p.t_wrist * 0.48, p.t_wrist * 0.69, p.bend_t + p.bend_r * p.bend_a + 0.004, p.t_mcp - 0.045]: w._strap(p, cv, t, web)
	return w

func _add(st: SurfaceTool, m: Material) -> void:
	st.generate_normals(); st.generate_tangents() if false else null
	var n: MeshInstance3D = MeshInstance3D.new(); n.mesh = st.commit(); n.material_override = m; add_child(n)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v: Vector3 in [a, b, c, a, c, d]: st.add_vertex(v)

## Zool: omtrek als ovaal met brede voorvoet, onderkant rond afgewikkeld (rocker).
func _sole(c: Vector3, fd: Vector3, up: Vector3, rt: Vector3, back: float, front: float, half: float, low: float, shell: Material, rub: Material) -> void:
	var n: int = 48; var L: float = (front - back) * 0.5; var m: float = (front + back) * 0.5
	var ring: Callable = func(grow: float, f: Callable) -> PackedVector3Array:
		var r: PackedVector3Array = PackedVector3Array()
		for i: int in n + 1:
			var a: float = TAU * i / n; var x: float = signf(cos(a)) * pow(absf(cos(a)), 0.62); var y: float = signf(sin(a)) * pow(absf(sin(a)), 0.62); var h: float = half * (0.90 + 0.10 * x)
			r.append(c + fd * (m + x * (L + grow)) + rt * y * (h + grow) + up * float(f.call(x)))
		return r
	var rock: Callable = func(x: float) -> float: return low - 0.040 + 0.026 * pow(absf(x), 2.6)
	var rings: Array = [ring.call(0.004, func(_x: float) -> float: return low + 0.020), ring.call(0.008, func(_x: float) -> float: return low + 0.018), ring.call(0.008, func(_x: float) -> float: return low - 0.008), ring.call(0.004, func(x: float) -> float: return minf(low - 0.009, float(rock.call(x)) + 0.006)), ring.call(-0.006, rock)]
	var inner: PackedVector3Array = ring.call(0.0, func(_x: float) -> float: return low + 0.018); var floor_r: PackedVector3Array = ring.call(-0.002, func(_x: float) -> float: return low - 0.001)
	var a: SurfaceTool = SurfaceTool.new(); a.begin(Mesh.PRIMITIVE_TRIANGLES); a.set_smooth_group(0); var b: SurfaceTool = SurfaceTool.new(); b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flip: bool = fd.cross(rt).dot(up) < 0.0
	var band: Callable = func(st: SurfaceTool, r0: PackedVector3Array, r1: PackedVector3Array, rev: bool) -> void:
		for i: int in n:
			if rev != flip: _quad(st, r0[i], r1[i], r1[i + 1], r0[i + 1])
			else: _quad(st, r0[i], r0[i + 1], r1[i + 1], r1[i])
	band.call(a, floor_r, inner, false); band.call(a, inner, rings[0], false); band.call(a, rings[0], rings[1], false); band.call(a, rings[1], rings[2], false); band.call(b, rings[2], rings[3], false); band.call(b, rings[3], rings[4], false)
	for k: int in 2:   # binnenzool en onderkant
		var r: PackedVector3Array = floor_r if k == 0 else rings[4]; var st: SurfaceTool = a if k == 0 else b
		for i: int in n / 2:
			var q: Array[Vector3] = [r[i], r[i + 1], r[n - i - 1], r[n - i]]
			if (k == 0) != flip: q.reverse()
			_quad(st, q[0], q[1], q[2], q[3])
	(shell as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED; (rub as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(a, shell); _add(b, rub)

## Zijstang: platte strip langs het been, onderaan vast aan de zool.
func _strut(p: LimbProfile, cv: CastView, th: float, sole: Vector3, up: Vector3, m: Material) -> void:
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); var side: Vector3 = p.dir(th); var pts: Array[Array] = []; var t: float = p.t_wrist * 0.20; var far: float = 0.0
	while t < p.bend_t: far = maxf(far, 0.0); pts.append([p.axis_point(t) + side * (_out(p, cv, t, th) + 0.005), 0.021 + 0.006 * t / p.bend_t]); t += 0.012
	var a: Vector3 = pts[-1][0]; var x: float = 0.0
	for q: int in range(int(p.nt * 0.6), p.nt): if p.row_t(q) > p.bend_t and p.row_t(q) < p.bend_t + p.bend_r * p.bend_a: x = maxf(x, _out(p, cv, p.row_t(q), th))
	var foot: Vector3 = a - up * (a - sole).dot(up); foot += side * (maxf((a - p.pivot).dot(side), x + 0.008) - (a - p.pivot).dot(side))
	for i: int in range(1, 9): var k: float = i / 8.0; pts.append([a.lerp(foot, k) , lerpf(0.027, 0.040, k * k)])
	var w: Vector3 = p.dorsal; var prev: Array[Vector3] = []
	for e: Array in pts:
		var c: Vector3 = e[0]; var h: float = e[1]; var r: Array[Vector3] = [c - w * h, c - w * h * 0.8 + side * 0.006, c + w * h * 0.8 + side * 0.006, c + w * h]
		if not prev.is_empty():
			for i: int in 3: _quad(st, prev[i], prev[i + 1], r[i + 1], r[i])
		prev = r
	_add(st, m)

static func _out(p: LimbProfile, cv: CastView, t: float, th: float) -> float:
	var r: float = 0.0
	for d: float in [-0.35, -0.15, 0.0, 0.15, 0.35]: r = maxf(r, cv.outer_radius(t, th + d) * cos(d))
	return r

func _strap(p: LimbProfile, cv: CastView, t: float, m: Material) -> void:
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); var n: int = 56; var w: float = 0.019; var pr: Array[Vector3] = []
	for j: int in n + 1:
		var th: float = TAU * j / n; var side: float = exp(-pow((absf(sin(th)) - 1.0) / 0.16, 2.0)); var r: Array[Vector3] = []
		for e: Array in [[-w, 0.001], [-w, 0.0035], [w, 0.0035], [w, 0.001]]:
			var tt: float = t + float(e[0]); r.append(p.axis_point(tt) + p.dir(th, tt) * (cv.outer_radius(tt, th) + float(e[1]) + side * 0.0130))
		if not pr.is_empty():
			for i: int in 3: _quad(st, pr[i], pr[i + 1], r[i + 1], r[i])
		pr = r
	(m as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED; _add(st, m)
	# klittenband-uiteinde op de voorkant
	var q: SurfaceTool = SurfaceTool.new(); q.begin(Mesh.PRIMITIVE_TRIANGLES); q.set_smooth_group(0); pr = []
	for j: int in 9:
		var th: float = lerpf(-0.15, 0.75, j / 8.0); var r: Array[Vector3] = []
		for e: float in [-0.015, 0.015]: r.append(p.axis_point(t + e) + p.dir(th, t + e) * (cv.outer_radius(t + e, th) + 0.0052))
		if not pr.is_empty(): _quad(q, pr[0], pr[1], r[1], r[0])
		pr = r
	var g: StandardMaterial3D = m.duplicate(); g.albedo_color = Color(0.30, 0.31, 0.33); _add(q, g)
