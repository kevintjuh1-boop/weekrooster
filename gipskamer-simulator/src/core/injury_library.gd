class_name InjuryLibrary
extends RefCounted
## Kiest per patient uit de seed een letsel en, los daarvan, het verhaal erachter. Het verhaal verraadt de diagnose dus niet.
## Alle kansen en getallen zijn fictieve spelparameters, geen incidentiecijfers.

## soort, kans, dorsaal [min,max], verkorting, instabiliteit, weke delen
const TYPES: Array[Dictionary] = [
	{"id": "breuk_verplaatst", "soort": "breuk", "naam": "Gebroken pols, bot staat scheef", "kans": 0.15, "d": [14.0, 32.0], "s": [1.5, 5.0], "i": [0.45, 0.85], "w": [0.3, 0.75]},
	{"id": "breuk_stabiel", "soort": "breuk", "naam": "Gebroken pols, bot staat goed", "kans": 0.1, "d": [3.0, 6.5], "s": [0.3, 1.0], "i": [0.14, 0.30], "w": [0.2, 0.45]},
	{"id": "kneuzing_licht", "soort": "kneuzing", "naam": "Licht gekneusde pols", "kans": 0.09, "d": [0.0, 0.0], "s": [0.0, 0.0], "i": [0.0, 0.0], "w": [0.08, 0.25]},
	{"id": "kneuzing_ernstig", "soort": "kneuzing", "naam": "Zwaar gekneusde pols", "kans": 0.1, "d": [0.0, 0.0], "s": [0.0, 0.0], "i": [0.0, 0.0], "w": [0.5, 0.75]},
	{"id": "verstuiking", "soort": "verstuiking", "naam": "Verstuikte pols", "kans": 0.08, "d": [0.0, 0.0], "s": [0.0, 0.0], "i": [0.0, 0.0], "w": [0.4, 0.6]},
	{"id": "schacht_verplaatst", "soort": "breuk", "naam": "Onderarm gebroken, beide botten, staat scheef", "kans": 0.05, "d": [14.0, 26.0], "s": [1.5, 4.0], "i": [0.55, 0.85], "w": [0.4, 0.7]},
	{"id": "schacht_stabiel", "soort": "breuk", "naam": "Ellepijp gebroken midden in de onderarm, staat goed", "kans": 0.05, "d": [3.0, 6.5], "s": [0.0, 0.3], "i": [0.12, 0.26], "w": [0.3, 0.5]},
	{"id": "scafoid", "soort": "breuk", "naam": "Gebroken handwortelbotje aan de duimkant (scafoïd)", "kans": 0.07, "d": [2.0, 5.0], "s": [0.0, 0.3], "i": [0.18, 0.34], "w": [0.12, 0.35]},
	{"id": "duim_stabiel", "soort": "breuk", "naam": "Gebroken duim, onderste bot, staat goed", "kans": 0.03, "d": [3.0, 7.0], "s": [0.0, 0.6], "i": [0.18, 0.32], "w": [0.25, 0.5]},
	{"id": "duim_los", "soort": "breuk", "naam": "Gebroken duim, onderste bot, staat scheef", "kans": 0.03, "d": [22.0, 34.0], "s": [1.0, 2.5], "i": [0.55, 0.8], "w": [0.4, 0.65]},
	{"id": "radiuskop", "soort": "breuk", "naam": "Gebroken kopje van het spaakbeen, bij de elleboog", "kans": 0.04, "d": [1.0, 4.0], "s": [0.0, 0.3], "i": [0.04, 0.10], "w": [0.2, 0.45]},
	{"id": "elleboog_stabiel", "soort": "breuk", "naam": "Gebroken punt van de elleboog, staat goed", "kans": 0.025, "d": [0.0, 3.0], "s": [0.2, 0.8], "i": [0.15, 0.28], "w": [0.3, 0.55]},
	{"id": "elleboog_los", "soort": "breuk", "naam": "Gebroken punt van de elleboog, losgetrokken", "kans": 0.025, "d": [14.0, 24.0], "s": [6.0, 12.0], "i": [0.7, 0.9], "w": [0.45, 0.75]},
	{"id": "pink_stabiel", "soort": "breuk", "naam": "Gebroken middenhandsbeentje bij de pink, staat goed genoeg", "kans": 0.05, "d": [4.0, 7.8], "s": [0.0, 0.5], "i": [0.06, 0.12], "w": [0.3, 0.5]},
	{"id": "pink_scheef", "soort": "breuk", "naam": "Gebroken middenhandsbeentje bij de pink, staat scheef", "kans": 0.03, "d": [40.0, 62.0], "s": [0.8, 2.0], "i": [0.30, 0.5], "w": [0.4, 0.6]},
	{"id": "kootje", "soort": "breuk", "naam": "Gebroken kootje van de pink, staat goed", "kans": 0.03, "d": [2.0, 6.0], "s": [0.0, 0.3], "i": [0.06, 0.12], "w": [0.2, 0.4]},
	{"id": "schouder", "soort": "breuk", "naam": "Gebroken bovenarm vlak onder de schouder, staat goed", "kans": 0.05, "d": [3.0, 7.5], "s": [0.3, 1.5], "i": [0.14, 0.26], "w": [0.4, 0.7]}]

