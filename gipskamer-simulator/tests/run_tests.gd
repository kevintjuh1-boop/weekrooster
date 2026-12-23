extends SceneTree
## godot --headless -s tests/run_tests.gd -- <suite>   (suites: cast, sim, traject, opslag, data)

var fails: int = 0
var count: int = 0
var ria: PatientCase

func ok(c: bool, msg: String) -> void:
	count += 1
	if not c:
		fails += 1; printerr("  FOUT: ", msg)

func _init() -> void:
	ria = GameDatabase.patient_case(&"ria_van_dijk")
	var suites: PackedStringArray = OS.get_cmdline_user_args()
	for s: String in suites:
		var n: int = fails
		call("suite_" + s)
		print("[%s] %s" % [s, "geslaagd" if fails == n else "MISLUKT"])
	print("%d controles, %d fouten" % [count, fails])
	quit(1 if fails > 0 else 0)

func _new() -> PatientState:
	return PatientState.create(ria, 1001)

func suite_cast() -> void:
	var s: PatientState = _new(); var p: LimbProfile = s.profile; var c: CastLayerSystem = s.cast
	ok(p.nt * p.na == p.radius.size(), "profielgrootte")
	for i: int in [5, 40, 80]:
		for th: float in [0.3, 2.0, 5.0]:
			var q: Vector3 = p.to_limb(p.axis_point(p.row_t(i)) + p.dir(th) * 0.05)
			ok(absf(q.x - p.row_t(i)) < 1e-4 and absf(angle_difference(q.y, th)) < 1e-3 and absf(q.z - 0.05) < 1e-4, "limb-coordinaten omkeerbaar")
	var st: CastLayerSystem.Stroke = c.begin_stroke(&"watten", 10.0, 0.12, 0.0, 2.0)
	c.advance(st, TAU, 0.0, 0.3)
	var mid: int = p.cell(int(p.t_row(0.12)), 10)
	var one: float = st.layer.thickness[mid]
	ok(absf(one - GameDatabase.material(&"watten").ply_mm) < 0.02, "een omwenteling = een laag (%.2f)" % one)
	c.advance(st, TAU, 0.0, 0.3)
	ok(absf(st.layer.thickness[mid] - 2.0 * one) < 0.02, "overlap telt op")
	ok(st.layer.thickness[p.cell(int(p.t_row(0.12 + 0.07)), 10)] == 0.0, "breedte wordt gerespecteerd")
	for i: int in p.nt * p.na:
		if p.thumb_hole[i] and st.layer.thickness[i] > 0.0:
			ok(false, "duimgat vrij"); break
	# resultaat hangt af van handeling, niet van stapgrootte
	var a: PatientState = _new(); var b: PatientState = _new()
	var sa: CastLayerSystem.Stroke = a.cast.begin_stroke(&"watten", 7.5, 0.1, 0.0, 2.0); a.cast.advance(sa, TAU * 3.0, 0.05, 0.4)
	var sb: CastLayerSystem.Stroke = b.cast.begin_stroke(&"watten", 7.5, 0.1, 0.0, 2.0)
	for k: int in 300:
		b.cast.advance(sb, TAU * 3.0 / 300.0, 0.05 / 300.0, 0.4)
	var diff: float = 0.0; var tot: float = 0.0
	for i: int in sa.layer.thickness.size():
		diff += absf(sa.layer.thickness[i] - sb.layer.thickness[i]); tot += sa.layer.thickness[i]
	ok(diff / tot < 0.04, "onafhankelijk van framerate (afwijking %.3f)" % (diff / tot))
	Trajectories.apply_cast(a, "A")
	ok(a.summary.circular and a.summary.rigid_present, "circulair gips herkend")
	ok(a.summary.mold_index > 0.8, "driepuntsmodellering gemeten")
	ok(not a.cast.mold(p.t_fracture, 0.0, 1.0, false), "uitgehard gips niet te modelleren")
	ok(not a.cast.spread(5.0), "spreiden kan pas na zagen")
	a.cast.saw(p.t0, p.t_fracture, 2.0); ok(not a.cast.is_split(), "half gezaagd is niet gespleten")
	a.cast.saw(p.t_fracture, p.t1, 2.0); ok(a.cast.is_split(), "volledig gezaagd is gespleten")
	ok(a.cast.cut_lines() == 1, "een zaaglijn")
	a.cast.saw(p.t0, p.t1, 5.2); ok(a.cast.cut_lines() == 2, "twee zaaglijnen: schaal kan eraf")
	ok(a.cast.spread(6.0), "spreiden lukt")
	var d: PatientState = _new(); d.cast.pull_stockinette(&"tricot", 0.05, 0.25, 2.0)
	d.cast.place_splint(&"spalk", 0.0, 0.08, 0.07, 0.23, 2.0); Trajectories.wind(d.cast, &"zwachtel", 8.0, 0.08, 0.22, 0.5, 0.3, 2.0); d.finish_cast()
	ok(not d.summary.circular and d.summary.rigid_present, "spalk is niet-circulair")
	var before: float = d.summary.distal_limit; d.cast.trim(p.t_mcp - 0.05, true); ok(d.refresh_summary().distal_limit < before, "inkorten verkort de rand")

func suite_sim() -> void:
	var a: PatientState = Trajectories.start("A", ria, 7); var b: PatientState = Trajectories.start("A", ria, 7); var c: PatientState = Trajectories.start("A", ria, 8)
	TimeSimulation.advance(a, 48.0, false)
	for k: int in 48:
		TimeSimulation.advance(b, 1.0, false)
	TimeSimulation.advance(c, 48.0, false)
	ok(JSON.stringify(Trajectories.report(a)) == JSON.stringify(Trajectories.report(b)), "deterministisch, onafhankelijk van opdeling van de tijd")
	ok(JSON.stringify(Trajectories.report(a)) != JSON.stringify(Trajectories.report(c)), "andere seed geeft variatie")
	for k: String in PatientState.FLOATS:
		ok(is_finite(float(a.get(k))), "eindig: " + k)
	# causale richtingen
	var hi: PatientState = Trajectories.start("A", ria, 7); hi.instructions.erase("hooghouden"); hi.aid = &""
	var lo: PatientState = Trajectories.start("A", ria, 7)
	TimeSimulation.advance(hi, 40.0, false); TimeSimulation.advance(lo, 40.0, false)
	ok(hi.edema > lo.edema, "niet hooghouden geeft meer zwelling")
	var b1: PatientState = Trajectories.start("B", ria, 7); TimeSimulation.advance(b1, 26.0, false)
	var p0: float = b1.constriction
	b1.cast.saw(b1.profile.t0, b1.profile.t1, 2.0); b1.cast.spread(8.0); TimeSimulation.advance(b1, 12.0, false)
	ok(b1.constriction < p0 * 0.6, "splijten en spreiden verlaagt druk (%.2f -> %.2f)" % [p0, b1.constriction])
	var low: float = b1.sens_median; TimeSimulation.advance(b1, 48.0, false); ok(b1.sens_median > low, "zenuwfunctie herstelt na ontlasting")
	var f: FractureSystem = FractureSystem.from_definition(ria.fracture)
	ok(f.fragment_transform(a.profile).basis.get_rotation_quaternion().get_angle() > 0.3, "fragment gekanteld"); var t: Vector3 = f.fragment_transform(a.profile) * a.profile.landmarks_pos("processus styloideus radii") - a.profile.landmarks_pos("processus styloideus radii")
	ok(t.dot(a.profile.fracture_axes["dorsal"]) > 0.0, "distaal fragment staat naar dorsaal")

