class_name RadiologySystem
extends Node
## Maakt projecties uit dezelfde 3D-botten, huid en gipslagen als de patient. Beeld = dikte per materiaal (R weke delen, G bot, B gips).

const SIZE: Vector2i = Vector2i(1024, 1280)
const HEIGHT_M: float = 0.235
const HEIGHT_SHIN: float = 0.36                 ## een scheenbeen past niet op het gewone beeldveld
const VIEWS: Dictionary = {"PA": "Van boven", "LAT": "Van opzij", "OBL": "Schuin"}
const DIR: String = "user://beelden"
const ENC: Vector3 = Vector3(9.0, 4.0, 3.0)     ## cm per kanaal bij waarde 1

var vp: SubViewport
var cam: Camera3D
var root: Node3D
var _sources: Dictionary = {}

func _ready() -> void:
	vp = SubViewport.new(); vp.size = SIZE; vp.own_world_3d = true; vp.use_hdr_2d = true; vp.transparent_bg = false; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; vp.msaa_3d = Viewport.MSAA_4X; vp.positional_shadow_atlas_size = 0
	add_child(vp)
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = HEIGHT_M; cam.near = 0.2; cam.far = 0.8
	var e: Environment = Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color.BLACK; e.tonemap_mode = Environment.TONE_MAPPER_LINEAR; e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED; cam.environment = e
	vp.add_child(cam); root = Node3D.new(); vp.add_child(root)

