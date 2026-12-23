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
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = HEIGHT_M; cam.near = 0.1; cam.far = 1.8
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
	if p.site != &"": return InjurySites.ALL[p.site]["foto"]
	return HEIGHT_M if not p.shaft else HEIGHT_SHIN if p.leg else 0.205

## Verschuiving van het midden van de foto ten opzichte van de breuk, langs de botas.
static func offset(p: LimbProfile) -> float:
	if p.site != &"": return 0.0
	return 0.022 if not p.shaft else 0.0 if p.leg else 0.02

## Gebieden waarvan een foto gemaakt kan worden. Het gebied met het hoofdletsel is de gewone foto ("").
static func areas(leg: bool) -> Dictionary:
	return {"enkel": "Enkel", "schacht": "Onderbeen", "knie": "Knie", "voet": "Voet"} if leg else {"pols": "Pols en hand", "schacht": "Onderarm", "elleboog": "Elleboog", "schouder": "Schouder"}

static func home(p: LimbProfile) -> String:
	return "schouder" if p.site == &"schouder" else "voet" if InjurySites.foot(p.site) else ("knie" if p.leg else "elleboog") if InjurySites.near_joint(p.site) else "schacht" if p.shaft else "enkel" if p.leg else "pols"

static func _area_of(p: LimbProfile, site: StringName) -> String:
	return "schouder" if site == &"schouder" else "voet" if InjurySites.foot(site) else ("knie" if p.leg else "elleboog") if InjurySites.near_joint(site) else "enkel" if p.leg else "pols"

static func area_height(p: LimbProfile, a: String) -> float:
	if a == "" or a == home(p): return height(p)
	return {"enkel": HEIGHT_M, "pols": 0.185, "knie": 0.26, "elleboog": 0.20, "schouder": 0.26, "voet": 0.26}.get(a, HEIGHT_SHIN if p.leg else 0.205)

static func area_center(p: LimbProfile, a: String) -> Vector3:
	if (home(p) if a == "" else a) == "voet":   # hele voet: midden tussen hiel en tenen
		var dv: Vector3 = p.view_axes["dorsal"]; var m: Vector3 = p.points["middenvoet"]; return m - dv * (m - p.ankle).dot(dv) * 0.75 + (p.view_axes["radial"] as Vector3) * 0.02 - p.axis * 0.012
	if (home(p) if a == "" else a) == "schouder":
		var q: Vector3 = p.points["schouder"]; return q + Vector3(-signf(q.x) * 0.035, 0.0, 0.0)
	if a == "" or a == home(p): return p.fracture_center + ((p.fracture_axes if p.site == &"" else p.view_axes)["axis"] as Vector3) * offset(p)
	if a == "knie": return p.points["knieschijf"]
	if a == "elleboog": return p.joint
	return p.axis_point(p.t_wrist) + p.axis * (0.018 if a == "pols" else 0.0) if a != "schacht" else p.axis_point(lerpf(p.t_base, p.t_wrist, 0.5))

