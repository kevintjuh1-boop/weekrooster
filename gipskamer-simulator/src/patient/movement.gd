class_name Movement
extends RefCounted
## Kleine en grote bewegingen van de patient zelf: samen of alleen oefenen na het gips, en wat mensen doen terwijl ze zitten.
## Hoe ver en hoe vlot een gewricht beweegt volgt uit de patienttoestand; deze klasse verandert die toestand niet.

const HOLD: float = 0.7                                ## seconden om een beweging in of uit te laten vloeien
var a: PatientActor
var quiet: bool = false                                ## tijdens het gipsen zit men stil
var pain: float = 0.0                                  ## gezicht tijdens het bewegen
var worry: float = 0.0
var reach: float = 0.0                                 ## grootste uitslag van het bewogen gewricht deze ronde (rad)
var leg_hold: float = -1.0
var _todo: Array[StringName] = []
var _now: StringName = &""
var _t: float = 0.0
var _dur: float = 0.0
var _k: float = 0.0
var _idle: float = 9.0
var _pose_before: int = -1
var _shift: Vector2 = Vector2.ZERO
var _shift_to: Vector2 = Vector2.ZERO
var _mark: Node3D
var _done: Callable
var _strained: bool = false

func _init(actor: PatientActor) -> void:
	a = actor; _mark = Node3D.new(); a.add_child(_mark)

func busy() -> bool: return _now != &"" or not _todo.is_empty()

func practising() -> bool: return _pose_before >= 0

func bare() -> bool: return a.state.cast.state.is_empty() and a.state.aid == &""

## Oefeningen die bij dit letsel horen: het gewricht dat stil heeft gestaan en alles eromheen.
func program() -> Array[StringName]:
	var s: PatientState = a.state; var near: bool = InjurySites.near_joint(s.profile.site); var r: Array[StringName] = []
	if s.profile.leg:
		r = [&"enkel", &"tenen", &"enkelrond"]
		if near or s.joint_mobility < 0.95: r.push_front(&"knie")
	else:
		r = [&"pols", &"vuist", &"polsrond"]
		if s.profile.site == &"schouder": return [&"schouder", &"elleboog", &"vuist"]
		if near or s.joint_mobility < 0.95: r.push_front(&"elleboog")
		if s.thumb_mobility < 0.95 or s.profile.site == &"duim": r.append(&"duim")
	return r

func practice(done: Callable = Callable(), short: bool = false) -> bool:
	if not a.sitting or a.walking() or a._trans < 1.0 or not bare(): return false
	stop(); _todo = program(); _done = done
	if short: _todo.resize(2)
	_pose_before = a.arm_pose
	if not a.state.profile.leg: a.set_arm(PatientActor.ArmPose.RAISED)
	return true

func stop() -> void:
	if _pose_before >= 0 and a.arm_pose == PatientActor.ArmPose.RAISED and not a.state.profile.leg: a.set_arm(_pose_before as PatientActor.ArmPose)
	_todo.clear(); _now = &""; _k = 0.0; _pose_before = -1; leg_hold = -1.0; a.glance = null; pain = 0.0; worry = 0.0

func play(kind: StringName, sec: float) -> void:
	if busy(): return
	_now = kind; _dur = sec; _t = 0.0; _k = 0.0; reach = 0.0; _strained = false

func wave() -> void: _now = &""; _todo.clear(); play(&"zwaaien", 1.9)

func mobility(kind: StringName) -> float:
	var s: PatientState = a.state
	match kind:
		&"vuist", &"tenen", &"wriemelen": return s.finger_mobility
		&"elleboog", &"knie": return s.joint_mobility
		&"duim": return s.thumb_mobility
		&"schouder": return s.shoulder_mobility
	return s.wrist_mobility

## Heen en weer met een rustpunt aan het eind; een stijf gewricht komt er langzaam en trillend.
static func sweep(t: float, period: float) -> float:
	var x: float = sin(t / period * TAU); return signf(x) * (1.0 - pow(1.0 - absf(x), 2.2))

func _next() -> void:
	if _todo.is_empty():
		var d: Callable = _done; _done = Callable()
		if _pose_before >= 0: stop()
		if d.is_valid(): d.call()
		return
	var n: StringName = _todo.pop_front(); play_now(n)

func play_now(n: StringName) -> void: _now = n; _t = 0.0; _k = 0.0; reach = 0.0; _strained = false; _dur = lerpf(12.5, 8.0, mobility(n))