func _model_meshes(model: StringName) -> Dictionary:
	if not _sources.has(model):
		var r: Dictionary = {}; var n: Node = (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate()
		for m: Node in n.find_children("*", "MeshInstance3D", true, false):
			r[String(m.name).trim_suffix("_L").trim_suffix("_R")] = (m as MeshInstance3D).mesh
		n.free(); _sources[model] = r
	return _sources[model]

func _mat(w: Vector3, shrink: float = 0.0, grain: float = 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new(); m.shader = load("res://src/radiology/density.gdshader")
	m.set_shader_parameter("weight", w / ENC); m.set_shader_parameter("shrink", shrink); m.set_shader_parameter("grain", grain); return m

func _add(mesh: Mesh, t: Transform3D, m: Material, cap: Material = null) -> void:
	var i: MeshInstance3D = MeshInstance3D.new(); i.mesh = mesh; i.transform = t; i.material_override = m; i.extra_cull_margin = 1.0
	if cap != null and mesh.get_surface_count() > 1:   # breukvlak: geen schijncortex
		i.material_override = null; i.set_surface_override_material(0, m); i.set_surface_override_material(1, cap)
	root.add_child(i)

## Kinderpols: open groeischijf vlak voor het botuiteinde en, bij een deukbreuk, een uitpuilende botrand.
func _child_bone(ms: Array[ShaderMaterial], mesh: Mesh, p: LimbProfile, n: String, f: FractureSystem) -> void:
	var ax: Vector3 = p.fracture_axes["axis"]; var plate: float = p.growth_center.dot(ax)
	if n == "ulna":
		plate = -INF
		for v: Vector3 in mesh.get_faces(): plate = maxf(plate, v.dot(ax))
		plate -= 0.0075
	var fr: float = p.fracture_center.dot(ax)
	for m: ShaderMaterial in ms:
		m.set_shader_parameter("plate", Vector4(ax.x, ax.y, ax.z, plate)); m.set_shader_parameter("plate_on", 0.8)
		if f.dented() and n.begins_with("radius"): m.set_shader_parameter("dent", Vector4(ax.x, ax.y, ax.z, fr)); m.set_shader_parameter("dent_mm", 1.5)

## Hoogte van het beeldveld in meters.
static func height(p: LimbProfile) -> float:
	return HEIGHT_M if not p.shaft else HEIGHT_SHIN if p.leg else 0.205

## Verschuiving van het midden van de foto ten opzichte van de breuk, langs de botas.
static func offset(p: LimbProfile) -> float:
	return 0.022 if not p.shaft else 0.0 if p.leg else 0.02

## Bouwt de scene voor de huidige toestand.
func _build(s: PatientState, view: String = "") -> void:
	for c: Node in root.get_children():
		root.remove_child(c); c.free()
	var p: LimbProfile = s.profile; var src: Dictionary = _model_meshes(s.case_def.model); var f: Transform3D = s.fracture.fragment_transform(p); var fb: Transform3D = s.fracture.bone_transform(p); var cut: Dictionary = BoneCutter.pieces(s.case_def.model, src, p, s.case_def.fracture); var q: float = float(s.traits.get("bone_quality", 0.5))
	var expo: float = clampf(0.0195 / p.radius[p.cell(int(p.t_row(p.t_fracture)), p.na / 4)], 0.58, 0.9) if p.leg else 1.0   # belichting past zich aan de dikte van het been aan
	for n: String in p.bone_map:
		if n.begins_with("spieren") or not src.has(n) or not s.fracture.shows_bone(n):
			continue
		var t: Transform3D = Transform3D.IDENTITY if n in p.fixed_bones else f
		var long: bool = n.begins_with("radius") or n == "ulna" or n.begins_with("fibula") or n == "tibia"; var small: bool = n.begins_with("falanx") or n.begins_with("teen")
		var cortex: float = 0.0032 if n == "tibia" else 0.0021 if long else 0.0011 if small else 0.0014 if n.begins_with("metacarpaal") or n.begins_with("metatars") else 0.0007
		var w: float = 0.22 if p.leg and view != "LAT" and (n.begins_with("teen") or n.begins_with("metatars") or n.begins_with("voetwortel")) else 0.55 if p.leg and view != "LAT" and n == "hielbeen" else 1.0
		w *= expo   # voorvoet ligt van voren in elkaars verlengde: minder zwaar, zoals bij een gerichte opname
		var ms: Array[ShaderMaterial] = [_mat(Vector3(0, w, 0), 0.0, 0.0), _mat(Vector3(0, -lerpf(0.80, 0.62, q) * w, 0), cortex * lerpf(0.8, 1.05, q), 0.13)]
		if s.fracture.child() and (n.begins_with("radius") or n == "ulna"): _child_bone(ms, src[n], p, n, s.fracture)
		var inner: Material = _mat(Vector3(0, -lerpf(0.80, 0.62, q) * w, 0), 0.0, 0.13)
		if cut.has(n):
			for x: BoneCutter.Piece in cut[n]:
				var pt: Transform3D = fb * x.extra if x.moves else x.extra; _add(x.mesh, pt, ms[0]); _add(x.mesh, pt, ms[1], inner)
		else: _add(src[n], t, ms[0]); _add(src[n], t, ms[1], inner)
	# weke delen: huidmesh in ruststand, deel distaal van de breuk beweegt mee
	var sk: ShaderMaterial = _mat(Vector3(0.5 if p.leg and (view != "LAT" or p.shaft) else 1.0, 0, 0)); sk.set_shader_parameter("moved", Projection(f)); sk.set_shader_parameter("blend_from", p.t_fracture); sk.set_shader_parameter("limb_span", p.limb_span)
	_add(src["lichaam"], Transform3D.IDENTITY, sk)
	# callus: diffuse wolk rond de breuk, eerst toenemend, later compacter
	var cal: float = s.fracture.callus
	if cal > 0.12 and s.fracture.is_fracture():
		var fat: float = 1.0 if not p.shaft else 1.7 if p.leg else 1.1
		var at: Array[Vector3] = [p.fracture_center]; if p.shaft: at.assign(_break_points(src, p, s.case_def.fracture))
		for k: int in 5 * at.size():
			var sm: SphereMesh = SphereMesh.new(); sm.radius = (0.0095 - 0.0012 * (k % 5)) * fat; sm.height = (0.013 - 0.0014 * (k % 5)) * fat * (1.6 if p.shaft else 1.0)
			var off: Vector3 = (Vector3(SimUtil.noise(s.seed_value, "cx%d" % k), SimUtil.noise(s.seed_value, "cy%d" % k), SimUtil.noise(s.seed_value, "cz%d" % k))) * 0.0035
			_add(sm, Transform3D(Basis(Quaternion(Vector3.UP, (p.fracture_axes["axis"] as Vector3))) if p.shaft else Basis(), at[k / 5] + off), _mat(Vector3(0, 0.05 * cal, 0), 0.0, 0.5))
	# gips: buitenvlak min binnenvlak per harde laag
	if not s.cast.state.is_empty():
		var v: CastView = CastView.new(); v.setup(s); v.rebuild_all()
		var inner: CastMeshGenerator.LayerMesh = CastMeshGenerator.create(p); var e: float = maxf(s.cast.state.edema_at_application, s.edema)
		for i: int in v.gen.size():
			var d: MaterialDefinition = GameDatabase.material(s.cast.state.layers[i].material); var k: float = 1.0 if d.id in [&"kalkgips", &"spalk"] else 0.5 if d.stiffness > 0.0 else 0.035
			var m1: ShaderMaterial = _mat(Vector3(0, 0, k)); var m2: ShaderMaterial = _mat(Vector3(0, 0, -k)); m1.set_shader_parameter("weave", 0.05 if d.stiffness > 0.0 else 0.0)
			_add(v.gen[i].mesh, Transform3D.IDENTITY, m1)
			if i > 0:
				_add(v.gen[i - 1].mesh, Transform3D.IDENTITY, m2)
			else:
				var l: CastState.Layer = s.cast.state.layers[0]; var keep: PackedFloat32Array = l.thickness.duplicate(); l.thickness.fill(0.0)
				CastMeshGenerator.update(p, s.cast.state, 0, CastMeshGenerator.skin_radius(p, e), inner, 0, p.nt - 1); CastMeshGenerator.commit(p, inner); l.thickness = keep
				_add(inner.mesh, Transform3D.IDENTITY, m2)
		v.free()

## Hartpunt van elk gebroken bot in de schacht: daar groeit het nieuwe bot.
func _break_points(src: Dictionary, p: LimbProfile, d: FractureDefinition) -> Array[Vector3]:
	var r: Array[Vector3] = []; var ax: Vector3 = p.fracture_axes["axis"]; var x: float = p.fracture_center.dot(ax)
	for n: String in (["tibia", "fibula_gaaf"] if p.leg else ["radius_gaaf", "ulna"]).slice(0 if p.leg or d.both else 1, 2 if d.both or not p.leg else 1):
		if not src.has(n): continue
		var c: Vector3 = Vector3.ZERO; var k: int = 0
		for v: Vector3 in ((src[n] as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			if absf(v.dot(ax) - x) < 0.006: c += v; k += 1
		if k > 0: r.append(c / k)
	return r

## Neemt een beeld op en voegt het toe aan het dossier. wobble = positioneringsfout (graden).
func acquire(s: PatientState, view: String, wobble: float = 0.0) -> Dictionary:
	_build(s, view)
	var p: LimbProfile = s.profile; var ax: Vector3 = p.fracture_axes["axis"]; var dv: Vector3 = p.fracture_axes["dorsal"]; var rv: Vector3 = p.fracture_axes["radial"]
	var from: Vector3 = dv if view == "PA" else rv if view == "LAT" else (dv + rv * 0.9).normalized()
	if p.leg: from = (rv + dv * 0.27).normalized() if view == "PA" else dv if view == "LAT" else (rv + dv * 0.8).normalized()   # van voren met de voet iets naar binnen gedraaid: het kuitbeen komt vrij
	from = from.rotated(ax, deg_to_rad(wobble)); var c: Vector3 = p.fracture_center + ax * offset(p); cam.size = height(p)
	cam.global_transform = Transform3D(Basis(), c + from * 0.5).looking_at(c, -ax if p.leg else ax)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(DIR)
	img.convert(Image.FORMAT_RGBH)
	var r: Dictionary = {"file": "%s/%s_%d_%d_%s.exr" % [DIR, s.case_def.id, s.seed_value, Time.get_ticks_usec(), view], "view": view, "hour": s.hours, "cast": s.summary.rigid_present, "dorsal": s.fracture.dorsal, "shortening": s.fracture.shortening, "notes": ""}
	img.save_exr(r["file"])
	s.images.append(r); s.log_event("beeld", "Röntgenfoto gemaakt: %s (simulatiebeeld)." % view_name(view, s.profile.leg).to_lower(), {"view": view})
	return r

static func view_name(v: String, leg: bool) -> String:
	return "Van voren" if leg and v == "PA" else VIEWS[v]

## Plek van de meest gebroken zone op elke foto (0..1).
static func focus_uv(p: LimbProfile) -> Vector2:
	return Vector2(0.5, 0.5 + (-1.0 if p.leg else 1.0) * offset(p) / height(p))

static func load_texture(r: Dictionary) -> Texture2D:
	if not FileAccess.file_exists(r["file"]):
		return null
	var i: Image = Image.load_from_file(r["file"])
	return ImageTexture.create_from_image(i) if i != null else null

static func film_material(tex: Texture2D, seed_v: float = 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new(); m.shader = load("res://src/radiology/film.gdshader"); m.set_shader_parameter("dens", tex); m.set_shader_parameter("seed", seed_v); return m