func suite_traject() -> void:
	var r: Dictionary = {}
	for k: String in Trajectories.LIST:
		var s: PatientState = Trajectories.start(k, ria, 1001)
		var first: TimeSimulation.Result = TimeSimulation.advance(s, 24.0 * 7.0)
		var at: float = s.hours
		TimeSimulation.advance(s, 24.0 * 35.0 - s.hours, false)
		r[k] = {"s": s, "contact": first.reason == TimeSimulation.Stop.CONTACT, "at": at}
		print("  ", k, " contact=", r[k]["contact"], " uur=", at, " ", Trajectories.report(s))
	ok(not r["A"]["contact"] and (r["A"]["s"] as PatientState).complications.is_empty(), "A: ongecompliceerd")
	ok(r["B"]["contact"] and r["B"]["at"] < 60.0, "B: vroege spoedcontrole")
	ok((r["B"]["s"] as PatientState).complications.has("zenuw_medianus"), "B: zenuwcompressie")
	ok((r["C"]["s"] as PatientState).complications.has("dislocatie") and (r["C"]["s"] as PatientState).complications.has("los"), "C: los gips en secundaire dislocatie")
	ok((r["D"]["s"] as PatientState).complications.has("schouderstijfheid") and (r["D"]["s"] as PatientState).complications.has("nek"), "D: schouderstijfheid en nekklachten")
	ok(not (r["D"]["s"] as PatientState).complications.has("dislocatie"), "D: stand blijft behouden")
	ok((r["A"]["s"] as PatientState).functional_recovery > (r["C"]["s"] as PatientState).functional_recovery + 0.1, "A herstelt beter dan C")
	for k: String in r:
		for c: Dictionary in (r[k]["s"] as PatientState).complications.values():
			ok(String(c["oorzaak"]).length() > 5, "elke complicatie heeft een oorzaak")

func suite_opslag() -> void:
	var a: PatientState = Trajectories.start("B", ria, 5); TimeSimulation.advance(a, 20.0, false)
	ok(SaveSystem.save("_test", {"p": a.to_dict()}) == OK, "opslaan")
	var b: PatientState = PatientState.from_dict(SaveSystem.restore("_test")["p"])
	ok(a.cast.state.layers.size() == b.cast.state.layers.size() and a.cast.state.layers[1].thickness == b.cast.state.layers[1].thickness, "gipslagen identiek")
	ok(a.timeline.size() == b.timeline.size(), "tijdlijn identiek")
	TimeSimulation.advance(a, 60.0, false); TimeSimulation.advance(b, 60.0, false)
	ok(JSON.stringify(Trajectories.report(a)) == JSON.stringify(Trajectories.report(b)), "zelfde verloop na laden\n%s\n%s" % [Trajectories.report(a), Trajectories.report(b)])
	var f: FileAccess = FileAccess.open(SaveSystem.path("_test"), FileAccess.WRITE); f.store_string("{\"version\":999}"); f.close()
	ok(SaveSystem.restore("_test").is_empty(), "onbekende versie wordt geweigerd"); DirAccess.remove_absolute(SaveSystem.path("_test"))

func suite_data() -> void:
	for m: MaterialDefinition in GameDatabase.materials().values():
		ok(m.widths_cm.size() > 0 and m.ply_mm > 0.0, "materiaal " + m.id)
	ok(GameDatabase.aids().size() >= 4, "hulpmiddelen")
	for k: String in GameDatabase.references():
		if not k.begins_with("_"):
			var d: Dictionary = GameDatabase.references()[k]
			ok(d["status"] in ["bron", "vereenvoudigd", "fictief"] and String(d["bron"]).length() > 3, "referentie " + k)
			ok(String(d.get("gewoon", "")).length() > 10 and d.has("bij"), "gewone uitleg bij " + k)
			ok(d["status"] != "bron" or String(d.get("url", "")).begins_with("https://"), "bron heeft url: " + k)
	var s: PatientState = _new(); var dlg: PatientDialogue = PatientDialogue.new(s)
	for ph: String in ["intake", "behandeling", "controle", "spoed"]:
		ok(dlg.topics(ph).size() >= 5, "gespreksonderwerpen " + ph)
	for t: Dictionary in dlg.data["topics"]:
		ok(String(dlg.ask(t)["reply"]).length() > 3, "antwoord op " + t["id"])
	for seed_value: int in 20:
		var a: PatientCase = CaseGenerator.generate(ria, seed_value); var b: PatientCase = CaseGenerator.generate(ria, seed_value)
		ok(a.fracture.dorsal_angulation == b.fracture.dorsal_angulation, "generator reproduceerbaar")
	ok(ria.fracture.dorsal_angulation == 22.0, "basiscasus blijft ongewijzigd")
	for z: int in LimbProfile.ZONE_COUNT:
		ok(ClinicalAssessment.inspect_skin(s, z).text.length() > 4, "inspectie zone")
	ok(ClinicalAssessment.palpate(s, 12, true, false).pain > ClinicalAssessment.palpate(s, 0, false, false).pain, "breuk is pijnlijker dan onderarm")
	ok(Debrief.build(Trajectories.start("A", ria, 1))["items"].size() > 6, "nabespreking")

## Afspraken, tijdsprong, gipswissel, verwijderen, opslaan en nabespreking.
func suite_sessie() -> void:
	var x: Session = Session.create(Session.Mode.CAREER, 7); x.add_patient(&"ria_van_dijk", 1001, 0.0); x.add_patient(&"sanne_de_wit", 1002, 1.25)
	ok(x.next_appointment().patient == 0, "eerste afspraak is Ria"); x.start_visit(x.next_appointment()); var s: PatientState = x.patients[0]
	s.fracture.reduce(0.9, s.hours); Trajectories.apply_cast(s, "A"); s.aid = &"mitella"; s.trust = 0.75; Trajectories.instruct(s, ["alarmsignalen", "hooghouden", "vingers_bewegen", "schouder_bewegen", "droog_houden", "niet_belasten", "pijnstilling", "hulpmiddel_kort"], 0.95)
	x.book(0, 24.0 * 14.0, "gipswissel"); x.book(0, 24.0 * 35.0, "verwijderen"); x.end_visit(0.75); ok(x.visit == null and x.now >= 0.75, "consult afgerond")
	var a: Session.Appointment = x.next_appointment(); ok(a.patient == 1 and a.kind == "intake", "Sanne volgt"); x.travel(a.at); x.start_visit(a); Trajectories.apply_cast(x.patients[1], "B"); x.patients[1].instructions.clear(); x.book(1, 24.0 * 10.0, "gipscontrole"); x.end_visit(0.5)
	var early: Session.Appointment = x.travel(24.0 * 10.0); ok(early != null and early.patient == 1 and early.kind == "spoed", "te strak gips leidt tot spoedafspraak")
	ok(absf(x.offsets[0] + s.hours - x.now) < 0.3, "alle patienten leven door tot hetzelfde moment")
	if early != null:
		x.start_visit(early); ok(x.patients[1].constriction > 0.2, "knelling is meetbaar bij spoed"); x.patients[1].cast.remove_all(); x.patients[1].refresh_summary(); x.end_visit(0.5)
	var y: Session = Session.from_dict(JSON.parse_string(JSON.stringify(x.to_dict()))); ok(y.open_appointments().size() == x.open_appointments().size() and y.patients[0].timeline.size() == s.timeline.size(), "opslaan bewaart agenda en tijdlijn")
	while x.next_appointment() != null and x.next_appointment().kind != "gipswissel":
		var n: Session.Appointment = x.next_appointment(); var e2: Session.Appointment = x.travel(n.at); x.start_visit(e2 if e2 != null else n); x.end_visit(0.25)
	var g: Session.Appointment = x.next_appointment(); ok(g != null and x.travel(g.at) == null, "goed gips haalt de gipswissel zonder spoed"); x.start_visit(g)
	ok(s.cast.has_kind(MaterialDefinition.Kind.RIGID), "oud gips zit er nog om"); var union_before: float = s.fracture.callus; s.cast.remove_all(); s.refresh_summary(); ok(not s.summary.rigid_present, "oud gips is eraf")
	Trajectories.apply_cast(s, "A"); ok(s.summary.rigid_present, "nieuw gips zit erom"); x.end_visit(0.75); g = x.next_appointment(); x.travel(g.at); x.start_visit(g); ok(s.fracture.callus > union_before, "bot geneest door na de gipswissel")
	x.end_visit(0.5); var d: Dictionary = x.close_patient(0); ok(float(d["total"]) > 0.0 and x.open_appointments().all(func(q: Session.Appointment) -> bool: return q.patient != 0), "nabespreking sluit het traject")