## Bouwt de scene voor de huidige toestand.
func _build(s: PatientState, view: String = "", area: String = "") -> void:
	for c: Node in root.get_children():
		root.remove_child(c); c.free()
	var p: LimbProfile = s.profile; var src: Dictionary = _model_meshes(s.case_def.model); var f: Transform3D = s.fracture.fragment_transform(p); var fb: Transform3D = s.fracture.bone_transform(p); var cut: Dictionary = BoneCutter.pieces(s.case_def.model, src, p, s.case_def.fracture).duplicate(); if s.occult(): cut.erase("scaphoid")
	var where: String = home(p) if area == "" else area; var joint: bool = where in ["knie", "elleboog"]; var foot: bool = where == "voet"; var high: bool = where == "schouder"; var up: Transform3D = Transform3D.IDENTITY if high else _upper(p, joint and view == "LAT" and not p.leg, s.summary.rigid_present)
	var flat: Vector4 = Vector4()   # wat op deze foto niet meetelt: het onderbeen boven de enkel, of de andere lichaamshelft
	if foot and view != "LAT": flat = Vector4(-p.axis.x, -p.axis.y, -p.axis.z, -p.axis.dot(p.ankle) + 0.004)
	elif high: flat = Vector4(-signf((p.points["schouder"] as Vector3).x), 0, 0, -absf((p.points["schouder"] as Vector3).x) + 0.13)
	var bones: PackedStringArray = PackedStringArray(p.bone_map.keys())
	var q: float = float(s.traits.get("bone_quality", 0.5))
	var expo: float = clampf(0.0195 / p.radius[p.cell(int(p.t_row(p.t_fracture)), p.na / 4)], 0.58, 0.9) if p.leg else 1.0   # belichting past zich aan de dikte van het been aan
	for n: String in bones:
		if n.begins_with("spieren") or not src.has(n) or not s.fracture.shows_bone(n):
			continue
		var t: Transform3D = up if n in ["humerus", "femur"] else Transform3D.IDENTITY if n in p.fixed_bones else f
		var long: bool = n.begins_with("radius") or n == "ulna" or n.begins_with("fibula") or n in ["tibia", "femur", "humerus"]; var small: bool = n.begins_with("falanx") or n.begins_with("teen")
		var cortex: float = 0.0032 if n in ["tibia", "femur"] else 0.0021 if long else 0.0011 if small else 0.0014 if n.begins_with("metacarpaal") or n.begins_with("metatars") else 0.0007
		var w: float = (0.72 if high else 1.0) if foot or high else 0.22 if p.leg and view != "LAT" and (n.begins_with("teen") or n.begins_with("metatars") or n.begins_with("voetwortel")) else 0.55 if p.leg and view != "LAT" and n == "hielbeen" else 1.0
		w *= expo   # voorvoet ligt van voren in elkaars verlengde: minder zwaar, zoals bij een gerichte opname
		var ms: Array[ShaderMaterial] = [_mat(Vector3(0, w, 0), 0.0, 0.0), _mat(Vector3(0, -lerpf(0.80, 0.62, q) * w, 0), cortex * lerpf(0.8, 1.05, q), 0.13)]
		for m: ShaderMaterial in ms: m.set_shader_parameter("squash", flat)
		if s.fracture.child() and (n.begins_with("radius") or n == "ulna"): _child_bone(ms, src[n], p, n, s.fracture)
		var inner: Material = _mat(Vector3(0, -lerpf(0.80, 0.62, q) * w, 0), 0.0, 0.13)
		if cut.has(n):
			for x: BoneCutter.Piece in cut[n]:
				var pt: Transform3D = fb * x.extra if x.moves else x.extra; if n == "humerus": pt = up * pt
				_add(x.mesh, pt, ms[0]); _add(x.mesh, pt, ms[1], inner)
		else: _add(src[n], t, ms[0]); _add(src[n], t, ms[1], inner)
	# weke delen: huidmesh in ruststand, deel distaal van de breuk beweegt mee
	var sk: ShaderMaterial = _mat(Vector3(0.5 if p.leg and (view != "LAT" or p.shaft) else 1.0, 0, 0)); sk.set_shader_parameter("moved", Projection(f)); sk.set_shader_parameter("blend_from", p.t_fracture); sk.set_shader_parameter("limb_span", p.limb_span)
	if joint: sk.set_shader_parameter("t_min", 0.0); sk.set_shader_parameter("upper", Projection(up)); sk.set_shader_parameter("upper_on", 1.0); sk.set_shader_parameter("keep", Vector4(p.joint.x, p.joint.y, p.joint.z, 0.20))
	sk.set_shader_parameter("squash", flat)
	if high: _shoulder_flesh(p, flat)   # onder kleding heeft de huid gaten: vloeiende vormen in plaats daarvan
	else: _add(src["lichaam"], Transform3D.IDENTITY, sk)
	if s.fracture.operated: _implants(s, src, fb)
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
	if not s.cast.state.is_empty() and not high:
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