const TYPES_LEG: Array[Dictionary] = [
	{"id": "breuk_verplaatst", "soort": "breuk", "naam": "Gebroken pols, bot staat scheef", "kans": 0.19, "d": [14.0, 32.0], "s": [1.5, 5.0], "i": [0.45, 0.85], "w": [0.3, 0.75]},
	{"id": "breuk_stabiel", "soort": "breuk", "naam": "Gebroken pols, bot staat goed", "kans": 0.13, "d": [3.0, 6.5], "s": [0.3, 1.0], "i": [0.14, 0.30], "w": [0.2, 0.45]},
	{"id": "kneuzing_licht", "soort": "kneuzing", "naam": "Licht gekneusde pols", "kans": 0.11, "d": [0.0, 0.0], "s": [0.0, 0.0], "i": [0.0, 0.0], "w": [0.08, 0.25]},
	{"id": "kneuzing_ernstig", "soort": "kneuzing", "naam": "Zwaar gekneusde pols", "kans": 0.11, "d": [0.0, 0.0], "s": [0.0, 0.0], "i": [0.0, 0.0], "w": [0.5, 0.75]},
	{"id": "verstuiking", "soort": "verstuiking", "naam": "Verstuikte pols", "kans": 0.11, "d": [0.0, 0.0], "s": [0.0, 0.0], "i": [0.0, 0.0], "w": [0.4, 0.6]},
	{"id": "schacht_verplaatst", "soort": "breuk", "naam": "Onderarm gebroken, beide botten, staat scheef", "kans": 0.08, "d": [14.0, 26.0], "s": [1.5, 4.0], "i": [0.55, 0.85], "w": [0.4, 0.7]},
	{"id": "schacht_stabiel", "soort": "breuk", "naam": "Ellepijp gebroken midden in de onderarm, staat goed", "kans": 0.06, "d": [3.0, 6.5], "s": [0.0, 0.3], "i": [0.12, 0.26], "w": [0.3, 0.5]},
	{"id": "knieschijf_stabiel", "soort": "breuk", "naam": "Gebroken knieschijf, staat goed", "kans": 0.06, "d": [0.0, 3.0], "s": [0.3, 1.0], "i": [0.15, 0.28], "w": [0.35, 0.6]},
	{"id": "knieschijf_los", "soort": "breuk", "naam": "Gebroken knieschijf, uit elkaar getrokken", "kans": 0.04, "d": [9.0, 18.0], "s": [8.0, 16.0], "i": [0.7, 0.9], "w": [0.5, 0.8]},
	{"id": "middenvoet", "soort": "breuk", "naam": "Afgescheurd puntje van het buitenste middenvoetsbeen", "kans": 0.07, "d": [2.0, 6.0], "s": [0.3, 1.2], "i": [0.06, 0.12], "w": [0.3, 0.5]},
	{"id": "jones", "soort": "breuk", "naam": "Gebroken buitenste middenvoetsbeen, langzaam genezend stuk", "kans": 0.04, "d": [2.0, 6.0], "s": [0.0, 0.5], "i": [0.22, 0.36], "w": [0.3, 0.5]}]

## Letsels bij kinderen. Kinderbot is buigzamer en heeft bij de pols nog een groeischijf.
const TYPES_CHILD: Array[Dictionary] = [
	{"id": "kind_deuk", "soort": "breuk", "naam": "Deukbreuk van de pols (bot is ingedeukt, niet doormidden)", "kans": 0.24, "d": [0.0, 1.5], "s": [0.0, 0.3], "i": [0.02, 0.08], "w": [0.15, 0.35]},
	{"id": "kind_twijg", "soort": "breuk", "naam": "Twijgbreuk van de pols (bot is geknikt als een jonge tak)", "kans": 0.18, "d": [14.0, 26.0], "s": [0.0, 0.8], "i": [0.35, 0.60], "w": [0.25, 0.5]},
	{"id": "kind_groeischijf", "soort": "breuk", "naam": "Breuk bij de groeischijf van de pols, bot is verschoven", "kans": 0.14, "d": [13.0, 24.0], "s": [0.5, 1.8], "i": [0.30, 0.55], "w": [0.35, 0.65]},
	{"id": "kneuzing_licht", "soort": "kneuzing", "naam": "Licht gekneusde pols", "kans": 0.15, "d": [0.0, 0.0], "s": [0.0, 0.0], "i": [0.0, 0.0], "w": [0.08, 0.25]},
	{"id": "verstuiking", "soort": "verstuiking", "naam": "Verstuikte pols", "kans": 0.09, "d": [0.0, 0.0], "s": [0.0, 0.0], "i": [0.0, 0.0], "w": [0.35, 0.5]},
	{"id": "kind_schacht", "soort": "breuk", "naam": "Twijgbreuk midden in de onderarm, beide botten geknikt", "kans": 0.11, "d": [14.0, 26.0], "s": [0.0, 0.6], "i": [0.40, 0.65], "w": [0.3, 0.5]},
	{"id": "kind_elleboog", "soort": "breuk", "naam": "Breuk vlak boven de elleboog, staat goed", "kans": 0.09, "d": [1.0, 5.0], "s": [0.0, 0.3], "i": [0.18, 0.32], "w": [0.3, 0.55]}]
const STORIES_CHILD: Array[Array] = [
	["Van het klimrek gevallen, opvang met de {hand}.", "Ik hing ondersteboven aan het klimrek en toen gleed ik. Ik viel op mijn {hand}."],
	["Van de trampoline gevallen, op de {hand} terechtgekomen.", "We sprongen met z'n tweeën op de trampoline en ik schoot eroverheen. Zo op mijn {hand}."],
	["Bij het skateboarden gevallen, opvang met de {hand}.", "Er lag een steentje. Mijn board stopte en ik niet. Ik ging op mijn {hand}."],
	["Tijdens de gymles gestruikeld, {hand} omgeklapt.", "Bij tikkertje struikelde ik over iemand z'n voet en toen klapte mijn {hand} om."],
	["Van de fiets gevallen, terechtgekomen op de {hand}.", "Ik keek achterom naar mijn vriend en toen reed ik tegen de stoep. Ik viel op mijn {hand}."],
	["Bij het voetballen een bal hard tegen de {hand} gekregen.", "Ik stond op doel en die bal kwam kei- en keihard op mijn {hand}."]]

