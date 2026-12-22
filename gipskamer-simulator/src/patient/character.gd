class_name Character
extends Node3D
## Gerigd MakeHuman-personage: laden, materialen, mimiek, ademhaling, knipperen, zithouding.

var skeleton: Skeleton3D
var pose: PoseSolver
var meshes: Dictionary = {}
var expression: Dictionary = {"pijn": 0.0, "zorgen": 0.0, "glimlach": 0.0, "praten": 0.0}
var model_name: StringName
var look_target: Node3D
var glance: Node3D                     ## kijkt hier even naar, daarna weer naar look_target
var _expr_now: Dictionary = {}
var _blink: float = 2.0
var _t: float = 0.0
var _morphs: Dictionary = {}
var _head_q: Quaternion = Quaternion.IDENTITY
var _head_base: Quaternion
var _talk: float = 0.0
var hair_tint: Color = Color.WHITE
var foot_lift: Dictionary = {}           ## extra hoogte onder een voet ("L"/"R"), bijvoorbeeld door een dikke zool
var hair_own: Color = Color(0, 0, 0, 0)  ## eigen haarkleur van deze persoon (Identity); doorzichtig = die van het model
var cloth_tint: Color = Color.WHITE
var outfit: Dictionary = {}            ## kleding uit Wardrobe; leeg = vast per model
var sitting: bool = false
var speed: float = 1.05                ## m/s
var stride: float = 1.18               ## m per volledige loopcyclus
signal arrived
var _path: Array[Vector3] = []
var _phase: float = 0.0
var _from: Array[Quaternion] = []
var _to: Array[Quaternion] = []
var _root_from: Vector3
var _root_to: Vector3
var _trans: float = 1.0
var _start: float = 1.0                ## 0..1: van stilstaan naar lopen
var _stood: Array[Quaternion] = []
var _stood_root: Vector3
var _vel: Vector3                      ## loopsnelheid; bochten worden rond gelopen
var _turn: float = 0.0                 ## draaisnelheid, loopt geleidelijk op en af
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

func load_model(n: StringName) -> void:
	model_name = n; rng.seed = hash(n)
	var root: Node = (load("res://assets/models/%s.glb" % n) as PackedScene).instantiate()
	add_child(root)
	skeleton = root.find_children("*", "Skeleton3D", true, false)[0]
	pose = PoseSolver.new(skeleton)
	for m: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m as MeshInstance3D
		meshes[String(mi.name)] = mi; mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		for i: int in mi.get_blend_shape_count():
			(_morphs.get_or_add(String(mi.mesh.get("blend_shape_names")[i]) if false else String((mi.mesh as ArrayMesh).get_blend_shape_name(i)), []) as Array).append([mi, i])
	_materials()

func _tex(mi: MeshInstance3D) -> Texture2D:
	var m: BaseMaterial3D = mi.mesh.surface_get_material(0) as BaseMaterial3D; var own: Texture2D = m.albedo_texture if m != null else null
	if own != null or HeavyFall.base_model(model_name) == model_name: return own
	if _lent.is_empty():   # varianten voor een zware val hebben geen eigen texturen
		var r: Node = (load("res://assets/models/%s.glb" % HeavyFall.base_model(model_name)) as PackedScene).instantiate()
		for x: Node in r.find_children("*", "MeshInstance3D", true, false):
			var b: BaseMaterial3D = (x as MeshInstance3D).mesh.surface_get_material(0) as BaseMaterial3D
			if b != null: _lent[String(x.name)] = b.albedo_texture
		r.free()
	return _lent.get(String(mi.name))

var _lent: Dictionary = {}