func _splint(s: PatientState) -> void:
	var p: LimbProfile = s.profile; Trajectories.wind(s.cast, &"watten", 7.5, 0.08, p.t_mcp - 0.05, 0.5, 0.2, s.hours); s.cast.place_splint(&"spalk", 0.0, 0.08, 0.08, p.t_mcp - 0.03, s.hours); Trajectories.wind(s.cast, &"zwachtel", 8.0, 0.09, p.t_mcp - 0.05, 0.4, 0.2, s.hours); s.cast.cure_step(60.0); s.finish_cast()

func _heal(injury: String, plan: String, days: float, total: float = 42.0) -> PatientState:
	var s: PatientState = PatientState.create(CaseGenerator.generate(ria, 77, injury), 77); s.generated = true; var p: LimbProfile = s.profile
	if injury == "breuk_verplaatst": s.fracture.reduce(0.88, s.hours)
	match plan:
		"kunststof": Trajectories.apply_cast(s, "A")
		"spalk": _splint(s)
		"zwachtel": Trajectories.wind(s.cast, &"watten", 7.5, 0.08, p.t_mcp - 0.04, 0.5, 0.2, s.hours); Trajectories.wind(s.cast, &"zwachtel", 8.0, 0.09, p.t_mcp - 0.05, 0.5, 0.25, s.hours); s.finish_cast()
	s.log_event("verband", "", {"keuze": InjuryLibrary.treatment(s.cast.state)}); Trajectories.instruct(s, ["vingers_bewegen", "hooghouden", "niet_belasten"], 0.9)
	TimeSimulation.advance(s, days * 24.0, false); s.cast.remove_all(); s.finish_cast(); TimeSimulation.advance(s, (total - days) * 24.0, false); return s

## Willekeurige letsels: spreiding, reproduceerbaarheid en gevolgen van te veel of te weinig behandelen.
func suite_letsel() -> void:
	var n: Dictionary = {}; var stories: Dictionary = {}
	for i: int in 1200:
		var c: PatientCase = CaseGenerator.generate(ria, 5000 + i); n[c.fracture.injury] = int(n.get(c.fracture.injury, 0)) + 1; stories[c.mechanism] = true
		if i < 20: ok(CaseGenerator.generate(ria, 5000 + i).fracture.injury == c.fracture.injury and not c.mechanism.contains("{"), "letsel reproduceerbaar")
	print("    ", n); ok(n.size() == InjuryLibrary.TYPES.size() and stories.size() == InjuryLibrary.STORIES.size() + InjuryLibrary.STORIES_ELBOW.size() + InjuryLibrary.STORIES_ARM.size() + InjuryLibrary.STORIES_HAND.size() + InjuryLibrary.STORIES_SHOULDER.size(), "alle letsels en verhalen komen voor")
	for k: Variant in n: ok(int(n[k]) > 15, "letsel %s komt geregeld voor" % k)
	var r: Dictionary = {}
	for x: Array in [["kneuzing_licht", "zwachtel", 5.0], ["kneuzing_licht", "kunststof", 28.0], ["kneuzing_ernstig", "spalk", 7.0], ["kneuzing_ernstig", "kunststof", 7.0], ["kneuzing_ernstig", "kunststof", 35.0], ["breuk_stabiel", "kunststof", 28.0], ["breuk_verplaatst", "kunststof", 35.0], ["breuk_verplaatst", "zwachtel", 14.0]]:
		var s: PatientState = _heal(x[0], x[1], x[2]); var j: Dictionary = InjuryLibrary.judge(s); r["%s/%s/%d" % x] = s; print("    %-18s %-10s %2d dgn  herstel %.2f pols %.2f atrofie %.2f dorsaal %.1f oordeel %.2f" % [x[0], x[1], int(x[2]), s.functional_recovery, s.wrist_mobility, s.atrophy, s.fracture.dorsal, j["score"]])
	ok((r["kneuzing_licht/zwachtel/5"] as PatientState).wrist_mobility > (r["kneuzing_licht/kunststof/28"] as PatientState).wrist_mobility + 0.05, "onnodig gips maakt stijver")
	ok((r["kneuzing_ernstig/kunststof/7"] as PatientState).functional_recovery > (r["kneuzing_ernstig/kunststof/35"] as PatientState).functional_recovery, "kort gips beter dan lang gips bij forse kneuzing")
	ok((r["breuk_verplaatst/zwachtel/14"] as PatientState).fracture.dorsal > (r["breuk_verplaatst/kunststof/35"] as PatientState).fracture.dorsal + 3.0, "zwachtel houdt een breuk niet op zijn plek")
	var a: PatientState = PatientState.create(CaseGenerator.generate(ria, 77, "kneuzing_ernstig"), 77); var b: PatientState = PatientState.create(CaseGenerator.generate(ria, 77, "kneuzing_ernstig"), 77); _splint(b); TimeSimulation.advance(a, 48.0, false); TimeSimulation.advance(b, 48.0, false)
	print("    pijn na 2 dagen: zonder %.2f, met spalk %.2f" % [a.pain, b.pain]); ok(b.pain < a.pain - 0.03, "spalk verlicht pijn bij forse kneuzing")
	var g: PatientState = PatientState.create(CaseGenerator.generate(ria, 77, "kneuzing_ernstig"), 77); Trajectories.apply_cast(g, "A"); TimeSimulation.advance(g, 48.0, false); print("    druk na 2 dagen: gesloten gips %.2f, spalk %.2f" % [g.constriction, b.constriction]); ok(g.constriction > b.constriction + 0.1, "gesloten gips op verse zwelling knelt meer dan een spalk")
	var x: Session = Session.create(Session.Mode.TRAINING, 3); x.add_patient(&"ria_van_dijk", 9, 0.0, true); x.patients[0] = PatientState.create(CaseGenerator.generate(ria, 77, "kneuzing_licht"), 77); x.patients[0].generated = true; x.offsets[0] = -2.0; x.start_visit(x.next_appointment()); x.end_visit(0.5); var w: Session.Appointment = x.leave_without_plan(0)
	print("    thuis: ", "geen afspraak" if w == null else w.kind, " dag %.1f pols %.2f pijn %.2f vinger %.2f" % [x.patients[0].day(), x.patients[0].wrist_mobility, x.patients[0].pain, x.patients[0].finger_mobility])
	ok(w == null and x.patients[0].day() >= 41.9 and x.patients[0].wrist_mobility > 0.9, "lichte kneuzing zonder verband geneest thuis")
	x = Session.create(Session.Mode.TRAINING, 3); x.add_patient(&"ria_van_dijk", 9, 0.0, true); x.patients[0] = PatientState.create(CaseGenerator.generate(ria, 77, "kneuzing_licht"), 77); x.patients[0].generated = true; x.offsets[0] = -2.0; x.start_visit(x.next_appointment()); Trajectories.apply_cast(x.patients[0], "A"); x.end_visit(0.5); w = x.leave_without_plan(0); ok(w != null, "met gips om komt de patient terug"); print("    terug: ", w.kind, " op ", Session.clock_text(w.at))
	ok(a.fracture.dorsal == 0.0 and ClinicalAssessment.palpate(a, 12, true, false).pain > 0.2, "kneuzing: geen standsafwijking, wel drukpijn")
	var q: PatientState = PatientState.from_dict(JSON.parse_string(JSON.stringify(a.to_dict()))) if a.generated else a; a.generated = true; q = PatientState.from_dict(JSON.parse_string(JSON.stringify(a.to_dict()))); ok(q.case_def.fracture.injury == a.case_def.fracture.injury and not q.fracture.is_fracture(), "letsel blijft na laden gelijk")


