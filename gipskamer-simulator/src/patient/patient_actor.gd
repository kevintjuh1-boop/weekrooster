class_name PatientActor
extends Character
## Visuele patient: koppelt PatientState aan houding, huid, botfragmenten en verband.

enum ArmPose { REST_TABLE, RAISED, SLING, LAP }

var state: PatientState
var limb: Node3D                       ## ruimte = rustpose van het skelet, vast aan de onderarm
var cast_view: CastView
var _turn_now: Quaternion = Quaternion.IDENTITY   ## stand van de onderarm bij een vastgezette elleboog
var _turn_set: bool = false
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
var crutches: Crutches
var loan: bool = false                 ## leenkrukken bij binnenkomst
var grip: float = 0.0                  ## 0 = krukken naast het lichaam (afstellen), 1 = handen op de greep
var grip_goal: float = 1.0
var _leg_k: float = 0.0                ## 0 = voet op de grond, 1 = been op de steun

## Kledingkleur per model; ook gebruikt voor wachtenden.
static func tint_of(m: StringName) -> Color:
	return Color(0.34, 0.45, 0.55) if m == &"patient_ria" else Color(0.44, 0.30, 0.36) if m == &"patient_els" else Color.WHITE

func setup(s: PatientState) -> void:
	state = s; cloth_tint = tint_of(s.case_def.model); outfit = Wardrobe.of(s); hair_own = Identity.hair(s.case_def, s.person_seed()) if s.generated else Color(0, 0, 0, 0); set_manner(absi(hash([s.person_seed(), "loop"])))
	load_model(s.case_def.model)
	skin = (meshes["lichaam"] as MeshInstance3D).material_override
	_skin_ranges(); var p: LimbProfile = s.profile
	limb = _attach(p.bone_name, "Limb")
	_setup_bones()
	cast_view = CastView.new(); limb.add_child(cast_view); cast_view.setup(s)
	_zone_img = Image.create(4, 5, false, Image.FORMAT_RGBAF); _zone_tex = ImageTexture.create_from_image(_zone_img); skin.set_shader_parameter("zone_tex", _zone_tex)
	var hi: Image = Image.create(8, 8, false, Image.FORMAT_RF); skin.set_shader_parameter("heat_tex", ImageTexture.create_from_image(hi))
	frag_shown = s.fracture.fragment_transform(p); bone_shown = s.fracture.bone_transform(p)
	_bend_k = _bend_free() if s.cast.state.is_empty() else 0.12; loan = p.leg and s.aid == &"" and s.pain > 0.5 and s.hours < 24.0
	moves = Movement.new(self)
	set_layers(0); sync_state(); update_crutches(); sit(); set_arm(ArmPose.SLING, true)

func _skin_ranges() -> void:
	var p: LimbProfile = state.profile
	for kv: Array in [["limb_span", p.limb_span], ["t_wrist", p.t_wrist], ["t_end", p.t_mcp], ["t0", p.t0], ["leg", 1.0 if p.leg else 0.0], ["t_break", p.t_fracture if p.shaft or InjurySites.near_joint(p.site) else -1.0], ["seg_t", Vector4(p.seg_t[0], p.seg_t[1], p.seg_t[2], p.seg_t[3])]]:
		skin.set_shader_parameter(kv[0], kv[1])

## Na een wissel tussen kort en lang gips: andere maten en de vaste stand van elleboog of knie.
func apply_profile() -> void:
	_skin_ranges(); _turn_set = false; cast_view._skin_e = -1.0; cast_view._skin = PackedFloat32Array(); cast_view.rebuild_all(); update_cover(); set_arm(arm_pose)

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

var _broken: Array[Array] = []         ## [node, BoneCutter.Piece]
var bone_shown: Transform3D = Transform3D.IDENTITY

func _raw_meshes() -> Dictionary:
	var r: Dictionary = {}
	for n: String in ["radius_gaaf", "ulna", "tibia", "fibula_gaaf"]:
		if meshes.has(n): r[n] = (meshes[n] as MeshInstance3D).mesh
	return r

func _setup_bones() -> void:
	var holders: Dictionary = {}; var cut: Dictionary = BoneCutter.pieces(state.case_def.model, _raw_meshes(), state.profile, state.case_def.fracture)
	var bm: StandardMaterial3D = StandardMaterial3D.new(); bm.albedo_color = Color(0.86, 0.80, 0.68); bm.roughness = 0.6; bm.subsurf_scatter_enabled = true; bm.subsurf_scatter_strength = 0.15
	var marrow: StandardMaterial3D = StandardMaterial3D.new(); marrow.albedo_color = Color(0.52, 0.16, 0.12); marrow.roughness = 0.8
	var mus: StandardMaterial3D = StandardMaterial3D.new(); mus.albedo_color = Color(0.50, 0.10, 0.08); mus.roughness = 0.38; mus.metallic_specular = 0.6
	for n: String in state.profile.bone_map:
		var mi: MeshInstance3D = meshes.get(n)
		if mi == null:
			push_error("Botmodel ontbreekt: " + n); continue
		if not state.fracture.shows_bone(n):
			mi.visible = false; mi.queue_free(); continue
		if cut.has(n):
			for x: BoneCutter.Piece in cut[n]:
				var pc: MeshInstance3D = MeshInstance3D.new(); pc.mesh = x.mesh; pc.visible = mi.visible; pc.set_surface_override_material(0, bm); (limb if state.profile.bone_map[n] == state.profile.bone_name else _holder(holders, state.profile.bone_map[n])).add_child(pc); bones["%s#%d" % [n, bones.size()]] = pc
				if x.mesh.get_surface_count() > 1: pc.set_surface_override_material(1, marrow)
				_broken.append([pc, x])
			mi.visible = false; mi.queue_free(); meshes.erase(n); continue
		var bn: String = state.profile.bone_map[n]
		_holder(holders, bn)
		mi.get_parent().remove_child(mi); mi.owner = null; (holders[bn] as Node3D).add_child(mi); mi.transform = Transform3D.IDENTITY; mi.skeleton = NodePath()
		mi.material_override = mus if n.begins_with("spieren") else null
		if not n.begins_with("spieren"):
			mi.set_surface_override_material(0, bm)
			if mi.mesh.get_surface_count() > 1:
				mi.set_surface_override_material(1, marrow)
		bones[n] = mi
	var sp: String = "spieren_onderbeen" if state.profile.leg else "spieren_onderarm"; bones[sp] = meshes[sp]; (meshes[sp] as MeshInstance3D).material_override = mus
	(meshes["skelet"] as MeshInstance3D).material_override = bm

