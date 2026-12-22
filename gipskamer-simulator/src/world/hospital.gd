class_name Hospital
extends Node3D
## Laadt het Blender-ziekenhuis en maakt er een speelbare wereld van: materialen, botsing, licht, deuren, interactie.

signal door_moved(pos: Vector3, opening: bool)

const ROOM_NAMES: Dictionary = {"gipskamer": "Gipskamer", "opslag": "Materialenopslag", "behandel1": "Behandelkamer 1", "behandel2": "Behandelkamer 2", "rontgen": "Röntgen", "wachtkamer": "Wachtkamer · Balie", "artsenkamer": "Artsenkamer", "seh": "Spoedeisende Hulp"}
const INTERACT: Dictionary = {"pacs": "PACS-werkstation (röntgen) openen", "epd": "Patiëntendossier openen", "kar_materialen": "Gipskar: aan het gips werken", "zaag": "Gipszaag: aan het gips werken", "hulpmiddelen": "Hulpmiddelen bekijken en aanmeten",
	"voorraad": "Voorraad bekijken", "pacs_rontgen": "Röntgenopname maken", "balie": "Dagplanning bekijken", "arts_pc": "Dagplanning bekijken"}

var markers: Dictionary = {}
var lights: Array[Light3D] = []
var static_meshes: Array[MeshInstance3D] = []
var _doors: Array[Dictionary] = []
var walkers: Array[Node3D] = []

func build(loading: LoadingScreen = null) -> void:
	var root: Node3D = (load("res://assets/models/hospital.glb") as PackedScene).instantiate()
	add_child(root)
	for n: Node in root.get_children():
		var n3: Node3D = n as Node3D
		if n3 is MeshInstance3D:
			_setup_mesh(n3 as MeshInstance3D)
		elif n3 != null:
			markers[String(n3.name)] = n3.global_transform
		if loading != null: await loading.breathe()
	_lights()
	if loading != null: await loading.breathe(true)
	_signs()
	if loading != null: await loading.breathe(true)
	_environment_props()

func marker(n: String) -> Vector3:
	return (markers.get(n, Transform3D.IDENTITY) as Transform3D).origin

func _setup_mesh(m: MeshInstance3D) -> void:
	var n: String = m.name
	for i: int in m.mesh.get_surface_count():
		var src: Material = m.mesh.surface_get_material(i)
		m.set_surface_override_material(i, MaterialLibrary.get_material(src.resource_name))
	m.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	if n.begins_with("door_"):
		_door(m); return
	static_meshes.append(m)
	if n.begins_with("nc_armatuur") or n.begins_with("nc_raam") or n.begins_with("nc_plafondprofiel"):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n.begins_with("arch_"):
		m.create_trimesh_collision()
	elif n.begins_with("prop_") or n.begins_with("int_"):
		var b: StaticBody3D = StaticBody3D.new(); var cs: CollisionShape3D = CollisionShape3D.new(); var bx: BoxShape3D = BoxShape3D.new()
		var ab: AABB = m.mesh.get_aabb(); bx.size = ab.size.max(Vector3.ONE * 0.05); cs.shape = bx; cs.position = ab.get_center(); b.add_child(cs); m.add_child(b)
		if n.begins_with("int_"):
			b.collision_layer = 2; b.collision_mask = 0
			if n == "int_zaag":     # dezelfde zaag als in je hand, liggend op het werkblad
				static_meshes.erase(m); m.mesh = null; var sw: SawView = SawView.new(); m.add_child(sw); sw.transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)), Vector3(0.13, 0.05, 0))
			b.set_meta("interact", n.trim_prefix("int_")); b.set_meta("label", INTERACT.get(n.trim_prefix("int_"), n))

func _door(m: MeshInstance3D) -> void:
	var b: AnimatableBody3D = AnimatableBody3D.new(); var cs: CollisionShape3D = CollisionShape3D.new(); var bx: BoxShape3D = BoxShape3D.new()
	var ab: AABB = m.mesh.get_aabb(); bx.size = ab.size; cs.shape = bx; cs.position = ab.get_center()
	b.sync_to_physics = false; m.add_child(b); b.add_child(cs)
	_doors.append({"node": m, "x0": m.position.x, "w": ab.size.x, "open": 0.0, "target": 0.0})

func _process(delta: float) -> void:
	for d: Dictionary in _doors:
		var m: Node3D = d["node"]
		var c: Vector3 = Vector3(d["x0"], 1.0, m.position.z)
		var near: bool = false
		for w: Node3D in walkers:
			if is_instance_valid(w) and Vector2(w.global_position.x - c.x, w.global_position.z - c.z).length() < (1.9 if d["target"] == 0.0 else 2.4):   # ruimer bij sluiten, anders klappert hij op de grens
				near = true
		if near and d["target"] == 0.0:
			door_moved.emit(c, true)
		elif not near and d["target"] == 1.0:
			door_moved.emit(c, false)
		d["target"] = 1.0 if near else 0.0
		d["open"] = move_toward(d["open"], d["target"], delta * 1.7)
		m.position.x = float(d["x0"]) + smoothstep(0.0, 1.0, d["open"]) * (float(d["w"]) - 0.12)