## Beengips: gebogen hartlijn, trajecten, walker, krukken en gewone woorden.
func suite_been() -> void:
	for id: StringName in [&"daan_visser", &"els_vermeer", &"amir_rahimi"]:
		var c: PatientCase = GameDatabase.patient_case(id); var s: PatientState = PatientState.create(c, 11); var p: LimbProfile = s.profile; var worst: float = 0.0
		for i: int in range(4, p.nt - 4, 5):
			for j: int in range(0, p.na, 9):
				if p.bend_at(p.row_t(i)) > 0.0 and absf(angle_difference(TAU * j / p.na, 0.0)) < 0.6: continue
				var q: Vector3 = p.to_limb(p.row_base(i) + p.row_dir(i, TAU * j / p.na) * p.radius[i * p.na + j]); worst = maxf(worst, absf(q.x - p.row_t(i)))
		ok(p.leg and worst < 0.004, "%s: punt op het been is terug te vinden (fout %.1f mm)" % [id, worst * 1000.0])
		for i: int in p.nt - 1: if p.row_base(i).distance_to(p.row_base(i + 1)) > 0.012: ok(false, "sprong in de hartlijn bij rij %d" % i)
		Trajectories.apply_cast(s, "A"); ok(s.summary.circular and s.summary.rigid_mean > 2.0 and s.summary.distal_limit <= 0.002, "%s: gips rondom, tenen vrij (%.1f mm)" % [id, s.summary.rigid_mean])
		s.cast.saw(p.t0, p.t1, 1.2); ok(s.cast.is_split(), "gips over de hiel heen open te zagen")
	var el: PatientCase = GameDatabase.patient_case(&"els_vermeer"); var r: Dictionary = {}
	for k: String in Trajectories.LIST:
		var s: PatientState = Trajectories.start(k, el, 1001); var first: TimeSimulation.Result = TimeSimulation.advance(s, 168.0); var at: float = s.hours; TimeSimulation.advance(s, 24.0 * 35.0 - s.hours, false); r[k] = s
		print("  been ", k, " contact=", first.reason == TimeSimulation.Stop.CONTACT, " uur=", at, " ", Trajectories.report(s)); s.set_meta("vroeg", first.reason == TimeSimulation.Stop.CONTACT) if false else null
		if k == "A": ok(first.reason != TimeSimulation.Stop.CONTACT and s.complications.is_empty(), "been A: ongecompliceerd %s" % [s.complications.keys()])
		if k == "B": ok(first.reason == TimeSimulation.Stop.CONTACT, "been B: komt eerder terug")
	ok((r["C"] as PatientState).complications.has("dislocatie"), "been C: bot verschuift opnieuw"); ok((r["D"] as PatientState).complications.has("nek"), "been D: verkeerde krukken geven klachten"); ok((r["A"] as PatientState).functional_recovery > (r["C"] as PatientState).functional_recovery, "been A herstelt beter dan C")
	# met en zonder krukken
	var w: Array[float] = []
	for aid: StringName in [&"krukken", &""]:
		var s: PatientState = PatientState.create(CaseGenerator.generate(el, 41, "breuk_stabiel"), 41); s.cast.place_splint(&"walker", 0.0, 1.0, s.profile.t0 + 0.035, s.profile.t_mcp - 0.004, 2.0); s.cast.state.cure = 1.0; s.finish_cast(); s.aid = aid; TimeSimulation.advance(s, 24.0 * 7.0, false); w.append(s.pain)
		ok(InjuryLibrary.treatment(s.cast.state) == "walker", "walker herkend")
	ok(w[0] < w[1], "met krukken minder pijn dan zonder (%.2f < %.2f)" % [w[0], w[1]])
	for a: Array in [["Klik op de pols.", "Klik op de enkel."], ["De vingers zijn warm.", "De tenen zijn warm."], ["De arm hoog leggen", "Het been hoog leggen"], ["Polsbrace", "Enkelbrace"], ["Neem de warmte weg", "Neem de warmte weg"]]: ok(Words.fit(a[0], true) == a[1], "%s -> %s" % [a[0], Words.fit(a[0], true)])
	var arm: RegEx = RegEx.create_from_string("(?i)\\b(pols|vingers?|duim|elleboog|onderarm|handrug|handpalm)\\b")
	for s: PatientState in r.values():
		for e: Dictionary in s.timeline: if arm.search(e["text"]) != null: ok(false, "armwoord bij been: " + String(e["text"])); break

func _kid(id: StringName, injury: String, s: int = 77) -> PatientState:
	var p: PatientState = PatientState.create(CaseGenerator.generate(GameDatabase.patient_case(id), s, injury), s); p.generated = true; return p

## Kinderen: eigen letsels, sneller herstel, soepel bot en gesprekken met de ouder.
func suite_kind() -> void:
	var noor: PatientCase = GameDatabase.patient_case(&"noor_bakker"); var n: Dictionary = {}
	for i: int in 300:
		var c: PatientCase = CaseGenerator.generate(noor, 900 + i); n[String(c.fracture.injury)] = int(n.get(String(c.fracture.injury), 0)) + 1; ok(not c.story.contains("{") and InjuryLibrary.STORIES_CHILD.any(func(x: Array) -> bool: return String(x[1]).left(12) == c.story.left(12)), "kinderverhaal")
	print("    ", n); ok(n.size() == InjuryLibrary.TYPES_CHILD.size() and not n.has("breuk_verplaatst"), "alleen kinderletsels")
	for i: int in 200: ok(not String(CaseGenerator.generate(ria, 900 + i).fracture.injury).begins_with("kind_"), "volwassene krijgt geen kinderbreuk")
	for id: StringName in [&"noor_bakker", &"sem_jansen"]:
		var s: PatientState = _kid(id, "kind_deuk"); ok(s.profile.radius.size() == s.profile.nt * s.profile.na and s.case_def.parent != "", "kinderprofiel"); ok(s.fracture.shows_bone("radius_gaaf") and not s.fracture.shows_bone("radius_distaal"), "deukbreuk: bot blijft een geheel")
		ok(s.profile.t_mcp < PatientState.create(ria, 1).profile.t_mcp, "kinderarm is korter"); var d: PatientDialogue = PatientDialogue.new(s)
		for t: Dictionary in d.data["topics"]: ok(String(d.ask(t)["reply"]) != "", "antwoord op " + String(t["id"]))
	var z: PatientState = _kid(&"noor_bakker", "kind_deuk"); Trajectories.wind(z.cast, &"watten", 7.5, 0.06, z.profile.t_mcp - 0.03, 0.5, 0.2, z.hours); Trajectories.wind(z.cast, &"zwachtel", 8.0, 0.07, z.profile.t_mcp - 0.04, 0.5, 0.25, z.hours); z.finish_cast(); z.log_event("verband", "", {"keuze": InjuryLibrary.treatment(z.cast.state)}); TimeSimulation.advance(z, 21.0 * 24.0, false)
	print("    deukbreuk met zwachtel, 3 weken: scheef %.1f genezing %.2f pijn %.2f oordeel %.2f" % [z.fracture.dorsal, z.fracture.callus, z.pain, InjuryLibrary.judge(z)["score"]]); ok(z.fracture.dorsal < 3.0 and z.fracture.callus > 0.75 and InjuryLibrary.judge(z)["score"] > 0.9, "deukbreuk geneest goed met een zwachtel")
	var k: PatientState = _kid(&"sem_jansen", "kind_twijg"); var v: PatientState = PatientState.create(CaseGenerator.generate(ria, 77, "breuk_verplaatst"), 77)
	for s: PatientState in [k, v]: s.fracture.reduce(0.9, s.hours); Trajectories.apply_cast(s, "A"); s.log_event("verband", "", {"keuze": "kunststof"}); Trajectories.instruct(s, ["vingers_bewegen", "hooghouden", "niet_belasten"], 0.9); TimeSimulation.advance(s, 21.0 * 24.0, false)
	print("    na 3 weken gips: kind %.2f volwassene %.2f genezen; kind staat %.1f graden scheef, druk %.2f" % [k.fracture.callus, v.fracture.callus, k.fracture.dorsal, k.constriction]); ok(k.fracture.callus > v.fracture.callus + 0.1, "kind geneest sneller"); ok(k.fracture.dorsal < 9.0, "gezette twijgbreuk blijft staan in gips")
	var o: PatientState = PatientState.from_dict(JSON.parse_string(JSON.stringify(k.to_dict()))); ok(o.fracture.child() and o.case_def.fracture.injury == &"kind_twijg" and absf(o.fracture.callus - k.fracture.callus) < 1e-4, "kind opslaan en laden")