## Voor het bepalen van de houding: romp en tijd.
func pre(delta: float) -> void:
	var free: bool = a.sitting and not a.walking() and a._trans >= 1.0
	if not free and _now != &"zwaaien":
		if busy(): stop()
		_shift = Vector2.ZERO; _shift_to = Vector2.ZERO; return
	pain = move_toward(pain, 0.0, delta * 0.8); worry = move_toward(worry, 0.0, delta * 0.5)
	if _now != &"":
		_t += delta; _k = smoothstep(0.0, HOLD, _t) * smoothstep(0.0, HOLD, _dur - _t)
		if _t >= _dur: _now = &""; a.glance = null; _k = 0.0; _next()
	elif practising() and a._arm_t >= 1.0: _next()
	elif not practising() and free:
		_idle -= delta
		if _idle < 0.0: _idle = a.rng.randf_range(7.0, 17.0); _pick()
	if free:
		_shift = _shift.lerp(_shift_to, 1.0 - exp(-delta * 2.2)); var i: int = a.pose.b("spine04")
		a.skeleton.set_bone_pose_rotation(i, a.skeleton.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(Vector3.FORWARD, _shift.x) * Quaternion(Vector3.RIGHT, _shift.y))
	leg_hold = -1.0
	if practising() and a.state.profile.leg and a._leg_goal() < 0.5 and _now in [&"enkel", &"tenen", &"enkelrond"]: leg_hold = 0.45
	elif _now == &"knie": leg_hold = 0.0

## Wat iemand uit zichzelf doet hangt af van hoe die zich voelt.
func _pick() -> void:
	var s: PatientState = a.state; var opts: Array[Array] = [[&"verzitten", 1.2 + (1.0 - s.comfort)], [&"rondkijken", 0.8]]
	if quiet: return
	if s.pain > 0.22: opts.append([&"wrijven", s.pain * 3.0])
	if not s.cast.state.is_empty(): opts.append([&"wriemelen", 1.4])
	if stiff(): opts.append([&"oefenen", 3.5])
	var sum: float = 0.0
	for o: Array in opts: sum += float(o[1])
	var r: float = a.rng.randf() * sum
	for o: Array in opts:
		r -= float(o[1])
		if r > 0.0: continue
		match o[0]:
			&"verzitten": _shift_to = Vector2(a.rng.randf_range(-0.05, 0.05), a.rng.randf_range(-0.03, 0.05))
			&"oefenen": practice(Callable(), true)
			&"wrijven": a.rub()
			_: play(o[0], a.rng.randf_range(2.6, 4.2))
		return

## Stijf geworden en sterk genoeg genezen om te mogen bewegen.
func stiff() -> bool:
	var s: PatientState = a.state; return bare() and s.fracture.callus > 0.6 and minf(minf(s.wrist_mobility, s.finger_mobility), minf(s.joint_mobility, minf(s.thumb_mobility, s.shoulder_mobility))) < 0.88 and s.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "verwijderd")