static func types(child: bool, leg: bool = false) -> Array[Dictionary]:
	return TYPES_CHILD if child else TYPES_LEG if leg else TYPES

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
	["Bij het instappen van de trein tussen perron en treeplank gestapt, {been} geraakt.", "Ik keek op mijn telefoon en stapte ernaast. Mijn {been} schoot ertussen en de rest van mij ging door."],
	["In een kuil in het gras gestapt, {voet} verzwikt.", "Ik zag die kuil niet. Eerst kon ik nog lachen, een uur later was mijn enkel twee keer zo dik."]]
## Alleen bij een letsel midden in het onderbeen: hier past "omgeklapt" of "verzwikt" niet.
const STORIES_SHIN: Array[Array] = [
	["Bij het voetballen een harde trap tegen het {been} gekregen.", "Ik was net te laat en hij trapte vol door. Ik voelde meteen: dit is niet goed."],
	["Onderuitgegaan op een gladde helling, {been} gedraaid onder het lichaam.", "Mijn voet bleef haken en ik draaide door. Alsof ik uit elkaar werd geschroefd, zo voelde het."],
	["Van de fiets gevallen, {been} tegen een paaltje geklapt.", "Dat paaltje stond er gisteren nog niet, zou ik zweren. Ik klapte er met mijn {been} tegenaan."],
	["Van een ladder gevallen, terechtgekomen op het {been}.", "Ik stond op de derde sport en die ladder gleed weg. Mijn {been} kwam als eerste neer."]]
const STORIES_ELBOW: Array[Array] = [
	["Van de trap gegleden, met de elleboog op een tree ({arm}).", "Ik gleed op mijn sokken uit en klapte met mijn {arm} op de rand van de tree. Mijn elleboog tintelde tot in mijn pink."],
	["Van de fiets gevallen, op de {arm} terechtgekomen.", "Ik wilde me nog opvangen, maar ik lag er al. Mijn {arm} kwam als eerste op de straat."],
	["Uitgegleden bij het schaatsen, op de {arm} gevallen.", "Mijn schaats bleef in een scheur hangen. Ik viel met gestrekte {arm} en mijn elleboog kreeg de klap."],
	["Achterover van een krukje gevallen, steunend op de {arm}.", "Ik leunde te ver naar achteren. Ik zette mijn {arm} nog achter me en toen voelde ik iets in mijn elleboog."]]
const STORIES_KNEE: Array[Array] = [
	["Voorover op straat gevallen, met de knie op de stoeprand ({been}).", "Ik struikelde en viel zo, bam, met mijn knie op de rand. Mijn {been} wilde daarna niet meer."],
	["Bij een botsing met de knie tegen het dashboard gestoten ({been}).", "We reden niet eens hard. Maar mijn {been} schoot naar voren, met de knie tegen het dashboard."],
	["Op het ijs gevallen, recht op de knie ({been}).", "Ik ging onderuit en landde met mijn hele gewicht op die ene knie. Mijn {been} zwol meteen op."],
	["Bij het hardlopen gestruikeld over een boomwortel, op de knie gevallen ({been}).", "Ik zag die wortel te laat. Ik viel op mijn knie en hoorde een tik in mijn {been}."]]
const STORIES_HAND: Array[Array] = [
	["Uit boosheid tegen een kast geslagen ({hand}).", "Ik schaam me een beetje. Ik was boos en gaf de kast een klap met mijn {hand}. De kast won."],
	["Bij het volleyballen de bal verkeerd geraakt ({hand}).", "De bal kwam keihard op mijn {hand}. Mijn pink klapte naar achteren en werd meteen dik."],
	["Met de hand tussen een lade gekomen ({hand}).", "Ik schoof de lade met mijn heup dicht en vergat dat mijn {hand} er nog tussen zat."],
	["Gevallen met iets in de hand ({hand}).", "Ik struikelde met een tas in mijn {hand}. Ik liet niet los en kwam op mijn vuist terecht."]]
const STORIES_SHOULDER: Array[Array] = [
	["Uitgegleden en op de schouder gevallen ({arm}).", "Ik gleed uit en viel zo op mijn zij. Mijn {arm} krijg ik nu niet meer omhoog."],
	["Van de fiets gevallen, op de schouder terechtgekomen ({arm}).", "Ik reed tegen een paaltje en vloog opzij. Mijn schouder kreeg de klap en mijn {arm} hangt er nu bij."],
	["Op de trap misgestapt en opgevangen met gestrekte {arm}.", "Ik greep naar de leuning en miste. Mijn {arm} klapte tegen de muur en ik voelde het tot in mijn schouder."],
	["In het donker over een drempel gevallen ({arm}).", "Ik deed het licht niet aan, dom natuurlijk. Ik viel vol op mijn schouder en houd mijn {arm} nu maar stil."]]
## Twee plekken in dezelfde arm geraakt.
const STORIES_ARM: Array[Array] = [
	["Van de trap gevallen, met de {arm} onder het lichaam.", "Ik miste de bovenste tree en rolde zo naar beneden. Mijn {arm} zat er steeds onder. Het doet op meer dan een plek zeer."],
	["Met de fiets over de kop gegaan, op de {arm} geland.", "Mijn tas kwam in het voorwiel. Ik vloog over het stuur en landde op mijn {arm}, met mijn hand er nog half onder."],
	["Van een keukentrapje gevallen, {arm} tegen het aanrecht en daarna op de grond.", "Eerst raakte ik het aanrecht en toen de vloer. Mijn {arm} heeft twee klappen gehad, zo voelt het ook."],
	["Bij het skeeleren hard gevallen op de {arm}.", "Ik kon niet meer remmen. Ik ving mezelf op met mijn {arm} en schoof nog een stuk door."]]
