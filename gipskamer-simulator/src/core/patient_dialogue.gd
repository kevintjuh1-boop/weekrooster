class_name PatientDialogue
extends RefCounted
## Gespreksmodel: onderwerpen uit JSON, antwoorden hangen af van de echte toestand, begrip en vertrouwen.

var data: Dictionary
var state: PatientState
var asked: Dictionary = {}
var visit: String = "intake"
var pending: Dictionary = {}           ## waarop de speler nu kan reageren: {"opties", "vraag"}
var known: PackedStringArray = PackedStringArray()   ## wat je in dit gesprek te weten kwam
var _count: int = 0

const TALK_FILE: String = "res://data/dialogue/gesprek.json"
static var _talk: Dictionary = {}

static func talk() -> Dictionary:
	if _talk.is_empty(): _talk = JSON.parse_string(FileAccess.get_file_as_string(TALK_FILE))
	return _talk

func _init(s: PatientState) -> void:
	state = s
	data = JSON.parse_string(FileAccess.get_file_as_string(s.case_def.dialogue_file))
	if s.limb_key != "": _borrow(s.profile.leg)
	Identity.speak(data["topics"], s.case_def)

const OWN: PackedStringArray = ["wat_gebeurd", "medicatie", "thuis", "werk"]
const NEUTRAL: Dictionary = {"hoe_gegaan": {"belast": "Eerlijk? Ik heb meer gedaan dan mocht. Stilzitten lukt me gewoon niet."}, "zorgen": {"": "Of ik straks alles weer kan. En hoelang het gaat duren.", "angstig": "Dat het verkeerd aan elkaar groeit, en dat ik er altijd last van houd."}}

## Zware val: antwoorden over het lichaam passen bij het ledemaat, die over werk en thuis bij de persoon.
func _borrow(leg: bool) -> void:
	var own: Dictionary = data; data = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/%s.json" % ("daan_visser" if leg else "sanne_de_wit")))
	for t: Dictionary in data["topics"]:
		if t["id"] in OWN:
			for o: Dictionary in own["topics"]:
				if o["id"] == t["id"]: t["replies"] = o["replies"]
		for r: Dictionary in t["replies"]:
			var k: String = "" if (r.get("if", []) as Array).is_empty() else String(r["if"][0])
			if NEUTRAL.get(t["id"], {}).has(k): r["text"] = NEUTRAL[t["id"]][k]
			elif t["id"] == "hoe_gegaan" and k == "": r["text"] = "Het went. Ik krijg hulp bij koken en wassen, want alleen red ik het niet."

func topics(phase: String) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	for t: Dictionary in (data["topics"] as Array):
		if phase in (t["phases"] as Array) and _all(t.get("if", [])):
			r.append(t)
	return r

func _all(conds: Array) -> bool:
	for c: String in conds:
		if not check(c):
			return false
	return true

func check(c: String) -> bool:
	var neg: bool = c.begins_with("!")
	var k: String = c.trim_prefix("!")
	var v: bool = false
	var s: PatientState = state
	match k:
		"kind": v = s.fracture.child()
		"been": v = s.profile.leg
		"vervolg": v = visit != "intake"
		"vertrouwt": v = s.trust > 0.5
		"uitleg_zaag": v = float(s.instructions.get("uitleg_zaag", 0.0)) > 0.0
		"schacht": v = s.profile.shaft
		"breuk": v = s.fracture.is_fracture()
		"gips": v = s.summary.rigid_present
		"hulpmiddel": v = s.aid != &""
		"pijn_hoog": v = s.pain > 0.58
		"pijn_laag": v = s.pain < 0.28
		"tintelt": v = minf(s.sens_median, minf(s.sens_ulnar, s.sens_radial)) < 0.72
		"koud": v = s.perfusion < 0.72
		"brandplek": v = s.worst_skin() >= 2
		"los": v = s.looseness > 0.55 and s.summary.rigid_present
		"nek": v = s.neck_strain > 0.4
		"schouder": v = s.shoulder_mobility < 0.8
		"slecht_slapen": v = s.sleep < 0.45
		"nat": v = s.wetness > 0.2 or s.macerat > 0.3
		"angstig": v = s.anxiety > 0.55
		"stijf": v = s.finger_mobility < 0.62
		"belast": v = s.instruct("niet_belasten") * s.adherence < 0.3
		_: v = s.instruct(k) > 0.0
	return v != neg

const WATER_SAY: String = "U mag met dit gips douchen. Laat het daarna goed uitlekken en drogen, en zwem niet in zee of een meer."