## Wachtkamer: volgorde kiezen, gevolgen van wachten en reproduceerbaarheid.
func suite_wacht() -> void:
	var hot: int = 0; var x: Session
	for i: int in 30:
		x = Session.create(Session.Mode.CAREER, 40 + i); x.fill_day(); var y: Session = Session.create(Session.Mode.CAREER, 40 + i); y.fill_day()
		var u: Array = x.waiting().map(func(a: Session.Appointment) -> int: return Triage.urgency(x.patients[a.patient])); ok(x.agenda.size() == 6 and x.waiting().size() == 3 and u.max() >= 2, "drie wachtenden, een met een scheef bot")
		if u.max() == 3: hot += 1
		var ids: Dictionary = {}
		for j: int in x.patients.size(): ids[x.patients[j].case_def.id] = true; ok(x.patients[j].case_def.id == y.patients[j].case_def.id and x.patients[j].pain == y.patients[j].pain, "dag reproduceerbaar")
		ok(ids.size() == 6, "zes verschillende mensen")
	print("    dagen met spoed: %d van 30" % hot); ok(hot > 5 and hot < 25, "soms spoed, soms niet")
	for i: int in 60:
		x = Session.create(Session.Mode.CAREER, 40 + i); x.fill_day()
		if x.waiting().any(func(a: Session.Appointment) -> bool: return Triage.urgency(x.patients[a.patient]) == 3): break
	var line: Array[Session.Appointment] = x.waiting(); line.sort_custom(func(a: Session.Appointment, b: Session.Appointment) -> bool: return Triage.urgency(x.patients[a.patient]) > Triage.urgency(x.patients[b.patient])); var first: PatientState = x.patients[line[0].patient]; var low: PatientState = x.patients[line[2].patient]
	print("    ", Triage.signs_text(first), " / ", Triage.signs_text(low)); ok(Triage.signs_text(first).contains("bleek") and not Triage.signs_text(first).contains("breuk"), "zichtbare tekenen zonder diagnose")
	var tr: float = first.trust; var bk: Session = Session.from_dict(JSON.parse_string(JSON.stringify(x.to_dict())))
	x.start_visit(line[2]); ok(low.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "volgorde" and not e["data"]["goed"]), "verkeerde volgorde genoteerd"); x.end_visit(1.0); x.start_visit(line[0]); ok(first.trust < tr - 0.05, "wachten kost vertrouwen"); ok(first.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "wachttijd"), "wachttijd genoteerd"); var bad: Dictionary = Debrief.build(first)
	first.fracture.reduce(0.95, first.hours); TimeSimulation.advance(first, 1.0, false); ok(first.perfusion > 0.9, "rechtzetten herstelt de doorbloeding")
	var a2: Session.Appointment = bk.waiting().filter(func(a: Session.Appointment) -> bool: return a.patient == line[0].patient)[0]; bk.start_visit(a2); var good: Dictionary = Debrief.build(bk.patients[a2.patient]); var sc: Callable = func(d: Dictionary) -> float: return (d["items"] as Array).filter(func(i: Dictionary) -> bool: return i["cat"] == "Volgorde")[0]["score"]
	ok(sc.call(bad) < 0.3 and sc.call(good) == 1.0, "nabespreking beoordeelt de volgorde (%.2f / %.2f)" % [sc.call(bad), sc.call(good)])

## Gipsvormen: over elleboog of knie, en met of zonder duim.
func suite_vorm() -> void:
	for id: StringName in [&"ria_van_dijk", &"henk_mulder", &"daan_visser"]:
		var s: PatientState = PatientState.create(GameDatabase.patient_case(id), 7); var rows: int = s.profile.nt; var old: Vector3 = s.profile.axis_point(s.profile.t_wrist)
		ok(s.set_long(true) and s.profile.long, "%s: lang gips kan" % id)
		var p: LimbProfile = s.profile; ok(p.nt > rows + 20 and p.nt * p.na == p.radius.size() and s.cast.state.cells == p.radius.size(), "profiel loopt door"); ok(old.distance_to(p.axis_point(p.t_wrist)) < 1e-4, "pols of enkel blijft op zijn plek")
		var worst: float = 0.0; var jump: float = 0.0
		for i: int in p.nt:
			for th: float in [0.3, 1.6, 3.2, 4.7]:
				var q: Vector3 = p.to_limb(p.axis_point(p.row_t(i)) + p.dir(th, p.row_t(i)) * 0.02); worst = maxf(worst, absf(q.x - p.row_t(i)) + absf(angle_difference(q.y, th)))
			if i > 0: jump = maxf(jump, p.row_base(i).distance_to(p.row_base(i - 1)))
		ok(worst < 0.02, "coordinaten omkeerbaar in de bocht (%.4f)" % worst); ok(jump < 0.012, "hartlijn zonder sprong (%.4f)" % jump)
		var bend: float = rad_to_deg(p.axis_at(p.t0).angle_to(p.axis_at(p.top_t + 0.01))); ok(absf(bend - (20.0 if p.leg else 90.0)) < 1.0, "stand van het gewricht %.0f graden" % bend)
		Trajectories.apply_cast(s, "A"); ok(s.refresh_summary().joint_fixed, "gewricht zit vast"); ok(not s.set_long(false), "vorm ligt vast zolang er gips om zit")
		if not p.leg: s.cast.state.take_thumb()
		var r: PatientState = PatientState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict()))); ok(r.profile.long and r.cast.state.cells == s.cast.state.cells and r.cast.state.thumb_fixed() == not p.leg, "opslaan bewaart de vorm")
		var k: PatientState = PatientState.create(GameDatabase.patient_case(id), 7); Trajectories.apply_cast(k, "A"); TimeSimulation.advance(s, 24.0 * 35.0, false); TimeSimulation.advance(k, 24.0 * 35.0, false)
		ok(s.joint_mobility < k.joint_mobility - 0.1, "lang gips maakt elleboog of knie stijf (%.2f / %.2f)" % [s.joint_mobility, k.joint_mobility]); ok(s.self_care < k.self_care, "lang gips kost zelfredzaamheid")
		if not p.leg: ok(s.thumb_mobility < 0.9 and k.thumb_mobility == 1.0, "duim wordt alleen stijf in duimgips")
		print("    ", id, " gewricht %.2f duim %.2f steun %.2f/%.2f" % [s.joint_mobility, s.thumb_mobility, s.support, k.support])

