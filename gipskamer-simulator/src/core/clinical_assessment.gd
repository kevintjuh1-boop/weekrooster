class_name ClinicalAssessment
extends RefCounted
## Vertaalt de verborgen toestand naar bevindingen. Elke bevinding heeft onzekerheid en komt in het dossier.

class Finding extends RefCounted:
	var action: String
	var place: String
	var text: String
	var abnormal: bool = false
	var pain: float = 0.0       ## uitgelokte pijn 0..1 (stuurt mimiek en stem)
	var value: float = 0.0

static func _f(s: PatientState, action: String, place: String, text: String, abnormal: bool, pain: float = 0.0, value: float = 0.0) -> Finding:
	var f: Finding = Finding.new()
	f.action = action; f.place = Words.fit(place, s.profile.leg); f.text = Words.fit(text, s.profile.leg); f.abnormal = abnormal; f.pain = pain; f.value = value
	s.log_event("onderzoek", "%s – %s: %s" % [action, place, text], {"actie": action, "afwijkend": abnormal})
	return f

static func covered(s: PatientState, z: int) -> bool:
	return s.summary.present and s.summary.coverage[z] > 0.35

static func _n(s: PatientState, k: String) -> float:
	return SimUtil.noise(s.seed_value, "%s/%.0f" % [k, s.hours * 4.0])

static func inspect_skin(s: PatientState, z: int) -> Finding:
	var place: String = s.profile.zone_name(z)
	if covered(s, z):
		var extra: String = " Er komt een muffe geur vandaan." if s.macerat > 0.35 else ""
		if s.skin_stage[z] >= 3:
			extra += " De patiënt wijst hier een brandende plek aan."
		return _f(s, "Inspectie", place, "Bedekt door verband; de huid is hier niet te beoordelen." + extra, s.macerat > 0.35 or s.skin_stage[z] >= 3)
	var parts: PackedStringArray = PackedStringArray()
	var seg: int = z / 4
	if seg >= (1 if s.profile.shaft else 2) and seg < 5:
		parts.append("forse zwelling" if s.edema > 0.62 else "matige zwelling" if s.edema > 0.33 else "geringe zwelling" if s.edema > 0.14 else "geen duidelijke zwelling")
		if s.hematoma > 0.22:
			parts.append("blauwe plek")
		if s.fracture.dorsal > 12.0 and s.profile.shaft and s.fracture.carries() and absi(seg - s.profile.break_seg()) <= 1:
			parts.append("midden in de onderarm zit een zichtbare knik")
		elif s.fracture.dorsal > 12.0 and seg == 3 and not s.profile.shaft:
			parts.append(("de voet staat zichtbaar scheef naar buiten" if s.profile.leg else "de pols staat zichtbaar scheef, naar de handpalm toe gezakt" if s.fracture.definition.forward else "de pols staat zichtbaar scheef, als een geknikte vork"))
	else:
		parts.append("geen zwelling")
	parts.append(["huid gaaf", "rode plek die wit wordt als je drukt", "geïrriteerde, rode huid", "blaar met helder vocht", "open drukplek"][s.skin_stage[z]])
	if s.macerat > 0.35:
		parts.append("witte, verweekte huid")
	return _f(s, "Inspectie", place, ", ".join(parts) + ".", s.edema > 0.4 or s.skin_stage[z] > 0 or s.fracture.dorsal > 12.0)

static func palpate(s: PatientState, z: int, near_fracture: bool, near_snuffbox: bool, where: String = "") -> Finding:
	var place: String = s.profile.zone_name(z) if where == "" else where
	if covered(s, z):
		var t: String = "Het gips voelt stevig." if s.cast.state.cure > 0.9 and s.wetness < 0.2 else "Het gips voelt zacht of vochtig."
		if s.looseness > 0.5:
			t += " Er past ruim een vinger tussen gips en huid; het gips schuift."
		elif s.constriction > 0.45:
			t += " Er is geen ruimte tussen gipsrand en huid."
		return _f(s, "Palpatie", place, t, s.looseness > 0.5 or s.constriction > 0.45, s.pain * 0.3)
	var p: float = s.pain * 0.25
	if near_fracture:
		p = SimUtil.sat((1.0 - s.fracture.callus) * _tender(s) + 0.1 + _n(s, "palp") * 0.09)
	elif s.profile.site != &"" and near_snuffbox: p = 0.12
	elif not s.fracture.is_fracture() and z / 4 >= 2:   # diffuse gevoeligheid rond de kneuzing
		p = SimUtil.sat((1.0 - s.fracture.callus) * _tender(s) * 0.8 + _n(s, "diffuus%d" % z) * 0.1)
	elif near_snuffbox:
		p = SimUtil.sat((1.0 - s.fracture.callus) * 0.32 + _n(s, "snuif") * 0.08)
	var txt: String = "Heel veel pijn als je hier drukt." if p > 0.65 else "Duidelijk pijn als je hier drukt." if p > 0.38 else "Lichte gevoeligheid." if p > 0.16 else "Geen pijn als je hier drukt."
	return _f(s, "Palpatie", place, txt, p > 0.38, p)

## Drukpijn op de breukplek; overlapt bewust tussen kneuzing en breuk, zodat onderzoek alleen niet beslist.
static func _tender(s: PatientState) -> float:
	return 0.85 if s.fracture.is_fracture() and s.fracture.definition.dorsal_angulation > 8.0 else 0.66 if s.fracture.is_fracture() else 0.18 + 0.55 * s.case_def.fracture.soft_tissue

