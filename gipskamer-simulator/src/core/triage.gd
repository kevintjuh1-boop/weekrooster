class_name Triage
extends RefCounted
## Wie gaat eerst? Leidt uit de werkelijke toestand af wat je vanuit de deuropening ziet en hoort, en hoe dringend het is.
## Spelregel, geen officieel triagesysteem: zie "volgorde_wachtkamer" in medical_references.json.

const NAMES: PackedStringArray = ["kan wachten", "gewoon aan de beurt", "liever niet te lang laten wachten", "moet nu"]

static func numb(s: PatientState) -> bool:
	return minf(s.sens_median, minf(s.sens_ulnar, s.sens_radial)) < 0.72

## 0 = kan wachten .. 3 = moet nu
static func urgency(s: PatientState) -> int:
	if s.perfusion < 0.75 or numb(s) or s.compartment > 0.4: return 3
	if s.fracture.is_fracture() and not s.fracture.reduced and s.fracture.dorsal > 12.0 or s.pain > 0.72: return 2
	return 1 if s.pain > 0.42 or s.edema > 0.45 else 0

## Wat valt op zonder de patient aan te raken. Verklapt geen diagnose.
static func signs(s: PatientState) -> PackedStringArray:
	var r: PackedStringArray = PackedStringArray(); var bare: bool = s.cast.state.is_empty()
	if s.perfusion < 0.75: r.append("vingers zien bleek en voelen koud, zegt de patiënt")
	if numb(s): r.append("zegt dat de vingers slapen")
	if bare and s.fracture.is_fracture() and s.fracture.dorsal > 12.0: r.append("de onderarm ziet er krom uit" if s.profile.shaft else "de pols ziet er krom uit")
	r.append("heeft veel pijn" if s.pain > 0.68 else "heeft pijn, maar houdt zich goed" if s.pain > 0.42 else "zit rustig, weinig pijn")
	if s.case_def.parent != "": r.append("%s zit erbij" % s.case_def.parent.to_lower())
	for i: int in r.size(): r[i] = Words.fit(r[i], s.profile.leg)
	return r

static func signs_text(s: PatientState) -> String:
	var t: String = ", ".join(signs(s)); return t[0].to_upper() + t.substr(1) + "."

## Wat de patient zelf zegt als je even langsloopt in de wachtkamer.
static func says(s: PatientState) -> String:
	var t: String = "“Het gaat wel hoor, ik wacht rustig.”"
	if s.perfusion < 0.75: t = "“Mijn vingers zijn zo koud, en ze worden wit. Is dat normaal?”"
	elif numb(s): t = "“Mijn vingers slapen steeds. Ik voel ze bijna niet.”"
	elif s.pain > 0.68: t = "“Duurt het nog lang? Het doet echt heel veel pijn.”"
	elif s.pain > 0.42: t = "“Het klopt en het doet zeer, maar ik houd het nog wel even vol.”"
	return Words.fit(t, s.profile.leg)

## Gevolgen van wachten, bij binnenkomst verrekend. wait in uren.
static func waited(s: PatientState, wait: float) -> void:
	if wait < 0.2: return
	var u: int = urgency(s); var w: float = minf(wait, 6.0)
	s.trust = SimUtil.sat(s.trust - 0.03 * w * (1.0 + 0.6 * u)); s.anxiety = SimUtil.sat(s.anxiety + 0.02 * w * (1.0 + u)); s.pain = SimUtil.sat(s.pain + 0.02 * w * u)
	if u == 3: s.edema = SimUtil.sat(s.edema + 0.03 * w)
	s.log_event("wachttijd", "Wachtte %d minuten in de wachtkamer%s." % [int(roundf(wait * 12.0)) * 5, "; dat was te lang voor deze klachten" if u == 3 and wait > 0.4 else ""], {"uur": wait, "urgentie": u})
