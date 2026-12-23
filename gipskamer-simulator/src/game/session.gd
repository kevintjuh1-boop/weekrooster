class_name Session
extends RefCounted
## Spelsessie: gedeelde ziekenhuisklok, patienten, afspraken en voorraad. Zuivere logica, los van de 3D-wereld.

enum Mode { CAREER, SANDBOX, TRAINING, EXAM }
const MODE_NAMES: PackedStringArray = ["Carrière", "Vrije sandbox", "Opleiding", "Examen"]
const VISITS: Dictionary = {"intake": "Eerste behandeling", "spoed": "Spoedcontrole", "gipscontrole": "Controle", "controlefoto": "Controle met foto", "gipswissel": "Gipswissel", "verwijderen": "Verband verwijderen", "functie": "Functieonderzoek en revalidatie"}
const CASES: Array[StringName] = [&"ria_van_dijk", &"henk_mulder", &"sanne_de_wit", &"daan_visser", &"els_vermeer", &"amir_rahimi", &"noor_bakker", &"sem_jansen"]

class Appointment extends RefCounted:
	var patient: int
	var at: float          ## absolute uren sinds start van de sessie
	var kind: String
	var note: String = ""
	var done: bool = false
	var limb: int = -1     ## bij een zware val: het ledemaat waar de klachten zitten

var mode: Mode = Mode.TRAINING
var now: float = 0.0                   ## uren sinds dag 1, 08:00
var patients: Array[PatientState] = []
var offsets: PackedFloat32Array = PackedFloat32Array()   ## now - patient.hours
var closed: PackedByteArray = PackedByteArray()
var group: PackedInt32Array = PackedInt32Array()         ## eerste ledemaat van dezelfde persoon (meestal de patient zelf)
var agenda: Array[Appointment] = []
var stock: Dictionary = {}
var current: int = -1
var visit: Appointment
var seed_value: int = 1
var debriefs: Array[Dictionary] = []

static func create(m: Mode, s: int = 1) -> Session:
	var x: Session = Session.new(); x.mode = m; x.seed_value = s
	for id: StringName in GameDatabase.materials():
		x.stock[String(id)] = GameDatabase.material(id).stock_start
	return x

func add_patient(case_id: StringName, case_seed: int, at: float, generated: bool = false, injury: String = "") -> int:
	var c: PatientCase = GameDatabase.patient_case(case_id)
	if generated:
		c = CaseGenerator.generate(c, case_seed, injury)
	var p: PatientState = PatientState.create(c, case_seed); p.generated = generated
	p.start_hour = fposmod(8.0 + at - p.hours + p.hours, 24.0)
	patients.append(p); offsets.append(at - p.hours); closed.append(0); group.append(patients.size() - 1)
	book(patients.size() - 1, at, "intake", c.mechanism)
	return patients.size() - 1

## Zware val: een persoon met een tot vier gewonde ledematen, elk een eigen PatientState.
func add_fall(case_id: StringName, case_seed: int, at: float, forced: PackedStringArray = PackedStringArray()) -> int:
	var all: PackedStringArray = forced if not forced.is_empty() else HeavyFall.limbs(case_seed); var first: int = patients.size()
	for l: String in all:
		var p: PatientState = HeavyFall.create(case_id, case_seed, l, all); p.start_hour = fposmod(8.0 + at, 24.0)
		patients.append(p); offsets.append(at - p.hours); closed.append(0); group.append(first)
	link(first); book(first, at, "intake", patients[first].case_def.mechanism); return first

func limbs(i: int) -> Array[int]:
	var r: Array[int] = []
	for j: int in patients.size():
		if group[j] == group[i]: r.append(j)
	return r

func same(a: int, b: int) -> bool: return a >= 0 and b >= 0 and group[a] == group[b]

## Een persoon heeft een geheugen: adviezen en karakter worden gedeeld.
func link(i: int) -> void:
	var l: Array[int] = limbs(i)
	for j: int in l: patients[j].instructions = patients[l[0]].instructions; patients[j].traits = patients[l[0]].traits
	settle_mood(i)