static func capillary_refill(s: PatientState, finger: String) -> Finding:
	var sec: float = clampf(1.1 + (1.0 - s.perfusion) * 5.5 + _n(s, "crt" + finger) * 0.25, 0.7, 7.0)
	return _f(s, "Capillaire refill", finger, "Kleur keert terug na ongeveer %.0f seconde(n); %s" % [maxf(1.0, roundf(sec)), "duidelijk vertraagd." if s.perfusion < 0.72 else "vlot."], s.perfusion < 0.72, 0.0, sec)

static func temperature(s: PatientState, finger: String) -> Finding:
	var t: String = "koud en bleek/blauwig" if s.perfusion < 0.5 else "koeler dan de andere hand" if s.perfusion < 0.75 else "warm en roze"
	return _f(s, "Kleur en temperatuur", finger, "Vingers %s." % t, s.perfusion < 0.75)

static func sensibility(s: PatientState, area: String) -> Finding:
	var v: float = s.sens_median if area == "n. medianus" else s.sens_ulnar if area == "n. ulnaris" else s.sens_radial
	v += _n(s, "sens" + area) * 0.05
	var where: String = {"n. medianus": "top wijsvinger", "n. ulnaris": "top pink", "n. radialis": "handrug bij duim"}[area]
	var t: String = "voelt de aanraking niet" if v < 0.35 else "doof, tintelend gevoel" if v < 0.72 else "iets anders dan de andere hand" if v < 0.88 else "normaal gevoel"
	return _f(s, "Sensibiliteit", {"top wijsvinger": "voetzool", "top pink": "buitenrand van de voet", "handrug bij duim": "bovenkant van de voet"}[where] if s.profile.leg else where, t.capitalize() + ".", v < 0.72, 0.0, v)

static func motor_test(s: PatientState, move: String) -> Finding:
	var p: float = SimUtil.sat(s.pain * 0.5 + (1.0 - s.finger_mobility) * 0.3)
	var ok: float = minf(s.motor, s.finger_mobility + 0.15)
	var t: String = "lukt volledig" if ok > 0.8 else "lukt gedeeltelijk, traag" if ok > 0.5 else "lukt nauwelijks"
	return _f(s, "Motoriek", move, t.capitalize() + (", met pijn." if p > 0.4 else "."), ok <= 0.8, p, ok)

## Been gestrekt optillen of arm strekken: test of de strekspier nog aan het bot vastzit.
static func stretch_test(s: PatientState) -> Finding:
	var knee: bool = s.profile.leg; var torn: bool = String(s.case_def.fracture.injury) in ["elleboog_los", "knieschijf_los"] and not s.fracture.operated and s.fracture.callus < 0.6
	var f: Finding = _f(s, "Motoriek", "strekken", ("Het been gestrekt optillen " if knee else "De arm strekken tegen de zwaartekracht in ") + ("lukt niet: de spier trekt wel, maar er beweegt niets." if torn else "lukt, met pijn." if s.pain > 0.35 else "lukt goed."), torn, s.pain * 0.6, 0.0 if torn else 1.0)
	return f

static func passive_stretch(s: PatientState) -> Finding:
	var p: float = SimUtil.sat(s.compartment * 1.15 + s.pain * 0.25)
	return _f(s, "Passief strekken", "vingers", "Heel veel pijn in de onderarm als jij de vingers strekt, veel meer dan je zou verwachten. Dit is een alarmsignaal." if s.compartment > 0.45 else "Jij kunt de vingers rustig strekken%s." % [" met enige pijn" if p > 0.25 else ""], s.compartment > 0.45, p)

static func range_of_motion(s: PatientState) -> Finding:
	if s.summary.rigid_present:
		return _f(s, "Gewrichtsfunctie", "pols", "De pols zit vast in het verband en is nu niet te testen. Vingers buigen voor %d%%." % int(s.finger_mobility * 100.0) + (" Ook %s zit vast." % ("de knie" if s.profile.leg else "de elleboog") if s.summary.joint_fixed else "") + (" De duim kan niet bewegen." if s.cast.state.thumb_fixed() else ""), s.finger_mobility < 0.62, s.pain * 0.3)
	return _f(s, "Gewrichtsfunctie", "pols", ("Polsbeweging ongeveer %d%% van de andere kant, vingers %d%%." if s.profile.leg else "Polsbeweging ongeveer %d%% van de andere kant, vingers %d%%, schouder %d%%.") % ([int(roundf(s.wrist_mobility * 20.0)) * 5, int(roundf(s.finger_mobility * 20.0)) * 5, int(roundf(s.shoulder_mobility * 20.0)) * 5].slice(0, 2 if s.profile.leg else 3)) + (" %s buigt en strekt voor ongeveer %d%%." % ["De knie" if s.profile.leg else "De elleboog", int(roundf(s.joint_mobility * 20.0)) * 5] if s.joint_mobility < 0.95 else "") + (" De duim beweegt voor ongeveer %d%%." % (int(roundf(s.thumb_mobility * 20.0)) * 5) if s.thumb_mobility < 0.95 else ""), s.wrist_mobility < 0.7, SimUtil.sat((1.0 - s.fracture.callus) * 0.8), s.wrist_mobility)

static func ask_nrs(s: PatientState) -> int:
	var v: int = clampi(int(roundf(s.pain * 10.0 + _n(s, "nrs") * 0.6 + (s.anxiety - 0.4) * 1.2)), 0, 10)
	s.log_event("onderzoek", "Pijncijfer: %d" % v, {"actie": "Pijnscore", "afwijkend": v >= 7})
	return v
