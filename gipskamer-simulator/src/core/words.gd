class_name Words
extends RefCounted
## Gewone taal. Alle teksten zijn geschreven voor een arm; fit() maakt er bij een beenpatient de juiste lichaamsdelen van.
## Vaktermen horen hier niet: wie speelt hoeft geen gipsverbandmeester te zijn.

const LEG: Array[Array] = [
	["(de|het|De|Het) andere hand", "$1 andere voet"], ["handrug bij (de )?duim", "bovenkant van de voet"], ["handpalmkant", "achterkant"], ["handpalm", "voetzool"], ["handrug", "bovenkant van de voet"],
	["linkerhand", "linkervoet"], ["rechterhand", "rechtervoet"], ["vuist maken en strekken", "tenen buigen en strekken"], ["een vuist maken", "de tenen buigen"], ["vuist maken", "tenen buigen"], ["vingertoppen", "toppen van de tenen"], ["vingertop", "top van de teen"],
	["vingeroefeningen", "teenoefeningen"], ["wijsvinger", "tweede teen"], ["middelvinger", "middelste teen"], ["ringvinger", "vierde teen"], ["pink", "kleine teen"], ["vingers", "tenen"], ["duimkant", "buitenkant"], ["duim", "grote teen"], ["knokkels", "tenen"],
	["pols(?=beweging|kneuzing|verstuiking|breuk|brace)", "enkel"], ["pols", "enkel"], ["(de|een|De|Een) onderarm", "$1~onderbeen"], ["onderarm", "onderbeen"], ["elleboog", "knie"],
	["(de|deze|die|De|Deze|Die) arm", "$1~been"], ["arm", "been"], ["hand", "voet"]]
const SITE_HELP: Dictionary = {
	&"scafoid": "Kijk naar het kleine botje aan de duimkant, net voorbij de pols. Het heeft de vorm van een bootje. Zoek een dunne donkere lijn door het midden. Let op: een verse breuk is hier vaak nog niet te zien. Doet het pijn in het kuiltje bij de duim, dan zegt een schone foto dus niet alles.",
	&"duim": "Volg de duim van de top naar beneden. Het langste botje onderaan, vlak voor de pols, is hier belangrijk. Loopt de witte rand door, en staat het botje recht op zijn gewricht?",
	&"olecranon": "Van opzij zie je de elleboog het best. De haak van de ellepijp pakt om de bovenarm heen. Zoek een donkere spleet in die haak en kijk of het puntje omhoog is getrokken.",
	&"radiuskop": "Kijk naar het ronde kopje boven aan het spaakbeen, tegen de bovenarm aan. Zoek een dunne lijn of een klein trapje in de rand. Zo'n breukje is makkelijk te missen.",
	&"bovenarm": "Kijk vlak boven de elleboog, waar het bovenarmbot breed en dun wordt. Zoek van opzij een lijn of een knikje in de rand.",
	&"knieschijf": "De knieschijf ligt van voren over het bovenbeen heen en is dus wat vager. Van opzij ligt hij vrij. Zoek een donkere dwarse spleet en kijk of de twee helften nog tegen elkaar liggen.",
	&"pink": "Kijk naar het lange botje in de hand dat naar de pink loopt. Vlak onder de knokkel zit de breuk vaak. Van opzij zie je of het ronde kopje naar de handpalm is gezakt.",
	&"kootje": "Volg de pink van de knokkel naar de top. Het eerste kootje na de knokkel is hier belangrijk. Zoek een dunne donkere lijn dwars door het botje.",
	&"schouder": "De ronde kop van de bovenarm hoort als een bal tegen de kom te liggen. Kijk vlak onder die kop, waar het bot smaller wordt. Zoek een lijn of een trapje in de rand.",
	&"middenvoet": "Kijk naar het buitenste lange botje van de voet. Aan de kant van de hiel steekt een puntje uit. Zoek daar een donkere lijn dwars door het bot.",
	&"jones": "Kijk naar het buitenste lange botje van de voet. Zoek een donkere lijn, ongeveer een duimbreedte van het puntje bij de hiel. Dat stuk geneest langzaam, dus de precieze plek telt."}
