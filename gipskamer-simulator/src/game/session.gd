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

var mode: Mode = Mode.TRAINING
var now: float = 0.0                   ## uren sinds dag 1, 08:00
var patients: Array[PatientState] = []
var offsets: PackedFloat32Array = PackedFloat32Array()   ## now - patient.hours
var closed: PackedByteArray = PackedByteArray()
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
	patients.append(p); offsets.append(at - p.hours); closed.append(0)
	book(patients.size() - 1, at, "intake", c.mechanism)
	return patients.size() - 1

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
		if closed[i] or i == current or _waiting_intake(i):
			continue
		var s: PatientState = patients[i]; var trial: PatientState = PatientState.from_dict(s.to_dict())
		var r: TimeSimulation.Result = TimeSimulation.advance(trial, goal - offsets[i] - s.hours)
		if r.reason == TimeSimulation.Stop.CONTACT:
			var t: float = offsets[i] + trial.hours
			if t < goal:
				goal = t; early = Appointment.new(); early.patient = i; early.at = goal; early.kind = "spoed"
	for i: int in patients.size():
		if closed[i] or i == current or _waiting_intake(i):
			continue
		TimeSimulation.advance(patients[i], goal - offsets[i] - patients[i].hours, false)
	now = maxf(now, goal)
	if early != null:
		patients[early.patient].log_event("contact", "De patiënt belt met klachten en komt met spoed terug.")
		return book(early.patient, goal, "spoed", "Belt met klachten.")
	return null

func _waiting_intake(i: int) -> bool:
	return agenda.any(func(a: Appointment) -> bool: return a.patient == i and a.kind == "intake" and not a.done)

## Wie zit er nu te wachten? extra = tijd die het lopende consult al duurt.
func waiting(extra: float = 0.0) -> Array[Appointment]:
	return agenda.filter(func(a: Appointment) -> bool: return not a.done and a != visit and a.at <= now + extra + 0.01)

## Drukke dag: zes mensen, een deel zit er al. Een van hen heeft een scheef bot; bij de helft van de dagen is dat echt spoed.
func fill_day() -> void:
	var ids: Array[StringName] = CASES.duplicate(); var g: RandomNumberGenerator = RandomNumberGenerator.new(); g.seed = hash([seed_value, "dag"])
	for i: int in range(ids.size() - 1, 0, -1):
		var j: int = g.randi_range(0, i); var t: StringName = ids[i]; ids[i] = ids[j]; ids[j] = t
	var at: Array[float] = [0.0, 0.0, 0.0, 0.5, 1.25, 2.0]; var hot: int = g.randi_range(0, 2); var urgent: bool = g.randf() < 0.5
	for i: int in at.size():
		var s: int = seed_value + i * 7; var k: String = ""
		if i == hot:
			k = "breuk_verplaatst" if GameDatabase.patient_case(ids[i]).fracture.age_group != "kind" else "kind_groeischijf"
			for tries: int in 80:
				if (PatientState.create(CaseGenerator.generate(GameDatabase.patient_case(ids[i]), s, k), s).kink() > 0.0) == urgent: break
				s += 101
		add_patient(ids[i], s, at[i], true, k)

func start_visit(a: Appointment) -> void:
	now = maxf(now, a.at); var line: Array[Appointment] = waiting(); visit = a; current = a.patient; var u: int = Triage.urgency(patients[current]); var worst: int = u
	for o: Appointment in line: worst = maxi(worst, Triage.urgency(patients[o.patient]))
	var wait: float = now - a.at; patients[current].hours = now - offsets[current]; Triage.waited(patients[current], wait)
	if line.size() > 1: patients[current].log_event("volgorde", "Uit %d wachtenden naar binnen geroepen (%s)." % [line.size(), Triage.NAMES[u]], {"goed": u == worst, "u": u, "hoogste": worst})
	patients[current].log_event("bezoek", VISITS[a.kind] + ".")

## Consult afronden: tijd die het consult kostte wordt ook gesimuleerd.
func end_visit(duration: float) -> void:
	if visit == null:
		return
	visit.done = true; var now_on: String = InjuryLibrary.treatment(patients[current].cast.state); patients[current].log_event("verband", "Patiënt vertrekt met: %s." % String(TreatmentPlan.PLANS[StringName(now_on)]["naam"]).to_lower(), {"keuze": now_on, "waterdicht": patients[current].cast.state.waterproof, "loopgips": patients[current].cast.state.sole})
	var s: PatientState = patients[current]; TimeSimulation.advance(s, maxf(0.25, duration), false); now = offsets[current] + s.hours
	# kloktijd op kwartieren houden
	visit = null; current = -1

## Vertrek zonder vervolgafspraak: laat de weken daarna echt verlopen. Geeft de afspraak terug als de patient toch terugkomt, anders null.
func leave_without_plan(i: int, until_day: float = 0.0) -> Appointment:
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

func close_patient(i: int) -> Dictionary:
	closed[i] = 1
	for a: Appointment in agenda:
		if a.patient == i:
			a.done = true
	var d: Dictionary = Debrief.build(patients[i]); d["name"] = patients[i].case_def.patient_name; debriefs.append({"name": d["name"], "total": d["total"]})
	return d

func use_stock(id: StringName, n: int = 1) -> bool:
	if int(stock.get(String(id), 0)) < n:
		return false
	stock[String(id)] = int(stock[String(id)]) - n; return true

static func clock_text(t: float) -> String:
	var c: float = fposmod(8.0 + t, 24.0); return "dag %d, %02d:%02d" % [int((8.0 + t) / 24.0) + 1, int(c), int(fmod(c, 1.0) * 60.0)]

func to_dict() -> Dictionary:
	return {"mode": mode, "now": now, "seed": seed_value, "stock": stock, "offsets": Array(offsets), "closed": Array(closed), "debriefs": debriefs, "patients": patients.map(func(p: PatientState) -> Dictionary: return p.to_dict()),
		"agenda": agenda.map(func(a: Appointment) -> Dictionary: return {"p": a.patient, "at": a.at, "k": a.kind, "n": a.note, "d": a.done})}

static func from_dict(d: Dictionary) -> Session:
	var x: Session = Session.new(); x.mode = int(d["mode"]) as Mode; x.now = d["now"]; x.seed_value = int(d["seed"]); x.stock = d["stock"]
	for p: Dictionary in d["patients"]:
		x.patients.append(PatientState.from_dict(p))
	for o: Variant in d["offsets"]:
		x.offsets.append(float(o))
	for o: Variant in d["closed"]:
		x.closed.append(int(o))
	x.debriefs.assign(d["debriefs"])
	for a: Dictionary in d["agenda"]:
		var b: Appointment = x.book(int(a["p"]), a["at"], a["k"], a["n"]); b.done = a["d"]
	return x
