class_name LimbProfile
extends RefCounted
## AnatomySystem: radiaal profiel van het ledemaat, in Blender gemeten aan het echte huid- en botmodel.
## Coordinaten: rustpose-ruimte van het skelet. Rij i loopt van elleboog naar knokkels,
## kolom j draait van dorsaal (0) via radiaal (duimzijde) naar volair en ulnair.
## Been: rij i loopt van knie via de enkel (bocht) naar de tenen; kolom 0 = voorkant/wreef, daarna buitenkant, achterkant/zool, binnenkant.

const SEGMENTS: PackedStringArray = ["onderarm bij de elleboog", "midden van de onderarm", "onderarm vlak voor de pols", "pols", "hand"]
const QUADRANTS: PackedStringArray = ["bovenkant", "duimkant", "onderkant", "pinkkant"]
const SEGMENTS_LEG: PackedStringArray = ["vlak onder de knie", "midden van het onderbeen", "onderbeen vlak boven de enkel", "enkel en hiel", "voet"]
const QUADRANTS_LEG: PackedStringArray = ["voorkant", "buitenkant", "achterkant", "binnenkant"]
## Alleen bij bovenarm- of bovenbeengips: gewricht en bovenstuk.
const SEGMENTS_LONG: PackedStringArray = ["elleboog", "bovenarm"]
const SEGMENTS_LONG_LEG: PackedStringArray = ["knie", "bovenbeen"]
const ZONE_COUNT: int = 28             ## 5 segmenten x 4 kwadranten, plus 2 x 4 voor het verlengde profiel

var nt: int
var na: int
var t0: float
var t1: float
var t_wrist: float
var t_mcp: float
var t_fracture: float
var origin: Vector3
var axis: Vector3
var dorsal: Vector3
var radial: Vector3
var bone_name: String
var center: PackedVector2Array
var radius: PackedFloat32Array       ## meters
var bone_depth: PackedFloat32Array   ## meters weefsel tussen huid en bot
var swell: PackedFloat32Array        ## radiale uitzetting (m) bij zwelling = 1
var thumb_hole: PackedByteArray
var thumb_oval: Vector4 = Vector4.ZERO ## duimopening: midden (t, hoek) en halve maten (t, hoek)
var thumb_sd: PackedFloat32Array      ## meters tot de duimopening (negatief = in de opening); vloeiend ovaal
var zone_of: PackedByteArray
var zone_cells: PackedInt32Array
var landmarks: Dictionary = {}
var fracture_center: Vector3
var growth_center: Vector3              ## midden van de groeischijf (alleen kinderen)
var fracture_axes: Dictionary = {}
var bone_map: Dictionary = {}
var limb_span: float = 0.4
var side: String = "L"
var leg: bool = false
var theta0: float = 0.0               ## richting waarin de breuk wegzakt (arm: bovenkant, been: buitenkant)
var tilt_scale: float = 1.0           ## hoeveel graden het bot zichtbaar kantelt per graad in het model
var fixed_bones: PackedStringArray = ["radius_proximaal", "radius_proximaal_groei", "radius_gaaf", "ulna", "humerus"]   ## botten aan de knie-/elleboogkant van de breuk
var site: StringName = &""             ## breukplek buiten pols, enkel en schacht (InjurySites)
var foot_bone: String = ""
var extra_site: StringName = &""       ## tweede, kleinere breuk in hetzelfde ledemaat
var need_joint: bool = false           ## elleboog of knie moet mee vastzitten
var tender: Array[Vector2] = []        ## plekken (t, hoek) met drukpijn op bot, alleen bij InjurySites
var view_axes: Dictionary = {}         ## richting van het ledemaat zelf, voor de rontgenfoto
var points: Dictionary = {}
var joint: Vector3                     ## draaipunt van elleboog of knie in rusthouding
var upper_axis: Vector3                ## richting van bovenarm of bovenbeen, naar het gewricht toe
var shaft: bool = false                ## breuk midden in onderarm of onderbeen
var shaft_long: bool = false           ## en dan alleen stil met elleboog of knie erbij in het gips
var seg_t: PackedFloat32Array = PackedFloat32Array()   ## grenzen tussen de vijf segmenten
var bend_t: float = -1.0              ## begin van de enkelbocht (<0 = recht ledemaat)
var bend_r: float = 0.06
var bend_a: float = 0.0
var pivot: Vector3
var ankle: Vector3                      ## draaipunt van de enkel in rusthouding
var long: bool = false                 ## profiel loopt door over elleboog of knie (gewricht staat vast in gipsstand)
var t_base: float                      ## begin van het gewone profiel, vlak onder elleboog of knie
var top_t: float = -9.0                ## vanaf hier (naar boven) buigt de hartlijn om het gewricht
var top_r: float = 0.05
var top_a: float = 0.0
var top_pivot: Vector3
var fold: Vector3                      ## buigzijde van het gewricht
var hinge: Vector3
var upper: Basis = Basis.IDENTITY      ## draaiing van het bovenstuk ten opzichte van de rusthouding, gezien vanuit onderarm of onderbeen
var thumb: Dictionary = {}             ## ringen rond de duim, voor gips met duim
var _fo: PackedVector3Array = PackedVector3Array()     ## per rij: hartlijnpunt, as en dorsaalrichting
var _fx: PackedVector3Array = PackedVector3Array()
var _fd: PackedVector3Array = PackedVector3Array()
var _fr: PackedVector3Array = PackedVector3Array()

