class_name CastView
extends Node3D
## Toont alle lagen; elke laag is afzonderlijk zichtbaar te maken (opleidingsmodus).

const WEAVE: Dictionary = {&"tricot": 0, &"watten": 1, &"kalkgips": 2, &"kunststof": 3, &"softcast": 3, &"zwachtel": 4, &"spalk": 5, &"brace": 4}
var state: PatientState
var gen: Array[CastMeshGenerator.LayerMesh] = []
var nodes: Array[MeshInstance3D] = []
var visible_upto: int = 99
var _skin: PackedFloat32Array
var _span: PackedFloat32Array

func setup(s: PatientState) -> void:
	state = s

func skin_r() -> PackedFloat32Array:
	return _skin

func rebuild_all() -> void:
	for n: MeshInstance3D in nodes:
		n.queue_free()
	nodes.clear(); gen.clear()
	var e: float = state.edema if state.cast.state.is_empty() or state.cast.state.applied_hour < 0.0 else maxf(state.cast.state.edema_at_application, state.edema)
	_skin = CastMeshGenerator.skin_radius(state.profile, e); _span = CastMeshGenerator.span_radius(state.profile, _skin)
	for i: int in state.cast.state.layers.size():
		_ensure(i); refresh_layer(i, 0, state.profile.nt - 1)

func _ensure(i: int) -> void:
	while nodes.size() <= i:
		var k: int = nodes.size()
		var m: MeshInstance3D = MeshInstance3D.new(); var g: CastMeshGenerator.LayerMesh = CastMeshGenerator.create(state.profile)
		var id: StringName = state.cast.state.layers[k].material
		var sm: ShaderMaterial = ShaderMaterial.new(); sm.shader = load("res://src/cast/bandage.gdshader"); sm.set_shader_parameter("base_color", GameDatabase.material(id).color); sm.set_shader_parameter("weave", WEAVE.get(id, 2)); sm.set_shader_parameter("alpha_cut", 0.4 if GameDatabase.material(id).stiffness > 0.0 else 0.03)
		m.mesh = g.mesh; m.material_override = sm; m.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC; add_child(m)
		nodes.append(m); gen.append(g)

func refresh_layer(i: int, r0: int, r1: int, c0: int = 0, c1: int = -1) -> void:
	_ensure(i)
	var inner: PackedFloat32Array = _skin if i == 0 else gen[i - 1].outer
	CastMeshGenerator.update(state.profile, state.cast.state, i, inner, gen[i], r0, r1, c0, c1, _span)
	CastMeshGenerator.commit(state.profile, gen[i])
	nodes[i].visible = i <= visible_upto

func refresh_rigid() -> void:
	for i: int in state.cast.state.layers.size():
		if GameDatabase.material(state.cast.state.layers[i].material).stiffness > 0.0 or i > 0:
			refresh_layer(i, 0, state.profile.nt - 1)

func outer_radius(t: float, theta: float) -> float:
	var a: PackedFloat32Array = _skin if gen.is_empty() else gen[-1].outer
	return state.profile.sample(a, t, theta)

func show_layers(n: int) -> void:
	visible_upto = n
	for i: int in nodes.size():
		nodes[i].visible = i <= n

func set_transparent(on: bool) -> void:
	for n: MeshInstance3D in nodes:
		(n.material_override as ShaderMaterial).set_shader_parameter("fade", 0.99 if on else 0.0); n.visible = not on

## Straal (in Limb-ruimte) tegen het buitenoppervlak: exact op het procedurele oppervlak. Geeft (t, theta, afstand) of afstand<0.
func raycast(from: Vector3, dir: Vector3) -> Vector3:
	var p: LimbProfile = state.profile
	var d: Vector3 = dir.normalized()
	var s: float = maxf(0.0, (p.axis_point((p.t0 + p.t1) * 0.5) - from).dot(d) - 0.28)
	var end: float = s + 0.6
	while s < end:
		var q: Vector3 = from + d * s
		var l: Vector3 = p.to_limb(q)
		if l.x > p.t0 and l.x < p.t1:
			var gap: float = l.z - outer_radius(l.x, l.y)
			if gap < 0.0003:
				return Vector3(l.x, l.y, s)
			s += clampf(gap * 0.6, 0.0004, 0.02)
		else:
			s += 0.004
	return Vector3(0, 0, -1)