func _holder(h: Dictionary, bn: String) -> Node3D:
	if not h.has(bn): h[bn] = _attach(bn, "Bot_" + bn.replace(".", "_"))
	return h[bn]

var _bend_k: float = 0.55              ## deel van de scheefstand dat in de huid zichtbaar is

func _bend_free() -> float: return 0.85 if state.profile.shaft else 0.55

## 0 = huid, 1 = spieren, 2 = botten (opleidingsmodus)
func set_layers(level: int) -> void:
	skin.set_shader_parameter("ghost", 0.0 if level == 0 else 1.0)
	for n: String in bones:
		(bones[n] as MeshInstance3D).visible = level > 0 and (not n.begins_with("spieren") or level == 1)
	(meshes["skelet"] as MeshInstance3D).visible = level == 2 and false

func set_arm(p: ArmPose, instant: bool = false) -> void:
	arm_pose = p
	if state.profile.leg:
		if instant: _leg_k = _leg_goal(); _solve_leg()
		return
	_wrist_from = _wrist_now; _wrist_to = _target(p); _arm_t = 1.0 if instant else 0.0
	if instant:
		_wrist_now = _wrist_to; _solve_arm()

## Draaiing van de borst ten opzichte van rechtop. Een arm in een doek zit vast aan de romp en draait dus helemaal mee.
func _torso() -> Basis:
	var i: int = pose.b("spine01"); return skeleton.get_bone_global_pose(i).basis.orthonormalized() * pose.rest_g[i].basis.orthonormalized().inverse()

var arm_out: float = 0.25          ## hoe ver de elleboog van de romp af staat in een doek

func _target(p: ArmPose) -> Vector3:
	var sh: Vector3 = pose.pos("upperarm01." + state.profile.side); var x: float = 1.0 if state.profile.side == "L" else -1.0
	if lying and sitting:
		match p:
			ArmPose.REST_TABLE: return Vector3(sh.x + x * 0.17, BED_HIP + 0.13, sh.z + 0.38)
			ArmPose.RAISED: return Vector3(sh.x + x * 0.17, BED_HIP + 0.27, sh.z + 0.39)
			ArmPose.SLING: return sh + _torso() * Vector3(-x * 0.15, -0.215, 0.185)   # achterover: onderarm op de buik, niet voor het gezicht
			ArmPose.LAP: return pose.pos("upperleg01." + state.profile.side) + Vector3(x * 0.055, 0.155, 0.13)
	match p:
		ArmPose.REST_TABLE: return Vector3(sh.x + x * 0.23, 0.795, sh.z + 0.395)
		ArmPose.RAISED: return Vector3(sh.x + x * 0.22, 0.955, sh.z + 0.40)
		ArmPose.SLING: return sh + _torso() * Vector3(-x * 0.15, -0.145, 0.205)
	return pose.pos("lowerleg01." + state.profile.side) + Vector3(x * 0.015, 0.155, -0.13)   # onderarm plat op het bovenbeen, ook met gips

func _leg_goal() -> float:
	if moves != null and moves.leg_hold >= 0.0: return moves.leg_hold
	return 1.0 if arm_pose in [ArmPose.REST_TABLE, ArmPose.RAISED] and sitting else 0.0

## Zittend been: van voet op de grond naar gestrekt op de steun. De enkel blijft in de stand van de rusthouding (haaks), zoals bij gipsen.
func _solve_leg() -> void:
	var s: String = state.profile.side; var x: float = 1.0 if s == "L" else -1.0; var k: float = smoothstep(0.0, 1.0, _leg_k)
	if sitting:
		for n: String in ["upperleg01.", "lowerleg01."]: skeleton.set_bone_pose_rotation(pose.b(n + s), skeleton.get_bone_rest(pose.b(n + s)).basis.get_rotation_quaternion())
		if lying:   # knie op een kussen, onderbeen vrij boven het bed
			pose.aim("upperleg01." + s, "lowerleg01." + s, Vector3(x * 0.10, -0.03, 1.0).normalized().slerp(Vector3(x * 0.15, 0.30, 1.0).normalized(), k))
			pose.aim("lowerleg01." + s, "foot." + s, Vector3(x * 0.04, -0.07, 1.0).normalized().slerp(Vector3(x * 0.10, -0.02, 1.0).normalized(), k))
		else: pose.aim("upperleg01." + s, "lowerleg01." + s, Vector3(x * 0.12, -0.03, 1.0).normalized().slerp(Vector3(x * 0.20, 0.05, 1.0).normalized(), k))
		if not lying: pose.aim("lowerleg01." + s, "foot." + s, Vector3(x * 0.01, -1.0, 0.06).normalized().slerp(Vector3(x * 0.14, -0.06, 1.0).normalized(), k))
		rest_arm(s)
	if state.profile.long: _fixed_knee(_long_seat(k) if sitting else Vector3(x * 0.05, -1.0, 0.24))
	_bend_joint("foot." + s)

func _toes(a: float) -> void:
	for f: int in range(1, 6):
		pose.curl("toe%d" % f, state.profile.side, a * 0.55, Vector3.RIGHT)

func _solve_arm() -> void:
	if state.profile.long: _solve_fixed_arm(); return
	_turn_set = false
	var s: String = state.profile.side; var x: float = 1.0 if s == "L" else -1.0
	var sh: Vector3 = pose.pos("upperarm01." + s)
	var pole: Vector3 = sh + (Vector3(x * 0.35, -0.6, -0.1) if arm_pose != ArmPose.SLING else _torso() * Vector3(x * arm_out, -0.8, -0.25))
	var i: int = pose.b("upperarm01." + s)
	skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion()); i = pose.b("lowerarm01." + s); skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())
	pose.two_bone("upperarm01." + s, "lowerarm01." + s, "wrist." + s, _wrist_now, pole)
	var want: Vector3 = Vector3(0, 1, 0) if arm_pose != ArmPose.SLING else _torso() * Vector3(x * 0.25, 0.15, 1.0)
	_dorsal_now = _dorsal_now.lerp(want.normalized(), 0.12 if _arm_t < 1.0 else 1.0).normalized()
	pose.twist("lowerarm01." + s, "wrist." + s, state.profile.dorsal, _dorsal_now)
	_bend_joint("wrist." + s)