static func _v(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

static func load_model(model: StringName, extended: bool = false) -> LimbProfile:
	var txt: String = FileAccess.get_file_as_string("res://assets/models/%s.json" % model)
	var d: Dictionary = JSON.parse_string(txt)
	var p: LimbProfile = LimbProfile.new()
	var q: Dictionary = d["profile"]
	p.nt = int(q["nt"]); p.na = int(q["na"]); p.t0 = q["t0"]; p.t1 = q["t1"]
	p.t_wrist = q["t_wrist"]; p.t_mcp = q["t_mcp"]; p.t_fracture = q["t_fracture"]
	p.origin = _v(q["origin"]); p.axis = _v(q["axis"]).normalized(); p.dorsal = _v(q["dorsal"]).normalized(); p.radial = _v(q["radial"]).normalized()
	p.bone_name = q["bone"]
	for k: String in d.get("points", {}): p.points[k] = _v(d["points"][k])
	var rest: Dictionary = d["rest"]; var up_n: String = ("upperleg02." if d.get("limb", "arm") == "leg" else "upperarm02.") + String(d["side"])
	p.joint = _v(rest[up_n]["tail"]); p.upper_axis = (p.joint - _v(rest[up_n]["head"])).normalized()
	if d.has("long"): p.upper = Basis(_v(d["long"]["upper"][0]), _v(d["long"]["upper"][1]), _v(d["long"]["upper"][2])).orthonormalized()
	if d.get("limb", "arm") == "leg": p.ankle = _v(rest["foot." + String(d["side"])]["head"])
	p.t_base = p.t0; p.thumb = d.get("thumb", {})
	if extended and d.has("long"):
		q = d["long"]; p.long = true; p.nt = int(q["nt"]); p.t0 = q["t0"]; p.top_t = q["te"]; p.top_r = q["r"]; p.top_a = q["a"]; p.top_pivot = _v(q["pivot"]); p.fold = _v(q["fold"]).normalized(); p.hinge = _v(q["hinge"]).normalized()
	var c: PackedFloat32Array = SimUtil.to_f32(q["center"])
	for i: int in p.nt:
		p.center.append(Vector2(c[i * 2], c[i * 2 + 1]))
	p.radius = SimUtil.to_f32(q["radius"]); p.bone_depth = SimUtil.to_f32(q["bone_depth"]); p.swell = SimUtil.to_f32(q["swell"])
	for x: Variant in (q["thumb_hole"] as Array):
		p.thumb_hole.append(int(x))
	p.foot_bone = d.get("foot_bone", ""); p.landmarks = d["landmarks"]; p.fracture_center = _v(d["fracture_center"]); p.growth_center = _v(d["growth_center"]) if (d.get("growth_center", []) as Array).size() == 3 else p.fracture_center; p.bone_map = d["bones"]
	for k: String in (d["fracture_axes"] as Dictionary):
		p.fracture_axes[k] = _v(d["fracture_axes"][k]).normalized()
	p.limb_span = d["limb_span"]; p.side = d["side"]
	p.leg = d.get("limb", "arm") == "leg"
	if p.leg:
		p.theta0 = PI * 0.5; p.tilt_scale = 0.36; p.fixed_bones = PackedStringArray(["tibia", "fibula_proximaal", "fibula_gaaf", "femur", "patella"])
		var e: Dictionary = d["profile"]; p.bend_t = e["bend_t"]; p.bend_r = e["bend_r"]; p.bend_a = e["bend_a"]; p.pivot = _v(e["pivot"])
	p.seg_t = PackedFloat32Array([p.t_wrist * 0.30, p.t_wrist * 0.64, p.t_wrist - 0.05, p.t_wrist + 0.055] if p.leg else [p.t_wrist * 0.33, p.t_wrist * 0.62, p.t_wrist - 0.022, p.t_wrist + 0.018])
	for i: int in p.nt:
		var t: float = p.row_t(i); p._fo.append(p._path(t)); p._fx.append(p.axis_at(t)); p._fd.append(p.dorsal_at(t)); p._fr.append(p.radial_at(t))
	p._smooth_thumb(); p._build_zones()
	return p

## Past plek en richting van de breuk aan op dit letsel.
func set_break(d: FractureDefinition) -> void:
	view_axes = fracture_axes; site = d.site if InjurySites.has(d.site) else &""; extra_site = d.extra
	if site != &"": _set_site(d)
	for x: StringName in [site, extra_site]:
		if x == &"": continue
		var fr: InjurySites.Frame = InjurySites.frame(self, x); tender.append(Vector2(fr.t, fr.theta)); need_joint = need_joint or InjurySites.ALL[x]["joint"]
	if site != &"": return
	if d.injury == &"kind_groeischijf": _move_break(t_fracture + (growth_center - fracture_center).dot(axis), growth_center)
	if d.site == &"schacht":
		shaft = true; shaft_long = d.both or leg; need_joint = need_joint or shaft_long; tilt_scale = 0.55 if leg else 0.7
		fracture_axes = {"axis": axis, "dorsal": radial if leg else dorsal, "radial": dorsal if leg else radial}
		var t: float = lerpf(t_base, t_wrist, d.level); _move_break(t, axis_point(t)); fixed_bones = PackedStringArray(["tibia", "fibula_gaaf", "radius_gaaf", "ulna", "humerus", "femur", "patella"])
		for i: int in nt:   # de zwelling zit rond de breuk, niet bij pols of enkel
			var k: float = exp(-pow((row_t(i) - t) / (0.06 if leg else 0.035), 2.0)) * (0.0075 if leg else 0.0048)
			swell[i] = swell[i] * 0.3 + k
	elif d.shape != "" and d.level != 0.0: _move_break(t_fracture + d.level * 0.001, fracture_center + (fracture_axes["axis"] as Vector3) * d.level * 0.001)
	if d.forward: theta0 += PI

func _set_site(d: FractureDefinition) -> void:
	var f: InjurySites.Frame = InjurySites.frame(self, site); fracture_axes = f.axes; tilt_scale = 0.5; var c: Vector3 = f.center; var z: Dictionary = InjurySites.ALL[site]
	_move_break(maxf(f.t, t_base + 0.004), c)
	for i: int in nt:
		var k: float = (row_t(i) - f.t) / float(z["zwel_t"]); swell[i] = swell[i] * (0.45 if not InjurySites.near_joint(site) else 0.15) + exp(-k * k) * float(z["zwel"])

func _move_break(t: float, c: Vector3) -> void:
	t_fracture = t; fracture_center = c; var k: String = "plek van de breuk" if leg else "fractuurzone radius"
	if landmarks.has(k): landmarks[k] = {"pos": [c.x, c.y, c.z], "t_theta": [t, (-0.35 if leg else 0.0) if shaft else float(landmarks[k]["t_theta"][1])]}

## Segment (0..4) waarin de breuk zit.
func break_seg() -> int:
	var s: int = 0
	for lim: float in seg_t: s += 1 if t_fracture > lim else 0
	return s

## De gemeten duimopening is rafelig (celraster). Een gips heeft daar een vloeiend ovaal gat; dat wordt hier op de meting gepast.
func _smooth_thumb() -> void:
	thumb_sd.resize(nt * na); thumb_sd.fill(1.0); var pts: PackedVector2Array = PackedVector2Array(); var m: Vector2 = Vector2.ZERO; var lim: float = t_mcp - 0.020
	for c: int in thumb_hole.size():
		if thumb_hole[c] and row_t(c / na) < lim:
			var q: Vector2 = Vector2(row_t(c / na), float(c % na) / na * TAU); pts.append(q); m += q
	if pts.size() < 8: return
	m /= pts.size(); var i_m: int = clampi(int(t_row(m.x)), 0, nt - 1); var rr: float = radius[i_m * na + int(m.y / TAU * na) % na]
	var a: float = 0.0; var b: float = 0.0
	for q: Vector2 in pts:
		a = maxf(a, absf(q.x - m.x)); b += pow((q.y - m.y) * rr, 2.0)
	a = maxf(a, 0.014) + 0.002; b = clampf(sqrt(b / pts.size()) * 2.0 + 0.002, 0.011, 0.019)
	thumb_oval = Vector4(m.x, m.y, a, b / rr)
	for c: int in thumb_hole.size():
		var x: float = (row_t(c / na) - m.x) / a; var y: float = angle_difference(m.y, float(c % na) / na * TAU) * rr / b; var k: float = sqrt(x * x + y * y)
		var g: float = sqrt(x * x / (a * a) + y * y / (b * b)); thumb_sd[c] = k * (k - 1.0) / maxf(g, 1e-3) if k > 0.05 else -minf(a, b)
		thumb_hole[c] = 1 if thumb_sd[c] < 0.0 else 0

func _build_zones() -> void:
	zone_of.resize(nt * na); zone_cells.resize(ZONE_COUNT)
	for i: int in nt:
		var t: float = row_t(i)
		var s: int = 0
		for lim: float in seg_t: s += 1 if t > lim else 0
		if long and t < t_base - 0.001: s = 5 if t > top_t - top_r * top_a - (0.05 if leg else 0.02) else 6
		for j: int in na:
			var z: int = s * 4 + (int(roundf(float(j) / na * 4.0)) % 4)
			zone_of[i * na + j] = z; zone_cells[z] += 1

func segments() -> PackedStringArray: return SEGMENTS_LEG if leg else SEGMENTS
func quadrants() -> PackedStringArray: return QUADRANTS_LEG if leg else QUADRANTS

func zone_name(z: int) -> String:
	if z >= 20: return "%s, %s" % [(SEGMENTS_LONG_LEG if leg else SEGMENTS_LONG)[z / 4 - 5], (QUADRANTS_LEG if leg else PackedStringArray(["buitenkant", "voorkant", "binnenkant", "achterkant"]))[z % 4]]
	return "%s, %s" % [segments()[z / 4], ["bovenkant", "buitenkant", "voetzool", "binnenkant"][z % 4] if leg and z >= 16 else quadrants()[z % 4]]

## Hoek van de enkelbocht op plaats t (0 = onderbeen, bend_a = voet).
func bend_at(t: float) -> float:
	return clampf((t - bend_t) / bend_r, 0.0, bend_a) if bend_t >= 0.0 else 0.0

## Hoek van de elleboog- of kniebocht op plaats t (0 = onderarm of onderbeen).
func top_at(t: float) -> float:
	return clampf((top_t - t) / top_r, 0.0, top_a) if long else 0.0

func radial_at(t: float) -> Vector3:
	var u: float = top_at(t); return radial if u == 0.0 else radial.rotated(hinge, u)

func axis_at(t: float) -> Vector3:
	var u: float = top_at(t)
	if u > 0.0: return axis.rotated(hinge, u)
	var a: float = bend_at(t); return axis if a == 0.0 else axis * cos(a) + dorsal * sin(a)

func dorsal_at(t: float) -> Vector3:
	var u: float = top_at(t)
	if u > 0.0: return dorsal.rotated(hinge, u)
	var a: float = bend_at(t); return dorsal if a == 0.0 else dorsal * cos(a) - axis * sin(a)

func _path(t: float) -> Vector3:
	if long and t < top_t: return top_pivot - fold.rotated(hinge, top_at(t)) * top_r - axis_at(t) * maxf(0.0, top_t - top_r * top_a - t)
	if bend_t < 0.0: return origin + axis * t
	return pivot - dorsal_at(t) * bend_r + (axis * (t - bend_t) if t < bend_t else axis_at(t) * maxf(0.0, t - bend_t - bend_r * bend_a))

func row_t(i: int) -> float:
	return lerpf(t0, t1, float(i) / (nt - 1))

func t_row(t: float) -> float:
	return (t - t0) / (t1 - t0) * (nt - 1)

func cell(i: int, j: int) -> int:
	return clampi(i, 0, nt - 1) * na + posmod(j, na)

func dir(theta: float, t: float = 0.0) -> Vector3:
	return dorsal_at(t) * cos(theta) + radial_at(t) * sin(theta)

## Middelpunt van doorsnede i.
func row_base(i: int) -> Vector3:
	return _fo[i] + _fd[i] * center[i].x + _fr[i] * center[i].y

func row_dir(i: int, theta: float) -> Vector3:
	return _fd[i] * cos(theta) + _fr[i] * sin(theta)

func axis_point(t: float) -> Vector3:
	var f: float = clampf(t_row(t), 0.0, nt - 1.001)
	var i: int = int(f)
	var c: Vector2 = center[i].lerp(center[mini(i + 1, nt - 1)], f - i)
	return _path(t) + dorsal_at(t) * c.x + radial_at(t) * c.y

func point(i: int, j: int, r: float) -> Vector3:
	return row_base(i) + row_dir(i, TAU * j / na) * r

## Punt -> (t, theta, straal)
func to_limb(p: Vector3) -> Vector3:
	var t: float = _t_of(p); var ax: Vector3 = axis_at(t)
	var r: Vector3 = p - axis_point(clampf(t, t0, t1))
	r -= ax * r.dot(ax)
	return Vector3(t, fposmod(atan2(r.dot(radial_at(t)), r.dot(dorsal_at(t))), TAU), r.length())

## Plaats langs de hartlijn. In de enkelbocht waaieren de doorsneden rond een draaipunt voor de wreef.
func _t_of(p: Vector3) -> float:
	if long:
		var w: Vector3 = p - top_pivot; var x: float = w.dot(axis); var y: float = w.dot(fold)
		if x < 0.0 or (top_a > 1.2 and y > x):
			var u: float = atan2(-x, -y) if x < 0.0 else top_a
			return top_t - top_r * top_a + minf(0.0, w.dot(axis.rotated(hinge, top_a))) if u >= top_a else top_t - top_r * u
	if bend_t < 0.0: return (p - origin).dot(axis)
	var q: Vector3 = p - pivot; var fwd: Vector3 = axis * cos(bend_a) + dorsal * sin(bend_a); var a: float = q.dot(axis); var b: float = q.dot(fwd)
	if a <= 0.0 and (b <= 0.0 or absf(q.dot(dorsal) + bend_r) < absf(q.dot(axis * sin(bend_a) - dorsal * cos(bend_a)) - bend_r)): return bend_t + a
	if b >= 0.0: return bend_t + bend_r * bend_a + b
	return bend_t + bend_r * clampf(atan2(a, -q.dot(dorsal)), 0.0, bend_a)

## Plaats langs het ledemaat die het dichtst bij een (muis)straal ligt.
func ray_t(from: Vector3, d: Vector3) -> float:
	if bend_t < 0.0 and not long:
		var w: Vector3 = from - origin; var b: float = d.dot(axis); var s: float = (b * axis.dot(w) - d.dot(w)) / maxf(1e-4, 1.0 - b * b); return clampf((w + d * s).dot(axis), t0, t1)
	var best: float = INF; var t: float = t0
	for i: int in range(0, nt - 1, 2):
		var a: Vector3 = row_base(i); var e: Vector3 = row_base(mini(i + 2, nt - 1)) - a; var w: Vector3 = from - a; var ee: float = e.dot(e); var b: float = d.dot(e)
		var u: float = clampf((e.dot(w) - b * d.dot(w)) / maxf(1e-9, ee - b * b), 0.0, 1.0); var x: Vector3 = a + e * u - from; var k: float = (x - d * x.dot(d)).length_squared()
		if k < best: best = k; t = lerpf(row_t(i), row_t(mini(i + 2, nt - 1)), u)
	return t

func mean_circumference() -> float:
	var s: float = 0.0
	for r: float in radius: s += r
	return TAU * s / radius.size() + 0.012

func landmarks_pos(k: String) -> Vector3:
	return _v(landmarks[k]["pos"])

func sample(a: PackedFloat32Array, t: float, theta: float) -> float:
	var fi: float = clampf(t_row(t), 0.0, nt - 1.001)
	var fj: float = fposmod(theta, TAU) / TAU * na
	var i: int = int(fi)
	var j: int = int(fj) % na
	var u: float = fi - i
	var v: float = fj - floorf(fj)
	var j2: int = (j + 1) % na
	return lerpf(lerpf(a[i * na + j], a[i * na + j2], v), lerpf(a[(i + 1) * na + j], a[(i + 1) * na + j2], v), u)

## Uitstekendheid 0..1: hoe dunner het weefsel boven bot, hoe hoger.
func prominence(c: int) -> float:
	return SimUtil.sat(1.0 - (bone_depth[c] - 0.0015) / 0.0065)

## Punt van de elleboog of knie op de hartlijn.
func joint_point() -> Vector3:
	return axis_point(top_t - top_r * top_a * 0.5) if long else axis_point(t0)

func side_word() -> String:
	return ("bovenbeen" if leg else "bovenarm") if long else ("onderbeen" if leg else "onderarm")
