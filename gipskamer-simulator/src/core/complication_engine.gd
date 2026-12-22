class_name ComplicationEngine
extends RefCounted
## Zet toestanden om in benoemde complicaties, ALTIJD met een herleidbare oorzaak. Geen dobbelstenen.

const LABELS: Dictionary = {
	"drukplek": "Drukplek onder het gips", "huidirritatie": "Huidirritatie", "blaar": "Blaarvorming", "verweking": "Huidverweking", "zenuw_medianus": "Compressie n. medianus",
	"zenuw_ulnaris": "Compressie n. ulnaris", "zenuw_radialis": "Compressie huidtak n. radialis", "circulatie": "Circulatiestoornis", "compartiment": "Dreigend compartimentsyndroom",
	"dislocatie": "Secundaire dislocatie", "los": "Loszittend gips", "vingerstijfheid": "Vingerstijfheid", "schouderstijfheid": "Schouderstijfheid", "nek": "Nekklachten door draagband", "atrofie": "Spieratrofie", "pijn": "Toenemende pijn"}

static func evaluate(s: PatientState) -> Array[String]:
	var fresh: Array[String] = []
	var sm: PressureSimulation.Summary = s.summary
	var hot: int = 0
	for z: int in LimbProfile.ZONE_COUNT:
		if s.skin_dose[z] > s.skin_dose[hot]:
			hot = z
	var why_p: String = _pressure_cause(s, hot)
	_mark(s, fresh, "huidirritatie", s.skin_stage[hot] >= 2, s.skin_dose[hot], why_p)
	_mark(s, fresh, "blaar", s.skin_stage[hot] == 3, s.skin_dose[hot], why_p)
	_mark(s, fresh, "drukplek", s.skin_stage[hot] >= 4, s.skin_dose[hot], why_p)
	_mark(s, fresh, "verweking", s.macerat > 0.4, s.macerat, "vocht onder het verband")
	var why_c: String = _constrict_cause(s, sm)
	_mark(s, fresh, "zenuw_medianus", s.sens_median < 0.72, 1.0 - s.sens_median, why_c)
	_mark(s, fresh, "zenuw_ulnaris", s.sens_ulnar < 0.72, 1.0 - s.sens_ulnar, why_c)
	_mark(s, fresh, "zenuw_radialis", s.sens_radial < 0.72, 1.0 - s.sens_radial, "druk aan de duimzijde van de pols; " + why_c)
	_mark(s, fresh, "circulatie", s.perfusion < 0.72, 1.0 - s.perfusion, why_c)
	_mark(s, fresh, "compartiment", s.compartment > 0.55, s.compartment, why_c)
	_mark(s, fresh, "los", sm.rigid_present and s.looseness > 0.55, s.looseness, "afgenomen zwelling" + (" en dikke polstering" if sm.pad_mean > 3.6 else "") + ("; weinig modellering" if sm.mold_index < 0.35 else ""))
	_mark(s, fresh, "dislocatie", s.fracture.is_fracture() and (s.fracture.reduced or s.fracture.definition.dorsal_angulation < 8.0) and s.fracture.dorsal > s.fracture.definition.dorsal_angulation * (1.0 - s.case_def.reduction_quality) + 7.0, s.fracture.malalignment(),
		"onvoldoende steun (%s%s)" % ["loszittend gips" if s.looseness > 0.45 else "beperkte modellering" if sm.mold_index < 0.4 else "instabiele fractuur", ", veel belasting" if s.instruct("niet_belasten") < 0.3 else ""])
	_mark(s, fresh, "vingerstijfheid", s.finger_mobility < 0.62, 1.0 - s.finger_mobility, "te weinig vingeroefeningen%s" % [" en gipsrand voorbij de knokkels" if sm.distal_limit > 0.002 else ""])
	_mark(s, fresh, "schouderstijfheid", s.shoulder_mobility < 0.78, 1.0 - s.shoulder_mobility, "langdurig dragen van het hulpmiddel zonder schouderoefeningen")
	_mark(s, fresh, "nek", s.neck_strain > 0.5, s.neck_strain, "druk van de draagband in de nek")
	_mark(s, fresh, "atrofie", s.atrophy > 0.4, s.atrophy, "duur van de immobilisatie")
	for k: String in fresh:
		s.log_event("complicatie", LABELS[k], {"id": k, "oorzaak": s.complications[k]["oorzaak"]})
	return fresh

static func _mark(s: PatientState, fresh: Array[String], id: String, on: bool, sev: float, cause: String) -> void:
	if on:
		if not s.complications.has(id):
			s.complications[id] = {"start": s.hours, "ernst": sev, "max": sev, "actief": true, "oorzaak": cause}
			fresh.append(id)
		var c: Dictionary = s.complications[id]
		c["ernst"] = sev; c["max"] = maxf(c["max"], sev); c["actief"] = true
	elif s.complications.has(id) and s.complications[id]["actief"]:
		var c2: Dictionary = s.complications[id]
		c2["ernst"] = sev
		if sev < float(c2["max"]) * 0.8:
			c2["actief"] = false; c2["einde"] = s.hours

static func _pressure_cause(s: PatientState, z: int) -> String:
	var sm: PressureSimulation.Summary = s.summary
	if not sm.present:
		return "eerdere druk"
	var parts: PackedStringArray = PackedStringArray()
	if sm.pad_mm[z] < 1.4:
		parts.append("dunne polstering (%s)" % LimbProfile.zone_name(z))
	if sm.dents > 0.35:
		parts.append("vingerafdrukken in het gips")
	if sm.tension_mean > 0.5:
		parts.append("strak gewikkeld")
	if s.edema > s.cast.state.edema_at_application + 0.12:
		parts.append("toegenomen zwelling")
	return ", ".join(parts) if not parts.is_empty() else "langdurige druk op %s" % LimbProfile.zone_name(z)

static func _constrict_cause(s: PatientState, sm: PressureSimulation.Summary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if s.edema > s.cast.state.edema_at_application + 0.08:
		parts.append("toenemende zwelling")
	if sm.circular and not sm.split:
		parts.append("in een gesloten circulair gips")
	if sm.tension_mean > 0.5:
		parts.append("met hoge wikkelspanning")
	if sm.pad_mean < 1.6:
		parts.append("en weinig polstering")
	return " ".join(parts) if not parts.is_empty() else "verhoogde weefseldruk"
