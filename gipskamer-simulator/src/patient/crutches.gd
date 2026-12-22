class_name Crutches
extends Node3D
## Twee elleboogkrukken. Ruimte = de patient (y omhoog, z vooruit). De onderbuis schuift in de bovenbuis: zo verandert de lengte.

var top: Array[Node3D] = []
var low: Array[Node3D] = []
var cuff: Array[Node3D] = []           ## manchet; scharniert bij de greep en volgt de onderarm

const CUFF: Vector3 = Vector3(0, 0.205, -0.046)   ## midden van de manchet vanaf de greep
const HANDLE: Vector3 = Vector3(0, 0.005, 0.056)  ## midden van de greep, waar de handpalm ligt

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
		for n: String in ["kruk_boven", "kruk_onder", "kruk_manchet"]:
			var m: Node3D = src.find_child(n, true, false) as Node3D
			m.get_parent().remove_child(m); m.owner = null; add_child(m); (top if n == "kruk_boven" else low if n == "kruk_onder" else cuff).append(m); _finish(m as MeshInstance3D)
		src.free()

## i: 0 = links, 1 = rechts. tip = punt op de vloer, grip = greep.
func place(i: int, tip: Vector3, grip: Vector3, fwd: Vector3 = Vector3(0, 0, 1)) -> void:
	if _blend < 1.0:
		var k: float = smoothstep(0.0, 1.0, _blend); var len: float = lerpf(_tip0[i].distance_to(_grip0[i]), tip.distance_to(grip), k); tip = _tip0[i].lerp(tip, k); grip = _grip0[i].lerp(grip, k); grip = tip + (grip - tip).normalized() * len
	_tip[i] = tip; _grip[i] = grip
	var y: Vector3 = (grip - tip).normalized(); var z: Vector3 = (fwd - y * fwd.dot(y)).normalized(); var b: Basis = Basis(y.cross(z), y, z)
	top[i].transform = Transform3D(b, grip); low[i].transform = Transform3D(b, tip); cuff[i].transform = Transform3D(b, grip)

func handle(i: int) -> Vector3: return top[i].transform * HANDLE

## Draai de manchet zo dat de onderarm (van pols naar elleboog) door het midden loopt. Meer dan 24 graden kan het scharnier niet.
func follow(i: int, wrist: Vector3, elbow: Vector3) -> void:
	var o: Vector3 = top[i].position; var u: Vector3 = (elbow - wrist).normalized(); var r: float = CUFF.length(); var w: Vector3 = wrist - o; var b: float = w.dot(u); var q: float = b * b - w.length_squared() + r * r
	if q < 0.0: return
	var to: Vector3 = (w + u * (sqrt(q) - b)).normalized(); var from: Vector3 = (top[i].basis * CUFF).normalized(); var a: float = from.angle_to(to)
	if a < 0.001: return
	cuff[i].transform = Transform3D(Basis(from.cross(to).normalized(), minf(a, 0.42)) * top[i].basis, o)

static var _mats: Dictionary = {}

## Geborsteld aluminium, ribbels op de zachte greep en dof rubber.
func _finish(m: MeshInstance3D) -> void:
	for i: int in m.mesh.get_surface_count():
		var src: BaseMaterial3D = m.mesh.surface_get_material(i) as BaseMaterial3D; var n: String = src.resource_name
		if not _mats.has(n):
			var x: StandardMaterial3D = src.duplicate() as StandardMaterial3D; _mats[n] = x
			if n in ["aluminium", "greep", "kunststof", "rubber"]:
				x.normal_enabled = true; x.normal_texture = load("res://assets/textures/cast/%s.png" % ("geborsteld" if n == "aluminium" else "korrel")); x.normal_scale = 0.35 if n == "aluminium" else 0.8; x.uv1_scale = Vector3(1, 1, 1) if n == "aluminium" else Vector3(2, 2, 1); x.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if n == "aluminium": x.roughness = 0.36; x.anisotropy_enabled = true; x.anisotropy = 0.5
		m.set_surface_override_material(i, _mats[n])
