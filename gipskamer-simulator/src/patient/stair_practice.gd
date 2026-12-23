class_name StairPractice
extends Node3D
## Oefentrap met drie treden en twee leuningen. De patient staat met een hand aan de leuning en beide krukken in de andere hand.
## Omhoog: eerst het goede been. Omlaag: eerst de krukken en het zere been. De speler geeft bij elke tree de aanwijzing.

signal stepped(ok: bool)
signal finished(mistakes: int)

const N: int = 3
const RISE: float = 0.16
const DEPTH: float = 0.29
const WIDTH: float = 0.86
const TOP: float = 1.0                 ## diepte van het plateau
const RAIL: float = 0.96
const MOVE: float = 1.35               ## seconden per beweging

var actor: PatientActor
var down: bool = false                 ## nu op weg naar beneden
var mistakes: int = 0
var over: bool = false
var _good: float = 0.0                 ## op welke tree staat het goede been (0..N), tijdens de beweging gebroken
var _bad: float = 0.0
var _t: float = -1.0
var _who: String = ""                  ## "goed" of "zeer"
var _wrong: bool = false
var _turn: float = -1.0
var _wob: float = 0.0

func _init() -> void:
	name = "Oefentrap"
	for i: int in N + 1:
		var last: bool = i == N
		if i == 0: continue
		var d: float = TOP if last else DEPTH; var z: float = (i - 1) * DEPTH + d * 0.5; _box(Vector3(WIDTH, i * RISE - 0.004, d), Vector3(0, (i * RISE - 0.004) * 0.5, z), "wood"); _box(Vector3(WIDTH + 0.01, 0.02, d + 0.02), Vector3(0, i * RISE - 0.01, z), "terrazzo"); _box(Vector3(WIDTH + 0.012, 0.022, 0.035), Vector3(0, i * RISE - 0.0105, (i - 1) * DEPTH + 0.010), "rubber")
	for x: float in [-1.0, 1.0]:
		var px: float = x * (WIDTH * 0.5 + 0.03); var a: Vector3 = Vector3(px, RAIL, -0.32); var b: Vector3 = Vector3(px, RAIL, 0.0); var c: Vector3 = Vector3(px, RAIL + N * RISE, N * DEPTH); var e: Vector3 = Vector3(px, RAIL + N * RISE, (N - 1) * DEPTH + TOP - 0.03)
		for q: Array in [[a, b], [b, c], [c, e]]: _tube(q[0], q[1], 0.019, "wood")
		for q2: Vector3 in [a, b, c, e]: _tube(Vector3(px, 0.0, q2.z), q2, 0.013, "steel"); _ball(q2, 0.0195)
		_tube(b.lerp(c, 0.5) * Vector3(1, 0, 1), b.lerp(c, 0.5), 0.013, "steel")

func _part(m: Mesh, t: Transform3D, mat: String) -> void:
	var i: MeshInstance3D = MeshInstance3D.new(); i.mesh = m; i.transform = t; i.material_override = MaterialLibrary.get_material(mat); add_child(i)

func _box(s: Vector3, at: Vector3, mat: String) -> void: var m: BoxMesh = BoxMesh.new(); m.size = s; _part(m, Transform3D(Basis(), at), mat)

func _ball(at: Vector3, r: float) -> void: var m: SphereMesh = SphereMesh.new(); m.radius = r; m.height = r * 2.0; _part(m, Transform3D(Basis(), at), "wood")

func _tube(a: Vector3, b: Vector3, r: float, mat: String) -> void:
	var m: CylinderMesh = CylinderMesh.new(); m.top_radius = r; m.bottom_radius = r; m.height = a.distance_to(b); m.radial_segments = 24; var y: Vector3 = (b - a).normalized(); var x: Vector3 = y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized(); _part(m, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), mat)

func begin(a: PatientActor) -> void:
	actor = a; actor.stairs = self; actor.sitting = false; actor.lying = false; actor._trans = 1.0; actor._path.clear(); _place()

func busy() -> bool: return _t >= 0.0 or _turn >= 0.0

## Welk been hoort nu: omhoog begint het goede been, omlaag het zere been.
func next() -> String:
	if _good == _bad: return "zeer" if down else "goed"
	return "goed" if down else "zeer"