func _materials() -> void:
	for n: String in meshes:
		var mi: MeshInstance3D = meshes[n]
		if n == "lichaam":
			var sm: ShaderMaterial = ShaderMaterial.new(); sm.shader = load("res://src/patient/skin.gdshader"); sm.set_shader_parameter("albedo_tex", _tex(mi)); mi.material_override = sm
			continue
		var src: BaseMaterial3D = mi.mesh.surface_get_material(0) as BaseMaterial3D
		if src == null:
			continue
		if n == "haar":
			var hm: ShaderMaterial = ShaderMaterial.new(); hm.shader = load("res://src/patient/hair.gdshader"); hm.set_shader_parameter("strands", load("res://assets/textures/haar_pluk.png")); hair_color = hair_own if hair_own.a > 0.0 else src.albedo_color * hair_tint; hm.set_shader_parameter("tint", hair_color); mi.material_override = hm; continue
		if n == "ogen":
			var em: ShaderMaterial = ShaderMaterial.new(); em.shader = load("res://src/patient/eye.gdshader"); em.set_shader_parameter("albedo_tex", _tex(mi)); mi.material_override = em; continue
		var m: BaseMaterial3D = src.duplicate(); m.vertex_color_use_as_albedo = false
		if n in ["wenkbrauwen", "wimpers"]:   # zacht doorschijnend; kleur volgt het haar
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 0.8; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var hc: Color = _brow_color(); m.albedo_color = Color(hc.r, hc.g, hc.b, 1.0) if n == "wenkbrauwen" else Color(0.5, 0.45, 0.42, 0.8)
			if n == "wenkbrauwen": m.emission_enabled = true; m.emission_texture = null; m.emission = hc * 0.12; m.albedo_texture = _alpha_only(m.albedo_texture)
		elif n == "kleding" and model_name != &"handen" and ResourceLoader.exists("res://assets/textures/kleding/%s.png" % HeavyFall.base_model(model_name)):
			mi.material_override = Wardrobe.material(model_name, _tex(mi), outfit if not outfit.is_empty() else Wardrobe.pick(hash(model_name))); continue
		elif n == "kleding" or n == "doktersjas":
			m.albedo_color = cloth_tint if n == "kleding" else m.albedo_color
			var f: Dictionary = MaterialLibrary.texture_set("fabric")
			if f.has("normal"):
				m.detail_enabled = false; m.normal_enabled = true; m.normal_texture = f["normal"]; m.normal_scale = 0.35; m.uv1_scale = Vector3.ONE
			m.roughness = 0.92; m.cull_mode = BaseMaterial3D.CULL_DISABLED
			if n == "kleding":
				m.grow = true; m.grow_amount = 0.005
		mi.material_override = m

var hair_color: Color = Color(0.2, 0.12, 0.06)
static var _brow_tex: Dictionary = {}

## Wenkbrauwen iets donkerder dan het haar, ook bij wit haar.
func _brow_color() -> Color:
	var h: MeshInstance3D = meshes.get("haar"); var c: Color = hair_own if hair_own.a > 0.0 else (h.mesh.surface_get_material(0) as BaseMaterial3D).albedo_color * hair_tint if h != null else hair_color
	return Color(minf(c.r, 0.40), minf(c.g, 0.38), minf(c.b, 0.36)).darkened(0.42)

## De brontextuur is bijna zwart; alleen de vorm (dekking) gebruiken, de kleur komt van het haar.
static func _alpha_only(t: Texture2D) -> Texture2D:
	if t == null: return null
	if not _brow_tex.has(t.resource_path):
		var im: Image = t.get_image(); if im.is_compressed(): im.decompress()
		im.clear_mipmaps(); im.convert(Image.FORMAT_RGBA8); im.resize(512, 512); var d: PackedByteArray = im.get_data()
		for i: int in range(0, d.size(), 4): d[i] = 255; d[i + 1] = 255; d[i + 2] = 255; d[i + 3] = int(255.0 * pow(d[i + 3] / 255.0, 0.55))
		im = Image.create_from_data(512, 512, false, Image.FORMAT_RGBA8, d); im.generate_mipmaps(); _brow_tex[t.resource_path] = ImageTexture.create_from_image(im)
	return _brow_tex[t.resource_path]

func set_morph(n: String, v: float) -> void:
	for e: Array in _morphs.get(n, []):
		(e[0] as MeshInstance3D).set_blend_shape_value(e[1], v)

## Midden van het gezicht (wereld).
func head_point() -> Vector3:
	return skeleton.global_transform * (skeleton.get_bone_global_pose(pose.b("head")).origin + Vector3(0, 0.07, 0.03))

## Eigen manier van lopen: armzwaai, veren, breedte en voorover.
var manner: Dictionary = {"zwaai": 1.0, "veer": 1.0, "breed": 0.8, "buig": 0.0, "kijk": 0.0}

func set_manner(s: int) -> void:
	var r: RandomNumberGenerator = RandomNumberGenerator.new(); r.seed = s
	manner["zwaai"] = r.randf_range(0.55, 1.35); manner["veer"] = r.randf_range(0.6, 1.6); manner["breed"] = r.randf_range(0.62, 1.0); manner["buig"] = r.randf_range(-0.02, 0.07)

## Bovenlichaam iets voorover; de armen worden daarna pas gezet.
func _lean(a: float) -> void:
	for n: String in ["spine04", "spine03"]: pose.rotate_global(n, Quaternion(Vector3.RIGHT, a * 0.5))

var _gest: String = ""
var _gest_t: float = 0.0

## "ja" = knikken, "nee" = hoofdschudden
func gesture(g: String) -> void:
	if g != "": _gest = g; _gest_t = 1.4

