class_name SlingView
extends MeshInstance3D
## Hulpmiddel als vervormbare doek (Verlet). De twee punten zijn echte grijppunten: de speler brengt ze zelf naar de nek.
## v loopt van de achterste punt (borstzijde), onder de onderarm door, naar de voorste punt. u loopt van elleboog naar hand.

const NU: int = 20
const NV: int = 36
const LOOK: Dictionary = {&"mitella": [Color(0.90, 0.86, 0.76), 1.0], &"sling": [Color(0.12, 0.22, 0.42), 0.86], &"schouderimmobilizer": [Color(0.13, 0.14, 0.17), 0.95], &"collar_cuff": [Color(0.78, 0.75, 0.68), 0.2]}
signal corner_attached(i: int)

var pts: PackedVector3Array = PackedVector3Array()
var old: PackedVector3Array = PackedVector3Array()
var rest_u: PackedFloat32Array = PackedFloat32Array()
var rest_v: PackedFloat32Array = PackedFloat32Array()
var actor: PatientActor
var aid: StringName
var corner: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   ## huidige plaats van beide punten (skeletruimte)
var attached: Array[bool] = [false, false]
var knot: MeshInstance3D
var strap: MeshInstance3D
var _settle: float = 3.0
var _elbow: Vector3
var _hand: Vector3
var _thick: PackedFloat32Array = PackedFloat32Array()   ## dikte van de onderarm met verband per strook, zodat de doek echt aansluit
var _age: int = 0
var _goal: PackedVector3Array = PackedVector3Array()
var _tris: PackedInt32Array = PackedInt32Array()

## Per hulpmiddel: stof, monsterbreedte (m), zoom (m), kleur van de zoom, stiksel, kreukels, doorschijnen.
const CLOTH: Dictionary = {
	&"mitella": ["linnen", 0.10, 0.008, Color(0.86, 0.81, 0.70), Color(0.96, 0.94, 0.88), 1.0, 0.16],
	&"sling": ["popeline", 0.07, 0.014, Color(0.045, 0.075, 0.15), Color(0.62, 0.70, 0.82), 0.45, 0.03],
	&"schouderimmobilizer": ["neopreen", 0.08, 0.012, Color(0.03, 0.03, 0.035), Color(0.55, 0.57, 0.60), 0.12, 0.0],
	&"collar_cuff": ["tricotage", 0.06, 0.0, Color(0.7, 0.67, 0.6), Color(0.9, 0.88, 0.82), 0.25, 0.08]}

static func cloth_material(id: StringName, wide: float) -> ShaderMaterial:
	var k: Array = CLOTH[id]; var m: ShaderMaterial = ShaderMaterial.new(); m.shader = load("res://src/cast/sling.gdshader") as Shader
	for p: Array in [["weave", load("res://assets/textures/stof/%s.png" % k[0])], ["tile", k[1]], ["hem", k[2]], ["trim_col", k[3]], ["thread", k[4]], ["crease", k[5]], ["through", k[6]], ["col", LOOK[id][0]], ["width_m", wide]]: m.set_shader_parameter(p[0], p[1])
	return m

func attach(a: PatientActor, id: StringName, tied: bool = true) -> void:
	actor = a; aid = id; a.skeleton.add_child(self); _measure(); material_override = cloth_material(id, _hand.distance_to(_elbow) * float(LOOK[id][1])); cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; sorting_offset = 0.1; gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	var narrow: ShaderMaterial = cloth_material(id, 0.09); narrow.set_shader_parameter("hem", 0.0); knot = MeshInstance3D.new(); knot.mesh = _knot_mesh(); knot.material_override = narrow; add_child(knot)
	strap = MeshInstance3D.new(); strap.material_override = narrow; add_child(strap)
	_measure()
	for i: int in 2:
		attached[i] = tied; corner[i] = neck_point(i) if tied else free_point(i)
	_init_cloth(tied)
	for k: int in 60:
		_simulate(1.0 / 60.0)
	_rebuild()

func _side() -> float:
	return 1.0 if actor.state.profile.side == "L" else -1.0

