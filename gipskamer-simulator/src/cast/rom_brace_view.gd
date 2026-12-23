class_name RomBraceView
extends WalkerView
## Instelbare scharnierbrace: gewatteerde manchetten met klittenbanden, metalen stangen aan beide kanten en een scharnier
## met gradenschijf. Twee gekleurde pennen op de schijf zijn echte aanslagen: de stang kan er niet voorbij.

const DISC: float = 0.0270
const PIN: Array[Color] = [Color(1.0, 0.70, 0.12), Color(0.20, 0.62, 1.0)]     ## strekken, buigen
var kind: StringName
var at: Vector3                        ## gewricht (rusthouding)
var out: Vector3                       ## naar de buitenkant, tevens draaias
var arm: Vector3                       ## richting van het bewegende deel in gipsstand
var turn: float = 1.0                  ## draairichting bij meer graden
var face: Vector3                      ## midden van de gradenschijf
var pins: Array[Node3D] = []
var tags: Array[Label3D] = []
var _bend: Vector2                     ## overgang van stil naar meedraaiend deel (enkel)

static func build_rom(prof: LimbProfile, view: CastView, k: StringName, lim: Vector2) -> RomBraceView:
	var w: RomBraceView = RomBraceView.new(); w.name = "Scharnierbrace"; w.p = prof; w.cv = view; w.kind = k; w._whole = prof.long; w._measure(); w._axes()
	if k == &"rom_enkel": w._boot()
	else: w._cuffs()
	w._finish(); w._pins(); w.set_limits(lim); w.set_angle(float(RomBrace.KINDS[k]["gips"]))
	for c: Node in w.get_children():
		if c is MeshInstance3D: (c as MeshInstance3D).extra_cull_margin = 0.5
	return w

## Draaias en draairichting; ook nodig voor de houding, dus zonder model te berekenen.
static func hinge_of(prof: LimbProfile, k: StringName) -> Array[Vector3]:
	var x: Vector3 = prof.radial if k == &"rom_enkel" else prof.hinge * (1.0 if (prof.hinge.dot(prof.radial) >= 0.0) == prof.leg else -1.0)   # been: buitenkant; arm: de kant die van de romp af wijst
	var m: Vector3 = prof.axis_at(prof.t1) if k == &"rom_enkel" else -(prof.upper * prof.upper_axis); x = (x - m * x.dot(m)).normalized()
	return [prof.ankle if k == &"rom_enkel" else prof.joint, x * signf(x.cross(m).dot(prof.axis)), m.normalized(), x]

func _axes() -> void:
	var h: Array[Vector3] = hinge_of(p, kind); at = h[0]; out = h[3]; arm = h[2]; turn = signf(h[1].dot(out))
	if p.leg: _bend = Vector2(p.bend_t + p.bend_r * p.bend_a * 0.15, p.bend_t + p.bend_r * p.bend_a * 0.85)

func _weight(q: Vector3) -> float: return smoothstep(_bend.x, _bend.y, p.to_limb(q).x)

## Hoek rond het ledemaat van de buiten- of binnenkant.
func _side(d: Vector3) -> float: return atan2(d.dot(p.radial_at(p.t_wrist * 0.5)), d.dot(p.dorsal_at(p.t_wrist * 0.5)))