## Welke breuken er samen in een arm of been kunnen zitten. De eerste bepaalt de behandeling, de tweede staat goed maar telt mee.
const PAIRS: Dictionary = {"pols": [&"radiuskop", &"scafoid", &"duim", &"olecranon", &"pink"], "schacht": [&"radiuskop", &"scafoid", &"duim"], "scafoid": [&"radiuskop", &"olecranon", &"duim"], "duim": [&"olecranon", &"radiuskop", &"scafoid"], "olecranon": [&"duim", &"scafoid", &"radiuskop", &"pink"], "enkel": [&"knieschijf", &"middenvoet"], "schouder": [&"radiuskop", &"scafoid", &"pink"], "pink": [&"kootje", &"scafoid"], "kind": [&"duim"]}
const EXTRA_NAMES: Dictionary = {&"duim": "het onderste bot van de duim", &"olecranon": "de punt van de elleboog", &"scafoid": "een handwortelbotje aan de duimkant", &"radiuskop": "het kopje van het spaakbeen bij de elleboog", &"knieschijf": "de knieschijf", &"pink": "het middenhandsbeentje bij de pink", &"kootje": "een kootje van de pink", &"middenvoet": "de buitenrand van de voet"}
const SITE_OF: Dictionary = {"scafoid": &"scafoid", "duim_stabiel": &"duim", "duim_los": &"duim", "radiuskop": &"radiuskop", "elleboog_stabiel": &"olecranon", "elleboog_los": &"olecranon", "kind_elleboog": &"bovenarm", "knieschijf_stabiel": &"knieschijf", "knieschijf_los": &"knieschijf", "pink_stabiel": &"pink", "pink_scheef": &"pink", "kootje": &"kootje", "schouder": &"schouder", "middenvoet": &"middenvoet", "jones": &"jones"}
const LEG_NAMES: Dictionary = {"schacht_verplaatst": "Onderbeen gebroken, beide botten, staat scheef", "schacht_stabiel": "Scheenbeen gebroken, staat goed", "breuk_verplaatst": "Gebroken enkel, bot staat scheef", "breuk_stabiel": "Gebroken enkel, bot staat goed", "kneuzing_licht": "Licht gekneusde enkel", "kneuzing_ernstig": "Zwaar gekneusde enkel", "verstuiking": "Verzwikte enkel (enkelband opgerekt of gescheurd)"}

const TREATMENTS: PackedStringArray = ["geen", "zwachtel", "brace", "walker", "rom_enkel", "rom_knie", "rom_elleboog", "spalk", "softcast", "kalkgips", "kunststof"]

static func roll(s: int, k: String) -> float:
	return _draw(s, "maat/" + k)

## Gelijkmatig verdeeld getal 0..1; ook opeenvolgende seeds liggen ver uit elkaar.
static func _draw(s: int, k: String) -> float:
	var g: RandomNumberGenerator = RandomNumberGenerator.new(); g.seed = hash([s, k]); g.randf(); return g.randf()

static func pick(s: int, child: bool = false, leg: bool = false) -> Dictionary:
	var r: float = _draw(s, "letsel"); var sum: float = 0.0
	for t: Dictionary in types(child, leg):
		sum += float(t["kans"])
		if r < sum: return t
	return types(child, leg)[-1]

static func by_id(id: StringName) -> Dictionary:
	for t: Dictionary in TYPES + TYPES_CHILD + TYPES_LEG:
		if t["id"] == String(id): return t
	return {}

static func apply(c: PatientCase, s: int, forced: String = "") -> void:
	var leg: bool = c.fracture.bone in [&"fibula", &"tibia"]; var t: Dictionary = by_id(StringName(forced)) if forced != "" else pick(s, c.fracture.age_group == "kind", leg); var f: FractureDefinition = c.fracture; var a: Callable = func(k: String) -> float: return lerpf(float(t[k][0]), float(t[k][1]), roll(s, k))
	f.injury = StringName(t["id"]); f.kind = t["soort"]; f.display_name = t["naam"]; f.dorsal_angulation = a.call("d"); f.shortening = a.call("s"); f.instability = a.call("i"); f.soft_tissue = a.call("w"); f.intra_articular = false
	var k: float = f.dorsal_angulation / 22.0; f.dorsal_shift = 3.0 * k; f.radial_deviation = 6.0 * k; f.rotation = 2.0 * k
	_vary(f, s, leg); var pool: Array[Array] = STORIES_KNEE if f.site == &"knieschijf" else STORIES_ARM if f.extra != &"" and not leg and f.age_group != "kind" else STORIES_SHOULDER if f.site == &"schouder" else STORIES_HAND if f.site in [&"pink", &"kootje"] else STORIES_ELBOW if f.site in [&"olecranon", &"radiuskop"] else STORIES_SHIN if leg and f.site == &"schacht" else STORIES_LEG if leg else STORIES_CHILD if f.age_group == "kind" else STORIES
	if leg: f.display_name = LEG_NAMES.get(t["id"], t["naam"])
	if f.extra != &"": f.display_name += ", en ook %s" % EXTRA_NAMES[f.extra]
	var st: Array = pool[mini(int(_draw(s, "verhaal") * pool.size()), pool.size() - 1)]; var hand: String = "linkerhand" if f.side == "L" else "rechterhand"
	c.mechanism = String(st[0]).format({"hand": hand, "voet": hand.replace("hand", "voet"), "been": hand.replace("hand", "been"), "arm": hand.replace("hand", "arm")}); c.story = String(st[1]).format({"hand": hand, "voet": hand.replace("hand", "voet"), "been": hand.replace("hand", "been"), "arm": hand.replace("hand", "arm")})