static var _re: Array = []

static func fit(t: String, leg: bool) -> String:
	if not leg: return t
	if _re.is_empty():
		for p: Array in LEG:
			var a: RegEx = RegEx.create_from_string("(?<![\\p{L}])" + p[0] + ("" if String(p[0]).contains("(?=") else "(?![\\p{L}])")); var c: String = p[0]
			var b: RegEx = null
			if not c.begins_with("("): b = RegEx.create_from_string("(?<![\\p{L}])" + c[0].to_upper() + c.substr(1) + ("" if c.contains("(?=") else "(?![\\p{L}])"))
			_re.append([a, p[1], b, String(p[1])[0].to_upper() + String(p[1]).substr(1)])
	for r: Array in _re:
		t = (r[0] as RegEx).sub(t, r[1], true)
		if r[2] != null: t = (r[2] as RegEx).sub(t, r[3], true)
	return t.replace("deze~", "dit ").replace("Deze~", "Dit ").replace("De~", "Het ").replace("Een~", "Een ").replace("Die~", "Dat ").replace("de~", "het ").replace("een~", "een ").replace("deze~", "dit ").replace("die~", "dat ").replace("het het", "het").replace("ze~", "it ")

## Zit het letsel midden in de onderarm of het onderbeen, dan heet de zere plek ook zo (na fit).
## Herkenningspunten op het lichaam in gewone woorden.
const SPOTS: Dictionary = {"MCP wijsvinger": "knokkel wijsvinger", "MCP pink": "knokkel pink", "tuberculum van Lister": "bobbeltje boven op de pols", "basis duim (CMC1)": "onderkant van de duim", "olecranon": "punt van de elleboog", "snuifdoos (scaphoid)": "kuiltje bij de duim", "processus styloideus radii": "botpunt aan de duimkant", "processus styloideus ulnae": "botknobbel aan de pinkkant"}

static func place(t: String, p: LimbProfile) -> String:
	if p.extra_site == &"": return _place(t, p)
	var more: String = InjurySites.ALL[p.extra_site]["waar"]; var hit: String = ""
	for x: String in ["aan de buitenkant van mijn enkel", "net boven mijn pols", "bij mijn pols"]:
		if hit == "" and t.contains(x): hit = x; t = t.replace(x, x + "\u2063")
	return _place(t, p).replace("\u2063", "" if hit == "" else ", en ook " + more)

static func _place(t: String, p: LimbProfile) -> String:
	if p.site != &"":
		var z: Dictionary = InjurySites.ALL[p.site]; var w: String = z["waar"]; var k: String = z["plek"]
		for x: Array in ([["aan de buitenkant van mijn enkel", w], ["mijn enkel", "mijn voet" if InjurySites.foot(p.site) else "mijn knie"], ["de enkel", k], ["De enkel", "De voet" if InjurySites.foot(p.site) else "De knie"], ["enkelbreuk", "voetbreuk" if InjurySites.foot(p.site) else "kniebreuk"]] if p.leg else [["net boven mijn pols", w], ["bij mijn pols", w], ["vlak boven de pols", "bij " + k]] + ([["mijn pols", "mijn elleboog"], ["de pols", k], ["De pols", "De elleboog"]] if InjurySites.near_joint(p.site) else [["mijn pols", "mijn schouder"], ["de pols", "de schouder"], ["De pols", "De schouder"]] if p.site == &"schouder" else [["mijn pols", "mijn hand"], ["de pols", "de hand"], ["De pols", "De hand"]] if p.site in [&"pink", &"kootje"] else [])): t = t.replace(x[0], x[1])
		return t
	if not p.shaft: return t
	for x: Array in ([["aan de buitenkant van mijn enkel", "midden op mijn scheenbeen"], ["de enkel", "het onderbeen"], ["De enkel", "Het onderbeen"], ["mijn enkel", "mijn onderbeen"], ["enkelbreuk", "onderbeenbreuk"]] if p.leg else [["net boven mijn pols", "midden op mijn onderarm"], ["bij mijn pols", "midden op mijn onderarm"], ["bij de pols", "in mijn onderarm"], ["vlak boven de pols", "midden in de onderarm"], ["de pols", "de onderarm"], ["De pols", "De onderarm"], ["mijn pols", "mijn onderarm"]]): t = t.replace(x[0], x[1])
	return t