## Elleboog zit haaks vast: de hele arm beweegt als een stuk vanuit de schouder.
func _solve_fixed_arm() -> void:
	var p: LimbProfile = state.profile; var s: String = p.side; var x: float = 1.0 if s == "L" else -1.0
	var on_table: bool = sitting and not walking() and _trans >= 1.0 and arm_pose in [ArmPose.REST_TABLE, ArmPose.RAISED]
	var up: Vector3 = Vector3(-x * 0.10, 1.0, -0.42) if on_table else Vector3(-x * 0.06, 1.0, -0.10); var fwd: Vector3 = Vector3(x * 0.22, 0.0, 1.0) if on_table else Vector3(-x * 0.62, 0.10, 0.78)
	up = up.normalized(); fwd = (fwd - up * fwd.dot(up)).normalized(); var f0: Vector3 = (p.fold - p.axis * p.fold.dot(p.axis)).normalized()
	var goal: Quaternion = (Basis(fwd, up, fwd.cross(up)) * Basis(p.axis, f0, p.axis.cross(f0)).inverse()).get_rotation_quaternion()
	_turn_now = _turn_now.slerp(goal, 1.0 - exp(-get_process_delta_time() * 4.0)) if _turn_set else goal; _turn_set = true
	var tr: Basis = Basis.IDENTITY if on_table else _torso(); _set_global("upperarm01." + s, tr * Basis(_turn_now) * _rom_share(on_table) * _upper()); _set_global("lowerarm01." + s, tr * Basis(_turn_now) * _rom_share(on_table)); _bend_joint("wrist." + s)
	_wrist_now = pose.pos("wrist." + s); _dorsal_now = tr * (_turn_now * (_rom_share(on_table) * p.dorsal))

## Zet een bot op een draaiing in skeletruimte ten opzichte van zijn rusthouding.
func _set_global(n: String, b: Basis) -> void:
	var i: int = pose.b(n); var pg: Basis = skeleton.get_bone_global_pose(skeleton.get_bone_parent(i)).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(i, (pg.inverse() * b * pose.rest_g[i].basis.orthonormalized()).get_rotation_quaternion())

## Knie zit licht gebogen vast: het onderbeen volgt het bovenbeen star.
func _fixed_knee(thigh: Vector3) -> void:
	var s: String = state.profile.side; var i: int = pose.b("upperleg01." + s); skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())
	pose.aim("upperleg01." + s, "lowerleg01." + s, thigh.normalized()); var h: Basis = skeleton.get_bone_global_pose(i).basis.orthonormalized() * pose.rest_g[i].basis.orthonormalized().inverse()
	_set_global("lowerleg01." + s, h * _upper().inverse())

func sit() -> void:
	super()
	if state != null and state.profile.leg and state.profile.long: _fixed_knee(_long_seat(0.0))

func stand() -> void:
	super()
	if state != null and state.profile.leg and state.profile.long: _fixed_knee(Vector3(0.05 if state.profile.side == "L" else -0.05, -1.0, 0.24))
	elif not foot_lift.is_empty():   # de dikke zool staat op de vloer, dus de knie iets gebogen; de voet zo ver naar voren dat het onderbeen recht blijft
		var s: String = state.profile.side; var hip: Vector3 = pose.pos("upperleg01." + s); pose.two_bone("upperleg01." + s, "lowerleg01." + s, "foot." + s, pose.rest_pos("foot." + s) + Vector3(0, float(foot_lift[s]), sqrt(2.0 * (pose.pos("lowerleg01." + s) - hip).length() * float(foot_lift[s]))), hip + Vector3(0, -0.4, 1.0)); pose.aim("foot." + s, "toe2-1." + s, (pose.rest_pos("toe2-1." + s) - pose.rest_pos("foot." + s)).normalized())

func _long_seat(k: float) -> Vector3:
	var more: float = maxf(0.0, _rom_deg() - 20.0) * 0.5 if RomBrace.kind_of(state.cast.state) == &"rom_knie" else 0.0   # verder buigen: knie omhoog, hiel schuift bij
	if lying: return Vector3(0.10 if state.profile.side == "L" else -0.10, tan(atan(lerpf(0.06, 0.30, k)) + deg_to_rad(more)), 1.0)
	var x: float = 1.0 if state.profile.side == "L" else -1.0; return Vector3(x * lerpf(0.12, 0.20, k), tan(atan(lerpf(-0.22, 0.14, k)) + deg_to_rad(more * k)), 1.0)

## Pols of enkel volgt het losse botstuk: zo ontstaat de zichtbare standsafwijking in de huid.
func _bend_joint(bone: String) -> void:
	if state.profile.shaft: bone = "lowerleg02." + state.profile.side if state.profile.leg else "lowerarm02." + state.profile.side
	var w: int = pose.b(bone); var k: float = _bend_k
	var f: Transform3D = FractureSystem.partial(frag_shown, state.profile.fracture_center, k)
	var rg: Transform3D = pose.rest_g[w]; var pg: Transform3D = pose.rest_g[skeleton.get_bone_parent(w)]
	var local: Transform3D = pg.affine_inverse() * (f * rg)
	skeleton.set_bone_pose_position(w, local.origin); skeleton.set_bone_pose_rotation(w, local.basis.get_rotation_quaternion())