const SHARED: PackedStringArray = ["gesprek", "afspraak", "volgorde", "wachttijd", "overleg"]

## Stemming en gesprekken van het zojuist behandelde ledemaat overnemen op de andere.
func sync(from: int) -> void:
	var s: PatientState = patients[from]; var l: Array[int] = limbs(from)
	for j: int in l:
		if j == from: continue
		var o: PatientState = patients[j]; o.trust = s.trust; o.anxiety = s.anxiety; o.adherence = s.adherence
		if o.profile.leg and s.profile.leg: o.aid = s.aid; o.crutch_cm = s.crutch_cm
		for e: Dictionary in s.timeline:
			if e["kind"] in SHARED and e.get("data", {}).get("alleen", "") == "" and not o.timeline.has(e): o.timeline.append(e)
		o.timeline.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["h"]) < float(b["h"]))
	_burdens(l)

## Met een gewonde arm op krukken steunen, of met twee gewonde benen, belast wat juist rust nodig heeft (fictieve waarden).
func _burdens(l: Array[int]) -> void:
	var legs: int = 0; var crutch: bool = false; var chair: bool = false
	for j: int in l:
		if patients[j].profile.leg: legs += 1; crutch = crutch or patients[j].aid == &"krukken"; chair = chair or patients[j].aid == &"rolstoel"
	for j: int in l: patients[j].burden = 0.0 if l.size() < 2 or chair else (0.35 if legs > 1 else 0.0) if patients[j].profile.leg else 0.40 if crutch else 0.15 if legs > 0 else 0.0

func settle_mood(i: int) -> void:
	var l: Array[int] = limbs(i); var t: float = 1.0; var a: float = 0.0; var ad: float = 1.0
	for j: int in l: t = minf(t, patients[j].trust); a = maxf(a, patients[j].anxiety); ad = minf(ad, patients[j].adherence)
	for j: int in l: patients[j].trust = t; patients[j].anxiety = a; patients[j].adherence = ad

## Ander ledemaat van dezelfde persoon behandelen.
func switch_limb(i: int) -> bool:
	if i == current or not same(i, current): return false
	sync(current); current = i; return true

func worst_limb(i: int) -> int:
	var b: int = i
	for j: int in limbs(i):
		if Triage.urgency(patients[j]) > Triage.urgency(patients[b]): b = j
	return b

func urgency(i: int) -> int: return Triage.urgency(patients[worst_limb(i)])

func book(p: int, at: float, kind: String, note: String = "") -> Appointment:
	var a: Appointment = Appointment.new(); a.patient = p; a.at = at; a.kind = kind; a.note = note
	agenda.append(a); agenda.sort_custom(func(x: Appointment, y: Appointment) -> bool: return x.at < y.at)
	return a

func open_appointments() -> Array[Appointment]:
	return agenda.filter(func(a: Appointment) -> bool: return not a.done)

func next_appointment() -> Appointment:
	var o: Array[Appointment] = open_appointments()
	return o[0] if not o.is_empty() else null

## Zet de klok vooruit. Alle patienten leven verder; wie klachten krijgt, komt eerder terug als spoedcontrole.
func travel(to: float) -> Appointment:
	var goal: float = to
	var early: Appointment = null
	for i: int in patients.size():
		if closed[i] or same(i, current) or _waiting_intake(i):
			continue
		var s: PatientState = patients[i]; var trial: PatientState = PatientState.from_dict(s.to_dict())
		var r: TimeSimulation.Result = TimeSimulation.advance(trial, goal - offsets[i] - s.hours)
		if r.reason == TimeSimulation.Stop.CONTACT:
			var t: float = offsets[i] + trial.hours
			if t < goal:
				goal = t; early = Appointment.new(); early.patient = i; early.at = goal; early.kind = "spoed"
	for i: int in patients.size():
		if closed[i] or same(i, current) or _waiting_intake(i):
			continue
		TimeSimulation.advance(patients[i], goal - offsets[i] - patients[i].hours, false)
	for i: int in patients.size():
		if group[i] == i and limbs(i).size() > 1: settle_mood(i)
	now = maxf(now, goal)
	if early != null:
		patients[early.patient].log_event("contact", "De patiënt belt met klachten en komt met spoed terug.")
		var b: Appointment = book(group[early.patient], goal, "spoed", "Belt met klachten."); b.limb = early.patient; return b
	return null

