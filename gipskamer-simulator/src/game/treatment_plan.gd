class_name TreatmentPlan
extends RefCounted
## De behandelopties die een gipsverbandmeester kan kiezen, met de stappen om ze op te bouwen.
## De teksten beschrijven eigenschappen; de keuze zelf is aan de speler en wordt niet voorgezegd.

const ORDER: Array[StringName] = [&"kunststof", &"kalkgips", &"softcast", &"spalk", &"brace", &"zwachtel", &"geen"]
const PLANS: Dictionary = {
	&"kunststof": {"naam": "Kunststofgips", "soort": "Circulair, hard", "plus": "Licht, sterk en snel hard", "min": "Geeft niet mee bij zwelling; minder goed te modelleren", "stappen": ["tricot", "watten", "gips", "modelleren", "randen"]},
	&"kalkgips": {"naam": "Kalkgips", "soort": "Circulair, hard", "plus": "Zeer goed te modelleren", "min": "Zwaar, hardt langzaam uit en mag niet nat worden", "stappen": ["tricot", "watten", "gips", "modelleren", "randen"]},
	&"softcast": {"naam": "Softcast", "soort": "Circulair, half stijf", "plus": "Blijft iets buigzaam en comfortabel", "min": "Minder stevige fixatie", "stappen": ["tricot", "watten", "gips", "modelleren", "randen"]},
	&"spalk": {"naam": "Gipsspalk", "soort": "Niet rondom, hard", "plus": "Laat ruimte voor zwelling", "min": "Minder stabiel dan rondom gips; zwachtel kan verschuiven", "stappen": ["tricot", "watten", "spalk", "zwachtel"]},
	&"brace": {"naam": "Polsbrace", "soort": "Afneembaar", "plus": "Af te doen voor wassen en oefenen", "min": "Beperkte steun; hangt af van trouw dragen", "stappen": ["brace"]},
	&"zwachtel": {"naam": "Steunverband", "soort": "Zwachtel over watten", "plus": "Steun en lichte druk, bewegen blijft mogelijk", "min": "Fixeert een botbreuk niet", "stappen": ["watten", "zwachtel"]},
	&"geen": {"naam": "Geen verband", "soort": "Alleen advies", "plus": "Volledige bewegingsvrijheid", "min": "Geen steun of bescherming", "stappen": []}}
const STEP_NAMES: Dictionary = {"tricot": "Tricot", "watten": "Watten", "gips": "Gips wikkelen", "modelleren": "Modelleren", "randen": "Randen", "spalk": "Spalk", "zwachtel": "Zwachtel", "brace": "Brace omdoen"}

static func done(step: String, plan: StringName, c: CastLayerSystem) -> bool:
	var has: Callable = func(m: StringName) -> bool: return c.state.layers.any(func(l: CastState.Layer) -> bool: return l.material == m and not l.fold)
	match step:
		"gips": return has.call(plan)
		"modelleren": return Array(c.state.mold).any(func(x: float) -> bool: return x < -0.4)
		"randen": return c.state.layers.any(func(l: CastState.Layer) -> bool: return l.fold)
	return has.call(StringName(step))

static func next_step(plan: StringName, c: CastLayerSystem) -> String:
	if not PLANS.has(plan): return ""
	for s: String in PLANS[plan]["stappen"]:
		if not done(s, plan, c): return s
	return ""
