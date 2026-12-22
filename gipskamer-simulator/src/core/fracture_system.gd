class_name FractureSystem
extends RefCounted
## Huidige fractuurstand, repositie, callusvorming en secundaire dislocatie.

var definition: FractureDefinition
var dorsal: float
var radial_dev: float
var shift: float
var shortening: float
var rotation: float
var callus: float = 0.0
var reduced: bool = false
var operated: bool = false
var reduction_hour: float = -1.0

static func from_definition(d: FractureDefinition) -> FractureSystem:
	var f: FractureSystem = FractureSystem.new()
	f.definition = d; f.dorsal = d.dorsal_angulation; f.radial_dev = d.radial_deviation; f.shift = d.dorsal_shift; f.shortening = d.shortening; f.rotation = d.rotation
	return f

func is_fracture() -> bool:
	return definition.kind == "breuk"

## Kind: soepeler bot, groeischijf zichtbaar, snellere genezing.
func child() -> bool:
	return definition.age_group == "kind"

## Deukbreuk: het bot is ingedeukt maar niet in twee delen.
func dented() -> bool:
	return definition.injury == &"kind_deuk"

## Het spaakbeen bestaat als gaaf bot en als twee breukdelen; maar een van beide hoort zichtbaar te zijn.
func shows_bone(n: String) -> bool:
	if not (n.begins_with("radius") or n.begins_with("fibula")): return true
	var whole: bool = not is_fracture() or dented()
	if definition.shape != "": whole = true      # breukstukken worden in het spel uit het gave bot gesneden
	if n.ends_with("_gaaf"): return whole
	return not whole and n.ends_with("_groei") == (definition.injury == &"kind_groeischijf")

func shaft() -> bool:
	return definition.site == &"schacht"

## Beweegt de hand of voet mee met het losse stuk? Niet als het andere bot in de schacht nog heel is.
func carries() -> bool:
	return definition.both or not (shaft() or local())

## Losse breukplek (scafoid, duim, elleboog, knieschijf): hand en voet blijven gewoon staan.
func local() -> bool: return InjurySites.has(definition.site)

## Geopereerd: plaat, schroeven of pennen houden het bot vast.
func operate(hour: float) -> void: reduce(0.97, hour); operated = true

## Zichtbare scheefstand in graden.
func tilt(p: LimbProfile) -> float:
	return dorsal * p.tilt_scale

## Repositie door de arts. quality 0..1.
func reduce(quality: float, hour: float) -> void:
	var r: float = 1.0 - quality
	dorsal = definition.dorsal_angulation * r; radial_dev = definition.radial_deviation * r; shift = definition.dorsal_shift * r
	shortening = definition.shortening * (0.15 + r * 0.8); rotation = definition.rotation * r
	reduced = true; reduction_hour = hour

func step(dt: float, day: float, support: float, stress: float, bone_quality: float, load_noise: float) -> void:
	var prm: SimParameters = GameDatabase.params()
	if not is_fracture():   # weke delen: herstel zonder standsverandering; callus staat hier voor weefselherstel
		var m: float = lerpf(4.0, 13.0, definition.soft_tissue) * (1.0 + 0.3 * (1.0 - support) * stress); callus = maxf(callus, minf(1.0 / (1.0 + exp(-(day - m) / (m * 0.32))), callus + dt * 0.02)); return
	var mid: float = prm.callus_midpoint_days * (1.18 - 0.36 * bone_quality) * (1.0 + 0.25 * (1.0 - support) * stress)
	if child(): mid *= prm.child_healing
	if shaft(): mid *= prm.shin_healing if definition.bone == &"tibia" else prm.shaft_healing   # hard bot midden in arm of been geneest langzamer
	var target: float = 1.0 / (1.0 + exp(-(day - mid) / (prm.callus_slope_days * (prm.child_healing if child() else 1.0))))
	callus = maxf(callus, minf(target, callus + dt * (0.02 if child() else 0.012)))
	var free: float = definition.instability * (1.0 - support) * pow(1.0 - callus, 2.0) * (0.55 + 0.9 * stress) * (1.0 + 0.25 * load_noise)
	free = maxf(0.0, free * (0.12 if operated else 1.0) - 0.10)
	var room: float = SimUtil.sat((maxf(definition.dorsal_angulation * 1.12, 26.0 * definition.instability) - dorsal) / maxf(definition.dorsal_angulation, 1.0))
	var d: float = free * dt / 24.0
	if child() and callus > 0.6: dorsal *= exp(-dt / 24.0 / prm.child_remodel_days)   # een groeiend bot trekt deels weer recht
	dorsal += prm.drift_deg_per_day * d * room; radial_dev += prm.drift_deg_per_day * 0.22 * d * room
	shortening = minf(shortening + prm.drift_mm_per_day * d * room, definition.shortening * 1.5); shift = minf(shift + 0.3 * d * room, definition.dorsal_shift * 1.2)

