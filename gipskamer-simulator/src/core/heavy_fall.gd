class_name HeavyFall
extends RefCounted
## Zware val: een persoon met een tot vier gewonde armen en benen. Elk ledemaat is een eigen PatientState; Session koppelt ze.
## Aantal en verdeling zijn spelvariatie, geen incidentie.

const PEOPLE: Array[StringName] = [&"daan_visser", &"sanne_de_wit", &"amir_rahimi"]
const LIMBS: PackedStringArray = ["arm_L", "arm_R", "been_L", "been_R"]
const NAMES: Dictionary = {"arm_L": "Linkerarm", "arm_R": "Rechterarm", "been_L": "Linkerbeen", "been_R": "Rechterbeen"}
const COUNT: PackedFloat32Array = [0.15, 0.45, 0.25, 0.15]   ## kans op 1, 2, 3 of 4 gewonde ledematen
const TEMPLATES: Dictionary = {"arm": "res://data/fractures/radius_distaal_sanne_de_wit.tres", "been": "res://data/fractures/enkel_daan_visser.tres"}
const STORIES: Array[Array] = [
	["Van een ladder gevallen, ongeveer twee meter hoog. Pijn aan: {waar}.", "Ik stond op de ladder om de dakgoot schoon te maken. Hij gleed weg en ik kwam met een klap op de tegels terecht. Het doet zeer aan mijn {waar}."],
	["Van de trap gevallen, een hele verdieping. Pijn aan: {waar}.", "Ik miste boven de eerste tree en ben helemaal naar beneden gerold. Onderaan kon ik niet meer opstaan. Ik voel het aan mijn {waar}."],
	["Met de scooter onderuitgegaan op nat wegdek. Pijn aan: {waar}.", "In de bocht lag blad op de weg. De scooter gleed weg en ik schoof meters door. Mijn helm is heel, maar mijn {waar} niet, denk ik."],
	["Bij het klimmen uit de wand gevallen. Pijn aan: {waar}.", "Ik was bijna boven in de klimhal toen ik losliet. De mat ving maar een deel op. Ik heb pijn aan mijn {waar}."],
	["Aangereden op de fiets en over de motorkap gegaan. Pijn aan: {waar}.", "Die auto zag me niet. Ik vloog over de motorkap en kwam op straat terecht. Mijn {waar} doen echt zeer."]]

static func limbs(s: int) -> PackedStringArray:
	var g: RandomNumberGenerator = RandomNumberGenerator.new(); g.seed = hash([s, "zware val"]); g.randf(); var r: float = g.randf(); var n: int = 1
	for k: float in COUNT:
		if r < k or n == 4: break
		r -= k; n += 1
	var all: Array[String] = []     # steeds een verse lijst, anders hangt de uitkomst af van eerdere aanroepen
	for l: String in LIMBS: all.append(l)
	for i: int in range(3, 0, -1): var j: int = g.randi_range(0, i); var t: String = all[i]; all[i] = all[j]; all[j] = t
	return PackedStringArray(all.slice(0, n))

static func limb_seed(s: int, limb: String) -> int: return absi(hash([s, limb])) % 1000003

static func listing(ls: PackedStringArray) -> String:
	var n: PackedStringArray = PackedStringArray()
	for l: String in LIMBS:   # vaste volgorde: links voor rechts, armen voor benen
		if l in ls: n.append(String(NAMES[l]).to_lower())
	return n[0] if n.size() == 1 else ", ".join(n.slice(0, -1)) + " en " + n[-1]

## all bepaalt het verhaal; het eerste ledemaat is altijd echt gebroken, de rest kan ook gekneusd of verstuikt zijn.
static func make(id: StringName, s: int, limb: String, all: PackedStringArray) -> PatientCase:
	var c: PatientCase = CaseGenerator.generate(GameDatabase.patient_case(id), s, "oud"); var leg: bool = limb.begins_with("been"); var side: String = limb.right(1)
	c.model = StringName("%s_%s" % [c.model, limb]); c.fracture = (load(TEMPLATES[limb.get_slice("_", 0)]) as Resource).duplicate(true); c.fracture.side = side; c.fracture.age_group = "volwassen"
	var q: int = limb_seed(s, limb); var kind: String = ""
	if all[0] == limb:
		for i: int in 40:
			var t: Dictionary = InjuryLibrary.pick(q + i * 31, false, leg)
			if t["soort"] == "breuk": kind = t["id"]; break
	InjuryLibrary.apply(c, q, kind)
	var st: Array = STORIES[mini(int(InjuryLibrary.roll(s, "zware val") * STORIES.size()), STORIES.size() - 1)]; var w: String = listing(all)
	c.mechanism = String(st[0]).format({"waar": w}); c.story = String(st[1]).format({"waar": w})
	if all.size() == 1: c.story = c.story.replace("doen echt zeer", "doet echt zeer")
	return c

static func create(id: StringName, s: int, limb: String, all: PackedStringArray) -> PatientState:
	var p: PatientState = PatientState.create(make(id, s, limb, all), limb_seed(s, limb)); p.generated = true; p.limb_key = limb; p.group_seed = s; p.group_limbs = all; return p

static func base_model(m: StringName) -> StringName:
	for l: String in LIMBS:
		if String(m).ends_with("_" + l): return StringName(String(m).trim_suffix("_" + l))
	return m