## Plek, richting en vorm van de breuk: bij iedere patient anders. Verdeling is spelvariatie, geen incidentie.
static func _vary(f: FractureDefinition, s: int, leg: bool) -> void:
	f.site = &""; f.extra = &""; f.shape = ""; f.both = false; f.tip = false; f.forward = false; f.level = 0.0; f.slope = 0.0; f.slope_dir = roll(s, "richting") * TAU; f.cut_seed = absi(hash([s, "breukvlak"])) % 100000
	if f.kind != "breuk" or f.injury in [&"kind_deuk", &"kind_groeischijf"]: return
	var a: float = roll(s, "vorm"); var bad: bool = f.dorsal_angulation > 8.0
	if SITE_OF.has(String(f.injury)):
		f.site = SITE_OF[String(f.injury)]; f.bone = {&"scafoid": &"scafoid", &"duim": &"duim", &"radiuskop": &"radius", &"olecranon": &"ulna", &"bovenarm": &"humerus", &"knieschijf": &"patella", &"pink": &"middenhand", &"kootje": &"vinger", &"schouder": &"humerus", &"middenvoet": &"fibula", &"jones": &"fibula"}[f.site]; f.shape = "schuin" if a > 0.5 and f.site != &"knieschijf" else "dwars"; f.slope = lerpf(10.0, 28.0, roll(s, "helling")) if f.shape == "schuin" else 0.0
		f.intra_articular = f.site in [&"olecranon", &"knieschijf", &"radiuskop"]
	elif f.injury in [&"schacht_verplaatst", &"schacht_stabiel", &"kind_schacht"]:
		f.site = &"schacht"; f.level = lerpf(0.42, 0.66, roll(s, "hoogte")); f.both = bad; f.bone = &"tibia" if leg else &"radius" if bad else &"ulna"
		f.shape = "twijg" if f.injury == &"kind_schacht" else "dwars" if a < 0.3 else "schuin" if a < 0.6 else "spiraal" if a < 0.82 or not bad else "wig"
		f.slope = {"dwars": 0.0, "twijg": 0.0, "schuin": lerpf(28.0, 48.0, roll(s, "helling")), "spiraal": lerpf(52.0, 66.0, roll(s, "helling")), "wig": lerpf(35.0, 48.0, roll(s, "helling"))}[f.shape]; f.forward = roll(s, "kant") < 0.4 and not leg
	elif leg:
		# ter hoogte van de enkel, of (alleen als het scheef staat) een stuk hoger; de binnenenkel kan mee afscheuren
		f.bone = &"fibula"; f.shape = "schuin" if a < 0.7 else "spiraal"; f.slope = lerpf(35.0, 52.0, roll(s, "helling")); f.slope_dir = PI * 0.5 + (roll(s, "richting") - 0.5) * 0.9
		f.level = lerpf(-46.0, -30.0, roll(s, "hoogte")) if bad and a > 0.55 else lerpf(-8.0, 6.0, roll(s, "hoogte"))
		if not bad and a < 0.3: f.level = lerpf(12.0, 17.0, roll(s, "hoogte")); f.shape = "dwars"; f.slope = 0.0
		f.tip = bad and roll(s, "puntje") < 0.55
	else:
		f.bone = &"radius"; f.shape = "twijg" if f.injury == &"kind_twijg" else "wig" if bad and a > 0.66 else "schuin" if a > 0.33 else "dwars"; f.slope = 0.0 if f.shape in ["twijg", "dwars"] else lerpf(12.0, 30.0, roll(s, "helling")) if f.shape == "schuin" else lerpf(20.0, 34.0, roll(s, "helling"))
		f.level = lerpf(-9.0, 4.0, roll(s, "hoogte")); f.forward = bad and roll(s, "kant") < 0.22 and f.age_group != "kind"; f.tip = f.age_group != "kind" and roll(s, "puntje") < (0.5 if bad else 0.25); f.intra_articular = f.age_group != "kind" and roll(s, "gewricht") < (0.35 if bad else 0.2)
		if f.shape == "wig": f.slope_dir = PI if f.forward else 0.0   # verbrokkeld aan de kant waar het bot in elkaar zakt
	var two: float = roll(s, "tweede breuk")   # soms breekt er bij dezelfde val nog een bot in hetzelfde ledemaat
	var pool: Array = PAIRS.get("enkel" if leg and f.site in [&"", &"schacht"] else "kind" if f.age_group == "kind" else "pols" if f.site == &"" else String(f.site), [])
	if not pool.is_empty() and two < (0.10 if f.age_group == "kind" else 0.26 if bad else 0.20): f.extra = pool[mini(int(_draw(s, "welke tweede") * pool.size()), pool.size() - 1)]
	if f.extra == &"olecranon": f.tip = false   # zelfde bot: niet ook nog het puntje bij de pols
	f.pattern = {"dwars": "recht door het bot", "schuin": "schuin door het bot", "spiraal": "gedraaid, als een kurkentrekker", "wig": "met een los wigje ertussen", "twijg": "geknikt, een kant van de bast nog heel"}[f.shape] + (", tot in het gewricht" if f.intra_articular else "") + ((", binnenenkel ook af" if leg else ", puntje van de ellepijp ook af") if f.tip else "")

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
	var fd: FractureDefinition = s.case_def.fracture; var pick: Callable = func(k: String) -> bool: return s.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "verband" and e["data"].get(k, false))
	if fd.extra != &"" and fd.kind == "breuk": _judge_extra(s, fd, j)
	if pick.call("loopgips"):
		var loose: bool = String(fd.injury) in ["breuk_verplaatst", "schacht_verplaatst"]
		if loose: j["score"] = float(j["score"]) * 0.75
		j["text"] += " Met het loopgips kon de patiënt al vroeg staan; %s" % ("bij deze losse breuk was dat een risico, want het gewicht duwt op de breuk." if loose else "dat hield de spieren sterker.")
	if pick.call("waterdicht"): j["text"] += " Het waterdichte gips maakte douchen makkelijk; goed laten drogen blijft nodig."
	if fd.injury == &"schacht_verplaatst": j["text"] += " In het echt wordt %s bij volwassenen meestal geopereerd; dat beslist de arts." % ("zo'n verschoven onderbeenbreuk" if s.profile.leg else "zo'n breuk van beide onderarmbotten")
	if s.profile.leg and String(s.case_def.fracture.injury) == "breuk_verplaatst": j["text"] += " In het echt wordt een verschoven enkelbreuk vaak geopereerd; dat beslist de arts."
	j["text"] = Words.fit(j["text"], s.profile.leg); return j

