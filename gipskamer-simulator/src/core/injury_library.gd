class_name InjuryLibrary
extends RefCounted
## Kiest per patient uit de seed een letsel en, los daarvan, het verhaal erachter. Het verhaal verraadt de diagnose dus niet.
## Alle kansen en getallen zijn fictieve spelparameters, geen incidentiecijfers.

## soort, kans, dorsaal [min,max], verkorting, instabiliteit, weke delen
const TYPES: Array[Dictionary] = [
	{"id": "breuk_verplaatst", "soort": "breuk", "naam": "Gebroken pols, bot staat scheef", "kans": 0.30, "d": [14.0, 32.0], "s": [1.5, 5.0], "i": [0.45, 0.85], "w": [0.3, 0.75]},
	{"id": "breuk_stabiel", "soort": "breuk", "naam": "Gebroken pols, bot staat goed", "kans": 0.22, "d": [3.0, 6.5], "s": [0.3, 1.0], "i": [0.14, 0.30], "w": [0.2, 0.45]},
	{"id": "kneuzing_licht", "soort": "kneuzing", "naam": "Licht gekneusde pols", "kans": 0.18, "d": [0.0, 0.0], "s": [0.0, 0.0], "i": [0.0, 0.0], "w": [0.08, 0.25]},
	{"id": "kneuzing_ernstig", "soort": "kneuzing", "naam": "Zwaar gekneusde pols", "kans": 0.16, "d": [0.0, 0.0], "s": [0.0, 0.0], "i": [0.0, 0.0], "w": [0.5, 0.75]},
	{"id": "verstuiking", "soort": "verstuiking", "naam": "Verstuikte pols", "kans": 0.14, "d": [0.0, 0.0], "s": [0.0, 0.0], "i": [0.0, 0.0], "w": [0.4, 0.6]}]

## Letsels bij kinderen. Kinderbot is buigzamer en heeft bij de pols nog een groeischijf.
const TYPES_CHILD: Array[Dictionary] = [
	{"id": "kind_deuk", "soort": "breuk", "naam": "Deukbreuk van de pols (bot is ingedeukt, niet doormidden)", "kans": 0.30, "d": [0.0, 1.5], "s": [0.0, 0.3], "i": [0.02, 0.08], "w": [0.15, 0.35]},
	{"id": "kind_twijg", "soort": "breuk", "naam": "Twijgbreuk van de pols (bot is geknikt als een jonge tak)", "kans": 0.24, "d": [14.0, 26.0], "s": [0.0, 0.8], "i": [0.35, 0.60], "w": [0.25, 0.5]},
	{"id": "kind_groeischijf", "soort": "breuk", "naam": "Breuk bij de groeischijf van de pols, bot is verschoven", "kans": 0.18, "d": [13.0, 24.0], "s": [0.5, 1.8], "i": [0.30, 0.55], "w": [0.35, 0.65]},
	{"id": "kneuzing_licht", "soort": "kneuzing", "naam": "Licht gekneusde pols", "kans": 0.16, "d": [0.0, 0.0], "s": [0.0, 0.0], "i": [0.0, 0.0], "w": [0.08, 0.25]},
	{"id": "verstuiking", "soort": "verstuiking", "naam": "Verstuikte pols", "kans": 0.12, "d": [0.0, 0.0], "s": [0.0, 0.0], "i": [0.0, 0.0], "w": [0.35, 0.5]}]
const STORIES_CHILD: Array[Array] = [
	["Van het klimrek gevallen, opvang met de {hand}.", "Ik hing ondersteboven aan het klimrek en toen gleed ik. Ik viel op mijn {hand}."],
	["Van de trampoline gevallen, op de {hand} terechtgekomen.", "We sprongen met z'n tweeën op de trampoline en ik schoot eroverheen. Zo op mijn {hand}."],
	["Bij het skateboarden gevallen, opvang met de {hand}.", "Er lag een steentje. Mijn board stopte en ik niet. Ik ging op mijn {hand}."],
	["Tijdens de gymles gestruikeld, {hand} omgeklapt.", "Bij tikkertje struikelde ik over iemand z'n voet en toen klapte mijn {hand} om."],
	["Van de fiets gevallen, terechtgekomen op de {hand}.", "Ik keek achterom naar mijn vriend en toen reed ik tegen de stoep. Ik viel op mijn {hand}."],
	["Bij het voetballen een bal hard tegen de {hand} gekregen.", "Ik stond op doel en die bal kwam kei- en keihard op mijn {hand}."]]