func _measure() -> void:
	var p: LimbProfile = actor.state.profile; var inv: Transform3D = actor.limb_xf()
	_elbow = inv * p.joint_point(); _hand = inv * p.axis_point(p.t1)
	_age += 1
	if not _thick.is_empty() and _age % 40 != 0: return
	_thick.resize(NU); var a0: Vector3 = p.joint_point(); var a1: Vector3 = p.axis_point(p.t1)
	for i: int in NU:
		var q: Vector3 = p.to_limb(a0.lerp(a1, _u(i))); var t: float = clampf(q.x, p.t0, p.t1); var r: float = 0.0
		for k: int in 12:
			var th: float = TAU * k / 12.0; r = maxf(r, (p.axis_point(t) + p.dir(th, t) * actor.cast_view.outer_radius(t, th) - (p.axis_point(t) + p.dir(q.y, t) * q.z)).length())
		_thick[i] = clampf(r, 0.024, 0.075) + 0.004

func _arm_r_at(s: float) -> float:
	var f: float = clampf((s - _u(0)) / (_u(NU - 1) - _u(0)), 0.0, 1.0) * (NU - 1); var i: int = mini(int(f), NU - 2); return lerpf(_thick[i], _thick[i + 1], f - i)

## Plek naast de hals waar punt i hoort: 0 = borstzijde over de schouder van de aangedane zijde, 1 = voorzijde over de andere schouder.
func neck_point(i: int) -> Vector3:
	var n: Vector3 = actor.pose.pos("neck01"); var s: float = _side()
	return n + _lean() * (Vector3(s * 0.068, 0.018, 0.012) if i == 0 else Vector3(-s * 0.068, 0.018, 0.012))

## Achterover op het bed kantelt alles wat om de romp hangt mee.
func _lean() -> Basis: return actor._torso() if actor.lying and actor.sitting else Basis.IDENTITY

## Waar de speler punt i naartoe brengt.
func target_point(i: int) -> Vector3:
	return neck_point(i)

static func create(id: StringName) -> SlingView:
	return FoamSlingView.new() if id == &"draagband" else SlingView.new()

func free_point(i: int) -> Vector3:
	var c: Vector3 = _elbow.lerp(_hand, 0.55)
	return c + _lean() * (Vector3(0, 0.12, -0.02) if i == 0 else Vector3(0, -0.24, 0.12))

func set_corner(i: int, p: Vector3) -> void:
	corner[i] = p; attached[i] = false; _settle = 2.0

## aimed: op het scherm bij het doel losgelaten; dan telt de diepte niet mee.
func release_corner(i: int, aimed: bool = false) -> bool:
	if aimed or corner[i].distance_to(neck_point(i)) < 0.11:
		corner[i] = neck_point(i); attached[i] = true; _settle = 2.5; corner_attached.emit(i); return true
	return false

func _frame() -> Array[Vector3]:
	var ax: Vector3 = (_hand - _elbow).normalized(); var fw: Vector3 = Vector3.UP.cross(ax).normalized()
	if fw.z < 0.0:
		fw = -fw
	return [ax, fw]

func _u(i: int) -> float:
	var k: float = float(i) / (NU - 1); var cover: float = LOOK[aid][1]
	return lerpf(0.86 - cover * 0.98, 0.93, k)

## Doelvorm: van punt 0 langs de borstzijde omlaag, onder de onderarm door en aan de voorzijde omhoog naar punt 1.
func _shape(i: int, j: int, f: Array[Vector3]) -> Vector3:
	var uu: float = _u(i); var c: Vector3 = _elbow + (_hand - _elbow) * uu; var g: float = float(i) / (NU - 1) - 0.5; var v: float = float(j) / (NV - 1)
	var r: float = _thick[i]; var deep: float = r + 0.023 + 0.0015 * sin(uu * 19.0)
	var a: Vector3 = c - f[1] * r + Vector3(0, 0.022, 0); var b: Vector3 = c + f[1] * r + Vector3(0, 0.022, 0)
	if v < 0.38:
		var k: float = v / 0.38; var p0: Vector3 = corner[0] + f[0] * g * lerpf(0.034, 0.05, k)
		return p0.lerp(a, k) + Vector3(0, 0, 0.012 * sin(k * PI)) + f[1] * 0.0022 * sin(g * 22.0 + k * 2.0) * (1.0 - k)
	if v <= 0.62:
		var an: float = lerpf(PI, TAU, (v - 0.38) / 0.24)
		return c + f[1] * cos(an) * r + Vector3(0, 0.022 + sin(an) * deep, 0)
	var k2: float = (v - 0.62) / 0.38; var p1: Vector3 = corner[1] + f[0] * g * lerpf(0.05, 0.034, k2)
	return b.lerp(p1, k2) + Vector3(0, 0, 0.010 * k2 * (1.0 - g)) + f[1] * (0.022 * sin(k2 * PI) + 0.0022 * sin(g * 22.0 + k2 * 3.0) * k2)

