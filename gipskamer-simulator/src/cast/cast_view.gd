class_name CastView
extends Node3D
## Toont alle lagen; elke laag is afzonderlijk zichtbaar te maken (opleidingsmodus).

## materiaal -> textuur, tegel (m), randhoogte, garencontrast, ruwheid droog/nat, relief, vlekkerigheid
const LOOK: Dictionary = {
	&"tricot": ["tricot", 0.024, 0.25, 0.42, 0.95, 0.95, 0.9, 0.02], &"watten": ["watten", 0.040, 0.45, 0.30, 0.98, 0.98, 0.8, 0.03], &"kalkgips": ["kalk", 0.048, 0.32, 0.22, 0.90, 0.24, 0.9, 0.05],
	&"kunststof": ["kunststof", 0.036, 0.62, 0.62, 0.52, 0.22, 1.0, 0.03], &"softcast": ["softcast", 0.036, 0.50, 0.48, 0.66, 0.30, 0.9, 0.03], &"zwachtel": ["zwachtel", 0.030, 0.40, 0.45, 0.95, 0.95, 0.9, 0.03],
	&"spalk": ["kalk", 0.048, 0.0, 0.22, 0.90, 0.24, 0.9, 0.05], &"walker": ["schuim", 0.024, 0.0, 0.35, 0.93, 0.93, 0.9, 0.03], &"brace": ["schuim", 0.024, 0.0, 0.35, 0.93, 0.93, 0.9, 0.03]}
## Kleuren zoals kunststofgips in de praktijk wordt geleverd.
const COLORS: Array[Color] = [Color(0.055, 0.20, 0.52), Color(0.62, 0.03, 0.05), Color(0.045, 0.048, 0.055), Color(0.84, 0.83, 0.74), Color(0.06, 0.34, 0.16), Color(0.74, 0.12, 0.36), Color(0.27, 0.10, 0.42)]
const COLOR_NAMES: PackedStringArray = ["Blauw", "Rood", "Zwart", "Naturel", "Groen", "Roze", "Paars"]
var state: PatientState
var gen: Array[CastMeshGenerator.LayerMesh] = []
var nodes: Array[MeshInstance3D] = []
var visible_upto: int = 99
var _lap: Array[PackedFloat32Array] = []
var _skin: PackedFloat32Array
var _span: PackedFloat32Array

func setup(s: PatientState) -> void:
	state = s

func skin_r() -> PackedFloat32Array:
	return _skin

func rebuild_all() -> void:
	for n: MeshInstance3D in nodes:
		n.queue_free()
	nodes.clear(); gen.clear(); _lap.clear()
	var e: float = state.edema if state.cast.state.is_empty() or state.cast.state.applied_hour < 0.0 else maxf(state.cast.state.edema_at_application, state.edema)
	_skin = CastMeshGenerator.skin_radius(state.profile, e); _span = CastMeshGenerator.span_radius(state.profile, _skin)
	for i: int in state.cast.state.layers.size():
		_ensure(i); refresh_layer(i, 0, state.profile.nt - 1)

func _ensure(i: int) -> void:
	while nodes.size() <= i:
		var k: int = nodes.size()
		var m: MeshInstance3D = MeshInstance3D.new(); var g: CastMeshGenerator.LayerMesh = CastMeshGenerator.create(state.profile)
		var l: CastState.Layer = state.cast.state.layers[k]; var sm: ShaderMaterial = layer_material(l)
		var p: LimbProfile = state.profile; sm.set_shader_parameter("t_range", Vector2(p.t0, p.t1)); sm.set_shader_parameter("circ", p.mean_circumference())
		m.mesh = g.mesh; m.material_override = sm; m.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC; add_child(m)
		nodes.append(m); gen.append(g)

static func layer_material(l: CastState.Layer) -> ShaderMaterial:
	var d: MaterialDefinition = GameDatabase.material(l.material); var k: Array = LOOK[l.material]; var sm: ShaderMaterial = ShaderMaterial.new(); sm.shader = load("res://src/cast/bandage.gdshader")
	var col: Color = COLORS[l.color] if l.material in [&"kunststof", &"softcast"] else d.color
	if l.material == &"softcast": col = col.lerp(Color(0.75, 0.74, 0.70), 0.18)
	sm.set_shader_parameter("base_color", col); sm.set_shader_parameter("weave_tex", load("res://assets/textures/cast/%s.png" % k[0])); sm.set_shader_parameter("tile", k[1]); sm.set_shader_parameter("edge_mm", k[2]); sm.set_shader_parameter("contrast", k[3]); sm.set_shader_parameter("rough", k[4]); sm.set_shader_parameter("rough_wet", k[5]); sm.set_shader_parameter("relief", k[6]); sm.set_shader_parameter("mottling", k[7])
	sm.set_shader_parameter("alpha_cut", 0.4 if d.stiffness > 0.0 or l.fold else 0.03); sm.set_shader_parameter("half_w", l.lap_w * 0.5); return sm

## Zet hartlijn, volgorde en zaagsnede van de bovenste slag klaar voor de shader.
func _lap_texture(i: int, r0: int, r1: int) -> void:
	var p: LimbProfile = state.profile; var na: int = p.na; var l: CastState.Layer = state.cast.state.layers[i]; var n: int = l.thickness.size(); var rigid: bool = GameDatabase.material(l.material).stiffness > 0.0 or l.fold; var cut: PackedByteArray = state.cast.state.cut
	while _lap.size() <= i: _lap.append(PackedFloat32Array())
	var f: PackedFloat32Array = _lap[i]; _lap[i] = PackedFloat32Array()   # geen kopie bij schrijven
	if f.size() != n * 4: f.resize(n * 4); r0 = 0; r1 = p.nt - 1
	for r: int in range(maxi(0, r0), mini(p.nt - 1, r1) + 1):
		var t: float = p.row_t(r); var e: float = 1.0 if l.fold else minf(l.trim_b - t, t - l.trim_a)
		for c: int in range(r * na, (r + 1) * na):
			var k: int = c * 4; f[k] = l.lap_t[c]; f[k + 1] = l.lap_o[c]; f[k + 2] = 1.0 if rigid and cut[c] else 0.0; f[k + 3] = e if l.fold else minf(p.thumb_sd[c], e)
	var im: Image = Image.create_from_data(na, p.nt, false, Image.FORMAT_RGBAF, f.to_byte_array()); _lap[i] = f; var sm: ShaderMaterial = nodes[i].material_override; var tx: ImageTexture = sm.get_shader_parameter("lap_tex")
	if tx == null: sm.set_shader_parameter("lap_tex", ImageTexture.create_from_image(im))
	else: tx.update(im)
	sm.set_shader_parameter("lapped", 1.0 if l.wrapped else 0.0); sm.set_shader_parameter("lap_dir", l.lap_dir); sm.set_shader_parameter("gap", state.cast.state.split_gap_mm * 0.001)

func refresh_layer(i: int, r0: int, r1: int, c0: int = 0, c1: int = -1) -> void:
	_ensure(i)
	var inner: PackedFloat32Array = _skin if i == 0 else gen[i - 1].outer
	CastMeshGenerator.update(state.profile, state.cast.state, i, inner, gen[i], r0, r1, c0, c1, _span)
	CastMeshGenerator.commit(state.profile, gen[i])
	_lap_texture(i, r0, r1); nodes[i].visible = i <= visible_upto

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
	var s: float = maxf(0.0, (p.axis_point((p.t0 + p.t1) * 0.5) - from).dot(d) - (0.40 if p.leg else 0.28))
	var end: float = s + (0.85 if p.leg else 0.6)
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