static func types(child: bool) -> Array[Dictionary]:
	return TYPES_CHILD if child else TYPES

## verwijzing (in het dossier) en antwoord op "Wat is er gebeurd?". {hand} wordt linker- of rechterhand.
const STORIES: Array[Array] = [
	["Uitgegleden op een natte badkamervloer, opvang met de {hand}.", "Ik gleed uit toen ik onder de douche vandaan kwam. In een reflex zette ik mijn {hand} neer, daar kwam ik met mijn hele gewicht op."],
	["Van de fiets gevallen bij een stoeprand, terechtgekomen op de {hand}.", "Mijn wiel schampte de stoeprand. Voor ik het wist lag ik op straat, op mijn {hand}. Een voorbijganger heeft me overeind geholpen."],
	["Van een keukentrapje gestapt en gevallen, {hand} onder het lichaam.", "Ik wilde iets van de bovenste plank pakken en stapte mis. Mijn {hand} zat onder me klem."],
	["Pols klem gehad tussen een dichtslaande autodeur, {hand}.", "Het portier waaide dicht terwijl mijn {hand} ertussen zat. Ik zag sterretjes."],
	["Gevallen op een gladde stoep, opvang met de {hand}.", "Het was glad en ik liep te haasten voor de bus. Mijn voeten gingen onder me vandaan en ik ving me op met mijn {hand}."],
	["Bij het klussen een zware plank op de {hand} gekregen.", "Er gleed een plank van de stapel, zo op mijn {hand}. Eerst voelde ik niets, daarna werd het snel dik."],
	["Gestruikeld over de hond, gevallen op de {hand}.", "De hond schoot voor me langs en ik ging languit. Ik heb me nog opgevangen met mijn {hand}."],
	["Tijdens het sporten gevallen, {hand} omgeklapt.", "Ik verloor mijn evenwicht en mijn {hand} klapte om toen ik neerkwam. Ik heb het nog een halfuur geprobeerd te negeren."]]

const STORIES_LEG: Array[Array] = [
	["Verstapt op een losse stoeptegel, {voet} omgeklapt.", "Er lag een tegel los. Mijn {voet} klapte om en ik hoorde iets, maar of dat bot was weet ik niet."],
	["Van de onderste traptree gemist, met het volle gewicht op de {voet}.", "Ik dacht dat ik er al was. Eén tree te weinig geteld, en daar ging ik, zo op mijn {voet}."],
	["Bij het voetballen onderuitgegaan, {voet} klem onder het lichaam.", "Het veld was nat. Ik draaide, mijn {voet} bleef staan en de rest van mij niet."],
	["Zware kist op de {voet} gekregen en daarbij gevallen.", "Er gleed een kist van het karretje, precies op mijn {voet}. Toen ik weg wilde stappen, ging ik door mijn enkel."],
	["Uitgegleden op een natte vloer, {voet} naar buiten gedraaid.", "De vloer was net gedweild. Mijn been schoot weg en mijn {voet} draaide de verkeerde kant op."],
	["Van de fiets gevallen, {voet} onder het frame.", "Ik moest uitwijken en viel om. De fiets kwam op mijn {voet} terecht."],
	["In een kuil in het gras gestapt, {voet} verzwikt.", "Ik zag die kuil niet. Eerst kon ik nog lachen, een uur later was mijn enkel twee keer zo dik."]]
const LEG_NAMES: Dictionary = {"breuk_verplaatst": "Gebroken enkel, bot staat scheef", "breuk_stabiel": "Gebroken enkel, bot staat goed", "kneuzing_licht": "Licht gekneusde enkel", "kneuzing_ernstig": "Zwaar gekneusde enkel", "verstuiking": "Verzwikte enkel (enkelband opgerekt of gescheurd)"}

