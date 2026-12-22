class_name Character
extends Node3D
## Gerigd MakeHuman-personage: laden, materialen, mimiek, ademhaling, knipperen, zithouding.

var skeleton: Skeleton3D
var pose: PoseSolver
var meshes: Dictionary = {}
var expression: Dictionary = {"pijn": 0.0, "zorgen": 0.0, "glimlach": 0.0, "praten": 0.0}
var model_name: StringName
var look_target: Node3D
var _expr_now: Dictionary = {}
var _blink: float = 2.0
var _t: float = 0.0
var _morphs: Dictionary = {}
var _head_q: Quaternion = Quaternion.IDENTITY
var _head_base: Quaternion
var _talk: float = 0.0
var hair_tint: Color = Color.WHITE
var cloth_tint: Color = Color.WHITE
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
	var m: BaseMaterial3D = mi.mesh.surface_get_material(0) as BaseMaterial3D
	return m.albedo_texture if m != null else null

func _materials() -> void:
	for n: String in meshes:
		var mi: MeshInstance3D = meshes[n]
		if n == "lichaam":
			var sm: ShaderMaterial = ShaderMaterial.new(); sm.shader = load("res://src/patient/skin.gdshader"); sm.set_shader_parameter("albedo_tex", _tex(mi)); mi.material_override = sm
			continue
		var src: BaseMaterial3D = mi.mesh.surface_get_material(0) as BaseMaterial3D
		if src == null:
			continue
		var m: BaseMaterial3D = src.duplicate(); m.vertex_color_use_as_albedo = false
		if n in ["haar", "wenkbrauwen", "wimpers"]:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if n != "haar" else BaseMaterial3D.TRANSPARENCY_ALPHA_HASH; m.alpha_scissor_threshold = 0.35; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 0.55
			m.albedo_color = hair_tint if n != "wimpers" else Color.WHITE
			if n != "haar":
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				m.anisotropy_enabled = true; m.anisotropy = 0.6
		elif n == "ogen":
			m.roughness = 0.06; m.metallic_specular = 0.7
		elif n == "kleding" or n == "doktersjas":
			m.albedo_color = cloth_tint if n == "kleding" else m.albedo_color
			var f: Dictionary = MaterialLibrary.texture_set("fabric")
			if f.has("normal"):
				m.detail_enabled = false; m.normal_enabled = true; m.normal_texture = f["normal"]; m.normal_scale = 0.35; m.uv1_scale = Vector3.ONE
			m.roughness = 0.92; m.cull_mode = BaseMaterial3D.CULL_DISABLED
			if n == "kleding":
				m.grow = true; m.grow_amount = 0.005
		mi.material_override = m

func set_morph(n: String, v: float) -> void:
	for e: Array in _morphs.get(n, []):
		(e[0] as MeshInstance3D).set_blend_shape_value(e[1], v)

func say(seconds: float) -> void:
	_talk = seconds

func sit() -> void:
	sitting = true; pose.reset()
	var down: Vector3 = Vector3(0, -1, 0); var fwd: Vector3 = Vector3(0, 0, 1)
	for s: String in ["L", "R"]:
		var x: float = 1.0 if s == "L" else -1.0
		pose.aim("upperleg01." + s, "lowerleg01." + s, Vector3(x * 0.12, -0.03, 1.0)); pose.aim("lowerleg01." + s, "foot." + s, Vector3(x * 0.01, -1.0, 0.06))
		var foot_rest: Vector3 = (pose.rest_pos("toe2-1." + s) - pose.rest_pos("foot." + s)).normalized()
		pose.aim("foot." + s, "toe2-1." + s, Vector3(foot_rest.x, foot_rest.y, absf(foot_rest.z)))
	# bekken laten zakken zodat het zitvlak op stoelhoogte komt
	var hip: float = pose.rest_pos("upperleg01.L").y; var root_i: int = pose.b("root")
	var g: Transform3D = skeleton.get_bone_global_rest(root_i); g.origin += Vector3(0, 0.565 - hip, 0)
	skeleton.set_bone_pose_position(root_i, g.origin if skeleton.get_bone_parent(root_i) < 0 else skeleton.get_bone_rest(root_i).origin + Vector3(0, 0.565 - hip, 0))
	for s: String in ["L", "R"]:
		rest_arm(s)

## Hand op het bovenbeen.
func rest_arm(s: String) -> void:
	var x: float = 1.0 if s == "L" else -1.0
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
	_path = points.duplicate(); _phase = 0.0; sitting = false

func walking() -> bool:
	return not _path.is_empty()

