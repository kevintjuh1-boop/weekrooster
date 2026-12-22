class_name Crutches
extends Node3D
## Twee elleboogkrukken. Ruimte = de patient (y omhoog, z vooruit). De onderbuis schuift in de bovenbuis: zo verandert de lengte.

var top: Array[Node3D] = []
var low: Array[Node3D] = []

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
	var y: Vector3 = (grip - tip).normalized(); var z: Vector3 = (fwd - y * fwd.dot(y)).normalized(); var b: Basis = Basis(y.cross(z), y, z)
	top[i].transform = Transform3D(b, grip); low[i].transform = Transform3D(b, tip)
