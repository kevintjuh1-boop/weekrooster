class_name Identity
extends RefCounted
## Naam, leeftijd, werk, thuissituatie en zorgen uit het startgetal, zodat je niet steeds dezelfde persoon krijgt.
## Alleen achtergrond: huid, botten en karakter blijven van de casus, dus de genezing verandert er niet door.

static var _data: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty(): _data = JSON.parse_string(FileAccess.get_file_as_string("res://data/identities.json"))
	return _data

static func _one(l: Array, s: int, k: String) -> Variant: return l[mini(int(InjuryLibrary.roll(s, "persoon/" + k) * l.size()), l.size() - 1)]

static func look(id: StringName) -> String: return data()["personen"].get(String(id), {}).get("kijk", String(id))

## Geboortedatum bij een leeftijd; vast ijkpunt, zodat hetzelfde startgetal altijd dezelfde datum geeft.
static func _born(age: int, s: int) -> String:
	var m: int = 1 + int(InjuryLibrary.roll(s, "persoon/maand") * 11.99); var d: int = 1 + int(InjuryLibrary.roll(s, "persoon/dag") * 27.99); return "%02d-%02d-%d" % [d, m, 2026 - age]

static func apply(c: PatientCase, s: int) -> void:
	var all: Dictionary = data(); var p: Dictionary = all["personen"].get(String(c.id), {})
	if p.is_empty(): return
	var a: Array = p["leeftijd"]; c.age = int(a[0]) + int(InjuryLibrary.roll(s, "persoon/leeftijd") * (float(a[1]) - float(a[0]) + 0.99)); c.birth_date = _born(c.age, s)
	c.patient_name = "%s %s" % [_one(all["namen"][p["voor"]], s, "voor"), _one(all["achternamen"][p["achter"]], s, "achter")]; var g: String = p["groep"]; c.lines = {}
	c.handedness = "links" if InjuryLibrary.roll(s, "persoon/hand") < 0.11 else "rechts"
	if g == "kind":
		var k: Array = _one(all["kind"], s, "hobby"); c.occupation = "Groep %d" % clampi(c.age - 3, 3, 8); c.lines = {"werk": "%s. %s" % [c.occupation, k[0]], "zorgen": k[1]}
		c.lines["samen_beslissen"] = ("Ik schrijf met deze hand." if (c.handedness == "links") == (c.fracture.side == "L") else "Ik schrijf met mijn andere hand, dus dat kan nog.") + " Mag het gips een mooie kleur?"; return
	var w: String = g
	if g == "ouder" and (c.age >= 67 or p["sekse"] == "m"): w = "pensioen_" + String(p["sekse"])
	var j: Array = _one(all["werk"][w], s, "werk"); c.occupation = j[0]; c.lines["werk"] = j[1]
	var h: Array = _one(all["thuis"][g], s, "thuis"); c.social = String(h[0]).replace("zijn of haar", "haar" if p["sekse"] == "v" else "zijn"); c.lines["thuis"] = h[1]; c.lines["hoe_gegaan"] = h[2]
	var z: Array = _one(all["zorgen"][g], s, "zorgen"); c.lines["zorgen"] = p.get("zorgen", z[0]); c.lines["samen_beslissen"] = z[1]
	var hist: PackedStringArray = PackedStringArray(); var med: PackedStringArray = PackedStringArray(); var say: PackedStringArray = PackedStringArray()
	var ex: Array = _one(all["extra"]["ouder" if g != "jong" else "jong"], s, "extra")
	for e: Variant in [p["vast"], ex]:
		if e == null or (e[0] == "" and p["vast"] != null): continue
		if e[0] != "": hist.append(e[0]); med.append(e[1])
		say.append(e[2])
	c.history = hist; c.medication = med; c.lines["medicatie"] = " ".join(say)
	c.allergies = "geen bekend"
	if InjuryLibrary.roll(s, "persoon/allergie") < 0.15: c.allergies = "Pleisters (roodheid)"; c.lines["medicatie"] += " En van pleisters krijg ik rode plekken, kan dat kwaad met gips?"

## Eigen antwoorden invullen in de gesprekken: alleen het gewone antwoord, klachten houden voorrang.
static func speak(topics: Array, c: PatientCase) -> void:
	for t: Dictionary in topics:
		if not c.lines.has(t["id"]): continue
		for r: Dictionary in t["replies"]:
			if (r.get("if", []) as Array).is_empty(): r["text"] = c.lines[t["id"]]

const HAIR: Dictionary = {
	"jong": [Color(0.62, 0.46, 0.27), Color(0.42, 0.28, 0.15), Color(0.25, 0.15, 0.08), Color(0.13, 0.08, 0.05), Color(0.46, 0.20, 0.09), Color(0.72, 0.58, 0.38)],
	"grijs": [Color(0.72, 0.71, 0.69), Color(0.52, 0.51, 0.50), Color(0.86, 0.85, 0.83), Color(0.40, 0.36, 0.32), Color(0.55, 0.43, 0.30), Color(0.33, 0.22, 0.14)],
	"donker": [Color(0.035, 0.028, 0.025), Color(0.06, 0.04, 0.03), Color(0.10, 0.06, 0.04), Color(0.16, 0.14, 0.13)]}

static func hair(c: PatientCase, s: int) -> Color:
	var p: Dictionary = data()["personen"].get(String(c.id), {}); var k: String = "donker" if p.get("achter", "") in ["carib", "oost"] else "grijs" if c.age >= 55 else "jong"
	return _one(HAIR[k], s, "haar")