func _cuffs() -> void:
	var web: ShaderMaterial = _mat(2, Color(0.032, 0.034, 0.038)); var ring: ShaderMaterial = _mat(4, Color(0.05, 0.052, 0.058)); var hi: float = p.top_t - p.top_r * p.top_a; var s: float = 1.0; var up: Vector2; var lo: Vector2
	if p.leg: up = Vector2(p.t0 + 0.014, hi - 0.050); lo = Vector2(p.top_t + 0.062, p.top_t + 0.270)
	else: up = Vector2(p.t0 + 0.006, hi + 0.002); lo = Vector2(p.top_t + 0.014, p.t_wrist - 0.022)
	for part: int in 2:
		var r: Vector2 = up if part == 0 else lo; _w = 1.0 if part == 0 else 0.0; _liner(r.x, r.y); var n: int = 2 if r.y - r.x > 0.09 else 1
		for k: int in n: _strap(lerpf(r.x + 0.030, r.y - 0.030, float(k) / maxi(1, n - 1)) if n > 1 else (r.x + r.y) * 0.5, 1.52, LINER + 0.0050, web, ring, s); s = -s
	for d: Vector3 in [out, -out] as Array[Vector3]:
		var th: float = _side(d); var far: float = 0.0
		for k: int in 7: var t: float = lerpf(hi - 0.012, p.top_t + 0.012, k / 6.0); far = maxf(far, (p.axis_point(t) + p.dir(th, t) * _rad(t, th) - at).dot(d))
		var c: Vector3 = at + d * (far + 0.012); _hinge(c, d)
		_w = 0.0; _bar(c, _line(lo.x + 0.012, lo.y - 0.014, th), d); _w = 1.0; _bar(c, _line(up.y - 0.012, up.x + 0.012, th), d)
	_w = 0.0

func _line(a: float, b: float, th: float) -> PackedVector3Array:
	var r: PackedVector3Array = PackedVector3Array()
	for k: int in 9: var t: float = lerpf(a, b, k / 8.0); r.append(p.axis_point(t) + p.dir(th, t) * (_rad(t, th) + LINER + 0.0022))
	return r

## Enkel: loopschoen met losse voet- en beenschaal, stangen langs de kuit en een voetstang tot op de zool.
func _boot() -> void:
	var grey: ShaderMaterial = _mat(0, Color(0.235, 0.25, 0.27)); var web: ShaderMaterial = _mat(2, Color(0.032, 0.034, 0.038)); var ring: ShaderMaterial = _mat(4, Color(0.05, 0.052, 0.058)); var ank: float = p.bend_t + p.bend_r * p.bend_a; var top: float = p.t_base + 0.022; var toe: float = p.t_mcp - 0.002
	_w = 1.0; _sole(LINER, false); _w = -1.0; _liner(top, toe); var calf: float = p.bend_t - top; var a: float = top + 0.022; var end: float = p.bend_t - 0.030
	_w = 0.0; var sm: ShaderMaterial = grey.duplicate(); sm.set_shader_parameter("vent", Vector2(a + 0.035, end - 0.045)); sm.set_shader_parameter("vent_u", 0.036)
	_panel(a, end, func(t: float) -> float: return lerpf(0.98, 1.22, smoothstep(a, end, t)), LINER, sm, false, 0.022); _plate(top + 0.030, p.bend_t - 0.040, grey)
	var s: float = 1.0
	for f: float in [0.12, 0.40, 0.66]: _strap(a + calf * f, 1.52, LINER + SHELL + 0.0040, web, ring, s); s = -s
	_w = 1.0; _panel(p.bend_t + p.bend_r * p.bend_a * 0.42, toe - 0.006, func(t: float) -> float: return lerpf(1.75, 2.02, smoothstep(ank - 0.02, toe, t)), LINER, grey, false, 0.020)
	for e: Vector2 in [Vector2(p.bend_t + p.bend_r * p.bend_a * 0.62, 1.50), Vector2(p.t_mcp - 0.030, 1.80)]: _strap(e.x, e.y, LINER + SHELL + 0.0014, web, ring, s); s = -s
	var down: Vector3 = -p.dorsal_at(p.t1)
	for d: Vector3 in [out, -out] as Array[Vector3]:
		var th: float = _side(d); var far: float = 0.0
		for k: int in 5: var t: float = p.bend_t - 0.05 + 0.012 * k; far = maxf(far, (p.axis_point(t) + p.dir(th, t) * _rad(t, th) - at).dot(d))
		var c: Vector3 = at + d * (far + LINER + SHELL + 0.008); _hinge(c, d)
		_w = 0.0; var l: PackedVector3Array = _line(p.bend_t - 0.075, a + 0.030, th)
		for k: int in l.size(): l[k] += d * SHELL
		_bar(c, l, d); _w = 1.0; var foot: PackedVector3Array = PackedVector3Array(); var low: float = (p.axis_point(p.t1) + down * cv.outer_radius(p.t1 - 0.02, PI) - at).dot(down)
		for k: int in 5: var q: Vector3 = c + down * lerpf(0.030, low + 0.004, k / 4.0); foot.append(q)
		_bar(c, foot, d)
	_w = 0.0