func _process(delta: float) -> void:
	super(delta)
	if state == null:
		return
	moves.pre(delta)
	if arm_pose == ArmPose.SLING and not state.profile.leg:
		_wrist_to = _target(arm_pose); _wrist_now = _wrist_to if _arm_t >= 1.0 else _wrist_now
	if _arm_t < 1.0:
		_arm_t = minf(1.0, _arm_t + delta / 1.1); _wrist_now = _wrist_from.lerp(_wrist_to, smoothstep(0.0, 1.0, _arm_t))
	_bend_k = move_toward(_bend_k, _bend_free() if state.cast.state.is_empty() else 0.12, delta * 0.7)   # zodra er verband omgaat houdt men de hand of voet recht
	var target: Transform3D = state.fracture.fragment_transform(state.profile)
	frag_shown = FractureSystem.blend(frag_shown, target, state.profile.fracture_center, 1.0 - exp(-delta * 2.0))
	if state.profile.leg:
		if _trans >= 1.0 and not walking(): _leg_k = move_toward(_leg_k, _leg_goal(), delta / 1.1)
		if not sitting and _trans >= 1.0: _leg_k = 0.0
		if _trans >= 1.0: _solve_leg()
		else: _bend_joint("foot." + state.profile.side)
		if stairs != null: stairs.pose(delta)
		elif crutches != null and not walking(): _hold_crutches(delta)
	else: _solve_arm()
	_rom_step(delta)
	pain_flash = maxf(0.0, pain_flash - delta * 0.55)
	if _point_t > 0.0 or _point_k > 0.0: _point(delta)
	_solve_mates(); _hide_web()
	if _fist_t > 0.0: _fist_t = maxf(0.0, _fist_t - delta); flex_target = lerpf(0.18, 1.25 * state.finger_mobility, sin(_fist_t / 2.4 * PI))
	_flex = lerpf(_flex, flex_target, 1.0 - exp(-delta * 4.0))
	if state.profile.leg: _toes(_flex - 0.12)
	else: relax_fingers(state.profile.side, _flex)
	moves.post(delta)
	for n: String in ["radius_distaal", "radius_distaal_groei", "fibula_distaal"]:
		if bones.has(n): (bones[n] as Node3D).transform = frag_shown
	if not _broken.is_empty():
		bone_shown = FractureSystem.blend(bone_shown, state.fracture.bone_transform(state.profile), state.profile.fracture_center, 1.0 - exp(-delta * 2.0))
		var bx: Transform3D = FractureSystem.partial(bone_shown, state.profile.fracture_center, _bend_k) if state.profile.shaft and state.fracture.carries() else bone_shown
		for x: Array in _broken: (x[0] as Node3D).transform = bx * (x[1] as BoneCutter.Piece).extra if (x[1] as BoneCutter.Piece).moves else (x[1] as BoneCutter.Piece).extra
	# carpus volgt het radiusfragment; de polsdraaiing dekt een deel al
	expression["pijn"] = maxf(moves.pain, clampf(state.pain * 0.75 - 0.18 + pain_flash, 0.0, 1.0))
	expression["zorgen"] = maxf(moves.worry, clampf(state.anxiety * 0.9 - 0.15 - pain_flash, 0.0, 1.0))
	expression["glimlach"] = clampf(state.trust * 1.2 - 0.55 - state.pain, 0.0, 0.7)
	if _mood_t > 0.0:
		_mood_t -= delta; expression[_mood] = maxf(float(expression.get(_mood, 0.0)), 0.75)

# ------------------------------------------------------------------ zware val: de andere gewonde ledematen
class Mate extends RefCounted:
	var state: PatientState
	var holder: Node3D
	var view: CastView

var mates: Array[Mate] = []

## Toont het verband om de andere ledematen; onderzoeken en gipsen kan alleen aan het actieve ledemaat.
func set_mates(list: Array[PatientState]) -> void:
	for m: PatientState in list:
		var x: Mate = Mate.new(); x.state = m; x.holder = _attach(m.profile.bone_name, "Ook_" + m.limb_key); x.view = CastView.new(); x.holder.add_child(x.view); x.view.setup(m); x.view.rebuild_all(); mates.append(x)
		var wv: WalkerView = WalkerView.for_state(m, x.view)
		if wv != null: x.holder.add_child(wv)
		if wv is RomBraceView: (wv as RomBraceView).set_angle(rom_rest(m))
	_solve_mates()

func mate_point(i: int) -> Vector3:
	var m: Mate = mates[i]; return m.holder.global_transform * m.state.profile.axis_point(m.state.profile.t_wrist)

## Dezelfde houdingsregels als voor het actieve ledemaat, met tijdelijk een andere toestand.
var _web_on: bool = false

## Met de duim in het gips zit ook de huid in de plooi tussen duim en hand in het gips.
func _hide_web() -> void:
	var inv: Array[Projection] = []; var mid: PackedVector4Array = PackedVector4Array(); var end: PackedVector4Array = PackedVector4Array(); var rim: PackedVector4Array = PackedVector4Array(); var views: Array[CastView] = [cast_view]
	for m: Mate in mates: views.append(m.view)
	for v: CastView in views:
		var w: Array[Vector4] = v.spica_skin()
		if not w.is_empty() and mid.size() < 2: inv.append(Projection(v.global_transform.affine_inverse())); mid.append(w[0]); end.append(w[1]); rim.append(w[2])
	if mid.is_empty() and not _web_on: return
	_web_on = not mid.is_empty()
	while mid.size() < 2: inv.append(Projection.IDENTITY); mid.append(Vector4.ZERO); end.append(Vector4.ZERO); rim.append(Vector4.ZERO)
	skin.set_shader_parameter("spica_inv", inv); skin.set_shader_parameter("spica_mid", mid); skin.set_shader_parameter("spica_end", end); skin.set_shader_parameter("spica_rim", rim)

func _solve_mates() -> void:
	if mates.is_empty(): return
	var keep: Array = [state, arm_pose, _wrist_now, _dorsal_now, _arm_t, _turn_now, _turn_set, frag_shown, _bend_k, _leg_k]
	for m: Mate in mates:
		state = m.state; frag_shown = state.fracture.fragment_transform(state.profile); _bend_k = _bend_free() if state.cast.state.is_empty() else 0.12; _arm_t = 1.0; _turn_set = false; _leg_k = 0.0
		if state.profile.leg:
			if state.profile.long and sitting: _fixed_knee(_long_seat(0.0))
			_bend_joint("foot." + state.profile.side)
		else:
			arm_pose = ArmPose.SLING if state.aid != &"" or not sitting else ArmPose.LAP; _wrist_now = _target(arm_pose); _solve_arm(); relax_fingers(state.profile.side, 0.25)
	state = keep[0]; arm_pose = keep[1]; _wrist_now = keep[2]; _dorsal_now = keep[3]; _arm_t = keep[4]; _turn_now = keep[5]; _turn_set = keep[6]; frag_shown = keep[7]; _bend_k = keep[8]; _leg_k = keep[9]

signal strained                        ## een stijf gewricht trekt aan het einde van de beweging
var moves: Movement
var _rubbing: bool = false
var _point_t: float = 0.0
var _point_k: float = 0.0
var _fist_t: float = 0.0