func ask(t: Dictionary) -> Dictionary:
	var id: String = t["id"]
	var again: bool = asked.has(id)
	asked[id] = true
	if t.get("instruct", "") == "droog_houden" and state.cast.state.waterproof: t = t.duplicate(true); t["say"] = WATER_SAY; t["confused"] = "Waterdicht, dus ik hoef er verder niets mee."; t["replies"] = [{"text": "Dus douchen mag, daarna goed uit laten lekken en droog föhnen op koud. Fijn!"}]
	var reply: String = ""; pending = {}; _count += 1; var confused: bool = false
	for a: Dictionary in (t["replies"] as Array):
		if _all(a.get("if", [])):
			reply = a["text"]; break
	if id == "wat_gebeurd" and state.case_def.story != "": reply = state.case_def.story
	if not again:
		state.trust = SimUtil.sat(state.trust + float(t.get("trust", 0.0)))
		state.anxiety = SimUtil.sat(state.anxiety - float(t.get("calm", 0.0)))
	if t.has("instruct"):
		# Begrip hangt af van gezondheidsvaardigheden, pijn, angst en of er is teruggevraagd.
		var u: float = clampf(0.42 + 0.45 * float(state.traits["health_literacy"]) - 0.22 * state.pain - 0.2 * state.anxiety + (0.22 if again else 0.0), 0.2, 1.0)
		state.instructions[t["instruct"]] = maxf(state.instruct(t["instruct"]), u)
		if u < 0.6 and t.has("confused"):
			reply = t["confused"]; confused = true
	if t.get("teach_back", false):
		for k: String in state.instructions:
			state.instructions[k] = SimUtil.sat(float(state.instructions[k]) + 0.25)
	state.log_event("gesprek", "%s → “%s”" % [t["say"], reply], {"id": id, "instructie": t.get("instruct", "")})
	if again and not t.has("instruct") and not t.get("teach_back", false):   # de patient merkt dat je iets twee keer vraagt
		reply = ("Dat vroeg je net ook al. " if check("kind") else "Dat vroeg u net ook al. " if check("vertrouwt") else "Dat heb ik al verteld. ") + reply; state.trust = SimUtil.sat(state.trust - (0.0 if check("vertrouwt") else 0.02))
	elif state.trust < 0.22 and not check("kind") and reply.length() > 40 and t["group"] == "Vragen": reply = reply.get_slice(".", 0) + "."   # wie je niet vertrouwt, vertelt minder
	if confused: _offer("verward", t["instruct"])
	elif not again: _offer(id, t.get("instruct", ""))
	return {"reply": Words.place(Words.fit(reply, state.profile.leg), state.profile), "mood": t.get("mood", ""), "head": "nee" if confused else "ja" if t.has("instruct") else ""}

# ------------------------------------------------------------------ doorpraten
func _offer(topic: String, instruct: String) -> void:
	for x: Dictionary in talk()["vervolg"].get(topic, []):
		if _all(x.get("if", [])): pending = {"opties": (x["opties"] as Array).filter(func(o: Dictionary) -> bool: return _all(o.get("if", []))), "instruct": instruct, "id": topic}; return

## Antwoord van de speler op wat de patient zei of vroeg.
func respond(i: int) -> Dictionary:
	var o: Dictionary = pending["opties"][i]; var ins: String = pending.get("instruct", ""); var from: String = pending.get("id", ""); pending = {}
	state.trust = SimUtil.sat(state.trust + float(o.get("t", 0.0))); state.anxiety = SimUtil.sat(state.anxiety - float(o.get("c", 0.0)))
	var teach: String = o.get("leer", ""); if teach == "*": teach = ins
	if teach != "": state.instructions[teach] = maxf(state.instruct(teach), 0.85)
	var wrong: String = o.get("fout", "")
	if wrong != "": state.instructions[wrong] = minf(state.instruct(wrong), 0.12)
	if o.has("slaap"): state.sleep = SimUtil.sat(state.sleep + float(o["slaap"]))
	if o.has("weet"): known.append(o["weet"])
	var note: Dictionary = {"id": "antwoord_" + from}
	if o.has("later"): note["later"] = o["later"]
	if wrong != "": note["fout"] = wrong
	state.log_event("gesprek", "Jij: “%s” → “%s”" % [o["z"], o["a"]], note)
	return {"reply": Words.place(Words.fit(o["a"], state.profile.leg), state.profile), "mood": o.get("mood", ""), "head": "" if float(o.get("t", 0.0)) < 0.0 else "ja", "doe": o.get("doe", ""), "minutes": float(o.get("min", 0.4))}

func _logged(id: String) -> bool:
	return state.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "gesprek" and (e["data"] as Dictionary).get("id", "") == id)