## Stang van het scharnier over de manchet: vlak profiel met afgeronde kanten.
func _bar(c: Vector3, rest: PackedVector3Array, d: Vector3) -> void:
	var q: PackedVector3Array = PackedVector3Array([c]); q.append_array(rest)
	var fine: PackedVector3Array = PackedVector3Array()
	for k: int in q.size() - 1:
		for i: int in 4: fine.append(q[k].lerp(q[k + 1], i / 4.0))
	fine.append(q[-1]); var n: int = fine.size()
	for it: int in 8:
		var m: PackedVector3Array = fine.duplicate()
		for k: int in range(1, n - 1): m[k] = (fine[k - 1] + fine[k] * 2.0 + fine[k + 1]) * 0.25
		fine = m
	var v: Array[PackedVector3Array] = []; var uv: Array[PackedVector2Array] = []; var ao: Array[PackedFloat32Array] = []; var hw: float = 0.0088; var len: float = 0.0
	for k: int in n:
		var tg: Vector3 = (fine[mini(k + 1, n - 1)] - fine[maxi(k - 1, 0)]).normalized(); var no: Vector3 = (d - tg * d.dot(tg)).normalized(); var sd: Vector3 = tg.cross(no); var r: PackedVector3Array = PackedVector3Array(); var u: PackedVector2Array = PackedVector2Array(); var s: PackedFloat32Array = PackedFloat32Array()
		if k > 0: len += fine[k].distance_to(fine[k - 1])
		var e: float = sqrt(clampf((n - 1 - k) / 1.5, 0.08, 1.0))
		for z: Vector2 in [Vector2(-1, 0), Vector2(-1, 0.7), Vector2(-0.86, 1), Vector2(0.86, 1), Vector2(1, 0.7), Vector2(1, 0), Vector2(-1, 0)] as Array[Vector2]: r.append(fine[k] + sd * z.x * hw * e + no * (z.y - 0.3) * 0.0034); u.append(Vector2(z.x * hw, len)); s.append(0.7 if z.y < 0.1 else 1.0)
		v.append(r); uv.append(u); ao.append(s)
	_grid(v, uv, ao, _steel)
	var riv: CylinderMesh = CylinderMesh.new(); riv.top_radius = 0.0032; riv.bottom_radius = 0.0040; riv.height = 0.0022; riv.radial_segments = 16
	for k: int in [int(n * 0.55), n - 3]: _put(riv, _dark, Transform3D(_basis(d), fine[k] + d * 0.0034))

var _steel: ShaderMaterial = _mat(9, Color(0.62, 0.64, 0.67))
var _dark: ShaderMaterial = _mat(4, Color(0.06, 0.063, 0.07))
var _white: ShaderMaterial = _mat(4, Color(0.86, 0.87, 0.88))

func _basis(d: Vector3) -> Basis: var x: Vector3 = arm; return Basis(x, d, x.cross(d)).orthonormalized()

