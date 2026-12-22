class_name HandRig
extends Node3D
## Gehandschoende hand van de speler: plaatsbaar op huid of gips, met grijp- en vlakke houding.

var side: String
var skeleton: Skeleton3D
var pose: PoseSolver
var _rest: Basis
var _curl: float = 0.0
var curl_goal: float = 0.3
var thumb_goal: float = 0.3
var _goal: Transform3D
var _snap: bool = true
var follow: float = 19.0                ## volgsnelheid (1/s)

static var _glove: StandardMaterial3D

func setup(s: String) -> void:
	side = s; var r: Node = (load("res://assets/models/handen.glb") as PackedScene).instantiate(); add_child(r)
	skeleton = r.find_children("*", "Skeleton3D", true, false)[0]; pose = PoseSolver.new(skeleton)
	if _glove == null:
		_glove = StandardMaterial3D.new(); _glove.albedo_color = Color(0.36, 0.33, 0.52); _glove.roughness = 0.42; _glove.metallic_specular = 0.55; _glove.rim_enabled = true; _glove.rim = 0.25; _glove.subsurf_scatter_enabled = true; _glove.subsurf_scatter_strength = 0.12
		var n: FastNoiseLite = FastNoiseLite.new(); n.frequency = 0.03; var nt: NoiseTexture2D = NoiseTexture2D.new(); nt.noise = n; nt.as_normal_map = true; nt.bump_strength = 5.0; nt.seamless = true; _glove.normal_enabled = true; _glove.normal_texture = nt; _glove.normal_scale = 0.35; _glove.uv1_scale = Vector3(14, 14, 14)
	for m: Node in r.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).visible = m.name == "hand_" + s; (m as MeshInstance3D).material_override = _glove; (m as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	var f: Vector3 = (pose.rest_pos("finger3-1." + s) - pose.rest_pos("wrist." + s)).normalized()
	_rest = _frame(f, _palm_rest(f)); visible = false

func _palm_rest(f: Vector3) -> Vector3:
	var across: Vector3 = pose.rest_pos("finger2-1." + side) - pose.rest_pos("finger5-1." + side); return f.cross(across).normalized() * (1.0 if side == "L" else -1.0)

static func _frame(f: Vector3, n: Vector3) -> Basis:
	var z: Vector3 = f.normalized(); var y: Vector3 = (n - z * n.dot(z)).normalized(); return Basis(y.cross(z), y, z)

## Zet de hand: anker (handpalm of vingertop) op punt p, vingers richting f, handpalm kijkt naar n.
func place(p: Vector3, f: Vector3, n: Vector3, anchor: String = "palm") -> void:
	var b: Basis = _frame(f, n) * _rest.inverse(); var a: Vector3
	match anchor:
		"palm": a = pose.rest_pos("finger3-1." + side) * 0.62 + pose.rest_pos("wrist." + side) * 0.38 + _palm_rest((pose.rest_pos("finger3-1." + side) - pose.rest_pos("wrist." + side)).normalized()) * 0.018
		"tip": a = skeleton.get_bone_global_pose(pose.b("finger2-3." + side)) * Vector3(0, 0.02, 0)
		_: a = (pose.pos("finger2-3." + side) + pose.pos("finger1-3." + side)) * 0.5
	_goal = Transform3D(b, p - b * a)
	if not visible or _snap:
		global_transform = _goal; _snap = false
	visible = true

func hide_hand() -> void:
	visible = false; _snap = true; follow = 19.0

func _process(delta: float) -> void:
	if not visible:
		return
	global_transform = global_transform.interpolate_with(_goal, 1.0 - exp(-delta * follow))
	_curl = lerpf(_curl, curl_goal, 1.0 - exp(-delta * 8.0))
	var ax: Vector3 = (pose.rest_pos("finger2-1." + side) - pose.rest_pos("finger5-1." + side)).normalized() * (-1.0 if side == "L" else 1.0)
	for f: int in range(2, 6):
		pose.curl("finger%d" % f, side, _curl * (0.9 + 0.05 * f), ax)
	pose.curl("finger1", side, thumb_goal, ax, 2)
