class_name PatientActor
extends Character
## Visuele patient: koppelt PatientState aan houding, huid, botfragmenten en verband.

enum ArmPose { REST_TABLE, RAISED, SLING, LAP }

var state: PatientState
var limb: Node3D                       ## ruimte = rustpose van het skelet, vast aan de onderarm
var cast_view: CastView
var bones: Dictionary = {}
var arm_pose: ArmPose = ArmPose.REST_TABLE
var pain_flash: float = 0.0
var table_point: Vector3               ## wereldpunt van de armsteun
var _arm_t: float = 1.0
var _wrist_from: Vector3
var _wrist_to: Vector3
var _wrist_now: Vector3
var _dorsal_now: Vector3 = Vector3.UP
var _flex: float = 0.18
var flex_target: float = 0.18
var _zone_img: Image
var _zone_tex: ImageTexture
var skin: ShaderMaterial
var frag_shown: Transform3D = Transform3D.IDENTITY

func setup(s: PatientState) -> void:
	state = s; cloth_tint = Color(0.34, 0.45, 0.55) if s.case_def.model == &"patient_ria" else Color.WHITE
	load_model(s.case_def.model)
	skin = (meshes["lichaam"] as MeshInstance3D).material_override
	var p: LimbProfile = s.profile
	for kv: Array in [["limb_span", p.limb_span], ["t_wrist", p.t_wrist], ["t_end", p.t_mcp], ["t0", p.t0]]:
		skin.set_shader_parameter(kv[0], kv[1])
	limb = _attach(p.bone_name, "Limb")
	_setup_bones()
	cast_view = CastView.new(); limb.add_child(cast_view); cast_view.setup(s)
	_zone_img = Image.create(4, 5, false, Image.FORMAT_RGBAF); _zone_tex = ImageTexture.create_from_image(_zone_img); skin.set_shader_parameter("zone_tex", _zone_tex)
	var hi: Image = Image.create(8, 8, false, Image.FORMAT_RF); skin.set_shader_parameter("heat_tex", ImageTexture.create_from_image(hi))
	frag_shown = s.fracture.fragment_transform(p)
	set_layers(0); sync_state(); sit(); set_arm(ArmPose.SLING, true)

## Limb-ruimte -> skeletruimte, direct uit de pose (BoneAttachment loopt een frame achter).
func limb_xf() -> Transform3D:
	var i: int = pose.b(state.profile.bone_name)
	return skeleton.get_bone_global_pose(i) * skeleton.get_bone_global_rest(i).affine_inverse()

## Node waarvan de lokale ruimte gelijk is aan de rustpose-skeletruimte, star aan een bot.
func _attach(bone: String, n: String) -> Node3D:
	var i: int = pose.b(bone)
	var a: BoneAttachment3D = BoneAttachment3D.new(); a.name = "BA_" + n; a.bone_name = skeleton.get_bone_name(i); skeleton.add_child(a)
	var r: Node3D = Node3D.new(); r.name = n; r.transform = skeleton.get_bone_global_rest(i).affine_inverse(); a.add_child(r)
	return r

func _setup_bones() -> void:
	var holders: Dictionary = {}
	var bm: StandardMaterial3D = StandardMaterial3D.new(); bm.albedo_color = Color(0.86, 0.80, 0.68); bm.roughness = 0.6; bm.subsurf_scatter_enabled = true; bm.subsurf_scatter_strength = 0.15
	var marrow: StandardMaterial3D = StandardMaterial3D.new(); marrow.albedo_color = Color(0.52, 0.16, 0.12); marrow.roughness = 0.8
	var mus: StandardMaterial3D = StandardMaterial3D.new(); mus.albedo_color = Color(0.50, 0.10, 0.08); mus.roughness = 0.38; mus.metallic_specular = 0.6
	for n: String in state.profile.bone_map:
		var mi: MeshInstance3D = meshes.get(n)
		if mi == null:
			push_error("Botmodel ontbreekt: " + n); continue
		if not state.fracture.shows_bone(n):
			mi.visible = false; mi.queue_free(); continue
		var bn: String = state.profile.bone_map[n]
		if not holders.has(bn):
			holders[bn] = _attach(bn, "Bot_" + bn.replace(".", "_"))
		mi.get_parent().remove_child(mi); mi.owner = null; (holders[bn] as Node3D).add_child(mi); mi.transform = Transform3D.IDENTITY; mi.skeleton = NodePath()
		mi.material_override = mus if n.begins_with("spieren") else null
		if not n.begins_with("spieren"):
			mi.set_surface_override_material(0, bm)
			if mi.mesh.get_surface_count() > 1:
				mi.set_surface_override_material(1, marrow)
		bones[n] = mi
	bones["spieren_onderarm"] = meshes["spieren_onderarm"]; (meshes["spieren_onderarm"] as MeshInstance3D).material_override = mus
	(meshes["skelet"] as MeshInstance3D).material_override = bm