## Mondstand uit de opname (0..1); onder nul beweegt de mond vanzelf.
var mouth: float = -1.0

func say(seconds: float) -> void:
	_talk = seconds

const BED_HIP: float = 0.880       ## heuphoogte op het behandelbed
const RECLINE: float = 0.80        ## rugleuning (rad)
var lying: bool = false            ## half rechtop op het bed in plaats van op de stoel
var seat_h: float = 0.565

func sit() -> void:
	sitting = true; pose.reset()
	if lying: _lie(); return
	var down: Vector3 = Vector3(0, -1, 0); var fwd: Vector3 = Vector3(0, 0, 1)
	for s: String in ["L", "R"]:
		var x: float = 1.0 if s == "L" else -1.0
		pose.aim("upperleg01." + s, "lowerleg01." + s, Vector3(x * 0.12, -0.03, 1.0)); pose.aim("lowerleg01." + s, "foot." + s, Vector3(x * 0.01, -1.0, 0.06))
		var foot_rest: Vector3 = (pose.rest_pos("toe2-1." + s) - pose.rest_pos("foot." + s)).normalized()
		pose.aim("foot." + s, "toe2-1." + s, Vector3(foot_rest.x, foot_rest.y, absf(foot_rest.z)))
	# bekken laten zakken zodat het zitvlak op stoelhoogte komt
	var hip: float = pose.rest_pos("upperleg01.L").y; var root_i: int = pose.b("root")
	var g: Transform3D = skeleton.get_bone_global_rest(root_i); g.origin += Vector3(0, seat_h - hip, 0)
	skeleton.set_bone_pose_position(root_i, g.origin if skeleton.get_bone_parent(root_i) < 0 else skeleton.get_bone_rest(root_i).origin + Vector3(0, seat_h - hip, 0))
	for s: String in ["L", "R"]:
		rest_arm(s)

## Rug tegen de schuine leuning, benen gestrekt op het bed.
func _lie() -> void:
	pose.rotate_global("root", Quaternion(Vector3.RIGHT, -RECLINE)); var ri: int = pose.b("root"); var hip: Vector3 = (pose.pos("upperleg01.L") + pose.pos("upperleg01.R")) * 0.5
	skeleton.set_bone_pose_position(ri, skeleton.get_bone_pose_position(ri) + Vector3(0, BED_HIP - hip.y, -hip.z))
	for s: String in ["L", "R"]:
		var x: float = 1.0 if s == "L" else -1.0
		pose.aim("upperleg01." + s, "lowerleg01." + s, Vector3(x * 0.10, -0.03, 1.0)); pose.aim("lowerleg01." + s, "foot." + s, Vector3(x * 0.04, -0.07, 1.0)); rest_arm(s)

## Hand op het bovenbeen.
func rest_arm(s: String) -> void:
	var x: float = 1.0 if s == "L" else -1.0
	if lying:
		pose.two_bone("upperarm01." + s, "lowerarm01." + s, "wrist." + s, pose.pos("upperleg01." + s) + Vector3(x * 0.055, 0.125, 0.13), pose.pos("upperarm01." + s) + Vector3(x * 0.6, -0.4, -0.2)); relax_fingers(s, 0.25); return
	var knee: Vector3 = pose.pos("lowerleg01." + s)
	pose.two_bone("upperarm01." + s, "lowerarm01." + s, "wrist." + s, knee + Vector3(-x * 0.01, 0.105, -0.16), pose.pos("upperarm01." + s) + Vector3(x * 0.5, -0.4, -0.35))
	relax_fingers(s, 0.25)

func stand() -> void:
	sitting = false; pose.reset()
	for s: String in ["L", "R"]:
		var x: float = 1.0 if s == "L" else -1.0
		pose.aim("upperarm01." + s, "lowerarm01." + s, Vector3(x * 0.16, -1.0, 0.0)); pose.aim("lowerarm01." + s, "wrist." + s, Vector3(x * 0.10, -1.0, 0.22)); relax_fingers(s, 0.3)

## Vloeiend van de huidige houding naar een andere (zitten, opstaan).
func transition(f: Callable) -> void:
	_from.clear(); _to.clear(); var ri: int = pose.b("root")
	for i: int in skeleton.get_bone_count():
		_from.append(skeleton.get_bone_pose_rotation(i))
	_root_from = skeleton.get_bone_pose_position(ri); f.call()
	for i: int in skeleton.get_bone_count():
		_to.append(skeleton.get_bone_pose_rotation(i))
	_root_to = skeleton.get_bone_pose_position(ri); _trans = 0.0; _apply_transition(0.0)