const TREATMENTS: PackedStringArray = ["geen", "zwachtel", "brace", "walker", "spalk", "softcast", "kalkgips", "kunststof"]

static func roll(s: int, k: String) -> float:
	return _draw(s, "maat/" + k)

## Gelijkmatig verdeeld getal 0..1; ook opeenvolgende seeds liggen ver uit elkaar.
static func _draw(s: int, k: String) -> float:
	var g: RandomNumberGenerator = RandomNumberGenerator.new(); g.seed = hash([s, k]); g.randf(); return g.randf()

static func pick(s: int, child: bool = false) -> Dictionary:
	var r: float = _draw(s, "letsel"); var sum: float = 0.0
	for t: Dictionary in types(child):
		sum += float(t["kans"])
		if r < sum: return t
	return types(child)[-1]

static func by_id(id: StringName) -> Dictionary:
	for t: Dictionary in TYPES + TYPES_CHILD:
		if t["id"] == String(id): return t
	return {}

static func apply(c: PatientCase, s: int, forced: String = "") -> void:
	var t: Dictionary = by_id(StringName(forced)) if forced != "" else pick(s, c.fracture.age_group == "kind"); var f: FractureDefinition = c.fracture; var a: Callable = func(k: String) -> float: return lerpf(float(t[k][0]), float(t[k][1]), roll(s, k))
	f.injury = StringName(t["id"]); f.kind = t["soort"]; f.display_name = t["naam"]; f.dorsal_angulation = a.call("d"); f.shortening = a.call("s"); f.instability = a.call("i"); f.soft_tissue = a.call("w"); f.intra_articular = false
	var k: float = f.dorsal_angulation / 22.0; f.dorsal_shift = 3.0 * k; f.radial_deviation = 6.0 * k; f.rotation = 2.0 * k
	var leg: bool = f.bone == &"fibula"; var pool: Array[Array] = STORIES_LEG if leg else STORIES_CHILD if f.age_group == "kind" else STORIES
	if leg: f.display_name = LEG_NAMES[t["id"]]
	var st: Array = pool[mini(int(_draw(s, "verhaal") * pool.size()), pool.size() - 1)]; var hand: String = "linkerhand" if f.side == "L" else "rechterhand"
	c.mechanism = String(st[0]).format({"hand": hand, "voet": hand.replace("hand", "voet")}); c.story = String(st[1]).format({"hand": hand, "voet": hand.replace("hand", "voet")})

## Welk verband zit er nu om? Afgeleid uit wat er werkelijk is aangelegd.
static func treatment(cs: CastState) -> String:
	var r: String = "geen"
	for l: CastState.Layer in cs.layers:
		var i: int = TREATMENTS.find(String(l.material))
		if i > TREATMENTS.find(r): r = String(l.material)
	return r

## Oordeel plus correctie als het verband zelf schade gaf.
static func judge(s: PatientState) -> Dictionary:
	var j: Dictionary = _judge(s)
	for k: String in ["compartiment", "circulatie", "zenuw_medianus", "zenuw_ulnaris", "zenuw_radialis", "drukplek"]:
		if s.complications.has(k) and not String(s.complications[k]["oorzaak"]).begins_with("het scheve bot"):
			j["score"] = minf(float(j["score"]), 0.4); j["text"] += " Het verband is wel gaan knellen of drukken. Bij een verse, snel zwellende pols laat een spalk of gespleten gips meer ruimte."; break
	if s.profile.leg and String(s.case_def.fracture.injury) == "breuk_verplaatst": j["text"] += " In het echt wordt een verschoven enkelbreuk vaak geopereerd; dat beslist de arts."
	j["text"] = Words.fit(j["text"], s.profile.leg); return j