## Scharnierhuis; aan de buitenkant met een gradenschijf en een wijzer op de bewegende stang.
func _hinge(c: Vector3, d: Vector3) -> void:
	var dial: bool = d.dot(out) > 0.0; var b: Basis = _basis(d); _w = 0.0
	for e: Array in [[DISC, DISC + 0.0014, 0.0068, 0.0, _dark], [DISC - 0.0022, DISC - 0.0022, 0.0010, 0.0038, _white if dial else _dark], [0.0062, 0.0070, 0.0040, 0.0056, _steel]]:
		var m: CylinderMesh = CylinderMesh.new(); m.top_radius = e[0]; m.bottom_radius = e[1]; m.height = e[2]; m.radial_segments = 48; _put(m, e[4], Transform3D(b, c + d * float(e[3])))
	if not dial: return
	face = c + d * 0.0046; var r: Vector2 = RomBrace.full(kind); var st: float = RomBrace.KINDS[kind]["stap"]; var n: int = int((r.y - r.x) / st)
	for k: int in n + 1:   # streepje per stand, langer bij elke derde
		var u: Vector3 = _ray(r.x + st * k); var big: bool = k % 3 == 0; var bx: BoxMesh = BoxMesh.new(); bx.size = Vector3(0.0050 if big else 0.0030, 0.0004, 0.0008); _put(bx, _dark, Transform3D(Basis(u, d, u.cross(d)), face + u * (DISC - 0.0052 if big else DISC - 0.0042)))
	_w = 1.0; var hand: BoxMesh = BoxMesh.new(); hand.size = Vector3(0.0145, 0.0012, 0.0020); _put(hand, _mat(4, Color(0.80, 0.08, 0.07)), Transform3D(Basis(arm, d, arm.cross(d)), face + arm * 0.0095 + d * 0.0010)); _w = 0.0

## Richting op de schijf van de bewegende stang bij zoveel graden.
func _ray(deg: float) -> Vector3: return arm.rotated(out, turn * deg_to_rad(deg - float(RomBrace.KINDS[kind]["gips"])))

func _pins() -> void:
	for i: int in 2:
		var h: Node3D = Node3D.new(); add_child(h); pins.append(h); var m: MeshInstance3D = MeshInstance3D.new(); var cy: CylinderMesh = CylinderMesh.new(); cy.top_radius = 0.0030; cy.bottom_radius = 0.0036; cy.height = 0.0075; cy.radial_segments = 20; m.mesh = cy; var sm: StandardMaterial3D = StandardMaterial3D.new(); sm.albedo_color = PIN[i]; sm.roughness = 0.35; m.material_override = sm; h.add_child(m); m.position.y = 0.0036
		var l: Label3D = Label3D.new(); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.fixed_size = false; l.pixel_size = 0.00022; l.font_size = 64; l.outline_size = 18; l.modulate = PIN[i]; l.font = UiKit.font("Inter-SemiBold") if ResourceLoader.exists("res://assets/ui/Inter-SemiBold.otf") else null; l.visible = false; h.add_child(l); tags.append(l)

func set_limits(lim: Vector2) -> void:
	for i: int in 2:
		var deg: float = lim[i]; var u: Vector3 = _ray(deg).rotated(out, turn * (0.13 if i == 1 else -0.13)); pins[i].transform = Transform3D(Basis(u, out, u.cross(out)), face + u * (DISC - 0.0050))
		tags[i].text = RomBrace.deg_text(deg); tags[i].position = Vector3(0.019, 0.004, 0.0)

func set_angle(deg: float) -> void:
	var a: float = turn * deg_to_rad(deg - float(RomBrace.KINDS[kind]["gips"]))
	for c: Node in get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial: var m: ShaderMaterial = (c as MeshInstance3D).material_override; m.set_shader_parameter("rom_p", at); m.set_shader_parameter("rom_x", out); m.set_shader_parameter("rom_a", a)

## Graden onder een straal (in ledemaatruimte), gemeten in het vlak van de schijf.
func degrees_at(o: Vector3, d: Vector3) -> float:
	var den: float = d.dot(out)
	if absf(den) < 0.05: return NAN
	var q: Vector3 = o + d * ((face - o).dot(out) / den) - face
	return rad_to_deg(arm.signed_angle_to(q, out)) * turn + float(RomBrace.KINDS[kind]["gips"])