func _init_cloth(_tied: bool) -> void:
	var f: Array[Vector3] = _frame(); pts.resize(NU * NV); rest_u.resize(NU * NV); rest_v.resize(NU * NV)
	for i: int in NU:
		for j: int in NV:
			pts[i * NV + j] = _shape(i, j, f)
	old = pts.duplicate(); _tris.clear()
	for i: int in NU - 1:
		for j: int in NV - 1:
			var k: int = i * NV + j
			_tris.append_array(PackedInt32Array([k, k + NV, k + 1, k + 1, k + NV, k + NV + 1]))

var _chest0: Transform3D            ## stand van de borst en plek van de pols waarbij de doek voor het laatst is uitgerekend
var _wrist0: Vector3

func _chest() -> Transform3D:
	return actor.skeleton.get_bone_global_pose(actor.pose.b("spine01")).orthonormalized()

## Een omgehangen doek beweegt ieder beeld star mee met de borst; alleen als de arm echt verplaatst wordt de vorm opnieuw uitgerekend.
func _process(delta: float) -> void:
	var c: Transform3D = _chest(); var w: Vector3 = c.affine_inverse() * (actor.limb_xf() * actor.state.profile.axis_point(actor.state.profile.t_wrist))
	var worn: bool = attached[0] and attached[1]; var busy: bool = actor.walking() or actor._trans < 1.0
	if worn and not busy and w.distance_to(_wrist0) > 0.008: _settle = maxf(_settle, 0.8)
	if worn and (busy or _settle < 0.0) and w.distance_to(_wrist0) < 0.008:   # hangt de arm intussen anders, dan rekenen we door, ook onder het lopen
		_settle = -1.0; transform = c * _chest0.affine_inverse(); return   # eenmaal omgehangen zit alles vast aan de borst
	if not transform.is_equal_approx(Transform3D.IDENTITY): _rebase(transform)   # verder rekenen vanaf waar de doek nu echt hangt
	_settle -= delta; transform = Transform3D.IDENTITY; _step(1.0 / 60.0); _chest0 = c; _wrist0 = w

func _rebase(x: Transform3D) -> void:
	pts = x * pts; old = x * old
	for i: int in 2: corner[i] = x * corner[i]

func _step(delta: float) -> void:
	_measure(); _simulate(delta); _rebuild()

