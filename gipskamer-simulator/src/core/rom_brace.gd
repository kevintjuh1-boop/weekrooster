class_name RomBrace
extends RefCounted
## Scharnierbrace waarvan je instelt hoe ver het gewricht mag bewegen (ROM = range of motion).
## Graden: 0 = gestrekt (knie, elleboog) of voet haaks (enkel). Bij de enkel is omhoog negatief en omlaag positief.
## Hoe ver iemand mag bewegen bepaalt de arts; het schema hieronder is bedacht voor het spel.

const KINDS: Dictionary = {
	&"rom_enkel": {"gewricht": "enkel", "min": -30.0, "max": 45.0, "stap": 7.5, "gips": 0.0, "lang": false},
	&"rom_knie": {"gewricht": "knie", "min": 0.0, "max": 120.0, "stap": 10.0, "gips": 20.0, "lang": true},
	&"rom_elleboog": {"gewricht": "elleboog", "min": 0.0, "max": 130.0, "stap": 10.0, "gips": 90.0, "lang": true}}
## Per periode: tot dag, van, tot.
const PLAN: Dictionary = {
	&"rom_enkel": [[14.0, 0.0, 0.0], [28.0, -7.5, 15.0], [999.0, -15.0, 30.0]],
	&"rom_knie": [[14.0, 0.0, 30.0], [28.0, 0.0, 60.0], [42.0, 0.0, 90.0], [999.0, 0.0, 120.0]],
	&"rom_elleboog": [[14.0, 60.0, 90.0], [28.0, 30.0, 110.0], [999.0, 0.0, 130.0]]}

static func kind_of(c: CastState) -> StringName:
	for l: CastState.Layer in c.layers:
		if KINDS.has(l.material): return l.material
	return &""

static func full(k: StringName) -> Vector2: return Vector2(KINDS[k]["min"], KINDS[k]["max"])

static func advice(k: StringName, day: float) -> Vector2:
	for x: Array in PLAN[k]:
		if day < float(x[0]): return Vector2(x[1], x[2])
	return full(k)

## Zet een grens op de dichtstbijzijnde stand; de grenzen kunnen elkaar niet passeren.
static func set_limit(c: CastState, upper: bool, deg: float) -> bool:
	var k: StringName = kind_of(c)
	if k == &"": return false
	var st: float = KINDS[k]["stap"]; var r: Vector2 = full(k); var v: float = roundf(deg / st) * st; var old: Vector2 = c.rom
	if upper: c.rom.y = clampf(v, c.rom.x, r.y)
	else: c.rom.x = clampf(v, r.x, c.rom.y)
	return c.rom != old

## Aandeel van de volle uitslag dat vrij is, 0 = op slot.
static func freedom(c: CastState) -> float:
	var k: StringName = kind_of(c)
	if k == &"": return 1.0
	var r: Vector2 = full(k); return SimUtil.sat((c.rom.y - c.rom.x) / (r.y - r.x))

## Graden die er ruimer is ingesteld dan afgesproken.
static func excess(k: StringName, c: CastState, day: float) -> float:
	var a: Vector2 = advice(k, day); return maxf(0.0, c.rom.y - a.y) + maxf(0.0, a.x - c.rom.x)

## Past de brace bij de plek van het letsel?
static func fits(p: LimbProfile, k: StringName) -> bool:
	match k:
		&"rom_enkel": return p.leg and p.site == &"" and not p.shaft
		&"rom_knie": return p.leg and p.site == &"knieschijf"
	return not p.leg and InjurySites.near_joint(p.site)

static func support(s: PatientState, k: StringName) -> float:
	if not fits(s.profile, k): return 0.12
	return SimUtil.sat((0.88 if s.case_def.fracture.dorsal_angulation <= 8.0 else 0.62) - 0.6 * SimUtil.sat(excess(k, s.cast.state, s.day()) / 45.0))

static func deg_text(v: float) -> String: return ("%.1f" % absf(v)).trim_suffix(".0").replace(".", ",") + "°"

static func limit_text(k: StringName, upper: bool, v: float) -> String:
	if k == &"rom_enkel":
		if v == 0.0: return "haaks (0°)"
		return "%s %s" % [deg_text(v), "omlaag" if v > 0.0 else "omhoog"]
	return deg_text(v) + (" (gestrekt)" if v == 0.0 else "")

static func range_text(k: StringName, r: Vector2) -> String:
	if is_equal_approx(r.x, r.y): return "vast op %s" % limit_text(k, true, r.x)
	return "van %s tot %s" % [limit_text(k, false, r.x), limit_text(k, true, r.y)]

## Stukken van het ledemaat waar de brace omheen zit; het gewricht zelf blijft vrij.
static func bands(p: LimbProfile, k: StringName) -> Array[Vector2]:
	var hi: float = p.top_t - p.top_r * p.top_a; var r: Array[Vector2] = []
	match k:
		&"rom_enkel": r = [Vector2(p.t_base + 0.022, p.t_mcp - 0.004)]
		&"rom_knie": r = [Vector2(p.t0 + 0.012, hi - 0.050), Vector2(p.top_t + 0.060, p.top_t + 0.272)]
		&"rom_elleboog": r = [Vector2(p.t0 + 0.004, hi + 0.002), Vector2(p.top_t + 0.014, p.t_wrist - 0.020)]
	return r

## Legt de brace aan met het scharnier nog helemaal open.
static func put(s: PatientState, k: StringName) -> void:
	s.cast.place_brace(k, bands(s.profile, k), s.hours); s.cast.state.rom = full(k)