## Gesprekken: elk onderwerp en elke keuze geeft een geldig antwoord; waarden blijven binnen bereik.
func suite_persoon() -> void:
	for id: StringName in Session.CASES:
		var names: Dictionary = {}; var ages: Dictionary = {}; var jobs: Dictionary = {}
		for q: int in 60:
			var c: PatientCase = CaseGenerator.generate(GameDatabase.patient_case(id), q * 13 + 5); var d: PatientCase = CaseGenerator.generate(GameDatabase.patient_case(id), q * 13 + 5)
			names[c.patient_name] = true; ages[c.age] = true; jobs[c.occupation + str(c.lines.get("zorgen"))] = true
			ok(c.patient_name == d.patient_name and c.age == d.age and c.lines == d.lines and c.birth_date == d.birth_date, "zelfde startgetal, zelfde persoon"); ok(c.age == 2026 - int(c.birth_date.right(4)), "geboortejaar past bij leeftijd")
			if not String(c.id) in ["noor_bakker", "sem_jansen"]: ok(not (c.age >= 67 and not c.occupation.begins_with("Gepensioneerd")), "ouder dan 67 is met pensioen")
		print("    %s: %d namen, %d leeftijden, %d achtergronden" % [id, names.size(), ages.size(), jobs.size()]); ok(names.size() > 45 and ages.size() >= 3 and jobs.size() >= 8, "genoeg verschillende mensen")
		var p: PatientState = PatientState.create(CaseGenerator.generate(GameDatabase.patient_case(id), 91), 91); p.generated = true; var t: PatientDialogue = PatientDialogue.new(p); var hit: bool = false
		for x: Dictionary in t.data["topics"]:
			if x["id"] == "werk": hit = x["replies"][-1]["text"] == p.case_def.lines["werk"]
		ok(hit, "patiënt vertelt over zijn eigen werk"); ok(PatientState.from_dict(JSON.parse_string(JSON.stringify(p.to_dict()))).case_def.patient_name == p.case_def.patient_name, "naam blijft na laden")

func suite_gesprek() -> void:
	var n: int = 0; var gaps: RegEx = RegEx.create_from_string("[%{}]|\\b(null|TODO)\\b")
	for id: StringName in [&"ria_van_dijk", &"henk_mulder", &"sanne_de_wit", &"daan_visser", &"els_vermeer", &"amir_rahimi", &"noor_bakker", &"sem_jansen"]:
		for visit: String in ["intake", "controle"]:
			for pick: int in 3:
				var s: PatientState = PatientState.create(GameDatabase.patient_case(id), 3 + pick); var d: PatientDialogue = PatientDialogue.new(s); d.visit = visit
				var seen: Array[String] = []; var o: Dictionary = d.opening(); if not o.is_empty(): seen.append(o["reply"])
				var phases: Array = []; 
				for t: Dictionary in (d.data["topics"] as Array):
					for p: String in (t["phases"] as Array): if not p in phases: phases.append(p)
				for ph: String in phases:
					for t: Dictionary in d.topics(ph):
						var a: Dictionary = d.ask(t); seen.append(a["reply"]); ok(String(a["reply"]) != "", "%s: antwoord op %s" % [id, t["id"]])
						if not d.pending.is_empty():
							var op: Array = d.pending["opties"]; ok(op.size() >= 2, "%s: keuze bij %s" % [id, t["id"]]); var r: Dictionary = d.respond(mini(pick, op.size() - 1)); seen.append(r["reply"]); ok(d.pending.is_empty() and String(r["reply"]) != "", "keuze afgehandeld")
				for q: int in 12:
					var v: Dictionary = d.own_question(true)
					if v.is_empty(): break
					seen.append(v["reply"]); seen.append(d.respond(mini(pick, (d.pending["opties"] as Array).size() - 1))["reply"])
				for x: String in seen: ok(gaps.search(x) == null, "nette tekst: " + x)
				ok(s.trust >= 0.0 and s.trust <= 1.0 and s.anxiety >= 0.0 and s.anxiety <= 1.0, "vertrouwen en angst binnen bereik"); n += seen.size()
	print("    %d antwoorden bekeken" % n)
	var lie: PatientState = PatientState.create(ria, 5); lie.log_event("gesprek", "x", {"id": "antwoord_x", "later": "U zei dat het zo over zou zijn."}); var b: PatientDialogue = PatientDialogue.new(lie); b.visit = "controle"
	ok(b.opening().get("reply", "") != "" and b.opening().is_empty(), "patient komt een keer terug op een verkeerde uitspraak")

func _meshes(m: StringName) -> Dictionary:
	var r: Dictionary = {}; var n: Node = (load("res://assets/models/%s.glb" % m) as PackedScene).instantiate()
	for x: Node in n.find_children("*", "MeshInstance3D", true, false): r[String(x.name)] = (x as MeshInstance3D).mesh
	n.free(); return r