func choose(who: String) -> void:
	if busy() or over: return
	_who = who; _wrong = who != next(); _t = 0.0
	if _wrong: mistakes += 1

func advance(delta: float) -> void:
	_wob = maxf(0.0, _wob - delta)
	if _turn >= 0.0:
		_turn += delta / 1.6
		if _turn >= 1.0: _turn = -1.0; down = true; _good = 0.0; _bad = 0.0
	elif _t >= 0.0:
		_t += delta / MOVE
		if _t >= 1.0:
			_t = -1.0; var ok: bool = not _wrong
			if ok:
				if _who == "goed": _good = roundf(_good + 1.0)
				else: _bad = roundf(_bad + 1.0)
			_wrong = false; stepped.emit(ok)
			if _good == N and _bad == N:
				if down: over = true; finished.emit(mistakes)
				else: _turn = 0.0

## Plaats vooruit en hoogte van tree i, gezien vanaf het begin van deze kant.
func _spot(i: float, lift: float = 0.0) -> Vector2:
	var k: int = clampi(floori(i), 0, N - 1); var f: float = i - k; var p: Array[Vector2] = []
	for j: int in [k, k + 1]: p.append(Vector2((j - 0.5) * DEPTH - 0.02 if not down else j * DEPTH - 0.08, j * RISE * (-1.0 if down else 1.0)))
	if i >= N: return p[1]
	var h: float = smoothstep(0.0, 0.6, f) if not down else smoothstep(0.4, 1.0, f); return Vector2(lerpf(p[0].x, p[1].x, smoothstep(0.15, 0.95, f)), lerpf(p[0].y, p[1].y, h) + lift * pow(sin(f * PI), 2.0))

func _origin() -> Vector3: return Vector3.ZERO if not down else Vector3(0, N * RISE, (N - 1) * DEPTH + 0.10)

func _now() -> Array[float]:
	var g: float = _good; var b: float = _bad; var k: float = 0.0
	if _t >= 0.0: k = smoothstep(0.0, 1.0, _t) if not _wrong else 0.42 * pow(sin(_t * PI), 2.0)
	if _who == "goed": g += minf(k, 0.9999) if _t >= 0.0 else 0.0
	else: b += minf(k, 0.9999) if _t >= 0.0 else 0.0
	return [g, b]

## Zet het lichaam op de trap en de benen, handen en krukken erbij.
func _place() -> void:
	var n: Array[float] = _now(); var fg: Vector2 = _spot(n[0], 0.05); var fb: Vector2 = _spot(n[1], 0.05); var mid: float = (fg.x + fb.x) * 0.5; var y: float = _spot(n[1]).y
	if _good == _bad and _who == "zeer" and _t >= 0.0 and not down: y = _spot(_bad).y   # fout: op het zere been komt het lichaam niet omhoog
	var o: Vector3 = _origin(); var yaw: float = PI if down else 0.0
	if _turn >= 0.0: var q: float = smoothstep(0.0, 1.0, _turn); yaw = PI * q; o = Vector3(0, N * RISE, lerpf((N - 0.5) * DEPTH - 0.02, (N - 1) * DEPTH + 0.04, q)); mid = 0.0; y = 0.0; fg = Vector2.ZERO; fb = Vector2.ZERO
	actor.global_transform = global_transform * Transform3D(Basis(Vector3.UP, yaw), o + (Vector3(0, y, mid) if yaw < 1.0 else Vector3(0, y, -mid)))
	actor.stand(); var p: PoseSolver = actor.pose; var bad: String = actor.state.profile.side; var good: String = "R" if bad == "L" else "L"; var ri: int = p.b("root"); var shake: float = sin(_wob * 26.0) * 0.03 * _wob
	if _wrong and _t > 0.3: _wob = 0.5
	p.sk.set_bone_pose_position(ri, p.sk.get_bone_rest(ri).origin + Vector3(shake, -0.035, 0.0)); actor._lean(0.10 if not down else 0.04)
	var hop: float = 0.0
	for s: String in [good, bad]:
		var f: Vector2 = fg if s == good else fb; var an: Vector3 = p.rest_pos("foot." + s); var hip: Vector3 = p.pos("upperleg01." + s); var x: float = 1.0 if s == "L" else -1.0; var up: float = float(actor.foot_lift.get(s, 0.0)) + (0.035 if s == bad else hop)
		var to: Vector3 = Vector3(an.x * 0.8, an.y + f.y - y + up, an.z + f.x - mid)
		p.two_bone("upperleg01." + s, "lowerleg01." + s, "foot." + s, to, hip + Vector3(x * 0.05, -0.4, 1.0))
		if s == bad:
			if actor.state.profile.long: actor._fixed_knee(Vector3(x * 0.05, -1.0, 0.36 + (f.x - mid) * 0.9))
			actor._bend_joint("foot." + s)
		else: p.aim("foot." + s, "toe2-1." + s, (p.rest_pos("toe2-1." + s) - p.rest_pos("foot." + s)).normalized())
	# krukken bij het zere been, in de hand aan de goede kant; de andere hand glijdt langs de leuning
	var h: float = actor.grip_height(); var c: int = 0 if good == "L" else 1; var cx: float = 1.0 if good == "L" else -1.0; var cr: Crutches = actor.crutches
	if cr != null:
		cr.mode("trap"); var tip: Vector3 = Vector3(cx * 0.30, fb.y - y, fb.x - mid + 0.07); var hand: Vector3 = tip + (Vector3(cx * 0.265, tip.y + h, 0.09) - tip).normalized() * h
		for i: int in 2: var off: Vector3 = Vector3(0, 0, 0) if i == c else Vector3(cx * 0.050, 0.0, 0.012); cr.place(i, tip + off, hand + off)
		actor._hand_to(c, 1.0)
	_rail_hand(bad, mid, y, yaw)