func _walk(delta: float) -> void:
	var to: Vector3 = _path[0] - position; to.y = 0.0
	if to.length() < 0.06:
		_path.remove_at(0)
		if _path.is_empty():
			stand(); arrived.emit()
		return
	var sp: float = speed; var yaw: float = atan2(to.x, to.z); var turn: float = angle_difference(rotation.y, yaw)
	rotation.y += clampf(turn, -3.2 * delta, 3.2 * delta); sp *= clampf(1.0 - absf(turn) / 1.6, 0.15, 1.0)
	position += to.normalized() * minf(sp * delta, to.length()); _phase = fposmod(_phase + sp * delta / stride, 1.0)
	_gait()

## Procedurele loopcyclus: voeten staan stil in de standfase, bekken en armen bewegen mee.
func _gait() -> void:
	stand(); var ri: int = pose.b("root")
	skeleton.set_bone_pose_position(ri, skeleton.get_bone_rest(ri).origin + Vector3(0.012 * sin(_phase * TAU), -0.028 + 0.012 * cos(_phase * TAU * 2.0), 0))
	for s: String in ["L", "R"]:
		var x: float = 1.0 if s == "L" else -1.0; var ph: float = fposmod(_phase + (0.0 if s == "L" else 0.5), 1.0); var an: Vector3 = pose.rest_pos("foot." + s)
		var z: float; var up: float = 0.0; var pitch: float = 0.0
		if ph < 0.58:
			z = lerpf(0.29, -0.30, ph / 0.58); pitch = -0.30 * clampf(1.0 - ph / 0.08, 0.0, 1.0) + 0.55 * smoothstep(0.42, 0.58, ph); up = 0.05 * smoothstep(0.44, 0.58, ph)
		else:
			var k: float = (ph - 0.58) / 0.42; z = lerpf(-0.30, 0.29, smoothstep(0.0, 1.0, k)); up = 0.05 * (1.0 - k) + 0.075 * sin(k * PI); pitch = lerpf(0.55, -0.30, k)
		var hip: Vector3 = pose.pos("upperleg01." + s)
		pose.two_bone("upperleg01." + s, "lowerleg01." + s, "foot." + s, Vector3(an.x * 0.8, an.y + up, an.z + z), hip + Vector3(x * 0.05, -0.4, 1.0))
		var toe: Vector3 = (pose.rest_pos("toe2-1." + s) - pose.rest_pos("foot." + s)).normalized().rotated(Vector3.RIGHT, pitch)
		pose.aim("foot." + s, "toe2-1." + s, toe)
		var sw: float = -sin((_phase + (0.0 if s == "L" else 0.5)) * TAU + 1.3) * 0.32
		pose.aim("upperarm01." + s, "lowerarm01." + s, Vector3(x * 0.15, -1.0, sw)); pose.aim("lowerarm01." + s, "wrist." + s, Vector3(x * 0.06, -1.0, sw + 0.28)); relax_fingers(s, 0.35)

func finger_axis(s: String) -> Vector3:
	# buigas = van pink- naar wijsvingerknokkel, teken zo gekozen dat positief = naar de handpalm
	return (pose.rest_pos("finger2-1." + s) - pose.rest_pos("finger5-1." + s)).normalized() * (1.0 if s == "L" else -1.0)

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
	for k: String in expression:
		var goal: float = expression[k] if k != "praten" else tk
		_expr_now[k] = lerpf(float(_expr_now.get(k, 0.0)), goal, 1.0 - exp(-delta * (18.0 if k == "praten" else 5.0)))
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
	if look_target != null and is_instance_valid(look_target):
		var hp: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(i).origin + Vector3(0, 0.07, 0)
		var d: Vector3 = (skeleton.global_basis.inverse() * (look_target.global_position - hp)).normalized()
		var yaw: float = clampf(atan2(d.x, d.z), -0.95, 0.95); var pitch: float = clampf(asin(clampf(d.y, -1, 1)), -0.6, 0.45)
		if absf(atan2(d.x, d.z)) < 1.9:
			want = Quaternion(Vector3.UP, yaw * 0.8) * Quaternion(Vector3.RIGHT, -pitch * 0.8)
	want = want * Quaternion(Vector3.RIGHT, sin(_t * 0.6) * 0.012) * Quaternion(Vector3.UP, sin(_t * 0.37) * 0.02)
	_head_q = _head_q.slerp(want, 1.0 - exp(-delta * 3.5))
	var g: Basis = pose.rest_g[i].basis.orthonormalized(); var p: int = skeleton.get_bone_parent(i); var pr: Basis = pose.rest_g[p].basis.orthonormalized()
	skeleton.set_bone_pose_rotation(i, (pr.inverse() * Basis(_head_q) * g).get_rotation_quaternion())