func _waiting_intake(i: int) -> bool:
	return agenda.any(func(a: Appointment) -> bool: return same(a.patient, i) and a.kind == "intake" and not a.done)

## Wie zit er nu te wachten? extra = tijd die het lopende consult al duurt.
func waiting(extra: float = 0.0) -> Array[Appointment]:
	return agenda.filter(func(a: Appointment) -> bool: return not a.done and a != visit and a.at <= now + extra + 0.01)

## Drukke dag: zes mensen, een deel zit er al. Een van hen heeft een scheef bot; bij de helft van de dagen is dat echt spoed.
func fill_day() -> void:
	var ids: Array[StringName] = CASES.duplicate(); var g: RandomNumberGenerator = RandomNumberGenerator.new(); g.seed = hash([seed_value, "dag"])
	for i: int in range(ids.size() - 1, 0, -1):
		var j: int = g.randi_range(0, i); var t: StringName = ids[i]; ids[i] = ids[j]; ids[j] = t
	var at: Array[float] = [0.0, 0.0, 0.0, 0.5, 1.25, 2.0]; var hot: int = g.randi_range(0, 2); var urgent: bool = g.randf() < 0.5; var fall: int = -1
	for i: int in ids.size():   # hooguit een zware val per dag, nooit de voorbereide spoedpatient
		if i < at.size() and i != hot and ids[i] in HeavyFall.PEOPLE: fall = i
	if g.randf() > 0.4: fall = -1
	for i: int in at.size():
		var s: int = seed_value + i * 7; var k: String = ""
		if i == hot:
			k = "breuk_verplaatst" if GameDatabase.patient_case(ids[i]).fracture.age_group != "kind" else "kind_groeischijf"
			for tries: int in 80:
				if (PatientState.create(CaseGenerator.generate(GameDatabase.patient_case(ids[i]), s, k), s).kink() > 0.0) == urgent: break
				s += 101
		if i == fall and ids[i] in HeavyFall.PEOPLE: add_fall(ids[i], s, at[i])
		else: add_patient(ids[i], s, at[i], true, k)

func start_visit(a: Appointment) -> void:
	now = maxf(now, a.at); var line: Array[Appointment] = waiting(); visit = a; current = a.limb if a.limb >= 0 else a.patient; var u: int = urgency(current); var worst: int = u
	for o: Appointment in line: worst = maxi(worst, urgency(o.patient))
	var wait: float = now - a.at; for j: int in limbs(current): patients[j].hours = now - offsets[j]; Triage.waited(patients[j], wait)
	if line.size() > 1: patients[current].log_event("volgorde", "Uit %d wachtenden naar binnen geroepen (%s)." % [line.size(), Triage.NAMES[u]], {"goed": u == worst, "u": u, "hoogste": worst})
	for j: int in limbs(current): patients[j].log_event("bezoek", VISITS[a.kind] + ".")
	settle_mood(current)

## Consult afronden: tijd die het consult kostte wordt ook gesimuleerd.
func end_visit(duration: float) -> void:
	if visit == null:
		return
	visit.done = true; sync(current)
	for j: int in limbs(current):
		if j != current: var o: PatientState = patients[j]; var on: String = InjuryLibrary.treatment(o.cast.state); o.log_event("verband", "Patiënt vertrekt met: %s." % String(TreatmentPlan.PLANS[StringName(on)]["naam"]).to_lower(), {"keuze": on, "waterdicht": o.cast.state.waterproof, "loopgips": o.cast.state.sole}); TimeSimulation.advance(o, maxf(0.25, duration), false)
	var now_on: String = InjuryLibrary.treatment(patients[current].cast.state); patients[current].log_event("verband", "Patiënt vertrekt met: %s." % String(TreatmentPlan.PLANS[StringName(now_on)]["naam"]).to_lower(), {"keuze": now_on, "waterdicht": patients[current].cast.state.waterproof, "loopgips": patients[current].cast.state.sole})
	var s: PatientState = patients[current]; TimeSimulation.advance(s, maxf(0.25, duration), false); now = offsets[current] + s.hours
	# kloktijd op kwartieren houden
	visit = null; current = -1