## 0 = huid, 1 = spieren, 2 = botten (opleidingsmodus)
func set_layers(level: int) -> void:
	skin.set_shader_parameter("ghost", 0.0 if level == 0 else 1.0)
	for n: String in bones:
		(bones[n] as MeshInstance3D).visible = level > 0 and (not n.begins_with("spieren") or level == 1)
	(meshes["skelet"] as MeshInstance3D).visible = level == 2 and false

func set_arm(p: ArmPose, instant: bool = false) -> void:
	arm_pose = p
	_wrist_from = _wrist_now; _wrist_to = _target(p); _arm_t = 1.0 if instant else 0.0
	if instant:
		_wrist_now = _wrist_to; _solve_arm()

func _target(p: ArmPose) -> Vector3:
	var sh: Vector3 = pose.pos("upperarm01." + state.profile.side); var x: float = 1.0 if state.profile.side == "L" else -1.0
	match p:
		ArmPose.REST_TABLE: return Vector3(sh.x + x * 0.23, 0.795, sh.z + 0.395)
		ArmPose.RAISED: return Vector3(sh.x + x * 0.22, 0.955, sh.z + 0.40)
		ArmPose.SLING: return Vector3(sh.x - x * 0.15, sh.y - 0.145, sh.z + 0.205)
	return pose.pos("lowerleg01." + state.profile.side) + Vector3(0, 0.1, -0.15)

func _solve_arm() -> void:
	var s: String = state.profile.side; var x: float = 1.0 if s == "L" else -1.0
	var sh: Vector3 = pose.pos("upperarm01." + s)
	var pole: Vector3 = sh + (Vector3(x * 0.35, -0.6, -0.1) if arm_pose != ArmPose.SLING else Vector3(x * 0.25, -0.8, -0.25))
	var i: int = pose.b("upperarm01." + s)
	skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion()); i = pose.b("lowerarm01." + s); skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())
	pose.two_bone("upperarm01." + s, "lowerarm01." + s, "wrist." + s, _wrist_now, pole)
	var want: Vector3 = Vector3(0, 1, 0) if arm_pose != ArmPose.SLING else Vector3(x * 0.25, 0.15, 1.0)
	_dorsal_now = _dorsal_now.lerp(want.normalized(), 0.12 if _arm_t < 1.0 else 1.0).normalized()
	pose.twist("lowerarm01." + s, "wrist." + s, state.profile.dorsal, _dorsal_now)
	# pols volgt het distale fragment: zo ontstaat de zichtbare standsafwijking in de huid
	var w: int = pose.b("wrist." + s); var k: float = 0.55 if not state.summary.rigid_present else 0.15
	var f: Transform3D = FractureSystem.partial(frag_shown, state.profile.fracture_center, k)
	var rg: Transform3D = pose.rest_g[w]; var pg: Transform3D = pose.rest_g[skeleton.get_bone_parent(w)]
	var local: Transform3D = pg.affine_inverse() * (f * rg)
	skeleton.set_bone_pose_position(w, local.origin); skeleton.set_bone_pose_rotation(w, local.basis.get_rotation_quaternion())