## Wat hand of voet (en de huid) meemaakt van de breuk.
func fragment_transform(p: LimbProfile, scale_factor: float = 1.0) -> Transform3D:
	return bone_transform(p, scale_factor) if carries() else Transform3D.IDENTITY

## Transformatie van het losse botstuk in rustpose-ruimte.
func bone_transform(p: LimbProfile, scale_factor: float = 1.0) -> Transform3D:
	var ax: Vector3 = p.fracture_axes["axis"]; var dv: Vector3 = p.fracture_axes["dorsal"]; var rv: Vector3 = p.fracture_axes["radial"]
	if definition.forward: dv = -dv
	if local():   # klein stuk: kantelt en wijkt; bij elleboogpunt en knieschijf trekt de spier het los
		var lb: Basis = Basis(ax.cross(dv).normalized(), deg_to_rad(tilt(p) * scale_factor)); var lc: Vector3 = p.fracture_center; var pull: float = shortening * (1.0 if definition.site in [&"olecranon", &"knieschijf"] else -1.0)
		return Transform3D(lb, lc - lb * lc + (ax * pull + dv * shift * 0.5) * 0.001 * scale_factor)
	if not carries():   # het hele bot ernaast houdt de lengte: het stuk draait een beetje om het gewricht
		var e: Vector3 = p.axis_point(p.t_wrist); var h: Basis = Basis(ax.cross(dv).normalized(), -deg_to_rad(tilt(p) * 0.4 * scale_factor)); return Transform3D(h, e - h * e)
	# dorsale kanteling: distale fragment draait om de radio-ulnaire as naar dorsaal
	var tilt_axis: Vector3 = ax.cross(dv).normalized()
	var b: Basis = Basis(tilt_axis, deg_to_rad(tilt(p) * scale_factor)) * Basis(ax.cross(rv).normalized(), deg_to_rad(radial_dev * p.tilt_scale * scale_factor)) * Basis(ax, deg_to_rad(rotation * scale_factor))
	var c: Vector3 = p.fracture_center
	if definition.shape == "twijg": c += dv * 0.0045   # scharnier aan de kant die nog heel is
	return Transform3D(b, c - b * c + (dv * shift * (1.7 if p.leg else 1.0) - ax * shortening * (0.4 if p.leg else 1.0)) * 0.001 * scale_factor)

## Deel k van een standsafwijking, gedraaid om de breuk zelf (niet om de oorsprong van het lichaam).
static func partial(f: Transform3D, c: Vector3, k: float) -> Transform3D:
	var b: Basis = Basis(Quaternion.IDENTITY.slerp(f.basis.get_rotation_quaternion(), k))
	return Transform3D(b, c - b * c + (f * c - c) * k)

static func blend(a: Transform3D, b: Transform3D, c: Vector3, k: float) -> Transform3D:
	var q: Basis = Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), k))
	return Transform3D(q, (a * c).lerp(b * c, k) - q * c)

func malalignment() -> float:
	return SimUtil.sat(dorsal / 25.0 * 0.6 + shortening / 6.0 * 0.3 + radial_dev / 12.0 * 0.1)

func to_dict() -> Dictionary:
	return {"d": dorsal, "r": radial_dev, "s": shift, "k": shortening, "o": rotation, "c": callus, "red": reduced, "op": operated, "rh": reduction_hour}

func load_dict(d: Dictionary) -> void:
	dorsal = d["d"]; radial_dev = d["r"]; shift = d["s"]; shortening = d["k"]; rotation = d["o"]; callus = d["c"]; reduced = d["red"]; operated = d.get("op", false); reduction_hour = d["rh"]

func copy() -> FractureSystem:
	var f: FractureSystem = FractureSystem.from_definition(definition); f.load_dict(to_dict()); return f