## Vertrek zonder vervolgafspraak: laat de weken daarna echt verlopen. Geeft de afspraak terug als de patient toch terugkomt, anders null.
func leave_without_plan(i: int, until_day: float = 0.0) -> Appointment:
	if limbs(i).size() > 1: return _leave_group(i)
	var s: PatientState = patients[i]; until_day = until_day if until_day > 0.0 else 98.0 if s.profile.shaft_long and s.profile.leg else 70.0 if s.profile.shaft_long else 42.0; var end: float = maxf(s.hours + 24.0, until_day * 24.0); var hard: bool = s.summary.hard
	var wear: float = 14.0 * 24.0 if hard or s.summary.rigid_present else 7.0 * 24.0
	var stop: float = minf(end, s.hours + wear); var trial: PatientState = PatientState.from_dict(s.to_dict())
	var r: TimeSimulation.Result = TimeSimulation.advance(trial, stop - s.hours)
	if r.reason != TimeSimulation.Stop.CONTACT and not hard:
		trial.cast.remove_all(); trial.finish_cast(); r = TimeSimulation.advance(trial, end - trial.hours)
	if r.reason == TimeSimulation.Stop.CONTACT:
		return book(i, offsets[i] + trial.hours, "spoed", "Belt met klachten; er was geen controle gepland.")
	if hard:
		s.trust = SimUtil.sat(s.trust - 0.1); return book(i, offsets[i] + stop, "gipscontrole", "Meldt zich zelf: er was geen afspraak gemaakt om het gips eraf te halen.")
	TimeSimulation.advance(s, stop - s.hours, false)
	if not s.cast.state.is_empty(): s.cast.remove_all(); s.finish_cast(); s.log_event("thuis", "De patiënt heeft het verband zelf afgedaan.")
	TimeSimulation.advance(s, end - s.hours, false); s.log_event("thuis", "%d weken na het letsel: polsbeweging %d%%, pijn %d van 10." % [int(roundf(s.hours / 168.0)), int(s.wrist_mobility * 100.0), int(roundf(s.pain * 10.0))])
	return null

## Zelfde regels als hierboven, maar wat het eerst misgaat brengt de hele persoon terug.
func _leave_group(i: int) -> Appointment:
	var l: Array[int] = limbs(i); var days: float = 0.0; var hard: bool = false; var rigid: bool = false; var h0: float = patients[i].hours
	for j: int in l: var s: PatientState = patients[j]; days = maxf(days, 98.0 if s.profile.shaft_long and s.profile.leg else 70.0 if s.profile.shaft_long else 42.0); hard = hard or s.summary.hard; rigid = rigid or s.summary.rigid_present
	var end: float = maxf(h0 + 24.0, days * 24.0); var goal: float = minf(end, h0 + (14.0 if hard or rigid else 7.0) * 24.0); var who: int = -1
	for j: int in l:
		var t: PatientState = PatientState.from_dict(patients[j].to_dict())
		if TimeSimulation.advance(t, goal - h0).reason == TimeSimulation.Stop.CONTACT: goal = t.hours; who = j
	if who < 0 and not hard:
		var last: float = end
		for j: int in l:
			var t: PatientState = PatientState.from_dict(patients[j].to_dict()); TimeSimulation.advance(t, goal - h0, false); t.cast.remove_all(); t.finish_cast()
			if TimeSimulation.advance(t, last - t.hours).reason == TimeSimulation.Stop.CONTACT: last = t.hours; who = j
		for j: int in l:
			var s: PatientState = patients[j]; TimeSimulation.advance(s, goal - h0, false)
			if not s.cast.state.is_empty(): s.cast.remove_all(); s.finish_cast(); s.log_event("thuis", "De patiënt heeft het verband zelf afgedaan.")
			if who < 0: TimeSimulation.advance(s, last - s.hours, false); s.log_event("thuis", "%d weken na het letsel: polsbeweging %d%%, pijn %d van 10." % [int(roundf(s.hours / 168.0)), int(s.wrist_mobility * 100.0), int(roundf(s.pain * 10.0))])
		settle_mood(i)
		if who < 0: return null
		goal = last
	if who < 0: patients[i].trust = SimUtil.sat(patients[i].trust - 0.1); settle_mood(i); return book(group[i], offsets[i] + goal, "gipscontrole", "Meldt zich zelf: er was geen afspraak gemaakt om het gips eraf te halen.")
	var a: Appointment = book(group[i], offsets[i] + goal, "spoed", "Belt met klachten; er was geen controle gepland."); a.limb = who; return a