## Botten breken in het spel: gesloten stukken, veel variatie, en breuken midden in onderarm en scheenbeen.
## Breuken bij duim, handwortel, elleboog en knie: zaagvlak, verborgen breuk, steun, operatie en tweede breuk.
func suite_plek() -> void:
	var who: Dictionary = {"scafoid": &"sanne_de_wit", "duim_stabiel": &"henk_mulder", "duim_los": &"ria_van_dijk", "radiuskop": &"henk_mulder", "elleboog_stabiel": &"ria_van_dijk", "elleboog_los": &"sanne_de_wit", "kind_elleboog": &"noor_bakker", "knieschijf_stabiel": &"daan_visser", "knieschijf_los": &"els_vermeer", "pink_stabiel": &"henk_mulder", "pink_scheef": &"sanne_de_wit", "kootje": &"ria_van_dijk", "schouder": &"ria_van_dijk", "middenvoet": &"daan_visser", "jones": &"amir_rahimi"}
	for k: String in who:
		var c0: PatientCase = GameDatabase.patient_case(who[k]); var ms: Dictionary = _meshes(c0.model); var c: PatientCase = CaseGenerator.generate(c0, 41, k); var s: PatientState = PatientState.create(c, 41); s.generated = true; var n: String = InjurySites.bone(s.profile, c.fracture.site)
		var cut: Dictionary = BoneCutter.pieces(c.model, ms, s.profile, c.fracture); ok(cut.has(n) and cut[n].size() >= 2, "%s: %s is gebroken" % [k, n])
		if not cut.has(n): continue
		var all: float = BoneCutter.volume(ms[n]); var part: float = BoneCutter.volume((cut[n][-1] as BoneCutter.Piece).mesh) / all; print("    %-18s %s los deel %.2f, plek t %.3f" % [k, n, part, s.profile.t_fracture])
		ok(part > 0.03 and part < 0.9 if n in ["scaphoid", "patella", "metacarpaal1", "metacarpaal5", "falanx5_1"] or n.begins_with("metatars") else part > 0.004 and part < 0.35, "%s: los deel heeft een logische grootte (%.3f)" % [k, part])
		ok(c.fracture.display_name != "" and not c.story.contains("{") and not c.mechanism.contains("{"), "teksten kloppen"); ok(PatientState.from_dict(s.to_dict()).profile.site == s.profile.site, "plek overleeft opslaan")
		var a: Vector3 = s.fracture.bone_transform(s.profile) * s.profile.fracture_center - s.profile.fracture_center
		if k in ["elleboog_los", "knieschijf_los"]: ok(a.dot(s.profile.fracture_axes["axis"]) > 0.005, "%s: spier trekt het stuk weg" % k)
		if s.profile.need_joint:
			var goed: PatientState = PatientState.from_dict(s.to_dict()); goed.generated = true; goed.set_long(true); Trajectories.apply_cast(goed, "A"); TimeSimulation.advance(goed, 72.0, false); var kort: PatientState = PatientState.from_dict(s.to_dict()); kort.set_long(false); Trajectories.apply_cast(kort, "A"); TimeSimulation.advance(kort, 72.0, false)
			print("        steun lang %.2f kort %.2f" % [goed.support, kort.support]); ok(goed.support > 0.5 and kort.support < 0.1, "%s: alleen met het gewricht erin zit de breuk stil" % k)
		if k.ends_with("_los"): ok(Views.may_operate(s), k + ": arts wil opereren"); s.fracture.operate(s.hours); ok(s.fracture.dorsal < 2.0 and PatientState.from_dict(s.to_dict()).fracture.operated, "operatie zet recht en wordt bewaard")
	var hid: int = 0
	for i: int in 60:
		var s: PatientState = PatientState.create(CaseGenerator.generate(ria, 700 + i, "scafoid"), 700 + i); hid += 1 if s.occult() else 0; s.hours = 12.0 * 24.0; ok(not s.occult(), "na twaalf dagen zichtbaar")
	ok(hid > 30 and hid < 56, "breuk in de handwortel is eerst vaak onzichtbaar (%d van 60)" % hid)
	var z: PatientState = PatientState.create(CaseGenerator.generate(ria, 700, "scafoid"), 700); var y: PatientState = PatientState.create(CaseGenerator.generate(ria, 700, "verstuiking"), 700)
	ok(ClinicalAssessment.palpate(z, 12, true, true, "het kuiltje bij de duim").pain > ClinicalAssessment.palpate(y, 12, false, true).pain, "drukpijn in het kuiltje onderscheidt")
	var ex: Dictionary = {}
	for i: int in 900:
		var c: PatientCase = CaseGenerator.generate([ria, GameDatabase.patient_case(&"daan_visser"), GameDatabase.patient_case(&"noor_bakker")][i % 3], 9000 + i)
		if c.fracture.extra != &"":
			var both: String = "%s + %s" % [c.fracture.site if c.fracture.site != &"" else &"pols/enkel", c.fracture.extra]; ex[both] = int(ex.get(both, 0)) + 1; if not ex.has("seed " + both): ex["seed " + both] = 9000 + i
			var es: PatientState = PatientState.create(c, 9000 + i); ok(es.profile.tender.size() == (2 if es.profile.site != &"" else 1) and Words.place("Het zit bij mijn pols." if not es.profile.leg else "Het zit aan de buitenkant van mijn enkel.", es.profile).contains(", en ook "), "patient noemt beide plekken"); var cut: Dictionary = BoneCutter.pieces(c.model, _meshes(c.model), PatientState.create(c, 9000 + i).profile, c.fracture); ok(cut.has(InjurySites.bone(es.profile, c.fracture.extra)) or c.fracture.extra == &"radiuskop", "tweede breuk zit ook in het bot (%s %s)" % [c.model, both])
	print("    tweede breuken: ", ex); ok(ex.has("olecranon + duim") or ex.has("duim + olecranon"), "elleboog en duim samen komt voor"); ok(ex.size() >= 20, "veel verschillende combinaties")

## Eerste seed met alleen deze breuk, zonder tweede.
func _single(c: PatientCase, t: String) -> int:
	var n: int = 77
	while CaseGenerator.generate(c, n, t).fracture.extra != &"": n += 1
	return n

func suite_breuk() -> void:
	var shapes: Dictionary = {}
	for x: Array in [[&"ria_van_dijk", "breuk_verplaatst"], [&"ria_van_dijk", "schacht_verplaatst"], [&"ria_van_dijk", "schacht_stabiel"], [&"daan_visser", "breuk_verplaatst"], [&"els_vermeer", "breuk_stabiel"], [&"amir_rahimi", "schacht_verplaatst"], [&"els_vermeer", "schacht_stabiel"], [&"noor_bakker", "kind_schacht"], [&"sem_jansen", "kind_twijg"]]:
		var c0: PatientCase = GameDatabase.patient_case(x[0]); var ms: Dictionary = _meshes(c0.model)
		for i: int in 5:
			var c: PatientCase = CaseGenerator.generate(c0, 300 + i * 7, x[1]); var s: PatientState = PatientState.create(c, 300 + i * 7); shapes[c.fracture.pattern] = true; var cut: Dictionary = BoneCutter.pieces(c.model, ms, s.profile, c.fracture)
			ok(not cut.is_empty() and cut.values().any(func(q: Array) -> bool: return q.any(func(z: BoneCutter.Piece) -> bool: return z.moves)), "%s heeft een los stuk" % x[1])
			for k: String in cut:
				var sum: float = 0.0
				for q: BoneCutter.Piece in cut[k]:
					var f: PackedVector3Array = q.mesh.get_faces(); var a: Vector3 = Vector3.ZERO; sum += BoneCutter.volume(q.mesh)
					for j: int in range(0, f.size(), 3): a += (f[j + 1] - f[j]).cross(f[j + 2] - f[j])
					if a.length() > 2e-7: ok(false, "%s %s: breukvlak niet gesloten" % [x[1], k])
				ok(absf(sum / BoneCutter.volume(ms[k]) - 1.0) < 0.02, "%s %s: stukken samen zijn het hele bot (%.3f)" % [x[1], k, sum / BoneCutter.volume(ms[k])])
				ok(s.fracture.shows_bone(k), "gaaf bot is de bron van de stukken")
			var o: PatientState = PatientState.from_dict(JSON.parse_string(JSON.stringify(_gen(s).to_dict()))); ok(o.case_def.fracture.cut_seed == c.fracture.cut_seed and is_equal_approx(o.profile.t_fracture, s.profile.t_fracture) and o.case_def.fracture.shape == c.fracture.shape, "zelfde breuk na laden")
	print("    ", shapes.size(), " verschillende breukvormen: ", shapes.keys()); ok(shapes.size() >= 9, "veel variatie")
	# lang gips houdt een schachtbreuk stil, een kort gips niet; de ellepijp alleen redt het wel met kort
	for y: Array in [[ria, "schacht_verplaatst", 70.0], [GameDatabase.patient_case(&"daan_visser"), "schacht_verplaatst", 98.0], [GameDatabase.patient_case(&"noor_bakker"), "kind_schacht", 42.0]]:
		var res: Array[PatientState] = []
		for long: bool in [true, false]:
			var n0: int = _single(y[0], y[1]); var s: PatientState = _gen(PatientState.create(CaseGenerator.generate(y[0], n0, y[1]), n0)); s.fracture.reduce(0.9, s.hours); s.set_long(long); Trajectories.apply_cast(s, "A"); s.log_event("verband", "", {"keuze": "kunststof"}); Trajectories.instruct(s, ["vingers_bewegen", "hooghouden", "niet_belasten", "alarmsignalen"], 0.9)
			var half: float = y[2] * 0.45; TimeSimulation.advance(s, half * 24.0, false)
			if long: s.cast.remove_all(); s.finish_cast(); s.set_long(false); Trajectories.apply_cast(s, "A"); ok(s.fracture.callus > 0.25, "al wat nieuw bot bij de wissel (%.2f)" % s.fracture.callus)
			TimeSimulation.advance(s, (y[2] - half) * 24.0, false); res.append(s); var j: Dictionary = InjuryLibrary.judge(s); print("    %s %s %s: scheef %.1f genezing %.2f steun %.2f oordeel %.2f %s | %s" % [y[1], s.case_def.id, "lang-kort" if long else "kort", s.fracture.dorsal, s.fracture.callus, s.support, j["score"], s.complications.keys(), j["text"]])
		ok(res[0].fracture.dorsal < res[1].fracture.dorsal - 1.5, "lang gips houdt beter recht"); ok(InjuryLibrary.judge(res[0])["score"] > InjuryLibrary.judge(res[1])["score"] + 0.3, "oordeel volgt"); ok(res[0].fracture.callus > 0.8, "genezen aan het eind")
	var u0: int = _single(ria, "schacht_stabiel"); var u: PatientState = _gen(PatientState.create(CaseGenerator.generate(ria, u0, "schacht_stabiel"), u0)); Trajectories.apply_cast(u, "A"); u.log_event("verband", "", {"keuze": "kunststof"}); TimeSimulation.advance(u, 42.0 * 24.0, false); print("    ellepijp kort gips: scheef %.1f oordeel %.2f" % [u.fracture.dorsal, InjuryLibrary.judge(u)["score"]]); ok(u.fracture.dorsal < 9.0 and InjuryLibrary.judge(u)["score"] > 0.9, "ellepijp: kort gips volstaat")
	ok(u.fracture.fragment_transform(u.profile) == Transform3D.IDENTITY and u.fracture.bone_transform(u.profile) != Transform3D.IDENTITY, "hand blijft staan als alleen de ellepijp breekt")
	var w: PatientDialogue = PatientDialogue.new(u)
	for t: Dictionary in w.data["topics"]: ok(not String(w.ask(t)["reply"]).contains("bij mijn pols"), "plek klopt in het gesprek")