## Beoordeling van de keuze door een ervaren collega (vereenvoudigd model). Score 0..1 en uitleg in gewone taal.
static func _judge(s: PatientState) -> Dictionary:
	var f: FractureDefinition = s.case_def.fracture; var kinds: Array[String] = []; 
	for e: Dictionary in s.timeline:
		if e["kind"] == "verband": kinds.append(String(e["data"]["keuze"]))
	var first: String = kinds[0] if not kinds.is_empty() else treatment(s.cast.state); var naam: String = Words.fit(TreatmentPlan.PLANS[StringName(first)]["naam"], s.profile.leg); var fixed: float = s.fixed_hours / 24.0; var hard: bool = first in ["spalk", "softcast", "kalkgips", "kunststof"]
	match String(f.injury):
		"kind_deuk":
			if hard: return {"score": 0.7 if first == "spalk" or fixed <= 22.0 else 0.4, "text": "%s kan bij een deukbreuk, maar meer dan nodig is het wel: het bot is niet doormidden en verschuift bijna nooit. In onderzoek was een zwachtel even goed tegen de pijn. Het zat %d dagen om." % [naam, int(fixed)]}
			return {"score": {"zwachtel": 1.0, "brace": 1.0}.get(first, 0.6), "text": "%s bij een deukbreuk: %s" % [naam, "precies genoeg. Het bot is stevig en geneest vanzelf." if first != "geen" else "het bot geneest ook zo, maar wat steun had pijn gescheeld en beschermt bij het spelen."]}
		"kneuzing_licht":
			if hard: return {"score": 0.35 if fixed > 5.0 else 0.55, "text": "%s was hier niet nodig: het bot is heel en het letsel licht. Het zat %d dagen om; dat kost beweeglijkheid en spierkracht zonder dat het sneller geneest." % [naam, int(fixed)]}
			return {"score": 1.0 if first in ["zwachtel", "geen"] else 0.85, "text": "%s past bij een lichte kneuzing. De pols kon blijven bewegen." % naam}
		"kneuzing_ernstig":
			if hard: return {"score": 0.9 if fixed <= 10.0 else 0.65 if fixed <= 16.0 else 0.35, "text": "%s bij een forse kneuzing kan: rust geeft pijnverlichting. Het zat %d dagen om; %s" % [naam, int(fixed), "dat is kort genoeg om stijfheid te beperken." if fixed <= 10.0 else "te lang, de pols is er onnodig stijf van geworden."]}
			return {"score": {"brace": 0.9, "walker": 0.95, "zwachtel": 0.75}.get(first, 0.45), "text": "%s bij een forse kneuzing: bewegen blijft mogelijk, maar de eerste week doet meer pijn%s." % [naam, " en er was geen steun" if first == "geen" else ""]}
		"verstuiking":
			if hard: return {"score": 0.75 if fixed <= 10.0 else 0.4, "text": "%s bij een verstuiking geeft rust, maar het zat %d dagen om. Vroeg bewegen met steun heeft meestal de voorkeur." % [naam, int(fixed)]}
			return {"score": {"brace": 1.0, "walker": 0.85, "zwachtel": 0.85}.get(first, 0.55), "text": "%s bij een verstuiking: %s" % [naam, "steun met behoud van beweging." if first != "geen" else "zonder steun duurt de pijn langer."]}
	if not hard:
		if s.profile.leg and first in ["walker", "brace"] and String(f.injury) == "breuk_stabiel": return {"score": 1.0 if first == "walker" else 0.85, "text": "%s past bij deze stabiele enkelbreuk: genoeg steun, en de enkel blijft soepeler dan in gips." % naam}
		var ok_brace: bool = first in ["brace", "walker"] and String(f.injury) == "breuk_stabiel"
		return {"score": 0.65 if ok_brace else 0.1, "text": ("Een brace bij deze stabiele breuk is verdedigbaar, maar vraagt trouw dragen en goede controle." if ok_brace else "Er is een botbreuk en %s houdt die niet op zijn plek. De stand kon daardoor verlopen; het bot staat nu %d° scheef." % [naam.to_lower(), int(s.fracture.tilt(s.profile))])}
	if fixed < 18.0 and s.fracture.callus < 0.6: return {"score": 0.4, "text": "%s was een passende keuze, maar het ging na %d dagen al af terwijl de breuk nog niet vast zat." % [naam, int(fixed)]}
	return {"score": 0.75 if first == "softcast" and String(f.injury) == "breuk_verplaatst" else 1.0, "text": "%s past bij deze breuk en zat %d dagen om." % [naam, int(fixed)]}
