class_name SawView
extends Node3D
## Gipszaag: het ronde blad draait niet rond maar trilt heel snel een paar graden heen en weer.
## Lokaal: +Y van blad naar snoer, blad ligt in het XY-vlak en raakt het gips in de oorsprong.

const RADIUS: float = 0.0325            ## straal zaagblad (m)
const SWING: float = 0.055              ## uitslag van het blad (rad), bewust iets groter dan echt zodat je het ziet
const GRIP: Vector3 = Vector3(0, 0.124, -0.021)
var running: bool = false
var _k: float = 0.0
var _blade: MeshInstance3D
var _ghosts: Array[MeshInstance3D] = [] ## doorschijnende kopieën: het blad oogt wazig als het trilt
static var _steel: StandardMaterial3D
var _flip: float = 1.0

func _init() -> void:
	var r: Node = (load("res://assets/models/gipszaag.glb") as PackedScene).instantiate()
	for m: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		m.get_parent().remove_child(m); m.owner = null; add_child(m)
		for i: int in m.mesh.get_surface_count(): m.set_surface_override_material(i, _mat(m.mesh.surface_get_material(i).resource_name))
		if m.name == "zaag_blad": _blade = m
	r.free()
	for i: int in 2:
		var g: MeshInstance3D = MeshInstance3D.new(); g.mesh = _blade.mesh; g.position = _blade.position; g.transparency = 0.55; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.visible = false; add_child(g); _ghosts.append(g)
		for k: int in g.mesh.get_surface_count(): g.set_surface_override_material(k, _blade.get_surface_override_material(k))

## Glad geslepen staal; het gedeelde staal van het meubilair is te grof geborsteld voor zo'n klein blad.
static func _mat(n: String) -> Material:
	if n != "steel": return MaterialLibrary.get_material(n)
	if _steel == null: _steel = StandardMaterial3D.new(); _steel.albedo_color = Color(0.80, 0.81, 0.83); _steel.metallic = 0.7; _steel.roughness = 0.34
	return _steel

func _process(delta: float) -> void:
	_k = move_toward(_k, 1.0 if running and is_visible_in_tree() else 0.0, delta * 6.0)
	if _k <= 0.0 and not _ghosts[0].visible: return
	_flip = -_flip; _blade.rotation.z = SWING * _k * _flip * randf_range(0.5, 1.0)
	for i: int in 2: _ghosts[i].visible = _k > 0.05; _ghosts[i].rotation.z = SWING * _k * (1.0 if i == 0 else -1.0)

## Zet het blad op punt p van het oppervlak (buitennormaal n), snijrichting along; geeft de richting van de steel terug.
func aim(p: Vector3, n: Vector3, along: Vector3, to_cam: Vector3) -> Vector3:
	var y: Vector3 = (n * 0.36 + (along - n * along.dot(n)).normalized() * 0.93).normalized(); var z: Vector3 = along.cross(n).normalized()
	if z.dot(to_cam) < 0.0: z = -z     # motor aan de achterkant, zodat je het blad ziet snijden
	global_transform = Transform3D(Basis(y.cross(z), y, z), p + n * RADIUS - y * RADIUS); return y