func _simulate(delta: float) -> void:
	var f: Array[Vector3] = _frame()
	_goal.resize(NU * NV)
	for i: int in 2:
		if attached[i]:
			corner[i] = neck_point(i)
	for i: int in NU:
		var g: float = (float(i) / (NU - 1) - 0.5) * 0.034
		pts[i * NV] = corner[0] + f[0] * g; pts[i * NV + NV - 1] = corner[1] + f[0] * g
	var grav: Vector3 = Vector3(0, -9.8, 0) * delta * delta
	for k: int in pts.size():
		if k % NV == 0 or k % NV == NV - 1:
			continue
		var v: Vector3 = (pts[k] - old[k]) * 0.93; old[k] = pts[k]; pts[k] += v.limit_length(0.012) + grav
	var sp: Vector3 = actor.pose.pos("neck01"); var pel: Vector3 = actor.pose.pos("spine05"); var tx: Vector3 = sp - pel; var T2: float = tx.length_squared()
	var ax: Vector3 = _hand - _elbow; var L2: float = ax.length_squared()
	for i: int in NU:   # rustlengtes volgen de doelvorm; de doek trekt er traag naartoe en houdt eigen plooien
		for j: int in NV:
			_goal[i * NV + j] = _shape(i, j, f)
	for i: int in NU:
		for j: int in NV:
			var k: int = i * NV + j
			rest_u[k] = _goal[k].distance_to(_goal[k + NV]) if i < NU - 1 else 0.0
			rest_v[k] = _goal[k].distance_to(_goal[k + 1]) if j < NV - 1 else 0.0
			pts[k] = pts[k].lerp(_goal[k], 0.10)
	for it: int in 3:
		for i: int in NU:
			for j: int in NV:
				var k: int = i * NV + j
				if j < NV - 1: _link(k, k + 1, rest_v[k])
				if i < NU - 1: _link(k, k + NV, rest_u[k])
		for k: int in pts.size():
			if k % NV == 0 or k % NV == NV - 1:
				continue
			var s2: float = (pts[k] - pel).dot(tx) / T2
			if s2 > 0.0 and s2 < 1.02:   # romp als ellips
				var c: Vector3 = pel + tx * s2; var rx: float = 0.165; var rz: float = lerpf(0.158, 0.10, smoothstep(0.62, 1.0, s2)); var d: Vector3 = pts[k] - c
				var q: float = 1.0 - d.x * d.x / (rx * rx)
				if q > 0.0:
					var zmin: float = c.z + rz * sqrt(q)
					if pts[k].z < zmin and pts[k].z > c.z - 0.02:
						pts[k].z = zmin
			var s: float = clampf((pts[k] - _elbow).dot(ax) / L2, -0.12, 1.02); var c: Vector3 = _elbow + ax * s; var d: Vector3 = pts[k] - c; var r: float = _arm_r_at(s) - 0.002
			if d.length_squared() < r * r:
				pts[k] = c + d.normalized() * r
		_stack()

## De voorste laag ligt altijd bovenop de laag langs de borst, zodat ze waar ze kruisen niet door elkaar steken.
const CELL: float = 0.02
func _stack() -> void:
	var top: Dictionary = {}; var last: int = int(0.40 * (NV - 1)); var start: int = int(0.60 * (NV - 1)) + 1
	for i: int in NU:
		for j: int in last:
			var p: Vector3 = pts[i * NV + j]; var c: Vector2i = Vector2i(floori(p.x / CELL), floori(p.y / CELL))
			for dx: int in range(-1, 2):
				for dy: int in range(-1, 2):
					var k: Vector2i = c + Vector2i(dx, dy); top[k] = maxf(top.get(k, -9.0), p.z)
	for i: int in NU:
		for j: int in range(start, NV):
			var n: int = i * NV + j; var q: Vector2 = Vector2(pts[n].x, pts[n].y) / CELL - Vector2(0.5, 0.5); var c: Vector2i = Vector2i(floori(q.x), floori(q.y)); var f: Vector2 = q - Vector2(c); var z: float = 0.0; var w: float = 0.0
			for dx: int in 2:
				for dy: int in 2:
					var h: float = top.get(c + Vector2i(dx, dy), -9.0)
					if h > -8.0: var g: float = (f.x if dx == 1 else 1.0 - f.x) * (f.y if dy == 1 else 1.0 - f.y); z += h * g; w += g
			if w > 0.05: pts[n].z = maxf(pts[n].z, z / w + 0.006 * smoothstep(0.0, 0.5, w))

func _link(a: int, b: int, r: float) -> void:
	var d: Vector3 = pts[b] - pts[a]; var l: float = d.length()
	if l < 1e-6:
		return
	var c: Vector3 = d * (0.5 * (l - r) / l * (1.0 if l > r else 0.25)); pts[a] += c; pts[b] -= c

func _rebuild() -> void:
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); var wide: float = _hand.distance_to(_elbow) * float(LOOK[aid][1])
	for i: int in NU:
		for j: int in NV:
			st.set_uv(Vector2(float(i) / (NU - 1) * wide, float(j) / (NV - 1) * 1.15)); st.set_uv2(Vector2(float(i) / (NU - 1), float(j) / (NV - 1))); st.add_vertex(pts[i * NV + j])
	for k: int in _tris:
		st.add_index(k)
	st.generate_normals(); st.generate_tangents(); mesh = st.commit()
	var both: bool = attached[0] and attached[1]
	knot.visible = both; strap.visible = both
	if both:
		_neck_strap()