func _process(delta: float) -> void:
	super(delta)
	if state == null:
		return
	if arm_pose == ArmPose.SLING and (walking() or _trans < 1.0):
		_wrist_to = _target(arm_pose); _wrist_now = _wrist_to if _arm_t >= 1.0 else _wrist_now
	if _arm_t < 1.0:
		_arm_t = minf(1.0, _arm_t + delta / 1.1); _wrist_now = _wrist_from.lerp(_wrist_to, smoothstep(0.0, 1.0, _arm_t))
	var target: Transform3D = state.fracture.fragment_transform(state.profile)
	frag_shown = FractureSystem.blend(frag_shown, target, state.profile.fracture_center, 1.0 - exp(-delta * 2.0))
	_solve_arm()
	pain_flash = maxf(0.0, pain_flash - delta * 0.55)
	_flex = lerpf(_flex, flex_target, 1.0 - exp(-delta * 4.0))
	relax_fingers(state.profile.side, _flex)
	if bones.has("radius_distaal"):
		(bones["radius_distaal"] as Node3D).transform = frag_shown
	# carpus volgt het radiusfragment; de polsdraaiing dekt een deel al
	expression["pijn"] = clampf(state.pain * 0.75 - 0.18 + pain_flash, 0.0, 1.0)
	expression["zorgen"] = clampf(state.anxiety * 0.9 - 0.15 - pain_flash, 0.0, 1.0)
	expression["glimlach"] = clampf(state.trust * 1.2 - 0.55 - state.pain, 0.0, 0.7)
	if _mood_t > 0.0:
		_mood_t -= delta; expression[_mood] = maxf(float(expression.get(_mood, 0.0)), 0.75)

var _mood: String = ""
var _mood_t: float = 0.0

func mood(m: String) -> void:
	_mood = m; _mood_t = 4.0

func react(p: float) -> void:
	pain_flash = maxf(pain_flash, p)

func sync_state() -> void:
	set_morph("zwelling", clampf(state.edema, 0.0, 1.3))
	for z: int in LimbProfile.ZONE_COUNT:
		var st: int = state.skin_stage[z]
		_zone_img.set_pixel(z % 4, z / 4, Color(clampf(st * 0.33, 0.0, 1.0), 1.0 if st >= 3 else 0.0, clampf(state.macerat * 1.3, 0.0, 1.0), state.zone_pressure[z]))
	_zone_tex.update(_zone_img)
	skin.set_shader_parameter("hematoma", state.hematoma); skin.set_shader_parameter("pallor", 1.0 - state.perfusion)
	cast_view.rebuild_all(); update_cover()

func set_heatmap(on: bool) -> void:
	skin.set_shader_parameter("heat_on", 1.0 if on else 0.0)
	if on:
		var m: PackedFloat32Array = PressureSimulation.cell_map(state.profile, state.cast, state.refresh_summary(), state.edema, state.settle)
		var im: Image = Image.create_from_data(state.profile.na, state.profile.nt, false, Image.FORMAT_RF, m.to_byte_array())
		skin.set_shader_parameter("heat_tex", ImageTexture.create_from_image(im))
	cast_view.set_transparent(on)

## Huid onder dekkend verband wordt niet getekend: niets kan door het gips heen steken.
func update_cover() -> void:
	var p: LimbProfile = state.profile; var cs: CastState = state.cast.state
	var d: PackedByteArray = PackedByteArray(); d.resize(p.nt * p.na)
	for l: CastState.Layer in cs.layers:
		if GameDatabase.material(l.material).ply_mm < 0.5 and l.material == &"zwachtel":
			continue
		for i: int in range(1, p.nt - 1):
			for j: int in p.na:
				var c: int = i * p.na + j
				if l.thickness[c] > 0.2 and l.thickness[c - p.na] > 0.2 and l.thickness[c + p.na] > 0.2 and cs.cut[c] == 0:
					d[c] = 255
	skin.set_shader_parameter("cover_tex", ImageTexture.create_from_image(Image.create_from_data(p.na, p.nt, false, Image.FORMAT_R8, d)))
	skin.set_shader_parameter("cover_on", 0.0 if cs.layers.is_empty() else 1.0)

## Vingertop (wereld) voor klik-onderzoek.
func fingertip(f: int) -> Vector3:
	return skeleton.global_transform * (skeleton.get_bone_global_pose(pose.b("finger%d-3.%s" % [f, state.profile.side])) * Vector3(0, 0.014, 0))