func _apply_transition(delta: float) -> void:
	_trans = minf(1.0, _trans + delta / 1.0); var k: float = smoothstep(0.0, 1.0, _trans)
	for i: int in _to.size():
		skeleton.set_bone_pose_rotation(i, _from[i].slerp(_to[i], k))
	skeleton.set_bone_pose_position(pose.b("root"), _root_from.lerp(_root_to, k))

func walk(points: Array[Vector3]) -> void:
	if sitting: stand()
	_trans = 1.0; _path = points.duplicate(); _phase = 0.0; sitting = false; _start = 0.0; _turn = 0.0; _vel = Vector3.ZERO; _stood.clear()
	for i: int in skeleton.get_bone_count(): _stood.append(skeleton.get_bone_pose_rotation(i))
	_stood_root = skeleton.get_bone_pose_position(pose.b("root"))

func walking() -> bool:
	return not _path.is_empty()

func _walk(delta: float) -> void:
	var to: Vector3 = _path[0] - position; to.y = 0.0
	while to.length() < (0.012 if _path.size() == 1 else 0.22):   # meteen door naar het volgende punt, anders hapert hij op elke hoek
		_path.remove_at(0)
		if _path.is_empty():
			transition(stand); arrived.emit(); return
		to = _path[0] - position; to.y = 0.0
	_start = minf(1.0, _start + delta / 0.5)
	var sp: float = speed; var yaw: float = atan2(to.x, to.z); var turn: float = angle_difference(rotation.y, yaw)
	_turn = move_toward(_turn, clampf(turn * 4.0, -2.6, 2.6), 14.0 * delta); rotation.y += _turn * delta; sp *= clampf(1.0 - absf(turn) / 1.6, 0.15, 1.0) * lerpf(0.1, 1.0, _start)
	if _path.size() == 1: sp *= clampf(to.length() / 0.35, 0.12, 1.0)   # afremmen bij het eindpunt
	_vel = _vel.move_toward(to.normalized() * minf(sp, to.length() / maxf(delta, 0.0001)), 5.0 * delta) if _path.size() > 1 or to.length() > 0.15 else to.normalized() * minf(sp, to.length() / maxf(delta, 0.0001))
	sp = _vel.length(); position += _vel * delta; _phase = fposmod(_phase + sp * delta / stride, 1.0)
	_gait()
	if _start < 1.0:
		var k: float = smoothstep(0.0, 1.0, _start); var ri: int = pose.b("root")
		for i: int in _stood.size(): skeleton.set_bone_pose_rotation(i, _stood[i].slerp(skeleton.get_bone_pose_rotation(i), k))
		skeleton.set_bone_pose_position(ri, _stood_root.lerp(skeleton.get_bone_pose_position(ri), k))

## Procedurele loopcyclus: voeten staan stil in de standfase, bekken en armen bewegen mee.
func _gait() -> void:
	stand(); var ri: int = pose.b("root")
	skeleton.set_bone_pose_position(ri, skeleton.get_bone_rest(ri).origin + Vector3(0.012 * sin(_phase * TAU), -0.028 + 0.012 * float(manner["veer"]) * cos(_phase * TAU * 2.0), 0)); _lean(manner["buig"])
	for s: String in ["L", "R"]:
		var x: float = 1.0 if s == "L" else -1.0; var ph: float = fposmod(_phase + (0.0 if s == "L" else 0.5), 1.0); var an: Vector3 = pose.rest_pos("foot." + s)
		var z: float; var up: float = 0.0; var pitch: float = 0.0
		if ph < 0.58:
			z = lerpf(0.29, -0.30, ph / 0.58); pitch = -0.30 * clampf(1.0 - ph / 0.08, 0.0, 1.0) + 0.55 * smoothstep(0.42, 0.58, ph); up = 0.05 * smoothstep(0.44, 0.58, ph)
		else:
			var k: float = (ph - 0.58) / 0.42; z = lerpf(-0.30, 0.29, smoothstep(0.0, 1.0, k)); up = 0.05 * (1.0 - k) + 0.075 * sin(k * PI); pitch = lerpf(0.55, -0.30, k)
		var hip: Vector3 = pose.pos("upperleg01." + s)
		pose.two_bone("upperleg01." + s, "lowerleg01." + s, "foot." + s, Vector3(an.x * float(manner["breed"]), an.y + up + float(foot_lift.get(s, 0.0)), an.z + z), hip + Vector3(x * 0.05, -0.4, 1.0))
		var toe: Vector3 = (pose.rest_pos("toe2-1." + s) - pose.rest_pos("foot." + s)).normalized().rotated(Vector3.RIGHT, pitch)
		pose.aim("foot." + s, "toe2-1." + s, toe)
		var sw: float = -sin((_phase + (0.0 if s == "L" else 0.5)) * TAU + 1.3) * 0.32 * float(manner["zwaai"])
		pose.aim("upperarm01." + s, "lowerarm01." + s, Vector3(x * 0.15, -1.0, sw)); pose.aim("lowerarm01." + s, "wrist." + s, Vector3(x * 0.06, -1.0, sw + 0.28)); relax_fingers(s, 0.35)