## Vuist maken en weer openen (of tenen buigen).
func make_fist() -> void: _fist_t = 2.4

## Met de vrije hand aanwijzen waar het pijn doet.
func point_at_pain() -> void: _point_t = 3.2; _rubbing = false

## Over de zere arm of het bovenbeen wrijven.
func rub() -> void:
	if _point_t <= 0.0 and _point_k <= 0.0: _point_t = 4.4; _rubbing = true

func _point(delta: float) -> void:
	_point_t = maxf(0.0, _point_t - delta); _point_k = move_toward(_point_k, 1.0 if _point_t > 0.0 else 0.0, delta / 0.8)
	if not sitting or _trans < 1.0 or walking(): _point_k = 0.0; return
	var s: String = "R" if state.profile.side == "L" else "L"; var x: float = 1.0 if s == "L" else -1.0; var k: float = smoothstep(0.0, 1.0, _point_k)
	var old: Array[Quaternion] = []; var ids: Array[int] = [pose.b("upperarm01." + s), pose.b("lowerarm01." + s)]
	rest_arm(s)
	for i: int in ids: old.append(skeleton.get_bone_pose_rotation(i))
	if k <= 0.0: return
	for i: int in ids: skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())
	var sh: Vector3 = pose.pos("upperarm01." + s); var goal: Vector3 = limb_xf() * state.profile.axis_point(state.profile.t_fracture) + Vector3(x * 0.05, 0.11, 0.0)
	if _rubbing:
		var p: LimbProfile = state.profile; var u: float = 0.5 + 0.5 * sin(_point_t * 4.2); goal = limb_xf() * p.axis_point(lerpf(p.t_base + 0.05, p.t_base + 0.13, u)) + Vector3(x * 0.02, 0.085, 0.0) if not p.leg else pose.pos("lowerleg01." + p.side) + Vector3(0, 0.10, lerpf(-0.14, -0.04, u))
	pose.two_bone("upperarm01." + s, "lowerarm01." + s, "wrist." + s, sh + (goal - sh).limit_length(0.50), sh + Vector3(x * 0.5, -0.4, -0.1))
	for i: int in 2: skeleton.set_bone_pose_rotation(ids[i], old[i].slerp(skeleton.get_bone_pose_rotation(ids[i]), k))
	if _rubbing: relax_fingers(s, lerpf(0.25, 0.32, k)); return
	relax_fingers(s, lerpf(0.25, 0.75, k)); pose.curl("finger2", s, 0.05 * k + 0.2 * (1.0 - k), finger_axis(s))

var _mood: String = ""
var _mood_t: float = 0.0

func mood(m: String) -> void:
	_mood = m; _mood_t = 4.0

func react(p: float) -> void:
	pain_flash = maxf(pain_flash, p)

func sync_state(now: bool = true) -> void:
	set_morph("zwelling", clampf(state.edema, 0.0, 1.3) * (0.3 if state.profile.shaft else 0.12 if InjurySites.near_joint(state.profile.site) else 0.6 if state.profile.site != &"" else 1.0)); skin.set_shader_parameter("shaft_swell", clampf(state.edema, 0.0, 1.3) * (0.0075 if state.profile.leg else 0.0048) if state.profile.shaft or InjurySites.near_joint(state.profile.site) else 0.0)
	for z: int in 20:   # de huidkaart in de shader kent alleen onderarm/onderbeen en hand/voet
		var st: int = state.skin_stage[z]
		_zone_img.set_pixel(z % 4, z / 4, Color(clampf(st * 0.33, 0.0, 1.0), 1.0 if st >= 3 else 0.0, clampf(state.macerat * 1.3, 0.0, 1.0), state.zone_pressure[z]))
	_zone_tex.update(_zone_img)
	skin.set_shader_parameter("hematoma", state.hematoma); skin.set_shader_parameter("pallor", 1.0 - state.perfusion)
	if now: cast_view.rebuild_all()
	else: cast_view.queue_all()
	update_cover(); _update_walker()

func set_heatmap(on: bool) -> void:
	skin.set_shader_parameter("heat_on", 1.0 if on else 0.0)
	if on:
		var m: PackedFloat32Array = PressureSimulation.cell_map(state.profile, state.cast, state.refresh_summary(), state.edema, state.settle)
		var im: Image = Image.create_from_data(state.profile.na, state.profile.nt, false, Image.FORMAT_RF, m.to_byte_array())
		skin.set_shader_parameter("heat_tex", ImageTexture.create_from_image(im))
	cast_view.set_transparent(on)

## Huid onder dekkend verband wordt niet getekend: niets kan door het gips heen steken.
func update_cover() -> void:
	skin.set_shader_parameter("cover_on", 0.0 if state.cast.state.layers.is_empty() else 1.0)
	if not is_inside_tree() or (DisplayServer.get_name() == "headless" and not OS.get_cmdline_user_args().has("achtergrond")): _show_cover(_cover_data(state.profile, state.cast.state)); return
	_cover_again = _cover_task >= 0
	if not _cover_again: var cs: CastState = state.cast.state.copy(); var p: LimbProfile = state.profile; _cover_task = WorkerThreadPool.add_task(func() -> void: _show_cover.call_deferred(_cover_data(p, cs)))

var _cover_task: int = -1

## De achtergrondtaak gebruikt deze patient; nooit weggaan voordat hij klaar is, anders crasht het spel.
func _exit_tree() -> void:
	if _cover_task >= 0: WorkerThreadPool.wait_for_task_completion(_cover_task); _cover_task = -1

var _cover_again: bool = false

## Huid mag alleen weg waar het verband haar ruim bedekt; bij randen en duim blijft een strook staan, anders lijkt ze afgescheurd.
static func _cover_data(p: LimbProfile, cs: CastState) -> PackedByteArray:
	var d: PackedByteArray = PackedByteArray(); d.resize(p.nt * p.na)
	for l: CastState.Layer in cs.layers:
		if GameDatabase.material(l.material).ply_mm < 0.5 and l.material == &"zwachtel":
			continue
		var k: int = 3 * p.na
		for c: int in range(p.na, (p.nt - 3) * p.na):
			if l.thickness[c] > 0.2 and l.thickness[c - p.na] > 0.2 and l.thickness[c + k] > 0.2 and cs.cut[c] == 0 and p.thumb_sd[c] > 0.0035 and p.row_t(c / p.na) < l.trim_b - 0.006:
				d[c] = 255
	return d

