class_name PoseSolver
extends RefCounted
## Analytische IK en richtposen op een MakeHuman-rig. Werkt in skeletruimte vanuit de rustpose.

var sk: Skeleton3D
var idx: Dictionary = {}
var rest_g: Array[Transform3D] = []

func _init(s: Skeleton3D) -> void:
	sk = s
	for i: int in s.get_bone_count():
		idx[s.get_bone_name(i)] = i; rest_g.append(s.get_bone_global_rest(i))

func b(n: String) -> int:
	return int(idx.get(n.replace(".", "_"), idx.get(n, -1)))

func rest_pos(n: String) -> Vector3:
	return rest_g[b(n)].origin

func pos(n: String) -> Vector3:
	return sk.get_bone_global_pose(b(n)).origin

func reset() -> void:
	sk.reset_bone_poses()

## Draai bot met een rotatie uitgedrukt in skeletruimte (bovenop de huidige pose).
func rotate_global(n: String, q: Quaternion) -> void:
	var i: int = b(n)
	if i < 0:
		return
	var p: int = sk.get_bone_parent(i)
	var pg: Basis = sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis.IDENTITY
	var g: Basis = Basis(q) * sk.get_bone_global_pose(i).basis.orthonormalized()
	sk.set_bone_pose_rotation(i, (pg.inverse() * g).get_rotation_quaternion())

## Richt het segment van bot n (tot joint child) naar een richting.
func aim(n: String, child: String, dir: Vector3) -> void:
	var cur: Vector3 = (pos(child) - pos(n)).normalized()
	rotate_global(n, Quaternion(cur, dir.normalized()))

## Draai rond de segmentas zodat vector (rust: ref_rest) zo goed mogelijk naar want wijst.
func twist(n: String, child: String, ref_rest: Vector3, want: Vector3) -> void:
	var i: int = b(n)
	var ax: Vector3 = (pos(child) - pos(n)).normalized()
	var cur: Vector3 = sk.get_bone_global_pose(i).basis.orthonormalized() * (rest_g[i].basis.orthonormalized().inverse() * ref_rest)
	var a: Vector3 = (cur - ax * cur.dot(ax)).normalized(); var w: Vector3 = (want - ax * want.dot(ax)).normalized()
	if a.length() < 0.5 or w.length() < 0.5:
		return
	rotate_global(n, Quaternion(ax, a.signed_angle_to(w, ax)))

## Twee-segment IK met poolvector.
func two_bone(root: String, mid: String, tip: String, target: Vector3, pole: Vector3) -> void:
	var a: Vector3 = pos(root); var l1: float = (rest_pos(mid) - rest_pos(root)).length(); var l2: float = (rest_pos(tip) - rest_pos(mid)).length()
	var d: Vector3 = target - a; var L: float = clampf(d.length(), absf(l1 - l2) + 0.005, l1 + l2 - 0.002); var u: Vector3 = d.normalized()
	var v: Vector3 = (pole - a); v = (v - u * v.dot(u)).normalized()
	var x: float = (L * L + l1 * l1 - l2 * l2) / (2.0 * L); var h: float = sqrt(maxf(0.0, l1 * l1 - x * x))
	aim(root, mid, u * x + v * h); aim(mid, tip, a + u * L - pos(mid))

func curl(prefix: String, side: String, angle: float, axis_rest: Vector3, first: int = 1) -> void:
	for k: int in range(first, 4):
		var n: String = "%s-%d.%s" % [prefix, k, side]
		var i: int = b(n)
		if i >= 0:
			var ax: Vector3 = rest_g[i].basis.orthonormalized().inverse() * axis_rest
			sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(ax.normalized(), angle))