## De tweede breuk moet ook krijgen wat hij nodig heeft.
static func _judge_extra(s: PatientState, f: FractureDefinition, j: Dictionary) -> void:
	var z: Dictionary = InjurySites.ALL[f.extra]; var far: float = s.joint_hours / 24.0; var th: bool = s.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "verband" and e["data"].get("duim", false)); var n: String = EXTRA_NAMES[f.extra]
	if z["thumb"] and not th: j["score"] = minf(float(j["score"]), 0.5); j["text"] += " Er zat ook een breuk in %s; de duim had mee gemoeten in het gips." % n
	elif z["joint"] and far < 10.0: j["score"] = minf(float(j["score"]), 0.5); j["text"] += " Ook %s was gebroken; %s had een paar weken mee vast gemoeten." % [n, "de knie" if s.profile.leg else "de elleboog"]
	elif z["joint"] or z["thumb"]: j["text"] += " Aan de tweede breuk, in %s, heb je ook gedacht." % n
	else: j["text"] += " Er zat ook een breuk in %s; die staat goed en geneest mee." % n

## Beoordeling van de keuze door een ervaren collega (vereenvoudigd model). Score 0..1 en uitleg in gewone taal.
static func _judge(s: PatientState) -> Dictionary:
	var f: FractureDefinition = s.case_def.fracture; var kinds: Array[String] = []; 
	for e: Dictionary in s.timeline:
		if e["kind"] == "verband": kinds.append(String(e["data"]["keuze"]))
	var first: String = kinds[0] if not kinds.is_empty() else treatment(s.cast.state); var naam: String = Words.fit(TreatmentPlan.PLANS[StringName(first)]["naam"], s.profile.leg); var fixed: float = s.fixed_hours / 24.0; var hard: bool = first in ["spalk", "softcast", "kalkgips", "kunststof"]
	if RomBrace.KINDS.has(StringName(first)): return _judge_rom(s, f, StringName(first), naam)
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
	if s.fracture.operated: return {"score": (1.0 if fixed <= 24.0 else 0.75) if first != "geen" else 0.7, "text": "De chirurg heeft het bot vastgezet. %s" % ("Daarna gaf %s rust; het zat %d dagen vast." % [naam.to_lower(), int(fixed)] if first != "geen" else "Zonder steun erna deden de eerste weken meer pijn.")}
	if f.site != &"" and f.site != &"schacht": return _judge_site(s, f, first, naam, fixed, hard)
	if f.site == &"schacht": return _judge_shaft(s, f, first, naam, fixed, hard)
	if not hard:
		if s.profile.leg and first in ["walker", "brace"] and String(f.injury) == "breuk_stabiel": return {"score": 1.0 if first == "walker" else 0.85, "text": "%s past bij deze stabiele enkelbreuk: genoeg steun, en de enkel blijft soepeler dan in gips." % naam}
		var ok_brace: bool = first in ["brace", "walker"] and String(f.injury) == "breuk_stabiel"
		return {"score": 0.65 if ok_brace else 0.1, "text": ("Een brace bij deze stabiele breuk is verdedigbaar, maar vraagt trouw dragen en goede controle." if ok_brace else "Er is een botbreuk en %s houdt die niet op zijn plek. De stand kon daardoor verlopen; het bot staat nu %d° scheef." % [naam.to_lower(), int(s.fracture.tilt(s.profile))])}
	if fixed < 18.0 and s.fracture.callus < 0.6: return {"score": 0.4, "text": "%s was een passende keuze, maar het ging na %d dagen al af terwijl de breuk nog niet vast zat." % [naam, int(fixed)]}
	return {"score": 0.75 if first == "softcast" and String(f.injury) == "breuk_verplaatst" else 1.0, "text": "%s past bij deze breuk en zat %d dagen om." % [naam, int(fixed)]}


