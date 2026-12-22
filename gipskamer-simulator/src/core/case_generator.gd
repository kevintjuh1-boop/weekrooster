class_name CaseGenerator
extends RefCounted
## Maakt variaties op een casus uit een seed (sandbox/examen). Zelfde seed = zelfde patient.

## injury: leeg = willekeurig letsel uit de seed; "oud" = alleen variatie op de breuk (oude opslag).
static func generate(base: PatientCase, s: int, injury: String = "") -> PatientCase:
	var c: PatientCase = base.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	var f: FractureDefinition = c.fracture
	var n: Callable = func(k: String) -> float: return SimUtil.noise(s, "gen/" + k)
	f.dorsal_angulation = clampf(f.dorsal_angulation + n.call("d") * 9.0, 4.0, 38.0)
	f.shortening = clampf(f.shortening + n.call("s") * 2.0, 0.0, 7.0)
	f.instability = clampf(f.instability + n.call("i") * 0.2, 0.15, 0.95)
	f.soft_tissue = clampf(f.soft_tissue + n.call("w") * 0.25, 0.05, 0.9)
	if injury != "oud": InjuryLibrary.apply(c, s, injury)
	for k: String in ["skin_fragility", "bone_quality", "anxiety", "pain_sensitivity", "conscientiousness", "health_literacy", "activity_drive"]:
		c.set(k, clampf(float(c.get(k)) + n.call(k) * 0.25, 0.05, 0.95))
	Identity.apply(c, s)
	return c