func _rail_hand(s: String, mid: float, y: float, yaw: float) -> void:
	var p: PoseSolver = actor.pose; var x: float = 1.0 if s == "L" else -1.0; var o: Vector3 = _origin(); var fwd: float = 0.02 if yaw > 1.6 else 0.20   # omlaag is de leuning laag: hand dichtbij houden
	var at: Callable = func(ahead: float) -> Vector3:   # punt op de leuning in de ruimte van de patient
		var w: Vector3 = actor.transform * Vector3(0, 0, ahead) if get_parent() == actor.get_parent() else Vector3.ZERO; var l: Vector3 = transform.affine_inverse() * w; var rh: float = RAIL + clampf(l.z / DEPTH, 0.0, N) * RISE; return actor.transform.affine_inverse() * (transform * Vector3(signf((transform.affine_inverse() * (actor.transform * Vector3(x, 0, 0))).x) * (WIDTH * 0.5 + 0.03), rh, l.z))
	var g: Vector3 = at.call(fwd); var dir: Vector3 = ((at.call(fwd + 0.12) as Vector3) - g).normalized(); var turn: float = sin(clampf(_turn, 0.0, 1.0) * PI) if _turn >= 0.0 else 0.0
	for q: String in ["upperarm01.", "lowerarm01.", "lowerarm02.", "wrist."]: p.sk.set_bone_pose_rotation(p.b(q + s), p.sk.get_bone_rest(p.b(q + s)).basis.get_rotation_quaternion())
	var sh: Vector3 = p.pos("upperarm01." + s); var wr: Vector3 = g - dir * 0.075 + Vector3(-x * 0.006, 0.040, 0.0); wr = wr.lerp(sh + Vector3(x * 0.12, -0.45, 0.10), turn)
	p.two_bone("upperarm01." + s, "lowerarm01." + s, "wrist." + s, wr, sh + Vector3(x * 0.35, -0.5, -0.8))
	var row: Vector3 = p.rest_pos("finger2-1." + s) - p.rest_pos("finger5-1." + s); var to: Vector3 = (dir + Vector3(x * 0.15, -0.22, 0)).normalized()
	p.twist("lowerarm02." + s, "wrist." + s, row, Vector3(-x, 0.0, 0.0)); p.aim("wrist." + s, "finger3-1." + s, to); p.twist("wrist." + s, "finger3-1." + s, row, Vector3(-x, 0.15, 0.0))
	for f: int in range(2, 6): p.curl("finger%d" % f, s, lerpf(0.75, 0.3, turn), actor.finger_axis(s))
	p.curl("finger1", s, 0.25, actor.finger_axis(s), 2)

func pose(delta: float) -> void: advance(delta); _place()

func _exit_tree() -> void:
	if is_instance_valid(actor) and actor.stairs == self: actor.stairs = null
