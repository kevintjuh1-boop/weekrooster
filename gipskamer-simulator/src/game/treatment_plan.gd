class_name TreatmentPlan
extends RefCounted
## De behandelopties die een gipsverbandmeester kan kiezen, met de stappen om ze op te bouwen.
## De teksten beschrijven eigenschappen; de keuze zelf is aan de speler en wordt niet voorgezegd.

const ORDER: Array[StringName] = [&"kunststof", &"kalkgips", &"softcast", &"spalk", &"brace", &"zwachtel", &"geen"]
const ORDER_LEG: Array[StringName] = [&"kunststof", &"kalkgips", &"softcast", &"spalk", &"walker", &"brace", &"zwachtel", &"geen"]
const PLANS: Dictionary = {
	&"kunststof": {"naam": "Kunststofgips", "soort": "Rondom dicht, hard", "plus": "Licht, sterk en snel hard", "min": "Geeft niet mee bij zwelling; laat zich minder goed vormen", "stappen": ["tricot", "watten", "gips", "modelleren", "randen"]},
	&"kalkgips": {"naam": "Kalkgips", "soort": "Rondom dicht, hard", "plus": "Laat zich heel goed in vorm drukken", "min": "Zwaar, hardt langzaam uit en mag niet nat worden", "stappen": ["tricot", "watten", "gips", "modelleren", "randen"]},
	&"softcast": {"naam": "Softcast", "soort": "Rondom dicht, half stijf", "plus": "Blijft iets buigzaam en comfortabel", "min": "Houdt minder stevig vast", "stappen": ["tricot", "watten", "gips", "modelleren", "randen"]},
	&"spalk": {"naam": "Gipsspalk", "soort": "Niet rondom, hard", "plus": "Laat ruimte voor zwelling", "min": "Minder stabiel dan rondom gips; zwachtel kan verschuiven", "stappen": ["tricot", "watten", "spalk", "zwachtel"]},
	&"walker": {"naam": "Walker", "soort": "Afneembare loopschoen", "plus": "Stevig, kan af voor wassen en oefenen, en je kunt erop lopen als dat mag", "min": "Zwaar en hoog; werkt alleen als de patiënt hem draagt", "stappen": ["walker"]},
	&"brace": {"naam": "Polsbrace", "soort": "Afneembaar", "plus": "Af te doen voor wassen en oefenen", "min": "Beperkte steun; hangt af van trouw dragen", "stappen": ["brace"]},
	&"zwachtel": {"naam": "Steunverband", "soort": "Zwachtel over watten", "plus": "Steun en lichte druk, bewegen blijft mogelijk", "min": "Houdt een gebroken bot niet op zijn plek", "stappen": ["watten", "zwachtel"]},
	&"geen": {"naam": "Geen verband", "soort": "Alleen advies", "plus": "Volledige bewegingsvrijheid", "min": "Geen steun of bescherming", "stappen": []}}
## Vormen: hoe ver het gips doorloopt. Alleen voor behandelingen met hard of half hard gips.
const SHAPED: Array[StringName] = [&"kunststof", &"kalkgips", &"softcast", &"spalk"]
const SHAPES: Dictionary = {
	"kort": ["Onderarm", "Van de knokkels tot net onder de elleboog. De elleboog blijft vrij."], "lang": ["Bovenarm", "Loopt door over de haakse elleboog tot halverwege de bovenarm. De onderarm kan dan niet meer draaien, maar de elleboog wordt stijf en veel gaat alleen met één hand."],
	"kort_been": ["Onderbeen", "Van de tenen tot net onder de knie. De knie blijft vrij."], "lang_been": ["Bovenbeen", "Loopt door over de licht gebogen knie tot halverwege het bovenbeen. Het been kan niet meer draaien, maar de knie wordt stijf en lopen is veel zwaarder."],
	"vrij": ["Zonder duim", "De duim blijft vrij en kan blijven grijpen."], "duim": ["Met duim", "Ook de duim zit vast, tot aan het bovenste kootje. Meer rust voor de duimkant, maar pakken en schrijven gaan lastig."]}

static func steps(plan: StringName, thumb: bool) -> Array:
	var r: Array = (PLANS[plan]["stappen"] as Array).duplicate()
	if thumb and plan in SHAPED: r.insert(r.find("spalk" if plan == &"spalk" else "gips") + 1, "duim")
	return r

const STEP_NAMES: Dictionary = {"duim": "Duim","tricot": "Kous", "watten": "Watten", "gips": "Gips wikkelen", "modelleren": "Aandrukken", "randen": "Randen", "spalk": "Spalk", "zwachtel": "Zwachtel", "brace": "Brace omdoen", "walker": "Walker aandoen"}

static func order(leg: bool) -> Array[StringName]: return ORDER_LEG if leg else ORDER

static func done(step: String, plan: StringName, c: CastLayerSystem) -> bool:
	var has: Callable = func(m: StringName) -> bool: return c.state.layers.any(func(l: CastState.Layer) -> bool: return l.material == m and not l.fold)
	match step:
		"duim": return c.state.thumb_fixed()
		"gips": return has.call(plan)
		"modelleren": return Array(c.state.mold).any(func(x: float) -> bool: return x < -0.4)
		"randen": return c.state.layers.any(func(l: CastState.Layer) -> bool: return l.fold)
	return has.call(StringName(step))

static func next_step(plan: StringName, c: CastLayerSystem, thumb: bool = false) -> String:
	if not PLANS.has(plan): return ""
	for s: String in steps(plan, thumb):
		if not done(s, plan, c): return s
	return ""