## Na het bepalen van de houding: het gewricht zelf bewegen.
func post(_delta: float) -> void:
	if _now == &"" or _k <= 0.0: return
	var s: PatientState = a.state; var p: LimbProfile = s.profile; var side: String = p.side; var mob: float = mobility(_now); var per: float = lerpf(6.2, 3.6, mob)
	var w: float = sweep(_t - HOLD * 0.5, per) * _k; var tremble: float = sin(_t * 39.0) * 0.010 * (1.0 - mob) * absf(w); var ang: float = 0.0
	match _now:
		&"pols", &"enkel":
			var full: float = 1.05 if not p.leg else (0.42 if w > 0.0 else 0.70); ang = w * lerpf(0.10, full, mob) + tremble; _hinge("wrist." if not p.leg else "foot.", _flex_axis(), ang)
		&"polsrond", &"enkelrond":
			var r: float = lerpf(0.06, 0.42 if not p.leg else 0.26, mob) * _k; var f: float = _t / per * TAU; ang = r
			_hinge("wrist." if not p.leg else "foot.", _flex_axis(), sin(f) * r); _hinge("wrist." if not p.leg else "foot.", (a.limb_xf().basis * p.dorsal).normalized() if not p.leg else (a.limb_xf().basis * p.axis).normalized(), (cos(f) - 1.0 + _k) * r * 0.55)
		&"vuist", &"duim": ang = (0.5 - 0.5 * cos(_t / per * TAU)) * _k * lerpf(0.35, 1.35, mob); _fingers(ang + 0.1)
		&"tenen": ang = w * lerpf(0.12, 0.6, mob); a._toes(ang)
		&"wriemelen":
			for f: int in range(1 if p.leg else 2, 6): var z: float = (0.5 + 0.5 * sin(_t * 5.0 - f * 0.9)) * lerpf(0.15, 0.7, mob) * _k; a.pose.curl(("toe%d" if p.leg else "finger%d") % f, side, 0.18 + z, Vector3.RIGHT if p.leg else a.finger_axis(side))
		&"schouder":   # arm rustig van het lichaam af heffen en laten zakken
			ang = (0.5 - 0.5 * cos(_t / per * TAU)) * _k * lerpf(0.12, 0.75, mob) + tremble; _hinge("upperarm01.", Vector3.RIGHT, -ang)
		&"elleboog":
			var e: Vector3 = a.pose.pos("lowerarm01." + side); var up: Vector3 = (e - a.pose.pos("upperarm01." + side)).normalized(); var fore: Vector3 = (a.pose.pos("wrist." + side) - e).normalized()
			ang = (0.5 - 0.5 * cos(_t / per * TAU)) * _k * lerpf(0.15, 0.85, mob) + tremble; _hinge("lowerarm01.", up.cross(fore), ang)
		&"knie":
			var q: Vector3 = a.pose.pos("lowerleg01." + side); var th: Vector3 = (q - a.pose.pos("upperleg01." + side)).normalized(); var sh: Vector3 = (a.pose.pos("foot." + side) - q).normalized()
			var c: float = (0.5 - 0.5 * cos(_t / per * TAU)) * _k; var hang: bool = th.dot(sh) < 0.6; ang = c * lerpf(0.20, 1.15, mob) + tremble; _hinge("lowerleg01.", th.cross((sh + Vector3.DOWN * 0.3).normalized()), -ang if hang else ang)
		&"rondkijken": _mark.position = a.pose.pos("head") + Vector3(sin(_t * 1.1) * 1.4, -0.1, 1.2); a.glance = _mark
		&"zwaaien": _wave()
	reach = maxf(reach, absf(ang))
	if not (_now in [&"rondkijken", &"zwaaien", &"wriemelen"]):   # kijkt mee, en aan het einde van de beweging trekt het
		_mark.global_position = a.limb.global_transform * p.axis_point(p.t_wrist); a.glance = _mark; var edge: float = smoothstep(0.75, 1.0, absf(w))
		pain = maxf(pain, edge * clampf((1.0 - mob) * 0.75 + s.pain * 0.4 - 0.12, 0.0, 0.8)); worry = maxf(worry, clampf(0.75 - mob, 0.0, 0.5))
		if edge > 0.9 and pain > 0.42 and not _strained: _strained = true; a.strained.emit()

func _flex_axis() -> Vector3:
	var b: Basis = a.limb_xf().basis; return (b * a.state.profile.axis).cross(b * a.state.profile.dorsal).normalized()

func _hinge(bone: String, axis: Vector3, ang: float) -> void:
	if axis.length_squared() > 1e-6: a.pose.rotate_global(bone + a.state.profile.side, Quaternion(axis.normalized(), ang))

func _fingers(x: float) -> void:
	var s: String = a.state.profile.side; var ax: Vector3 = a.finger_axis(s)
	if _now == &"vuist": a.relax_fingers(s, x)
	else: a.pose.curl("finger1", s, x * 0.45, ax, 2); a.pose.curl("finger5", s, x * 0.7, ax)

## Met de gezonde hand gedag zeggen.
func _wave() -> void:
	var s: String = "R" if a.state.profile.side == "L" else "L"; var x: float = 1.0 if s == "L" else -1.0; var sh: Vector3 = a.pose.pos("upperarm01." + s); var ids: Array[int] = [a.pose.b("upperarm01." + s), a.pose.b("lowerarm01." + s)]; var old: Array[Quaternion] = []
	for i: int in ids: old.append(a.skeleton.get_bone_pose_rotation(i)); a.skeleton.set_bone_pose_rotation(i, a.skeleton.get_bone_rest(i).basis.get_rotation_quaternion())
	a.pose.two_bone("upperarm01." + s, "lowerarm01." + s, "wrist." + s, sh + Vector3(x * (0.17 + 0.055 * sin(_t * 8.5)), 0.20, 0.20), sh + Vector3(x * 0.5, -0.6, -0.1))
	for i: int in 2: a.skeleton.set_bone_pose_rotation(ids[i], old[i].slerp(a.skeleton.get_bone_pose_rotation(ids[i]), _k))
	a.relax_fingers(s, 0.12)
