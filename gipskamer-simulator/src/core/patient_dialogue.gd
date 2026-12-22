class_name PatientDialogue
extends RefCounted
## Gespreksmodel: onderwerpen uit JSON, antwoorden hangen af van de echte toestand, begrip en vertrouwen.

var data: Dictionary
var state: PatientState
var asked: Dictionary = {}

func _init(s: PatientState) -> void:
	state = s
	data = JSON.parse_string(FileAccess.get_file_as_string(s.case_def.dialogue_file))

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

func ask(t: Dictionary) -> Dictionary:
	var id: String = t["id"]
	var again: bool = asked.has(id)
	asked[id] = true
	var reply: String = ""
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
			reply = t["confused"]
	if t.get("teach_back", false):
		for k: String in state.instructions:
			state.instructions[k] = SimUtil.sat(float(state.instructions[k]) + 0.25)
	state.log_event("gesprek", "%s → “%s”" % [t["say"], reply], {"id": id, "instructie": t.get("instruct", "")})
	return {"reply": Words.fit(reply, state.profile.leg), "mood": t.get("mood", "")}
