class_name ImmobilizationSystem
extends RefCounted
## Effect van hulpmiddelen en thuisgedrag, afhankelijk van instructies, therapietrouw en tijdstip.

class Behaviour extends RefCounted:
	var asleep: bool
	var elevation: float
	var exercise: float
	var shoulder_exercise: float
	var stress: float
	var aid_worn: bool

static func behaviour(s: PatientState) -> Behaviour:
	var b: Behaviour = Behaviour.new()
	var c: float = s.clock()
	b.asleep = c >= 23.0 or c < 7.0
	var a: AidDefinition = GameDatabase.aid(s.aid) if s.aid != &"" else null
	var ad: float = s.adherence
	var d: int = int(s.day())
	var upright: bool = not b.asleep and fmod(c, 3.0) < 1.6
	# Zonder uitleg over "kort dragen" draagt de patient een hulpmiddel uit voorzichtigheid vrijwel continu.
	var brief: float = s.instruct("hulpmiddel_kort") * ad
	b.aid_worn = a != null and (upright or brief < 0.35) and not (b.asleep and brief > 0.2) and (s.day() < 6.0 or brief < 0.45)
	var elev: float = s.instruct("hooghouden") * ad
	b.elevation = clampf(0.28 + 0.62 * elev, 0.0, 1.0)
	if upright:
		b.elevation = maxf(b.elevation * 0.55, (0.25 + a.elevation * 0.5) if b.aid_worn else 0.12)
	elif b.asleep:
		b.elevation = 0.38 + 0.4 * elev
	var ex: float = s.instruct("vingers_bewegen") * ad
	b.exercise = 0.0 if b.asleep else clampf(0.22 + 0.75 * ex - s.pain * 0.25, 0.0, 1.0)
	b.shoulder_exercise = 0.0 if b.asleep else clampf(0.15 + 0.8 * s.instruct("schouder_bewegen") * ad, 0.0, 1.0)
	var overdo: float = float(s.traits["activity_drive"]) * (1.0 - s.instruct("niet_belasten") * ad)
	b.stress = 0.08 if b.asleep else clampf(0.18 + 0.7 * overdo + 0.15 * SimUtil.noise(s.seed_value, "act/%d" % d), 0.0, 1.0)
	if s.profile.leg:   # een been draagt bij elke stap het hele gewicht, tenzij krukken dat overnemen
		b.aid_worn = a != null and upright
		if upright: b.elevation = 0.18 + 0.15 * elev
		if not b.asleep:
			var boot: bool = s.cast.state.layers.any(func(l: CastState.Layer) -> bool: return l.material in [&"walker", &"rom_enkel"])
			b.stress = clampf(b.stress * 0.55 if a != null else b.stress * (0.8 if boot else 1.0) + (0.10 if boot else 0.14 if s.cast.state.sole else 0.30), 0.0, 1.0)
	elif b.aid_worn and not b.asleep:
		b.stress *= 0.8
	if not b.asleep: b.stress = clampf(b.stress + s.burden, 0.0, 1.0)
	return b