func _show_cover(d: PackedByteArray) -> void:
	if _cover_task >= 0: WorkerThreadPool.wait_for_task_completion(_cover_task); _cover_task = -1
	skin.set_shader_parameter("cover_tex", ImageTexture.create_from_image(Image.create_from_data(state.profile.na, state.profile.nt, false, Image.FORMAT_R8, d)))
	if _cover_again: update_cover()
	else: skin.set_shader_parameter("pull", Vector2(9, 9))

## Vingertop (wereld) voor klik-onderzoek.
func fingertip(f: int) -> Vector3:
	if state.profile.leg: return skeleton.global_transform * (skeleton.get_bone_global_pose(pose.b("toe%d-%d.%s" % [f, 2 if f == 1 else 3, state.profile.side])) * Vector3(0, 0.013, 0))
	return skeleton.global_transform * (skeleton.get_bone_global_pose(pose.b("finger%d-3.%s" % [f, state.profile.side])) * Vector3(0, 0.014, 0))

# ------------------------------------------------------------------ walker en krukken
var _walker: WalkerView

func _update_walker() -> void:
	if _walker != null: _walker.queue_free(); _walker = null
	foot_lift = {}
	_walker = WalkerView.for_state(state, cast_view)
	if _walker != null: limb.add_child(_walker)
	if _walker != null and _walker.sole_half > 0.0: foot_lift = {state.profile.side: clampf((meshes["schoenen"] as MeshInstance3D).mesh.get_aabb().position.y - _walker.lowest, 0.0, 0.06) if meshes.has("schoenen") else 0.03}

# ------------------------------------------------------------------ scharnierbrace
var rom_deg: float = 0.0               ## huidige stand van het gewricht in de brace
var rom_seen: StringName = &""
var _own: PatientState                 ## bij een zware val wisselt state even naar een ander ledemaat
var _rom_t: float = -1.0
const ROM_TURN: float = 3.4            ## seconden voor een keer heen en terug

## Laat de patient twee keer van aanslag tot aanslag bewegen.
func play_rom() -> void: _rom_t = 0.0

func rom_playing() -> bool: return _rom_t >= 0.0

static func rom_rest(s: PatientState) -> float:
	var c: CastState = s.cast.state; var k: StringName = RomBrace.kind_of(c); return clampf(float(RomBrace.KINDS[k]["gips"]), c.rom.x, c.rom.y) if k != &"" else 0.0

func _rom_deg() -> float: return rom_deg if state == _own else rom_rest(state)

func _rom_basis(part: float = 1.0) -> Basis:
	var k: StringName = RomBrace.kind_of(state.cast.state)
	if k == &"" or not state.profile.long: return Basis.IDENTITY
	var h: Array[Vector3] = RomBraceView.hinge_of(state.profile, k); return Basis(h[1], deg_to_rad(_rom_deg() - float(RomBrace.KINDS[k]["gips"])) * part)

## Stand van bovenarm of bovenbeen ten opzichte van het stuk eronder.
func _upper() -> Basis: return _rom_basis() * state.profile.upper

## Buigen doet de onderarm; bij strekken op tafel komt vooral de bovenarm naar voren.
func _rom_share(on_table: bool) -> Basis:
	return _rom_basis(-0.15 if on_table and _rom_deg() < 90.0 else -1.0)

func _rom_step(delta: float) -> void:
	_own = state; var c: CastState = state.cast.state; var k: StringName = RomBrace.kind_of(c)
	if k == &"": rom_seen = &""; _rom_t = -1.0; return
	var goal: float = rom_rest(state)
	if rom_seen != k: rom_seen = k; rom_deg = float(RomBrace.KINDS[k]["gips"])
	if _rom_t >= 0.0:
		_rom_t += delta; goal = lerpf(c.rom.x, c.rom.y, 0.5 - 0.5 * cos(_rom_t / ROM_TURN * TAU)); moves.pain = maxf(moves.pain, state.pain * 0.5 * (1.0 - RomBrace.support(state, k)))
		if _rom_t > ROM_TURN * 2.0: _rom_t = -1.0
	rom_deg = move_toward(rom_deg, goal, delta * 130.0)
	if k == &"rom_enkel": var h: Array[Vector3] = RomBraceView.hinge_of(state.profile, k); pose.rotate_global("foot." + state.profile.side, Quaternion((limb_xf().basis * h[1]).normalized(), deg_to_rad(rom_deg)))
	if _walker is RomBraceView: (_walker as RomBraceView).set_angle(rom_deg)

var stairs: StairPractice             ## oefent nu op de trap

## Krukken tonen als de patient ze heeft (eigen of geleend).
func update_crutches() -> void:
	var want: bool = state.profile.leg and (state.aid == &"krukken" or loan)
	if want and crutches == null: 
		crutches = Crutches.new(); add_child(crutches); var r: float = Crutches.arm_radius([meshes.get("kleding"), meshes.get("lichaam")], pose.rest_pos("wrist.R"), pose.rest_pos("lowerarm01.R"))
		if r > 0.02: crutches.fit = clampf((r + 0.009) / 0.055, 0.75, 1.35)
	elif not want and crutches != null: crutches.queue_free(); crutches = null

## Hoogte van de polsplooi bij hangende armen: daar hoort de greep.
func wrist_height() -> float:
	return pose.rest_pos("upperarm01.L").y - (pose.rest_pos("lowerarm01.L") - pose.rest_pos("upperarm01.L")).length() * 0.985 - (pose.rest_pos("wrist.L") - pose.rest_pos("lowerarm01.L")).length() * 0.97

func grip_height() -> float:
	return wrist_height() + (0.0 if loan else state.crutch_cm * 0.01)

func rise() -> void:
	if sitting: transition(stand)