const CHEST_AT: Vector3 = Vector3(0.1595, 1.0892, 0.0450)   ## schouder in het model waar borstkas.glb van gemaakt is
## Weke delen van schouder, bovenarm, borstkas en hals.
func _shoulder_flesh(p: LimbProfile, flat: Vector4) -> void:
	var q: Vector3 = p.points["schouder"]; var ax: Vector3 = (p.points["schouder_as"] as Vector3).normalized(); if ax.y > 0.0: ax = -ax
	var sx: float = signf(q.x); var turn: Basis = Basis(Quaternion(Vector3.DOWN, ax)); var m: ShaderMaterial = _mat(Vector3(0.27, 0, 0)); m.set_shader_parameter("squash", flat)
	# schouderblad, sleutelbeen en ribben: een gesloten model, op maat geschoven en voor rechts gespiegeld
	var k: float = absf(q.x) / absf(CHEST_AT.x); var fit: Basis = Basis.from_scale(Vector3(k * sx * signf(CHEST_AT.x), k, k)); var chest: Mesh = _model_meshes(&"borstkas").values()[0]
	_add(chest, Transform3D(fit, q - fit * CHEST_AT + Vector3(sx * 0.018, -0.006, 0.014) * k), _mat(Vector3(0, 0.24 * signf(fit.determinant()), 0)))   # spiegelen keert voor- en achterkant om
	for x: Array in [[q + ax * 0.13, turn, Vector3(0.050, 0.210, 0.050)], [q - ax * 0.005 + Vector3(-sx * 0.012, 0, 0), turn, Vector3(0.054, 0.085, 0.056)], [q + Vector3(-sx * 0.150, -0.16, 0), Basis(), Vector3(0.150, 0.235, 0.095)], [q + Vector3(-sx * 0.165, 0.09, 0), Basis(), Vector3(0.060, 0.150, 0.060)]]:
		var o: SphereMesh = SphereMesh.new(); o.radius = 1.0; o.height = 2.0; o.radial_segments = 96; o.rings = 64; _add(o, Transform3D((x[1] as Basis) * Basis.from_scale(x[2]), x[0]), m)

## Bovenarm of bovenbeen zoals dat staat: gestrekt, haaks voor de foto van opzij, of in de stand van het lange gips.
func _upper(p: LimbProfile, bent: bool, fixed: bool) -> Transform3D:
	if not (bent or p.long and fixed): return Transform3D.IDENTITY
	return Transform3D(p.upper, p.joint - p.upper * p.joint)

func _implants(s: PatientState, src: Dictionary, _fb: Transform3D) -> void:
	var p: LimbProfile = s.profile; var m: Material = _mat(Vector3(0, 5.0, 0)); var ax: Vector3 = p.fracture_axes["axis"]; var side: Vector3 = p.fracture_axes["dorsal"]; var at: Array[Vector3] = [p.fracture_center]; var r: float = 0.007 if not p.leg else 0.012
	if p.shaft: at.assign(_break_points(src, p, s.case_def.fracture))
	if p.site == &"knieschijf": r = 0.008; side = p.dorsal
	elif p.site == &"olecranon": r = 0.008; side = -p.radial
	for i: int in at.size():
		for x: Array in Implants.parts(p.site, at[i], ax, side, r * (0.55 if p.leg and (i == 1 or not p.shaft) and p.site == &"" else 1.0), p.leg): _add(x[0], x[1], m)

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

## Waar de straal vandaan komt, wat boven is op de foto en waar het midden ligt.
class Aim extends RefCounted:
	var from: Vector3
	var up: Vector3
	var center: Vector3