const AREA_HELP: Dictionary = {"schouder": "De schouder. De ronde kop van de bovenarm ligt tegen de kom van het schouderblad. Kijk of de rand van de bovenarm vlak onder de kop netjes doorloopt.", "voet": "De voet. Volg de vijf lange botjes een voor een, van de tenen naar de hiel. Let op het puntje van het buitenste botje.", "elleboog": "De elleboog. Volg de rand van elk bot: de punt van de elleboog, het ronde kopje van het spaakbeen en het bovenarmbot. Elke rand hoort zonder onderbreking door te lopen.", "knie": "De knie. Kijk naar de knieschijf (het losse ronde bot voorop) en naar de randen van het bovenbeen en het scheenbeen.", "pols": "De pols en de duim. Kijk naar het uiteinde van het spaakbeen, de kleine handwortelbotjes en het onderste bot van de duim.", "enkel": "De enkel. Kijk naar de knobbels aan beide kanten en of de ruimte rond het gewricht overal even breed is.", "schacht": "Het middenstuk. Volg elk bot van boven naar beneden: de rand hoort strak en recht door te lopen."}

## Uitleg bij de foto's: wat zie je, en waar let je op.
static func xray_help(view: String, leg: bool, child: bool = false, shaft: bool = false, site: StringName = &"") -> String:
	if SITE_HELP.has(site): return SITE_HELP[site]
	if shaft:
		return {"PA": "Volg elk bot van boven naar beneden, een voor een. ", "LAT": "Van opzij. Hier zie je of een bot naar voren of naar achteren knikt. ", "OBL": "Schuin. Handig als twee botten op de andere foto over elkaar liggen. "}[view] + ("Je ziet het dikke scheenbeen en het smalle kuitbeen. Een breuk loopt recht, schuin of als een kurkentrekker. Kijk of het tweede bot ook gebroken is, vaak een stukje hoger of lager." if leg else "Je ziet twee botten naast elkaar: spaakbeen (duimkant) en ellepijp (pinkkant). Kijk of er één of allebei gebroken zijn, en of ze nog in één lijn staan.")
	return _xray_help(view, leg) + (" Let op bij een kind: de dunne donkere streep dwars door het botuiteinde is de groeischijf. Die hoort er en is geen breuk." if child else "")

static func _xray_help(view: String, leg: bool) -> String:
	if view == "LAT":
		return "Van opzij. Volg de voorrand en achterrand van het bot. Lopen ze mooi door, of zit er een knik of trapje in? Hier zie je het best of het bot scheef staat." if not leg else "Van opzij. Het smalle bot (kuitbeen) ligt deels achter het dikke scheenbeen. Zoek een schuine donkere lijn vlak boven de enkel, en kijk of het bovenste voetbotje netjes onder het scheenbeen ligt."
	if view == "OBL": return "Schuin. Handig als je op de andere foto's twijfelt: een fijne scheur is soms alleen vanuit deze hoek te zien."
	return "Van boven op de hand. De pols heeft twee botten: het dikke aan de duimkant breekt het vaakst. Zoek een donkere lijn of een knik in de witte buitenrand, vlak voor de handwortel." if not leg else "Van voren. Aan de buitenkant zie je het smalle kuitbeen, aan de binnenkant het dikke scheenbeen. Zoek een donkere lijn in het smalle bot. De spleet rond het voetbotje moet overal even breed zijn."
