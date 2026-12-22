class_name Crutches
extends Node3D
## Twee elleboogkrukken. Ruimte = de patient (y omhoog, z vooruit). De onderbuis schuift in de bovenbuis: zo verandert de lengte.

var top: Array[Node3D] = []
var low: Array[Node3D] = []

var _tip: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _grip: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _tip0: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _grip0: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _mode: String = ""
var _blend: float = 1.0

## Andere houding (lopen, staan, tegen de stoel): vloeiend overgaan vanaf de huidige plaats.
func mode(m: String) -> void:
	if m == _mode: return
	_blend = 1.0 if _mode == "" else 0.0; _mode = m; _tip0 = _tip.duplicate(); _grip0 = _grip.duplicate()

func _process(delta: float) -> void:
	_blend = minf(1.0, _blend + delta / 0.6)

func _init() -> void:
	name = "Krukken"
	for i: int in 2:
		var src: Node = (load("res://assets/models/kruk.glb") as PackedScene).instantiate()
		for n: String in ["kruk_boven", "kruk_onder"]:
			var m: Node3D = src.find_child(n, true, false) as Node3D
			m.get_parent().remove_child(m); m.owner = null; add_child(m); (top if n == "kruk_boven" else low).append(m)
		src.free()

## i: 0 = links, 1 = rechts. tip = punt op de vloer, grip = greep.
func place(i: int, tip: Vector3, grip: Vector3, fwd: Vector3 = Vector3(0, 0, 1)) -> void:
	if _blend < 1.0:
		var k: float = smoothstep(0.0, 1.0, _blend); var len: float = lerpf(_tip0[i].distance_to(_grip0[i]), tip.distance_to(grip), k); tip = _tip0[i].lerp(tip, k); grip = _grip0[i].lerp(grip, k); grip = tip + (grip - tip).normalized() * len
	_tip[i] = tip; _grip[i] = grip
	var y: Vector3 = (grip - tip).normalized(); var z: Vector3 = (fwd - y * fwd.dot(y)).normalized(); var b: Basis = Basis(y.cross(z), y, z)
	top[i].transform = Transform3D(b, grip); low[i].transform = Transform3D(b, tip)