static func aim(p: LimbProfile, view: String, area: String, fixed: bool = false) -> Aim:
	var where: String = home(p) if area == "" else area
	if area == home(p): area = ""
	var va: Dictionary = p.fracture_axes if p.site == &"" and area == "" else p.view_axes; var ax: Vector3 = va["axis"]; var dv: Vector3 = va["dorsal"]; var rv: Vector3 = va["radial"]; var r: Aim = Aim.new(); r.center = area_center(p, area); r.up = -ax if p.leg else ax
	r.from = dv if view == "PA" else rv if view == "LAT" else (dv + rv * 0.9).normalized()
	if p.leg: r.from = (rv + dv * 0.27).normalized() if view == "PA" else dv if view == "LAT" else (rv + dv * 0.8).normalized()   # van voren met de voet iets naar binnen gedraaid: het kuitbeen komt vrij
	match where:
		"elleboog":   # van opzij haaks gebogen, van voren gestrekt
			var straight: Vector3 = p.upper_axis.cross(dv).normalized()
			if straight.dot(rv) < 0.0: straight = -straight
			if p.long and fixed: straight = (rv - ax * 0.9).normalized()   # in een haaks gips kan de arm niet recht: schuin van voren
			r.from = dv if view == "LAT" else straight if view == "PA" else (straight + dv * 0.8).normalized()
		"voet":   # van boven met de straal iets naar de hiel; schuin komt de buitenrand vrij
			var lat: Vector3 = dv * signf(((p.points["middenvoet"] as Vector3) - p.ankle).dot(dv))
			if view != "LAT": r.from = (-ax + rv * 0.27 + (lat * 0.75 if view == "OBL" else Vector3.ZERO)).normalized(); r.up = (rv - r.from * rv.dot(r.from)).normalized()
		"schouder":   # recht op het schouderblad, erlangs, of schuin van boven
			var out: Vector3 = Vector3(signf((p.points["schouder"] as Vector3).x), 0, 0); r.up = Vector3.UP
			r.from = (Vector3.BACK + out * 0.6).normalized() if view == "PA" else (out + Vector3.BACK * 0.6).normalized() if view == "LAT" else (Vector3.BACK + out * 0.6 + Vector3.UP * 0.7).normalized()
	return r

## Neemt een beeld op en voegt het toe aan het dossier. wobble = positioneringsfout (graden).
func acquire(s: PatientState, view: String, wobble: float = 0.0, area: String = "") -> Dictionary:
	var p: LimbProfile = s.profile; if area == home(p): area = ""
	_build(s, view, area)
	var a: Aim = aim(p, view, area, s.summary.rigid_present); cam.size = area_height(p, area)
	var from: Vector3 = a.from.rotated(a.up, deg_to_rad(wobble)); cam.global_transform = Transform3D(Basis(), a.center + from * 0.9).looking_at(a.center, a.up)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(DIR)
	img.convert(Image.FORMAT_RGBH)
	var r: Dictionary = {"file": "%s/%s_%d_%d_%s.exr" % [DIR, s.case_def.id, s.seed_value, Time.get_ticks_usec(), view], "view": view, "gebied": area, "hour": s.hours, "cast": s.summary.rigid_present, "verborgen": s.occult(), "dorsal": s.fracture.dorsal, "shortening": s.fracture.shortening, "notes": ""}
	img.save_exr(r["file"])
	s.images.append(r); s.log_event("beeld", "Röntgenfoto gemaakt: %s, %s (simulatiebeeld)." % [String(areas(p.leg)[area if area != "" else home(p)]).to_lower(), view_name(view, p.leg, area if area != "" else home(p)).to_lower()], {"view": view, "gebied": area if area != "" else home(p)})
	return r

static func view_name(v: String, leg: bool, area: String = "") -> String:
	if v == "PA" and area == "schouder": return "Van voren"
	if v == "PA" and area == "voet": return "Van boven"
	return "Van voren" if leg and v == "PA" else VIEWS[v]

## Plek van de meest gebroken zone op elke foto (0..1). Buiten beeld (-9) als er in dit gebied niets te zien is.
static func focus_uv(p: LimbProfile, area: String = "", view: String = "PA", fixed: bool = false) -> Vector2:
	var c: Vector3 = p.fracture_center
	if area != "" and area != home(p):
		if p.extra_site == &"" or _area_of(p, p.extra_site) != area: return Vector2(-9, -9)
		c = InjurySites.frame(p, p.extra_site).center
	var a: Aim = aim(p, view, area, fixed); var h: float = area_height(p, area); c -= a.center; var right: Vector3 = a.up.cross(a.from).normalized(); var up: Vector3 = a.from.cross(right)
	return Vector2(0.5 + c.dot(right) / (h * SIZE.x / SIZE.y), 0.5 - c.dot(up) / h)

static func load_texture(r: Dictionary) -> Texture2D:
	if not FileAccess.file_exists(r["file"]):
		return null
	var i: Image = Image.load_from_file(r["file"])
	return ImageTexture.create_from_image(i) if i != null else null

static func film_material(tex: Texture2D, seed_v: float = 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new(); m.shader = load("res://src/radiology/film.gdshader"); m.set_shader_parameter("dens", tex); m.set_shader_parameter("seed", seed_v); return m