func _gen(s: PatientState) -> PatientState:
	s.generated = true; return s

## Zware val: meerdere ledematen bij een persoon.
func suite_val() -> void:
	for q: int in 40: var one: PackedStringArray = HeavyFall.limbs(q); HeavyFall.limbs(q + 7); ok(one == HeavyFall.limbs(q), "zelfde startgetal, zelfde gewonde ledematen")
	var n: PackedInt32Array = [0, 0, 0, 0, 0]; var combos: Dictionary = {}; var per: Dictionary = {}
	for i: int in 800:
		var l: PackedStringArray = HeavyFall.limbs(i); n[l.size()] += 1; var q: Array = Array(l); q.sort(); combos["+".join(PackedStringArray(q))] = true
		for x: String in l: per[x] = int(per.get(x, 0)) + 1
	print("    aantallen: ", n, " combinaties: ", combos.size(), " per ledemaat: ", per); ok(combos.size() == 15, "alle combinaties van armen en benen komen voor")
	for k: int in range(1, 5): ok(n[k] > 40, "%d ledematen komt voor" % k)
	var types: Dictionary = {}
	for i: int in 24:
		var id: StringName = HeavyFall.PEOPLE[i % 3]; var x: Session = Session.create(Session.Mode.TRAINING, i); x.add_fall(id, 500 + i, 0.0, HeavyFall.LIMBS); ok(x.patients.size() == 4 and x.agenda.size() == 1, "vier ledematen, een afspraak")
		ok(x.patients[0].fracture.is_fracture(), "het eerste ledemaat is echt gebroken")
		for p: PatientState in x.patients:
			types[p.case_def.fracture.injury] = true; ok(p.profile.side == p.limb_key.right(1) and p.profile.leg == p.limb_key.begins_with("been") and p.case_def.fracture.side == p.profile.side, "kant en ledemaat kloppen: " + p.limb_key); ok(p.case_def.patient_name == x.patients[0].case_def.patient_name and p.case_def.story == x.patients[0].case_def.story, "zelfde persoon en verhaal")
	print("    letsels: ", types.keys()); ok(types.size() > 8, "veel verschillende letsels")
	var x: Session = Session.create(Session.Mode.TRAINING, 5); x.add_fall(&"daan_visser", 91, 0.0, PackedStringArray(["been_R", "arm_L", "been_L"])); x.add_patient(&"ria_van_dijk", 9, 1.0, true)
	x.start_visit(x.next_appointment()); x.patients[0].instruct("x"); x.patients[0].instructions["hooghouden"] = 0.8; ok(x.patients[2].instruct("hooghouden") == 0.8, "advies geldt voor de hele persoon")
	x.patients[0].trust = 0.77; x.patients[0].aid = &"krukken"; x.patients[0].log_event("gesprek", "proef", {"id": "p"}); ok(x.switch_limb(1) and x.current == 1 and x.patients[1].trust == 0.77, "wisselen neemt vertrouwen mee"); ok(x.patients[1].timeline.any(func(e: Dictionary) -> bool: return e["text"] == "proef"), "gesprek gedeeld")
	ok(x.patients[1].burden > 0.3 and x.patients[2].burden > 0.3 and x.patients[2].aid == &"krukken", "krukken belasten arm en andere been"); x.patients[0].aid = &"rolstoel"; x.current = 0; x.sync(0); ok(x.patients[1].burden == 0.0, "rolstoel geeft rust"); ok(not x.switch_limb(3), "niet wisselen naar iemand anders")
	Trajectories.apply_cast(x.patients[0], "A"); x.end_visit(1.0); ok(x.patients[0].hours == x.patients[2].hours and x.current == -1, "tijd loopt gelijk")
	var y: Session = Session.from_dict(JSON.parse_string(JSON.stringify(x.to_dict()))); ok(y.limbs(1).size() == 3 and y.limbs(3).size() == 1 and y.patients[2].limb_key == "been_L" and is_equal_approx(y.patients[1].pain, x.patients[1].pain) and y.patients[1].case_def.fracture.injury == x.patients[1].case_def.fracture.injury, "opslaan en laden")
	y.patients[1].instructions["droog_houden"] = 0.5; ok(y.patients[0].instruct("droog_houden") == 0.5, "adviezen ook na laden gedeeld")
	x.patients[0].cast.remove_all(); x.patients[0].finish_cast(); var a: Session.Appointment = x.leave_without_plan(0); print("    zonder afspraak: ", "geen" if a == null else "%s dag %.1f ledemaat %d" % [a.kind, a.at / 24.0, a.limb]); ok(a == null or a.patient == 0, "hoort bij de persoon")
	if a != null: x.travel(a.at); x.start_visit(a); ok(x.same(x.current, 0) and absf(x.patients[1].hours - x.patients[2].hours) < 0.3, "komt terug met alle ledematen"); x.end_visit(0.5)
	var d: Dictionary = x.close_patient(0); ok((d["delen"] as Array).size() == 3 and float(d["samen"]) > 0.0 and x.closed[2] == 1 and x.closed[3] == 0, "nabespreking per ledemaat")
	var alone: Session = Session.create(Session.Mode.TRAINING, 5); alone.add_fall(&"sanne_de_wit", 12, 0.0, PackedStringArray(["been_L"])); alone.start_visit(alone.next_appointment()); alone.end_visit(0.5); ok(not alone.close_patient(0).has("delen"), "een ledemaat: gewone nabespreking")
	for m: String in ["daan", "sanne", "amir"]:
		for l: String in HeavyFall.LIMBS:
			var b: LimbProfile = LimbProfile.load_model(StringName("patient_%s_%s" % [m, l])); ok(b.side == l.right(1) and b.leg == l.begins_with("been") and b.nt > 60, "profiel %s %s" % [m, l])
