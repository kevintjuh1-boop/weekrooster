class_name RollView
extends Node3D
## Beeld bij het aanbrengen: het losse stuk verband tussen rol en ledemaat, de opgerolde kousrand en de hulplijnen.

const AROUND: int = 48
var strip: MeshInstance3D
var sock: MeshInstance3D
var guides: Array[MeshInstance3D] = []
var _actor: PatientActor
var _at: Transform3D                 ## stand van arm of been toen de hulplijnen zijn getekend
var _key: String = ""

func _init() -> void:
	strip = _node(); sock = _node()
	for i: int in 2:
		var g: MeshInstance3D = _node(); var m: StandardMaterial3D = StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(0.25, 0.95, 0.80, 0.55); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; g.material_override = m; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; guides.append(g)
	# alvast een keer opbouwen: dan staat het materiaal klaar en hapert de eerste slag niet
	set_layer_look(&"kunststof", 0, 0.075); _strip_mesh(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK, 0.01, 0.01, 0.3)

func _node() -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new(); m.mesh = ArrayMesh.new(); m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; m.visible = false; add_child(m); return m

static func _node_plain(to: Node3D) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new(); m.mesh = ArrayMesh.new(); m.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC; to.add_child(m); return m

static func _look(id: StringName, color: int, w: float) -> ShaderMaterial:
	var l: CastState.Layer = CastState.Layer.new(); l.material = id; l.color = color; l.lap_w = w; l.wrapped = false; var m: ShaderMaterial = CastView.layer_material(l)
	m.set_shader_parameter("lap_tex", ImageTexture.create_from_image(Image.create_from_data(1, 1, false, Image.FORMAT_RGBAF, PackedFloat32Array([0.0, 0.0, 0.0, 1.0]).to_byte_array()))); m.set_shader_parameter("lapped", 0.0); m.set_shader_parameter("circ", 1.0); m.set_shader_parameter("alpha_cut", 0.01); return m

func set_layer_look(id: StringName, color: int, w: float) -> void:
	var k: String = "%s%d%.3f" % [id, color, w]
	if k != _key: _key = k; strip.material_override = _look(id, color, w)

static func _fill(m: MeshInstance3D, v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, cols: int, rows: int, th: float) -> void:
	var ix: PackedInt32Array = PackedInt32Array(); var u2: PackedVector2Array = PackedVector2Array(); u2.resize(v.size()); u2.fill(Vector2.ONE); var c: PackedColorArray = PackedColorArray(); c.resize(v.size()); c.fill(Color(th, 0.3, 1.0, 0.0))
	for i: int in rows - 1:
		for j: int in cols - 1: var a: int = i * cols + j; ix.append_array(PackedInt32Array([a, a + 1, a + cols, a + 1, a + cols + 1, a + cols]))
	var ar: Array = []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = n; ar[Mesh.ARRAY_TEX_UV] = uv; ar[Mesh.ARRAY_TEX_UV2] = u2; ar[Mesh.ARRAY_COLOR] = c; ar[Mesh.ARRAY_INDEX] = ix
	(m.mesh as ArrayMesh).clear_surfaces(); (m.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)

func _strip_mesh(from: Vector3, along: Vector3, n: Vector3, ax: Vector3, length: float, w: float, run: float) -> void:
	var v: PackedVector3Array = PackedVector3Array(); var nn: PackedVector3Array = PackedVector3Array(); var uv: PackedVector2Array = PackedVector2Array()
	for i: int in 7:
		var k: float = i / 6.0
		for j: int in 9:
			var s: float = j / 8.0 - 0.5; var pull: float = 1.0 - 0.10 * sin(PI * k)   # onder trek wordt de band in het midden iets smaller
			v.append(from + along * length * (k - 0.06) + ax * s * w * pull + n * (0.0006 + 0.0012 * sin(PI * k) * cos(s * 9.0))); nn.append(n); uv.append(Vector2(run + k * length, s * w))
	_fill(strip, v, nn, uv, 9, 7, 0.12)

## from = plek waar het verband het ledemaat raakt, along = richting van de rol (alles in wereldruimte).
func show_strip(from: Vector3, along: Vector3, n: Vector3, ax: Vector3, length: float, w: float, run: float) -> void:
	strip.global_transform = Transform3D(Basis.IDENTITY, from); _strip_mesh(Vector3.ZERO, along, n, ax, length, w, run); strip.visible = true

## Ring rond het ledemaat op plaats t, dikte in meters (half) langs en dwars.
func _ring(m: MeshInstance3D, a: PatientActor, t: float, long: float, high: float, lift: float) -> void:
	var p: LimbProfile = a.state.profile; var v: PackedVector3Array = PackedVector3Array(); var nn: PackedVector3Array = PackedVector3Array(); var uv: PackedVector2Array = PackedVector2Array(); var K: int = 8
	var c: Vector3 = p.axis_point(t); var ax: Vector3 = p.axis_at(t)
	for i: int in K + 1:
		var q: float = TAU * i / K
		for j: int in AROUND + 1:
			var th: float = TAU * j / AROUND; var d: Vector3 = p.dir(th, t); var r: float = a.cast_view.outer_radius(t, th) + lift + high * (1.0 + sin(q))
			v.append(c + d * r + ax * cos(q) * long); nn.append((d * sin(q) + ax * cos(q)).normalized()); uv.append(Vector2(float(j) / AROUND * 0.2, q * 0.004))
	_fill(m, v, nn, uv, AROUND + 1, K + 1, 0.3); m.global_transform = a.limb.global_transform; m.visible = true

func show_sock(a: PatientActor, t: float, size: float) -> void:
	if sock.material_override == null: sock.material_override = _look(&"tricot", 0, 0.075)
	_ring(sock, a, t, 0.0065 * size, 0.0040 * size, -0.0004)

func show_guides(a: PatientActor, lo: float, hi: float) -> void:
	_actor = a; _at = a.limb.global_transform; follow()
	_ring(guides[0], a, lo, 0.0018, 0.0008, 0.0035); _ring(guides[1], a, hi, 0.0018, 0.0008, 0.0035)

## Hulplijnen bewegen mee met arm of been.
func follow() -> void:
	if _actor == null or not is_instance_valid(_actor): return
	var x: Transform3D = _actor.limb.global_transform * _at.affine_inverse()
	for g: MeshInstance3D in guides: g.global_transform = x

func hide_guides() -> void:
	for g: MeshInstance3D in guides: g.visible = false

func hide_all() -> void:
	strip.visible = false; sock.visible = false; hide_guides()