func close_patient(i: int) -> Dictionary:
	for j: int in limbs(i): closed[j] = 1
	for a: Appointment in agenda:
		if same(a.patient, i):
			a.done = true
	var d: Dictionary = Debrief.build(patients[i]); var l: Array[int] = limbs(i)
	if l.size() > 1:
		var parts: Array[Dictionary] = []; var sum: float = 0.0
		for j: int in l: var e: Dictionary = Debrief.build(patients[j]); e["deel"] = HeavyFall.NAMES[patients[j].limb_key]; sum += float(e["total"]); parts.append(e)
		d = parts[0]; d["delen"] = parts; d["samen"] = sum / parts.size()
	d["name"] = patients[i].case_def.patient_name; debriefs.append({"name": d["name"], "total": d.get("samen", d["total"])})
	return d

func use_stock(id: StringName, n: int = 1) -> bool:
	if int(stock.get(String(id), 0)) < n:
		return false
	stock[String(id)] = int(stock[String(id)]) - n; return true

static func clock_text(t: float) -> String:
	var c: float = fposmod(8.0 + t, 24.0); return "dag %d, %02d:%02d" % [int((8.0 + t) / 24.0) + 1, int(c), int(fmod(c, 1.0) * 60.0)]

func to_dict() -> Dictionary:
	return {"mode": mode, "now": now, "seed": seed_value, "stock": stock, "offsets": Array(offsets), "closed": Array(closed), "group": Array(group), "debriefs": debriefs, "patients": patients.map(func(p: PatientState) -> Dictionary: return p.to_dict()),
		"agenda": agenda.map(func(a: Appointment) -> Dictionary: return {"p": a.patient, "at": a.at, "k": a.kind, "n": a.note, "d": a.done, "l": a.limb})}

static func from_dict(d: Dictionary) -> Session:
	var x: Session = Session.new(); x.mode = int(d["mode"]) as Mode; x.now = d["now"]; x.seed_value = int(d["seed"]); x.stock = d["stock"]
	for id: StringName in GameDatabase.materials():   # materiaal dat bij het opslaan nog niet bestond
		if not x.stock.has(String(id)): x.stock[String(id)] = GameDatabase.material(id).stock_start
	for p: Dictionary in d["patients"]:
		x.patients.append(PatientState.from_dict(p))
	for o: Variant in d["offsets"]:
		x.offsets.append(float(o))
	for o: Variant in d["closed"]:
		x.closed.append(int(o))
	for i: int in x.patients.size(): x.group.append(int(d["group"][i]) if d.has("group") else i)
	for i: int in x.patients.size():
		if x.group[i] == i and x.limbs(i).size() > 1: x.link(i)
	x.debriefs.assign(d["debriefs"])
	for a: Dictionary in d["agenda"]:
		var b: Appointment = x.book(int(a["p"]), a["at"], a["k"], a["n"]); b.done = a["d"]; b.limb = int(a.get("l", -1))
	return x