func _hold_crutches(delta: float) -> void:
	crutches.mode("stoel" if sitting else "staan")
	if sitting:   # tegen de stoel gezet, aan de vrije kant
		var x: float = -1.0 if state.profile.side == "L" else 1.0
		var o: float = 0.10 if lying else 0.0   # naast het bed staan ze rechter
		for i: int in 2: crutches.place(i, Vector3(x * (0.50 + o + 0.07 * i), 0.0, 0.10), Vector3(x * (0.40 + o * 1.4 + 0.07 * i), grip_height(), -0.22))
		return
	grip = move_toward(grip, grip_goal, delta / 0.7); var k: float = smoothstep(0.0, 1.0, grip); var h: float = grip_height()
	for i: int in 2:
		var x: float = 1.0 if i == 0 else -1.0; var tip: Vector3 = Vector3(x * lerpf(0.36, 0.31, k), 0.0, lerpf(0.02, 0.20, k)); var hand: Vector3 = Vector3(x * lerpf(0.36, 0.265, k), h, lerpf(0.02, 0.055, k))
		crutches.place(i, tip, tip + (hand - tip).normalized() * h); _hand_to(i, k)

## Hand op de greep van kruk i: de palm rust erop, de knokkels wijzen naar voren, de vingers sluiten eromheen en de onderarm loopt door de manchet.
func _hand_to(i: int, k: float) -> void:
	var s: String = "L" if i == 0 else "R"; var x: float = 1.0 if i == 0 else -1.0; var ids: Array[int] = [pose.b("upperarm01." + s), pose.b("lowerarm01." + s), pose.b("lowerarm02." + s), pose.b("wrist." + s)]
	for q: int in ids: skeleton.set_bone_pose_rotation(q, skeleton.get_bone_rest(q).basis.get_rotation_quaternion())
	var sh: Vector3 = pose.pos("upperarm01." + s); var fw: Vector3 = crutches.top[i].basis.z; var low_: Array[Quaternion] = []
	if k < 1.0:   # hangende arm
		pose.two_bone("upperarm01." + s, "lowerarm01." + s, "wrist." + s, Vector3(sh.x + x * 0.05, wrist_height(), sh.z + 0.04), sh + Vector3(x * 0.25, -0.35, -0.6))
		for q: int in ids: low_.append(skeleton.get_bone_pose_rotation(q)); skeleton.set_bone_pose_rotation(q, skeleton.get_bone_rest(q).basis.get_rotation_quaternion())
	var pr: Callable = pose.rest_pos; var len_h: float = ((pr.call("finger3-1." + s) as Vector3) - (pr.call("wrist." + s) as Vector3)).length(); var row: Vector3 = (pr.call("finger2-1." + s) as Vector3) - (pr.call("finger5-1." + s) as Vector3)
	var dir: Vector3 = (Vector3(x * 0.62, -0.80, 0.06)).normalized(); dir = (dir - fw * dir.dot(fw) * 0.6).normalized(); var back: Vector3 = fw.cross(dir).normalized() * x   # handrug: naar buiten en boven
	if back.x * x < 0.0: back = -back
	var goal: Vector3 = crutches.handle(i) - dir * len_h * 0.78 + back * 0.031
	pose.two_bone("upperarm01." + s, "lowerarm01." + s, "wrist." + s, goal, sh + Vector3(x * 0.16, -0.5, -0.9))
	pose.twist("lowerarm02." + s, "wrist." + s, row, fw); pose.aim("wrist." + s, "finger3-1." + s, dir); pose.twist("wrist." + s, "finger3-1." + s, row, fw)
	crutches.follow(i, pose.pos("wrist." + s), pose.pos("lowerarm01." + s))
	if k < 1.0:
		for q: int in 4: skeleton.set_bone_pose_rotation(ids[q], low_[q].slerp(skeleton.get_bone_pose_rotation(ids[q]), k))
	relax_fingers(s, 0.3)
	for f: int in range(2, 6):   # om de greep heen: eerst de knokkel, dan de twee kootjes erachter
		pose.curl("finger%d" % f, s, lerpf(0.3, 0.95, k), finger_axis(s)); pose.curl("finger%d" % f, s, lerpf(0.3, 1.30, k), finger_axis(s), 2)
	pose.curl("finger1", s, 0.35 * k, finger_axis(s), 2)
	_thumb_round(s, i, k)

## Duim aan de binnenkant om de greep: elk kootje komt met zijn eind op de omtrek van de greep uit.
func _thumb_round(s: String, i: int, k: float) -> void:
	var fw: Vector3 = crutches.top[i].basis.z; var o: Vector3 = crutches.handle(i); var side: float = -1.0 if s == "L" else 1.0
	for q: int in [2, 3]:
		var n: String = "finger1-%d.%s" % [q, s]; var id: int = pose.b(n); var old: Quaternion = skeleton.get_bone_pose_rotation(id); var p: Vector3 = pose.pos(n) - o; p -= fw * p.dot(fw)
		var l: float = (pose.rest_pos("finger1-3." + s) - pose.rest_pos("finger1-2." + s)).length() * (1.0 if q == 2 else 0.75); var r: float = THUMB_R if q == 2 else THUMB_R - 0.003
		var c: float = clampf((p.length_squared() + r * r - l * l) / (2.0 * p.length() * r), -0.9, 1.0)
		var to: Vector3 = p.normalized().rotated(fw, acos(c) * -side) * r; var dir: Vector3 = (to - p).normalized()
		if q == 2: pose.aim(n, "finger1-3." + s, dir)
		else: pose.rotate_global(n, Quaternion((pose.pos("finger1-3." + s) - pose.pos("finger1-2." + s)).normalized(), dir))
		skeleton.set_bone_pose_rotation(id, old.slerp(skeleton.get_bone_pose_rotation(id), k))

const THUMB_R: float = 0.029   ## greep plus halve duim