## Band achterlangs de nek met knoop naast de wervelkolom (niet op het doornuitsteeksel).
func _neck_strap() -> void:
	var n: Vector3 = actor.pose.pos("neck01"); var a: Vector3 = corner[0]; var b: Vector3 = corner[1]; var s: float = _side()
	var line: PackedVector3Array = PackedVector3Array(); var ups: PackedVector3Array = PackedVector3Array(); var seg: int = 24
	for i: int in seg + 1:
		var k: float = float(i) / seg; var an: float = k * PI
		line.append(a.lerp(b, 0.5 - 0.5 * cos(an)) + Vector3(0, 0.022 * sin(an), -0.082 * sin(an))); ups.append(Vector3(0, 0.97, 0.24))
	knot.position = line[7] + Vector3(0, 0, -0.008); var tg: Vector3 = (line[8] - line[6]).normalized(); knot.basis = Basis(tg, Vector3.UP, tg.cross(Vector3.UP)).orthonormalized()
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); _tube(st, line, ups, 0.017, 0.0045, 4.0, 0.0); st.generate_normals(); st.generate_tangents(); strap.mesh = st.commit()

## Samengeplooide reep stof langs een lijn: platte doorsnede met plooien. taper = hoe spits het einde toeloopt.
static func _tube(st: SurfaceTool, line: PackedVector3Array, ups: PackedVector3Array, wide: float, thick: float, pleats: float, taper: float) -> void:
	var S: int = 20; var n: int = line.size(); var len: float = 0.0; var ring: Array[PackedVector3Array] = []; var ln: PackedFloat32Array = PackedFloat32Array()
	for i: int in n:
		var tg: Vector3 = (line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]).normalized(); var u: Vector3 = (ups[i] - tg * ups[i].dot(tg)).normalized(); var o: Vector3 = tg.cross(u); var q: PackedVector3Array = PackedVector3Array(); var f: float = 1.0 - taper * smoothstep(0.55, 1.0, float(i) / (n - 1))
		if i > 0: len += line[i].distance_to(line[i - 1])
		ln.append(len)
		for s: int in S:
			var a: float = TAU * s / S; var fold: float = 1.0 + 0.22 * cos(a * pleats * 2.0 + len * 14.0); q.append(line[i] + u * cos(a) * wide * f + o * sin(a) * thick * fold)
		ring.append(q)
	for i: int in range(1, n):
		for s: int in S:
			var z: int = (s + 1) % S
			for v: Array in [[i - 1, s, s], [i, s, s], [i - 1, z, s + 1], [i - 1, z, s + 1], [i, s, s], [i, z, s + 1]]:
				st.set_smooth_group(0); st.set_uv(Vector2(float(v[2]) / S * wide * 4.0, ln[v[0]])); st.set_uv2(Vector2(0.5, 0.5)); st.add_vertex(ring[v[0]][v[1]])

## Platte knoop: twee slagen om elkaar heen, met twee losse punten die eruit hangen.
static func _knot_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m: float in [1.0, -1.0]:
		var line: PackedVector3Array = PackedVector3Array(); var ups: PackedVector3Array = PackedVector3Array()
		for i: int in 19:   # een slag om de band heen
			var a: float = float(i) / 18.0 * TAU; line.append(Vector3(m * (0.008 + 0.004 * sin(a)), cos(a) * 0.017, sin(a) * 0.012)); ups.append(Vector3(1, 0.15 * m, 0))
		_tube(st, line, ups, 0.0085, 0.0045, 3.0, 0.0); line = PackedVector3Array(); ups = PackedVector3Array()
		for i: int in 12:   # los uiteinde
			var k: float = float(i) / 11.0; line.append(Vector3(m * (0.004 + 0.040 * k), 0.006 - 0.055 * k * k, -0.012 - 0.010 * sin(k * PI))); ups.append(Vector3(0.75 * m, 0.65, 0.0))
		_tube(st, line, ups, 0.012, 0.0028, 2.0, 0.75)
	st.generate_normals(); st.generate_tangents(); return st.commit()
