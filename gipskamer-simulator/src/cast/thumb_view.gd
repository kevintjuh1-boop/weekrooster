class_name ThumbView
extends Node3D
## Gips om de duim: watten en gips in een spiraal van de duimbasis tot vlak onder het bovenste kootje.
## De ringen zijn in Blender aan de echte duim gemeten (LimbProfile.thumb).

const TURNS: float = 6.0
const PAD: float = 0.0026
const SHELL: float = 0.0050
var _actor: PatientActor
var mate: PatientState                ## ander gewond ledemaat dan het actieve

func _st() -> PatientState: return mate if mate != null else _actor.state

var _pad: MeshInstance3D
var _shell: MeshInstance3D
var _key: String = ""

func setup(a: PatientActor) -> void:
	_actor = a; _pad = RollView._node_plain(self); _shell = RollView._node_plain(self); show_now()

func _data() -> Dictionary: return _st().profile.thumb

## Ring i (mag gebroken zijn): midden, e1, e2 in rustruimte.
func _ring(f: float) -> Array[Vector3]:
	var d: Dictionary = _data(); var n: int = int(d["rows"]); var i: int = clampi(int(f), 0, n - 2); var u: float = clampf(f - i, 0.0, 1.0); var r: Array[Vector3] = []
	for k: String in ["center", "e1", "e2"]: r.append(LimbProfile._v(d[k][i]).lerp(LimbProfile._v(d[k][i + 1]), u))
	return r

func _radius(f: float, a: float) -> float:
	var d: Dictionary = _data(); var n: int = int(d["rows"]); var m: int = int(d["cols"]); var i: int = clampi(int(f), 0, n - 2); var u: float = clampf(f - i, 0.0, 1.0); var j: int = posmod(int(roundf(a / TAU * m)), m)
	return lerpf(float(d["radius"][i * m + j]), float(d["radius"][(i + 1) * m + j]), u)

## Plek van de rol bij voortgang k: punt, as en richting naar buiten (wereld).
func spot(k: float, a: float) -> Array[Vector3]:
	var f: float = k * (int(_data()["rows"]) - 1); var r: Array[Vector3] = _ring(f); var q: Vector3 = r[1] * cos(a) + r[2] * sin(a); var b: Basis = global_basis
	return [global_transform * (r[0] + q * (_radius(f, a) + SHELL)), (b * r[1].cross(r[2])).normalized(), (b * q).normalized()]

func show_now() -> void:
	var t: Dictionary = _st().cast.state.thumb; visible = not _st().profile.leg and not t.is_empty() and float(t.get("k", 0.0)) > 0.01
	if not visible: return
	var k: float = t["k"]; var id: StringName = StringName(t["m"]); var c: int = int(t["c"])
	var key: String = "%s%d" % [id, c]
	if key != _key: _key = key; _pad.material_override = RollView._look(&"watten", 0, 0.05); _shell.material_override = RollView._look(id, c, 0.025)
	(_shell.material_override as ShaderMaterial).set_shader_parameter("wetness", 1.0 - _st().cast.state.cure)
	_tube(_pad, k, PAD, 1.0); _tube(_shell, k, SHELL, 0.0)

## Buis tot voortgang k; de slagen tekenen zich af als een lichte spiraal. more = hoeveel ringen verder dan het gips.
func _tube(m: MeshInstance3D, k: float, lift: float, more: float) -> void:
	var d: Dictionary = _data(); var n: int = int(d["rows"]); var cols: int = 37; var end: float = k * (n - 1.6) + more * 1.3 * k; var rows: int = maxi(3, int(end * 2.0) + 2)
	var v: PackedVector3Array = PackedVector3Array(); var nn: PackedVector3Array = PackedVector3Array(); var uv: PackedVector2Array = PackedVector2Array(); var run: float = 0.0; var last: Vector3 = _ring(0.0)[0]
	for i: int in rows + 2:
		var f: float = end * minf(1.0, float(i) / (rows - 1)); var r: Array[Vector3] = _ring(f); run += r[0].distance_to(last); last = r[0]; var ax: Vector3 = r[1].cross(r[2]); var inn: float = 0.0 if i < rows else 0.4 if i == rows else 1.0
		for j: int in cols:
			var a: float = TAU * j / (cols - 1); var o: Vector3 = r[1] * cos(a) + r[2] * sin(a); var turn: float = fposmod(f / (n - 1) * TURNS - a / TAU, 1.0)
			var h: float = lift + (0.0005 * turn if more == 0.0 else 0.0); v.append(r[0] + o * (_radius(f, a) + lerpf(h, 0.0002, inn)) + ax * 0.0008 * sin(inn * PI)); nn.append((o * (1.0 - inn) + ax * inn).normalized()); uv.append(Vector2(a / TAU * 0.075, run + lift * inn))
	RollView._fill(m, v, nn, uv, cols, rows + 2, 0.3); m.visible = true
