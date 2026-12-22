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
var _goal: PackedVector3Array = PackedVector3Array()
var _tris: PackedInt32Array = PackedInt32Array()

static func cloth_material(col: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.95; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.backlight_enabled = true; m.backlight = col * 0.18
	var f: Dictionary = MaterialLibrary.texture_set("gauze")
	if f.has("normal"):
		m.normal_enabled = true; m.normal_texture = f["normal"]; m.normal_scale = 0.8; m.albedo_texture = f["color"]; m.uv1_scale = Vector3(3, 3, 1)
	return m

func attach(a: PatientActor, id: StringName, tied: bool = true) -> void:
	actor = a; aid = id; a.skeleton.add_child(self); material_override = cloth_material(LOOK[id][0]); cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; sorting_offset = 0.1; gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	knot = MeshInstance3D.new(); var sm: SphereMesh = SphereMesh.new(); sm.radius = 0.017; sm.height = 0.026; knot.mesh = sm; knot.material_override = material_override; add_child(knot)
	strap = MeshInstance3D.new(); strap.material_override = material_override; add_child(strap)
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

## Plek naast de hals waar punt i hoort: 0 = borstzijde over de schouder van de aangedane zijde, 1 = voorzijde over de andere schouder.
func neck_point(i: int) -> Vector3:
	var n: Vector3 = actor.pose.pos("neck01"); var s: float = _side()
	return n + (Vector3(s * 0.068, 0.018, 0.012) if i == 0 else Vector3(-s * 0.068, 0.018, 0.012))

## Waar de speler punt i naartoe brengt.
func target_point(i: int) -> Vector3:
	return neck_point(i)

static func create(id: StringName) -> SlingView:
	return FoamSlingView.new() if id == &"draagband" else SlingView.new()

func free_point(i: int) -> Vector3:
	var c: Vector3 = _elbow.lerp(_hand, 0.55)
	return c + (Vector3(0, 0.12, -0.02) if i == 0 else Vector3(0, -0.30, 0.10))

func set_corner(i: int, p: Vector3) -> void:
	corner[i] = p; attached[i] = false; _settle = 2.0

func release_corner(i: int) -> bool:
	if corner[i].distance_to(neck_point(i)) < 0.11:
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
	var r: float = lerpf(0.061, 0.053, clampf(uu, 0.0, 1.0)); var deep: float = r + 0.024 + 0.006 * sin(uu * 19.0)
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
	if worn and (busy or _settle < 0.0) and _wrist0 != Vector3.ZERO:
		transform = c * _chest0.affine_inverse(); return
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
			var s: float = clampf((pts[k] - _elbow).dot(ax) / L2, -0.12, 1.02); var c: Vector3 = _elbow + ax * s; var d: Vector3 = pts[k] - c; var r: float = lerpf(0.055, 0.050, s)
			if d.length_squared() < r * r:
				pts[k] = c + d.normalized() * r

func _link(a: int, b: int, r: float) -> void:
	var d: Vector3 = pts[b] - pts[a]; var l: float = d.length()
	if l < 1e-6:
		return
	var c: Vector3 = d * (0.5 * (l - r) / l * (1.0 if l > r else 0.25)); pts[a] += c; pts[b] -= c

func _rebuild() -> void:
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0)
	for i: int in NU:
		for j: int in NV:
			st.set_uv(Vector2(float(i) / NU, float(j) / NV * 2.0)); st.add_vertex(pts[i * NV + j])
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
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg: int = 20; var prev: Array[Vector3] = []
	for i: int in seg + 1:
		var k: float = float(i) / seg; var an: float = k * PI
		var c: Vector3 = a.lerp(b, 0.5 - 0.5 * cos(an)) + Vector3(0, 0.022 * sin(an), -0.082 * sin(an))
		var up: Vector3 = Vector3(0, 0.016, 0.004); var now: Array[Vector3] = [c - up, c + up]
		if i > 0:
			for q: Vector3 in [prev[0], now[0], prev[1], prev[1], now[0], now[1]]:
				st.set_uv(Vector2(k, 0)); st.add_vertex(q)
		if i == 6:
			knot.position = c + Vector3(0, 0, -0.008)
		prev = now
	st.generate_normals(); strap.mesh = st.commit()