func _lights() -> void:
	for k: String in markers:
		if not k.begins_with("light_"):
			continue
		var t: Transform3D = markers[k]
		if k.begins_with("light_raam"):
			continue
		# neerwaartse armatuur: breed spotlicht met zachte schaduw; alleen de gipskamer krijgt standaard schaduwen
		var l: SpotLight3D = SpotLight3D.new()
		l.position = t.origin; l.rotation_degrees = Vector3(-90, 0, 0); l.spot_angle = 78.0; l.spot_range = 5.2; l.spot_attenuation = 0.7; l.spot_angle_attenuation = 0.6
		l.light_color = Color(1.0, 0.965, 0.92); l.light_energy = 1.5; l.light_size = 0.35
		l.shadow_enabled = k.begins_with("light_gipskamer") or k.begins_with("light_gang_1") or k.begins_with("light_wacht")
		l.shadow_bias = 0.04; l.shadow_normal_bias = 1.2
		l.distance_fade_enabled = true; l.distance_fade_begin = 13.0; l.distance_fade_length = 4.0; l.distance_fade_shadow = 9.0
		add_child(l); lights.append(l)

func _label(text: String, t: Transform3D, size: float, col: Color, offset: Vector3) -> Label3D:
	var l: Label3D = Label3D.new(); l.text = text; l.font_size = 96; l.pixel_size = size / 96.0; l.modulate = col; l.outline_size = 0; l.shaded = true; l.double_sided = false
	l.transform = t; l.translate_object_local(offset); add_child(l)
	return l

func _signs() -> void:
	for k: String in markers:
		var t: Transform3D = markers[k]
		if k.begins_with("sign_"):
			var room: String = k.trim_prefix("sign_")
			var bg: MeshInstance3D = MeshInstance3D.new(); var q: BoxMesh = BoxMesh.new(); q.size = Vector3(1.3, 0.2, 0.012); bg.mesh = q
			var m: StandardMaterial3D = StandardMaterial3D.new(); m.albedo_color = Color(0.07, 0.30, 0.35); m.roughness = 0.5; bg.material_override = m; bg.transform = t; add_child(bg)
			_label(ROOM_NAMES.get(room, room), t, 0.11, Color.WHITE, Vector3(0, 0, 0.009))
	if markers.has("mk_nc_poster_gips"):
		_label("LET OP BIJ GIPS\n\n• Meer pijn of knellen\n• Tintelingen, doof gevoel\n• Blauwe, bleke of koude vingers\n• Nat of kapot gips\n\nBel direct de gipskamer", markers["mk_nc_poster_gips"], 0.039, Color(0.05, 0.12, 0.2), Vector3(0, 0, 0.011))
	if markers.has("mk_nc_poster_wacht"):
		_label("Welkom\n\nMeld u aan bij de balie.\nSpoed gaat voor.\n\nHeeft u toenemende pijn?\nZeg het ons direct.", markers["mk_nc_poster_wacht"], 0.042, Color(0.05, 0.12, 0.2), Vector3(0, 0, 0.011))
	if markers.has("mk_infoscherm"):
		var l: Label3D = _label("Gipskamer: loopt op tijd\nSEH: ca. 25 min wachttijd\nRöntgen: loopt op tijd", markers["mk_infoscherm"], 0.075, Color(0.7, 0.95, 1.0), Vector3(0, 0, 0.035)); l.shaded = false
	for i: int in 4:
		if markers.has("mk_monitor%d" % i):
			var l2: Label3D = _label("HF 72   SpO2 98\n120/80   —–^–—", markers["mk_monitor%d" % i], 0.045, Color(0.3, 1.0, 0.5), Vector3(0, 0, 0.004)); l2.shaded = false

func _environment_props() -> void:
	# buitenwereld achter de ramen: gazon en zachte bomenrij
	var g: MeshInstance3D = MeshInstance3D.new(); var pm: PlaneMesh = PlaneMesh.new(); pm.size = Vector2(240, 240); g.mesh = pm; g.position = Vector3(14, -0.35, 0)
	var gm: StandardMaterial3D = StandardMaterial3D.new(); gm.albedo_color = Color(0.21, 0.33, 0.12); gm.roughness = 1.0; g.material_override = gm; add_child(g)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new(); rng.seed = 4
	var tm: StandardMaterial3D = StandardMaterial3D.new(); tm.albedo_color = Color(0.13, 0.25, 0.09); tm.roughness = 1.0
	var mm: MultiMesh = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var sm: SphereMesh = SphereMesh.new(); sm.radial_segments = 14; sm.rings = 8; sm.material = tm; mm.mesh = sm; mm.instance_count = 160
	for i: int in 160:
		var s: float = rng.randf_range(2.0, 4.6); var side: float = 1.0 if i % 2 == 0 else -1.0
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s * 1.5, s)), Vector3(rng.randf_range(-25, 55), s * 0.9, side * rng.randf_range(24, 44))))
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new(); mi.multimesh = mm; add_child(mi)