## De patient begint zelf: komt terug op iets van een vorige keer, of stelt een vraag. Leeg = niets.
func opening() -> Dictionary:
	if visit == "intake": return {}
	for e: Dictionary in state.timeline:
		var d: Dictionary = e.get("data", {})
		if e["kind"] == "gesprek" and d.has("later") and not d.get("gezegd", false):
			d["gezegd"] = true; pending = {"id": "terugkomen", "opties": [
				{"z": "Dat had ik toen anders moeten zeggen. Sorry, ik kijk er nu goed naar.", "a": "Dank u. Dat waardeer ik.", "t": 0.12, "c": 0.06},
				{"z": "Vertel eens hoe het precies is gegaan.", "a": "Dat zal ik doen.", "t": 0.04},
				{"z": "Dat heb ik zo niet gezegd.", "a": "Ik weet toch wat ik heb gehoord.", "t": -0.15, "mood": "zorgen"}]}
			if check("kind"): pending["opties"][0]["a"] = "Oké. Dankjewel."; pending["opties"][2]["a"] = "Wel waar!"
			return {"reply": Words.place(Words.fit(d["later"], state.profile.leg), state.profile), "mood": "zorgen", "head": ""}
	return {}

## Na een paar onderwerpen vraagt de patient zelf iets.
func own_question(force: bool = false) -> Dictionary:
	if not pending.is_empty() or (not force and _count < 2): return {}
	for q: Dictionary in talk()["vraag"]:
		if asked.has("v_" + q["id"]) or _logged("antwoord_v_" + q["id"]) or not _all(q.get("if", [])): continue
		_count = 0; asked["v_" + q["id"]] = true; pending = {"id": "v_" + q["id"], "opties": q["opties"], "vraag": true}
		return {"reply": Words.place(Words.fit(q["tekst"], state.profile.leg), state.profile), "mood": "", "head": ""}
	return {}

## Opmerking tijdens het aanleggen, passend bij de stap.
func bench_remark(step: String) -> Dictionary:
	if not pending.is_empty(): return {}
	for q: Dictionary in talk()["bank"]:
		if q["stap"] != step or asked.has(q["id"]): continue
		asked[q["id"]] = true; pending = {"id": q["id"], "opties": q["opties"], "vraag": true}
		return {"reply": Words.place(Words.fit(q["tekst"], state.profile.leg), state.profile), "mood": "", "head": ""}
	return {}

func small_talk() -> Array:
	return (talk()["praat"].get(String(state.case_def.id), []) as Array).filter(func(x: Dictionary) -> bool: return not _logged("praatje"))

func chat(x: Dictionary) -> Dictionary:
	state.trust = SimUtil.sat(state.trust + 0.04); state.anxiety = SimUtil.sat(state.anxiety - 0.04); pending = {"id": "praatje", "opties": x["opties"]}
	return {"reply": x["a"], "mood": "glimlach", "head": ""}

const GESTURES: Dictionary = {"wijzen": "Laat aanwijzen waar het pijn doet", "schouder": "Raak even geruststellend de schouder aan", "ademen": "Samen rustig ademhalen", "water": "Een glas water geven"}

## Iets doen in plaats van zeggen. Werkt een keer per bezoek; effecten zijn fictief.
func gesture(id: String) -> Dictionary:
	var again: bool = asked.has("g_" + id); asked["g_" + id] = true; var kid: bool = check("kind"); var r: String; var calm: float = 0.0; var trust: float = 0.0
	match id:
		"wijzen": r = "Hier. Precies hier." if state.pain > 0.3 else "Ongeveer hier, maar het valt mee."
		"schouder":
			if state.trust < 0.25: r = "Liever niet, als u het niet erg vindt." if not kid else "Niet doen."; trust = -0.03
			else: r = "Dank u. Dat doet me goed." if not kid else "Je hebt warme handen."; calm = 0.08; trust = 0.03
		"ademen": r = "In... en uit. Ja, dat helpt." if state.anxiety > 0.3 else "Ik ben eigenlijk best rustig, hoor."; calm = 0.12 if state.anxiety > 0.3 else 0.0
		"water": r = "Lekker, dank u wel." if not kid else "Dankjewel! Heb je ook limonade?"; calm = 0.04; trust = 0.05
	if again and id != "wijzen": r = "Dat hoeft niet nog een keer, dank u." if not kid else "Hoeft niet meer."; calm = 0.0; trust = 0.0
	state.trust = SimUtil.sat(state.trust + trust); state.anxiety = SimUtil.sat(state.anxiety - calm)
	state.log_event("gesprek", "%s → “%s”" % [GESTURES[id], r], {"id": "gebaar_" + id}); pending = {}
	return {"reply": r, "mood": "glimlach" if calm > 0.0 else "", "head": ""}

## Wat je aan de houding ziet; nooit de kale getallen.
func look() -> String:
	var a: String = "gespannen" if state.anxiety > 0.6 else "wat onrustig" if state.anxiety > 0.35 else "ontspannen"; var b: String = "kijkt je open aan" if state.trust > 0.6 else "luistert naar je" if state.trust > 0.35 else "ontwijkt je blik"
	return "%s oogt %s en %s." % [state.case_def.patient_name.get_slice(" ", 0), a, b]