func _gait() -> void:
	if not state.profile.leg: super(); return
	if crutches == null: _limp(); return
	crutches.mode("lopen"); stand(); var g: Dictionary = gait; var ri: int = pose.b("root"); var bad: String = state.profile.side; var good: String = "R" if bad == "L" else "L"; var h: float = grip_height()
	# stap 1: krukken en het zere been naar voren; stap 2: het goede been erlangs
	var sup: float = clampf(sin((_phase - 0.52) * TAU), 0.0, 1.0)
	skeleton.set_bone_pose_position(ri, skeleton.get_bone_rest(ri).origin + Vector3((-0.02 if bad == "L" else 0.02) * (1.0 - sup), -0.03 + 0.018 * sup * float(g["veer"]), 0.0)); _lean(float(g["buig"]) + 0.05 * sin(_phase * TAU + 0.6))
	var st: Callable = func(ph: float, a: float, b: float, lift: float) -> Vector2:   # x = plaats naar voren, y = hoogte
		if ph < 0.6: return Vector2(lerpf(a, b, ph / 0.6), 0.0)
		var k: float = (ph - 0.6) / 0.4; var m: float = (b - a) / 0.6 * 0.4   # vertrekt en landt zonder snelheid ten opzichte van de vloer
		return Vector2(lerpf(b, a, smoothstep(0.0, 1.0, k)) + m * k * (1.0 - k) * (1.0 - 2.0 * k), lift * pow(sin(k * PI), 2.0))
	var L: float = stride * 0.6; var reach: float = g["reik"]; var fo: Vector2 = st.call(_phase, g["voet"], float(g["voet"]) - L, g["til"]); var load_foot: bool = g["steun"]
	for s: String in ["L", "R"]:
		var x: float = 1.0 if s == "L" else -1.0; var an: Vector3 = pose.rest_pos("foot." + s); var hip: Vector3 = pose.pos("upperleg01." + s); var i: int = 0 if s == "L" else 1
		var off: float = 0.45 if not g["omenom"] else 0.58 if s == good else 0.08; var cr: Vector2 = st.call(fposmod(_phase + off, 1.0), reach, reach - L, 0.05)
		if s == good:
			pose.two_bone("upperleg01." + s, "lowerleg01." + s, "foot." + s, Vector3(an.x * 0.7, an.y + fo.y, an.z + fo.x), hip + Vector3(x * 0.05, -0.4, 1.0))
			pose.aim("foot." + s, "toe2-1." + s, (pose.rest_pos("toe2-1." + s) - pose.rest_pos("foot." + s)).normalized())
		elif load_foot:   # het zere been mag mee steunen: voet neerzetten tussen de krukken
			var bf: Vector2 = st.call(fposmod(_phase + (0.5 if g["omenom"] else 0.47), 1.0), reach - 0.20, reach - 0.20 - L, 0.045)
			pose.two_bone("upperleg01." + s, "lowerleg01." + s, "foot." + s, Vector3(an.x, an.y + maxf(0.012, float(foot_lift.get(s, 0.0))) + bf.y, an.z + bf.x), hip + Vector3(x * 0.05, -0.4, 1.0))
			if state.profile.long: _fixed_knee(Vector3(x * 0.04, -1.0, bf.x * 0.8))
			_bend_joint("foot." + s)
		else:   # zere been blijft van de grond
			pose.two_bone("upperleg01." + s, "lowerleg01." + s, "foot." + s, Vector3(an.x, an.y + 0.10, an.z + 0.12 + cr.x * 0.35), hip + Vector3(x * 0.05, -0.4, 1.0))
			if state.profile.long: _fixed_knee(Vector3(x * 0.04, -1.0, 0.40 + cr.x * 0.25))
			_bend_joint("foot." + s)
		var tip: Vector3 = Vector3(x * float(g["wijd"]), cr.y, cr.x); crutches.place(i, tip, tip + (Vector3(x * 0.265, h, 0.03 + cr.x * 0.16) - tip).normalized() * h); _hand_to(i, 1.0)

## Eigen manier van lopen met krukken. Wie ze net heeft loopt klein en voorzichtig en kijkt naar de grond; na een paar dagen gaat het vlotter.
var gait: Dictionary = {}

func _pick_gait() -> void:
	var r: RandomNumberGenerator = RandomNumberGenerator.new(); r.seed = absi(hash([state.seed_value, "krukkenloop"])); var used: bool = state.aid_hours > 72.0; var hurt: float = clampf(state.pain, 0.0, 1.0); var worry: float = state.anxiety
	var may: bool = state.cast.state.sole or (state.hours > 24.0 * 35.0 and hurt < 0.35)   # loopzool of (bijna) genezen: het been mag mee steunen
	var bold: float = clampf(r.randf() * 0.8 + (0.35 if used else 0.0) - hurt * 0.3 - worry * 0.25, 0.0, 1.0); var step: float = lerpf(0.52, 1.0, bold)
	gait = {"steun": may, "omenom": may and r.randf() < 0.5, "soort": "steunend" if may else "aansluiten" if bold < 0.3 else "doorstappen" if bold < 0.62 else "zwaaien",
		"stap": step, "tempo": lerpf(0.40, 0.92, bold), "rust": lerpf(0.75, 0.0, bold) * r.randf_range(0.6, 1.0), "reik": lerpf(0.33, 0.42, bold), "voet": lerpf(0.12, 0.25, bold), "til": lerpf(0.035, 0.085, bold),
		"veer": lerpf(0.6, 1.9, bold), "buig": r.randf_range(0.0, 0.10) + 0.05 * worry, "wijd": r.randf_range(0.29, 0.36)}
	manner["kijk"] = clampf(1.0 - bold * 1.3, 0.0, 0.9) * (0.5 if used else 1.0)

## Bij het vertrek pakken de handen de greep waar de kruk op dat moment echt is.
func _walk(delta: float) -> void:
	if crutches != null: speed = float(gait["tempo"]) * (1.0 - float(gait["rust"]) * pow(maxf(0.0, cos((_phase - 0.30) * TAU)), 2.0))   # even rust als alles staat
	super(delta)
	if crutches == null or not walking(): return
	grip = move_toward(grip, 1.0, delta / 0.4)
	if _start < 1.0:
		for i: int in 2: _hand_to(i, smoothstep(0.0, 1.0, grip))

## Zonder krukken: hinken, met een korte stap op het zere been.
func _limp() -> void:
	super._gait(); var ri: int = pose.b("root"); var bad: String = state.profile.side; var ph: float = fposmod(_phase + (0.0 if bad == "L" else 0.5), 1.0); var k: float = clampf(state.pain * 1.6, 0.0, 1.0) * maxf(0.0, sin(ph * TAU))
	skeleton.set_bone_pose_position(ri, skeleton.get_bone_pose_position(ri) + Vector3((0.05 if bad == "R" else -0.05) * k, -0.02 * k, 0.0)); _bend_joint("foot." + bad)

func walk(points: Array[Vector3]) -> void:
	super(points); update_crutches(); grip_goal = 1.0
	if state.profile.leg: _pick_gait(); speed = float(gait["tempo"]) if crutches != null else lerpf(1.0, 0.6, clampf(state.pain * 1.5, 0.0, 1.0)); stride = float(gait["stap"]) if crutches != null else 1.0