## Breuk midden in de onderarm of het onderbeen: zit de elleboog of knie mee vast zolang dat nodig is, en niet langer?
static func _judge_shaft(s: PatientState, f: FractureDefinition, first: String, naam: String, fixed: float, hard: bool) -> Dictionary:
	var joint: String = "elleboog"; var far: float = s.joint_hours / 24.0; var place: String = "midden in de onderarm"
	if not hard:
		if not s.profile.shaft_long: return {"score": {"brace": 0.85}.get(first, 0.35), "text": "%s bij een gebroken ellepijp die goed staat: %s" % [naam, "dat kan. Het spaakbeen ernaast is heel en werkt als spalk." if first == "brace" else "dat geeft weinig steun en meer pijn dan nodig."]}
		return {"score": 0.05, "text": "Er is een breuk %s en %s houdt die niet op zijn plek; het bot staat nu %d° scheef." % [place, naam.to_lower(), int(s.fracture.tilt(s.profile))]}
	if not s.profile.shaft_long:
		return {"score": 1.0 if far < 1.0 else 0.65 if far < 22.0 else 0.45, "text": "%s past bij deze breuk van alleen de ellepijp. %s" % [naam, "De elleboog kon gewoon blijven bewegen." if far < 1.0 else "De elleboog zat %d dagen mee vast; dat was hier niet nodig." % int(far)]}
	if far < 1.0: return {"score": 0.3, "text": "%s was te kort: bij een breuk %s draait en buigt het bot mee zolang de %s vrij is. Het bot staat nu %d° scheef." % [naam, place, joint, int(s.fracture.tilt(s.profile))]}
	if fixed < 28.0 and s.fracture.callus < 0.6: return {"score": 0.45, "text": "%s met de %s erin was goed gekozen, maar na %d dagen was de breuk nog niet vast genoeg." % [naam, joint, int(fixed)]}
	if fixed - far > 5.0: return {"score": 1.0, "text": "Eerst een lang gips (%d dagen), daarna een korter: de breuk bleef staan en de %s kwam op tijd weer los." % [int(far), joint]}
	return {"score": 0.9 if far < 45.0 else 0.75, "text": "%s met de %s erin past bij een breuk %s. Het zat %d dagen om; halverwege wisselen naar een kort gips had stijfheid gescheeld." % [naam, joint, place, int(far)]}

## Scharnierbrace: zit hij om het goede gewricht, en stond hij zo ver open als afgesproken?
static func _judge_rom(s: PatientState, f: FractureDefinition, k: StringName, naam: String) -> Dictionary:
	var j: String = RomBrace.KINDS[k]["gewricht"]; var over: float = s.rom_over / maxf(1.0, s.rom_hours)
	if not s.fracture.operated and (String(f.injury).ends_with("_los") or f.kind == "breuk" and f.dorsal_angulation > 8.0 and not s.fracture.reduced): return {"score": 0.2, "text": "%s houdt een breuk die zo scheef staat niet op zijn plek. Hier moest de arts eerst over beslissen." % naam}
	if f.kind != "breuk": return {"score": 0.6 if f.injury != &"kneuzing_licht" and k == &"rom_enkel" else 0.35, "text": "%s was hier zwaarder dan nodig: er was niets gebroken. Een eenvoudige brace of zwachtel laat meer vrij." % naam}
	if not RomBrace.fits(s.profile, k): return {"score": 0.15, "text": "%s regelt alleen de %s, maar de breuk zat ergens anders en kon dus blijven bewegen." % [naam, j]}
	if over > 0.35: return {"score": 0.45, "text": "%s paste bij deze breuk, maar stond %d%% van de tijd ruimer dan afgesproken. Daardoor kwam er te vroeg kracht op de breuk." % [naam, int(over * 100)]}
	var mob: float = s.wrist_mobility if k == &"rom_enkel" else s.joint_mobility
	if mob < (0.3 if k == &"rom_enkel" else 0.6) and s.rom_hours > 24.0 * 21.0: return {"score": 0.7, "text": "%s paste bij deze breuk en beschermde goed, maar het scharnier bleef lang (bijna) op slot. De %s is er stijver van geworden dan nodig." % [naam, j]}
	return {"score": 1.0 if over < 0.05 else 0.85, "text": "%s paste bij deze breuk: de %s mocht stap voor stap verder bewegen en werd daardoor minder stijf dan in gips." % [naam, j]}