func finger_axis(s: String) -> Vector3:
	# buigas = van pink- naar wijsvingerknokkel, teken zo gekozen dat positief = naar de handpalm
	return (pose.rest_pos("finger2-1." + s) - pose.rest_pos("finger5-1." + s)).normalized() * (-1.0 if s == "L" else 1.0)

func relax_fingers(s: String, a: float) -> void:
	for f: int in range(2, 6):
		pose.curl("finger%d" % f, s, a * (0.8 + 0.12 * f), finger_axis(s))

func _process(delta: float) -> void:
	_t += delta; _blink -= delta
	if _trans < 1.0:
		_apply_transition(delta)
	elif walking():
		_walk(delta)
	if _blink < 0.0:
		_blink = rng.randf_range(2.2, 5.5)
	var bl: float = clampf(1.0 - absf(_blink - 0.09) / 0.09, 0.0, 1.0) if _blink < 0.18 else 0.0
	_talk = maxf(0.0, _talk - delta)
	var tk: float = (0.5 + 0.5 * sin(_t * 17.0)) * (0.32 + 0.16 * sin(_t * 5.3)) if _talk > 0.0 else 0.0
	if mouth >= 0.0: tk = mouth * 0.72
	for k: String in expression:
		var goal: float = expression[k] if k != "praten" else tk
		_expr_now[k] = lerpf(float(_expr_now.get(k, 0.0)), goal, 1.0 - exp(-delta * (26.0 if k == "praten" else 5.0)))
		set_morph(k, _expr_now[k])
	set_morph("knipperen", bl * (1.0 - 0.5 * float(_expr_now.get("pijn", 0.0))))
	_breathe(); _look(delta)

func _breathe() -> void:
	var i: int = pose.b("spine02")
	var a: float = sin(_t * 1.5) * 0.008 * (1.0 + float(expression["pijn"]))
	skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, a))

func _look(delta: float) -> void:
	var i: int = pose.b("head")
	if i < 0:
		return
	var want: Quaternion = Quaternion.IDENTITY
	var eye: Node3D = glance if glance != null and is_instance_valid(glance) else look_target
	if eye != null and is_instance_valid(eye):
		var hp: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(i).origin + Vector3(0, 0.07, 0)
		var d: Vector3 = (skeleton.global_basis.inverse() * (eye.global_position - hp)).normalized()
		var yaw: float = clampf(atan2(d.x, d.z), -0.95, 0.95); var pitch: float = clampf(asin(clampf(d.y, -1, 1)), -0.6, 0.45)
		if absf(atan2(d.x, d.z)) < 1.9:
			want = Quaternion(Vector3.UP, yaw * 0.8) * Quaternion(Vector3.RIGHT, -pitch * 0.8)
	if lying and sitting: want = Quaternion(Vector3.RIGHT, RECLINE * 0.8) * want   # kin naar de borst, om vooruit te kijken
	if walking(): want = want.slerp(Quaternion(Vector3.RIGHT, 0.42), manner["kijk"])   # naar de grond kijken
	want = want * Quaternion(Vector3.RIGHT, sin(_t * 0.6) * 0.012) * Quaternion(Vector3.UP, sin(_t * 0.37) * 0.02)
	_head_q = _head_q.slerp(want, 1.0 - exp(-delta * 3.5)); var act: Quaternion = Quaternion.IDENTITY
	if _gest_t > 0.0:   # knikken of hoofdschudden, uitdovend
		_gest_t = maxf(0.0, _gest_t - delta); var f: float = (1.4 - _gest_t) / 1.4; var a: float = sin(f * TAU * 2.0) * sin(f * PI) * 0.16
		act = Quaternion(Vector3.RIGHT, absf(a) * 1.1) if _gest == "ja" else Quaternion(Vector3.UP, a * 1.3)
	var g: Basis = pose.rest_g[i].basis.orthonormalized(); var p: int = skeleton.get_bone_parent(i); var pr: Basis = pose.rest_g[p].basis.orthonormalized()
	skeleton.set_bone_pose_rotation(i, (pr.inverse() * Basis(_head_q * act) * g).get_rotation_quaternion())