## Breuken bij duim, handwortel, elleboog en knie.
static func _judge_site(s: PatientState, f: FractureDefinition, first: String, naam: String, fixed: float, hard: bool) -> Dictionary:
	var far: float = s.joint_hours / 24.0; var low: String = naam.to_lower(); var again: bool = s.images.any(func(i: Dictionary) -> bool: return float(i["hour"]) > 9.0 * 24.0)
	match f.site:
		&"scafoid":
			if not hard: return {"score": 0.45 if first == "brace" else 0.15, "text": "In de handwortel zat een breuk die op de eerste foto vaak nog niet te zien is. Pijn in het kuiltje bij de duim is dan het signaal. Met %s kreeg het botje te weinig rust, en juist dit botje geneest slecht." % low}
			if fixed < 35.0 and s.fracture.callus < 0.7: return {"score": 0.5, "text": "%s was goed gekozen, maar na %d dagen was dit langzaam genezende botje nog niet vast." % [naam, int(fixed)]}
			return {"score": 1.0 if again else 0.85, "text": "Goed dat je de pijn in het kuiltje bij de duim serieus nam. %s gaf het botje rust.%s" % [naam, " Op de tweede foto was de breuk wel te zien." if again else " Een tweede foto na ongeveer twee weken had zekerheid gegeven."]}
		&"duim":
			if String(f.injury) == "duim_los": return {"score": 0.4, "text": "Deze duimbreuk stond te scheef om zo te laten. Hier hoort de vraag aan de arts bij of er geopereerd moet worden."}
			if not hard: return {"score": 0.2, "text": "Een gebroken duim heeft een verband nodig waar de duim zelf in vastzit; %s doet dat niet." % low}
			var th: bool = s.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "verband" and e["data"].get("duim", false)); return {"score": 1.0 if th else 0.4, "text": "%s %s" % [naam, "met de duim erin: precies wat deze breuk nodig heeft." if th else "zonder duim houdt een gebroken duim niet stil."]}
		&"radiuskop":
			if hard: return {"score": 0.6 if fixed <= 8.0 else 0.35, "text": "Dit kopje bij de elleboog staat goed en geneest vanzelf. Het zat %d dagen vast; de elleboog wordt daar vooral stijf van. Een mitella en snel weer bewegen is meestal genoeg." % int(fixed)}
			return {"score": 1.0, "text": "Niet vastzetten was hier een goede keuze: dit kopje staat goed, en een elleboog die snel weer beweegt wordt minder stijf. Een mitella helpt de eerste dagen tegen de pijn."}
		&"pink":
			if String(f.injury) == "pink_scheef" and not s.fracture.reduced and not s.fracture.operated: return {"score": 0.4, "text": "Het kopje stond flink naar de handpalm gezakt. Zo'n stand hoort eerst met de arts besproken en rechtgezet te worden."}
			if f.injury == &"pink_scheef": return {"score": 1.0 if hard and fixed <= 30.0 else 0.75 if hard else 0.55, "text": "Eerst rechtzetten en daarna %s: %s" % [low, "dat hield het kopje op zijn plek." if hard else "dat geeft na het zetten weinig houvast."]}
			if hard: return {"score": 0.9 if fixed <= 22.0 else 0.55, "text": "%s kan bij deze breuk, maar in onderzoek deed de pink aan de ringvinger vasttapen het na drie maanden even goed. Het zat %d dagen om." % [naam, int(fixed)]}
			return {"score": 1.0 if first in ["zwachtel", "brace"] else 0.7, "text": "%s bij deze breuk: %s" % [naam, "een goede keuze. De vingers bleven bewegen en worden dan minder stijf." if first != "geen" else "het bot geneest ook zo, maar wat steun scheelt pijn."]}
		&"kootje":
			if hard: return {"score": 0.8 if fixed <= 22.0 else 0.45, "text": "%s was hier meer dan nodig. Een kootje dat goed staat wordt meestal aan de vinger ernaast getapet, zodat je kunt blijven bewegen. Het zat %d dagen om." % [naam, int(fixed)]}
			return {"score": 1.0 if first in ["zwachtel", "brace"] else 0.6, "text": "%s bij dit kootje: %s" % [naam, "prima. In het echt tape je de pink dan aan de ringvinger." if first != "geen" else "steun van de vinger ernaast had pijn gescheeld."]}
		&"schouder":
			var sling: bool = s.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "hulpmiddel" and (String(e["text"]).begins_with("Mitella") or String(e["text"]).contains("aangelegd")))
			if hard: return {"score": 0.3, "text": "Een gips komt niet tot boven de schouder en houdt deze breuk dus niet stil. Het gewicht trekt er juist aan. Een mitella of draagband is hier de behandeling."}
			return {"score": 1.0 if sling else 0.35, "text": "Een breuk vlak onder de schouder die goed staat %s" % ("geneest in een mitella of draagband. Na één tot twee weken mag de arm voorzichtig gaan slingeren, dan wordt de schouder minder stijf." if sling else "heeft een mitella of draagband nodig: zonder steun hangt het gewicht van de arm aan de breuk.")}
		&"middenvoet":
			if hard: return {"score": 0.65 if fixed <= 24.0 else 0.4, "text": "%s mag, maar dit afgescheurde puntje geneest met minder steun even goed. Het zat %d dagen om en dat kost beweeglijkheid." % [naam, int(fixed)]}
			return {"score": {"walker": 1.0, "zwachtel": 1.0, "brace": 0.8}.get(first, 0.5), "text": "%s bij dit afgescheurde puntje: %s" % [naam, "goed gekozen. Lopen mag zodra de pijn het toelaat." if first != "geen" else "lopen kan, maar met steun is het de eerste weken veel prettiger."]}
		&"jones":
			var cr: bool = s.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "hulpmiddel" and (String(e["text"]).begins_with("Krukken") or String(e["text"]).begins_with("Rolstoel")))
			if not hard: return {"score": 0.45 if first == "walker" else 0.2, "text": "Dit stuk van het middenvoetsbeen krijgt weinig bloed en geneest langzaam. %s was te weinig; een gips en niet op de voet staan geeft de beste kans." % naam}
			return {"score": 1.0 if cr and fixed >= 30.0 else 0.65, "text": "%s past bij deze langzaam genezende breuk en zat %d dagen om.%s%s" % [naam, int(fixed), "" if cr else " Krukken ontbraken: op de voet staan vertraagt de genezing.", "" if fixed >= 30.0 else " Dat was wel aan de korte kant."]}
	var knee: bool = f.site == &"knieschijf"; var joint: String = "knie" if knee else "elleboog"
	if String(f.injury).ends_with("_los"): return {"score": 0.25, "text": "De spier trekt hier de twee botstukken uit elkaar. Gips kan dat niet tegenhouden; de arts moet beslissen over opereren."}
	if not hard or far < 1.0: return {"score": 0.2, "text": "Met %s kon de %s blijven bewegen, terwijl de breuk daar juist zit. De %s moest mee vastzitten." % [low, joint, joint]}
	var top: float = 45.0 if knee else 28.0; var least: float = 24.0 if knee else 15.0
	if far < least and s.fracture.callus < 0.6: return {"score": 0.5, "text": "De %s zat goed vast, maar na %d dagen was de breuk nog niet stevig genoeg." % [joint, int(far)]}
	return {"score": 1.0 if far <= top else 0.65, "text": "%s met de %s erin past bij deze breuk en zat %d dagen om.%s" % [naam, joint, int(far), "" if far <= top else " Dat was langer dan nodig; de %s is er stijver van geworden." % joint]}
