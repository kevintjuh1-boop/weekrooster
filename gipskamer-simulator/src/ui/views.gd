class_name Views
extends RefCounted
## Dossier, gesprek, planning, overleg, voorraad, nabespreking en menu. Elke functie geeft een Control terug.

const INSTR: Dictionary = {"alarmsignalen": "wanneer bellen", "hooghouden": "hooghouden", "vingers_bewegen": "blijven bewegen", "schouder_bewegen": "schouder bewegen", "niet_belasten": "niet belasten", "hulpmiddel_kort": "hulpmiddel kort gebruiken"}
const STATUS_COL: Dictionary = {"bron": UiKit.ACC, "vereenvoudigd": UiKit.WARN, "fictief": UiKit.DIM}

static func dossier(g: Game, close: Callable) -> Control:
	var s: PatientState = g.state(); var c: PatientCase = s.case_def; var u: Dictionary = UiKit.screen("Patiëntendossier  ·  %s" % c.patient_name, close); var b: HBoxContainer = u["body"]
	var l: VBoxContainer = UiKit.vbox(8); l.custom_minimum_size.x = 520; b.add_child(l)
	l.add_child(UiKit.head("Patiënt", "user-round"))
	for r: Array in [["Geboren", "%s (%d jaar, %s)" % [c.birth_date, c.age, c.sex]], ["Werk", c.occupation], ["Thuis", c.social], ["Voorkeurshand", c.handedness], ["Eerdere ziektes", ", ".join(c.history) if not c.history.is_empty() else "geen"], ["Medicatie", ", ".join(c.medication) if not c.medication.is_empty() else "geen"], ["Allergie", c.allergies], ["Reden van komst", c.mechanism], ["Kant", "links" if s.profile.side == "L" else "rechts"]]:
		var h: HBoxContainer = UiKit.hbox(); var k: Label = UiKit.label(r[0], 18, UiKit.DIM); k.custom_minimum_size.x = 160; h.add_child(k); h.add_child(UiKit.label(r[1], 18, UiKit.TXT, true)); l.add_child(h)
	l.add_child(UiKit.head("Huidig", "bandage"))
	var cs: CastState = s.cast.state; var mats: PackedStringArray = PackedStringArray()
	for y: CastState.Layer in cs.layers: mats.append(GameDatabase.material(y.material).display_name.to_lower())
	l.add_child(UiKit.label("Verband: %s" % (", ".join(mats) if not mats.is_empty() else "geen"), 18, UiKit.TXT, true)); l.add_child(UiKit.label("Hulpmiddel: %s" % (GameDatabase.aid(s.aid).display_name if s.aid != &"" else "geen"), 18))
	var ins: PackedStringArray = PackedStringArray()
	for k: String in s.instructions:
		if k != "uitleg_zaag": ins.append(String(INSTR.get(k, k.replace("_", " "))))
	l.add_child(UiKit.label("Gegeven adviezen: %s" % (", ".join(ins) if not ins.is_empty() else "nog geen"), 18, UiKit.TXT, true))
	var m: VBoxContainer = UiKit.vbox(); m.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_child(m); m.add_child(UiKit.head("Tijdlijn", "clock")); var tl: VBoxContainer = UiKit.scroll(m)
	for i: int in range(s.timeline.size() - 1, -1, -1):
		var e: Dictionary = s.timeline[i]; tl.add_child(UiKit.label("Dag %d · %s" % [int(float(e.get("h", 0.0)) / 24.0) + 1, e["kind"]], 15, UiKit.DIM)); tl.add_child(UiKit.label(e["text"], 18, UiKit.TXT, true))
	var r2: VBoxContainer = UiKit.vbox(8); r2.custom_minimum_size.x = 470; b.add_child(r2); r2.add_child(UiKit.head("Vervolg plannen", "calendar-days"))
	if g.session.visit == null:
		r2.add_child(UiKit.label("Er is geen lopend consult.", 18, UiKit.DIM, true)); return u["root"]
	var kind: OptionButton = OptionButton.new(); var kinds: Array[String] = ["gipscontrole", "gipswissel", "controlefoto", "verwijderen", "functie"]
	for k: String in kinds: kind.add_item(Session.VISITS[k])
	r2.add_child(kind); var hh: HBoxContainer = UiKit.hbox(); var days: SpinBox = SpinBox.new(); days.min_value = 1; days.max_value = 120; days.value = 7; days.suffix = "dagen"; days.custom_minimum_size.x = 180; hh.add_child(UiKit.label("Over", 20)); hh.add_child(days); r2.add_child(hh)
	kind.item_selected.connect(func(i: int) -> void: days.value = ([7, 14, 28, 84, 98] if g.state().profile.shaft_long else [7, 14, 14, 35, 42])[i])
	var booked: VBoxContainer = UiKit.vbox(4)
	var fill: Callable = func() -> void:
		UiKit.clear(booked)
		for a: Session.Appointment in g.session.open_appointments():
			if g.session.same(a.patient, g.session.current) and a != g.session.visit: booked.add_child(UiKit.button("✕  %s, %s" % [Session.VISITS[a.kind], Session.clock_text(a.at)], func() -> void: a.done = true; g.session.agenda.erase(a); g.open_view("epd")))
	r2.add_child(UiKit.icon_button("calendar-days", "Afspraak inplannen", func() -> void:
		var hour: float = float(g.session.patients.size() + g.session.open_appointments().size() % 6) * 0.5 + 1.0
		var base: float = floorf((g.session.now + 8.0) / 24.0) * 24.0 - 8.0; g.session.book(g.session.group[g.session.current], base + days.value * 24.0 + hour, kinds[kind.selected]); s.log_event("afspraak", "%s gepland over %d dagen." % [Session.VISITS[kinds[kind.selected]], int(days.value)]); fill.call()))
	r2.add_child(UiKit.label("Geplande afspraken (klik om te annuleren)", 16, UiKit.DIM)); r2.add_child(booked); fill.call()
	var sp: Control = Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; r2.add_child(sp)
	r2.add_child(UiKit.label("Zonder vervolgafspraak gaat de patiënt naar huis. Loopt het goed, dan volgt de nabespreking als het bot de tijd heeft gehad om te genezen; bij klachten komt de patiënt terug.", 16, UiKit.DIM, true)); r2.add_child(UiKit.primary("check", "Consult afronden", g.finish_visit)); return u["root"]

static func planning(g: Game, close: Callable) -> Control:
	var u: Dictionary = UiKit.screen("Dagplanning  ·  %s" % Session.clock_text(g.session.now), close); var b: HBoxContainer = u["body"]; var l: VBoxContainer = UiKit.vbox(); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_child(l); var v: VBoxContainer = UiKit.scroll(l)
	var line: Array[Session.Appointment] = g.session.waiting(); var free: bool = g.session.visit == null
	var card: Callable = func(a: Session.Appointment, text: String, button: String) -> void:
		var p: PatientState = g.session.patients[a.patient]; var pc: PanelContainer = PanelContainer.new(); pc.add_theme_stylebox_override("panel", UiKit.box(Color(0.34, 0.12, 0.11) if a.kind == "spoed" else UiKit.CARD, 10, 16, UiKit.BAD if a.kind == "spoed" else UiKit.LINE)); v.add_child(pc)
		var h: HBoxContainer = UiKit.hbox(24); pc.add_child(h); var t: Label = UiKit.label(Session.clock_text(a.at), 22, UiKit.ACC); t.custom_minimum_size.x = 190; h.add_child(t)
		var x: VBoxContainer = UiKit.vbox(2); x.size_flags_horizontal = Control.SIZE_EXPAND_FILL; x.add_child(UiKit.label("%s, %d jaar  ·  %s" % [p.case_def.patient_name, p.case_def.age, Session.VISITS[a.kind].to_lower()] + ("  ·  zware val, ligt op de spoedeisende hulp" if p.limb_key != "" and a.kind == "intake" else ""), 22))
		if a.note != "": x.add_child(UiKit.label(a.note, 17, UiKit.DIM, true))
		if text != "": x.add_child(UiKit.label(text, 19, UiKit.TXT, true))
		h.add_child(x)
		if button == "bezig": h.add_child(UiKit.label("in behandeling", 20, UiKit.WARN))
		elif button != "": h.add_child(UiKit.primary("chevron-right", button, func() -> void: g.call_next(false, a)))
	if not free: card.call(g.session.visit, "", "bezig")
	if not line.is_empty():
		v.add_child(UiKit.label("In de wachtkamer: %d" % line.size() + ("   ·   wie roep je als eerste?" if line.size() > 1 and free else ""), 22, UiKit.ACC))
		for a: Session.Appointment in line:
			var w: int = int((g.session.now - a.at) * 60.0); card.call(a, Triage.signs_text(g.session.patients[g.session.worst_limb(a.patient)]) + ("  Wacht al %d minuten." % w if w >= 5 else ""), "Roep binnen" if free else "")
		if line.size() > 1: v.add_child(UiKit.label("Je kunt ook zelf naar de wachtkamer lopen en vragen hoe het gaat.", 17, UiKit.DIM, true))
	var later: Array[Session.Appointment] = g.session.open_appointments().filter(func(a: Session.Appointment) -> bool: return a != g.session.visit and not line.has(a))
	if not later.is_empty(): v.add_child(UiKit.label("Later", 22, UiKit.ACC))
	for i: int in later.size(): card.call(later[i], "", "Ga naar deze afspraak" if i == 0 and line.is_empty() and free else "")
	if line.is_empty() and later.is_empty() and free: v.add_child(UiKit.label("Geen afspraken meer. Alle trajecten zijn afgerond.", 22, UiKit.DIM))
	if g.session.mode == Session.Mode.SANDBOX or g.session.mode == Session.Mode.CAREER:
		l.add_child(UiKit.label("Nieuwe patiënt aannemen", 20, UiKit.DIM)); var h2: HFlowContainer = HFlowContainer.new(); l.add_child(h2)
		for id: StringName in Session.CASES: h2.add_child(UiKit.button(Identity.look(id), func() -> void: g.session.add_patient(id, 100 + g.session.patients.size() * 37 + g.session.seed_value, g.session.now + 0.25, true); g.open_view("balie")))
		for id: StringName in HeavyFall.PEOPLE: h2.add_child(UiKit.button("%s, zware val" % Identity.look(id), func() -> void: g.session.add_fall(id, 100 + g.session.patients.size() * 37 + g.session.seed_value, g.session.now + 0.25); g.open_view("balie")))
	return u["root"]

static func stock(g: Game, close: Callable) -> Control:
	var u: Dictionary = UiKit.screen("Voorraad", close); var v: VBoxContainer = UiKit.scroll(u["body"])
	for id: StringName in GameDatabase.materials():
		var m: MaterialDefinition = GameDatabase.material(id); var n: int = int(g.session.stock.get(String(id), 0)); var h: HBoxContainer = UiKit.hbox(20); v.add_child(h)
		var a: Label = UiKit.label(m.display_name, 22); a.custom_minimum_size.x = 340; h.add_child(a); h.add_child(UiKit.bar(float(n) / m.stock_start, 260, UiKit.BAD if n < m.stock_start * 0.2 else UiKit.ACC)); var c: Label = UiKit.label("%d stuks" % n, 20); c.custom_minimum_size.x = 110; h.add_child(c); h.add_child(UiKit.label(m.info, 17, UiKit.DIM, true)); h.add_child(UiKit.button("Bijbestellen", func() -> void: g.session.stock[String(id)] = m.stock_start; g.open_view("voorraad")))
	return u["root"]

const SITE_SAID: Dictionary = {
	"scafoid": "Mee eens. Dit botje geneest langzaam, dus rust is hier belangrijk. De duim hoeft niet altijd mee. Plan wel een controlefoto.",
	"duim_stabiel": "Mee eens, en hij staat goed genoeg. Neem de duim mee in het gips, anders blijft hij bewegen.",
	"duim_los": "Mee eens. Zo scheef, vlak bij het gewricht: dit wil ik met de chirurg bespreken.",
	"radiuskop": "Mee eens. Dit kopje staat goed. Een mitella tegen de pijn en snel weer bewegen, anders wordt de elleboog stijf.",
	"elleboog_stabiel": "Mee eens, en de arm strekken lukt nog. Zet de elleboog een paar weken vast en maak na een week een controlefoto.",
	"elleboog_los": "Mee eens. De spier trekt het puntje los, dus gips houdt dit niet. Dit wordt opereren.",
	"kind_elleboog": "Mee eens, en het staat goed. Een gips met de elleboog erin, drie tot vier weken. Let extra op de doorbloeding van de hand.",
	"knieschijf_stabiel": "Mee eens. Het been gestrekt optillen lukt nog, dus zonder operatie kan. Houd de knie zo goed als gestrekt vast.",
	"knieschijf_los": "Mee eens. De twee helften zijn uit elkaar getrokken. Dit wordt opereren.",
	"pink_stabiel": "Mee eens. Een breuk vlak onder de knokkel van de pink. Een beetje scheef is hier niet erg. Geef hem steun en laat de vingers bewegen. Kijk wel of de pink niet over de ringvinger heen draait.",
	"pink_scheef": "Mee eens. Het kopje is flink gezakt, dat wil ik eerst rechtzetten. Daarna kies jij waarmee je hem vastzet.",
	"kootje": "Mee eens, en hij staat goed. Steun van de vinger ernaast is vaak genoeg. Laat hem snel weer buigen.",
	"schouder": "Mee eens, en hij staat goed. Geen gips: de arm mag rusten in een mitella of draagband. Na een week of twee rustig gaan slingeren.",
	"middenvoet": "Mee eens. Het puntje is afgescheurd, dat geneest bijna altijd goed. Een zwachtel of walker, en lopen op geleide van de pijn.",
	"jones": "Mee eens. Dit stuk van het botje geneest slecht. Dus een gips, krukken en niet op de voet staan. Controleer na zes weken."}

## Wanneer de arts opereren overweegt. Vereenvoudigd: in het echt telt veel meer mee.
static func may_operate(s: PatientState) -> bool:
	var f: FractureDefinition = s.case_def.fracture; var los: bool = String(f.injury).ends_with("_los")
	return s.fracture.is_fracture() and not s.fracture.operated and not s.fracture.child() and s.fracture.callus < 0.4 and (los or f.site == &"schacht" and f.both or s.profile.leg and f.dorsal_angulation > 8.0 or s.fracture.dorsal > 10.0 and s.fracture.reduced)

static func consult(g: Game, close: Callable) -> Control:
	var s: PatientState = g.state(); var u: Dictionary = UiKit.screen("Overleg met dokter Yilmaz", close); var v: VBoxContainer = UiKit.vbox(12); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; (u["body"] as Control).add_child(v); var out: Label = UiKit.label("“Vertel, wat heb je?”", 26, UiKit.TXT, true)
	v.add_child(out); v.add_child(UiKit.label("De arts beslist over rechtzetten en opereren. Jij vertelt wat je hebt gezien en legt het verband aan.", 17, UiKit.DIM, true))
	var nv: bool = s.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "onderzoek"); var fresh: Array = s.images.filter(func(i: Dictionary) -> bool: return s.hours - float(i["hour"]) < 6.0)
	var said: Array = s.timeline.filter(func(e: Dictionary) -> bool: return e["kind"] == "conclusie"); var doubt: bool = not said.is_empty() and said[-1]["data"]["keuze"] == "twijfel"
	if g.session.visit != null and (g.session.visit.kind == "intake" or doubt):
		v.add_child(UiKit.label("Jouw conclusie", 18, UiKit.ACC)); var row: HBoxContainer = UiKit.hbox(10); v.add_child(row)
		for o: Array in [["breuk_los", "Gebroken, bot staat scheef"], ["breuk_goed", "Gebroken, bot staat goed"], ["kneuzing", "Niet gebroken: gekneusd"], ["verstuiking", "Niet gebroken: verstuikt"]] + ([] if s.profile.leg else [["twijfel", "Niets te zien, maar ik vertrouw het niet"]]):
			row.add_child(UiKit.button(o[1], func() -> void:
				if s.images.is_empty(): out.text = "“Laten we eerst een foto maken voordat we iets concluderen.”"; return
				var f: FractureDefinition = s.case_def.fracture; var truth: String = f.kind if f.kind != "breuk" else "breuk_los" if f.dorsal_angulation > 8.0 else "breuk_goed"; var hid: bool = s.occult() and f.site == &"scafoid" and f.extra == &""; var right: bool = o[0] == truth or hid and o[0] == "twijfel"; s.log_event("conclusie", "Conclusie: %s." % String(o[1]).to_lower(), {"keuze": o[0], "naam": o[1], "juist": right})
				var soft: bool = String(o[0]) in ["kneuzing", "verstuiking"]
				if right: out.text = {"breuk_los": "“Mee eens. Dat bot wil ik eerst rechtzetten. Daarna kies jij waarmee je hem vastzet.”", "breuk_goed": "“Mee eens, en hij staat goed. Kies zelf hoe je hem steunt en plan een controle.”"}.get(truth, "“Mee eens, ik zie ook geen breuk. Hoeveel steun de pols nodig heeft laat ik aan jou.”")
				elif soft and f.kind != "breuk": out.text = "“Een breuk zie ik ook niet. Of het nu kneuzing of verstuiking is: kijk goed naar de pijn bij bewegen en kies je steun daarop.”"
				elif soft: out.text = "“Kijk nog eens goed naar de foto, vooral die van opzij. Ik ben er niet gerust op dat dit bot heel is.”"
				elif f.kind != "breuk": out.text = "“Waar zie jij die breuk? De botranden lopen voor mij door. Kijk nog eens.”"
				else: out.text = "“Dat er een breuk is klopt. Kijk op de foto van opzij nog eens of het bot recht staat.”"
				if soft and truth == "breuk_goed" and s.fracture.dented(): out.text = "“Kijk eens naar de botrand, vlak boven de pols. Zie je dat kleine bobbeltje? Dat is een deukbreuk, dat zie je veel bij kinderen.”"
				elif right and s.fracture.dented(): out.text = "“Klopt: een deukbreuk. Het bot is alleen ingedeukt en blijft vanzelf staan. Veel steun is er niet voor nodig.”"
				elif right and f.injury == &"kind_twijg": out.text = "“Mee eens. Kinderbot knikt als een jonge tak: aan één kant nog heel. Ik zet hem recht, jij houdt hem recht.”"
				elif right and f.injury == &"kind_groeischijf": out.text = "“Mee eens. De breuk zit bij de groeischijf, het zachte laagje waar het bot groeit. Ik zet hem voorzichtig recht; daarna moet hij goed vastzitten.”"
				if right and SITE_SAID.has(String(f.injury)): out.text = "“%s”" % SITE_SAID[String(f.injury)]
				if o[0] == "twijfel": out.text = "“Goed dat je dat zegt. Pijn in het kuiltje bij de duim en een schone foto: dan gaan we uit van een breuk tot we het zeker weten. Geef hem rust en maak over tien tot veertien dagen een nieuwe foto.”" if hid else "“Kijk nog eens rustig: op deze foto is wel iets te zien.”" if f.kind == "breuk" else "“Kan altijd. Maar druk eerst in het kuiltje bij de duim. Doet het daar niet echt zeer, dan hoef je niet aan een verborgen breuk te denken.”"
				elif hid and soft: out.text = "“Op de foto zie ik ook niets. Maar heb je in het kuiltje bij de duim gedrukt? Daar zit een botje dat op de eerste foto vaak nog heel lijkt.”"
				elif hid and right: out.text = "“Zeker weten kan ik het op deze foto niet, maar de pijn past erbij. Behandel het als een breuk en maak over tien tot veertien dagen een nieuwe foto.”"
				if f.extra != &"" and f.kind == "breuk" and String(o[0]).begins_with("breuk"): out.text = out.text.trim_suffix("”") + " Er zit trouwens nog een tweede breuk: ook %s. Houd daar rekening mee.”" % InjuryLibrary.EXTRA_NAMES[f.extra]
				if right and f.site == &"schacht": out.text = "“%s”" % Words.fit("Mee eens, midden in de onderarm. Bij volwassenen wordt dit meestal geopereerd. Hier gaan we uit van zetten en gips. Neem de elleboog mee, anders draait de breuk." if f.both and not s.fracture.child() else "Mee eens. Beide botten zijn geknikt. Ik zet ze recht, daarna een gips met de elleboog erin." if f.both else "Mee eens, het staat goed. Zolang de knie vrij is kan het bot draaien, dus begin met een lang gips. Later kan het korter." if s.profile.leg else "Mee eens. Alleen de ellepijp, en het spaakbeen is heel. De elleboog mag vrij blijven.", s.profile.leg)
				elif right and f.intra_articular and f.site == &"": out.text = out.text.trim_suffix("”") + " De breuk loopt door tot in het gewricht, dus daar letten we extra op bij de controlefoto.”"
				s.log_event("overleg", "Overleg met arts: " + out.text)))
	v.add_child(UiKit.button("Bevindingen en foto bespreken", func() -> void:
		var t: String
		if not nv: t = "“Heb je doorbloeding, gevoel en beweging al getest? Doe dat eerst, dan weet ik waar we staan.”"
		elif s.compartment > 0.45: t = "“Zoveel pijn als jij de vingers strekt? Dit is spoed. Maak gips en watten nu helemaal open, ik bel de chirurg.”"
		elif s.summary.rigid_present and (s.constriction > 0.45 or s.perfusion < 0.72 or minf(s.sens_median, s.sens_ulnar) < 0.72): t = "“Dit klinkt als een te krap gips. Zaag het over de hele lengte open, maak de spleet wijder en controleer daarna opnieuw.”"
		elif s.kink() > 0.0: t = "“Koude, bleke vingers en zo'n scheef bot? Dan heeft het haast. Maak snel een foto, dan zet ik het meteen recht.”" if s.images.is_empty() else "“Koude vingers bij zo'n scheef bot: dit heeft haast. Laat mij het nu rechtzetten en controleer daarna of de kleur terugkomt.”"
		elif s.images.is_empty(): t = "“Ik wil eerst een foto in twee richtingen zien.”"
		elif s.fracture.dorsal > 10.0 and not s.summary.rigid_present and s.fracture.callus < 0.35: t = "“Dit bot staat scheef. Ik wil het rechtzetten voordat jij iets aanlegt.”"
		elif s.fracture.dorsal > 10.0 and s.summary.rigid_present: t = "“Het bot is weer gaan verschuiven. Gips eraf, dan beoordeel ik of we opnieuw zetten of de chirurg vragen.”"
		elif s.fracture.callus > 0.8: t = "“De breuk oogt voldoende vast. Het gips mag eraf, daarna oefenen.”" if s.fracture.is_fracture() else "“Dit is goed hersteld. Steun is niet meer nodig, gewoon weer gaan bewegen.”"
		elif not s.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "conclusie") and g.session.visit != null and g.session.visit.kind == "intake": t = "“Ik heb de foto voor me. Wat is jouw conclusie?”"
		elif not s.fracture.is_fracture(): t = "“Geen breuk. Kijk hoe de pijn en de beweging zich ontwikkelen, en laat de pols niet langer vastzitten dan nodig.”"
		else: t = "“Het bot staat goed genoeg. Zorg dat hij goed vast blijft staan en laat over ongeveer een week terugkomen voor controle.”"
		if String(s.case_def.fracture.injury).ends_with("_los") and not s.fracture.operated and not s.images.is_empty() and s.compartment <= 0.45 and s.fracture.callus < 0.4: t = "“Dit houdt gips niet bij elkaar. Vraag of de chirurg het vastzet.”"
		elif s.profile.need_joint and not s.profile.shaft_long and s.fracture.is_fracture() and s.summary.hard and not s.summary.joint_fixed and s.fracture.callus < 0.5 and s.compartment <= 0.45: t = Words.fit("“De elleboog kan nog bewegen, en juist daar zit de breuk. Neem hem mee in het gips.”", s.profile.leg)
		elif s.fracture.is_fracture() and s.profile.shaft_long and s.summary.hard and not s.summary.joint_fixed and s.fracture.callus < 0.5 and s.compartment <= 0.45: t = Words.fit("“Dit gips is te kort voor een breuk midden in de onderarm. Neem de elleboog mee, tot halverwege de bovenarm.”", s.profile.leg)
		elif s.profile.shaft_long and s.summary.joint_fixed and s.fracture.callus > 0.45 and s.fracture.callus <= 0.8: t = Words.fit("“Er zit al wat nieuw bot omheen. Je mag wisselen naar een korter gips, dan kan de elleboog weer bewegen.”", s.profile.leg)
		t = Words.place(t, s.profile); out.text = t; s.log_event("overleg", "Overleg met arts: " + t)))
	if not s.summary.rigid_present and s.fracture.callus < 0.35 and not s.fracture.reduced or s.fracture.dorsal > 10.0 and not s.summary.rigid_present:
		v.add_child(UiKit.button("Vraag de arts het bot recht te zetten (met verdoving)", func() -> void:
			if fresh.is_empty(): out.text = "“Zonder actuele foto ga ik niet zetten.”"; return
			if String(s.case_def.fracture.injury).ends_with("_los"): out.text = "“Dit krijg ik van buitenaf niet op zijn plek. Hier moet de chirurg naar kijken.”"; return
			if s.fracture.dorsal <= 8.0: out.text = "“Hier valt niets te zetten.”"; return
			g.reduce_fracture(); close.call()))
	if s.fracture.is_fracture() and not s.fracture.operated and s.fracture.callus < 0.4:
		v.add_child(UiKit.button("Vraag of er geopereerd moet worden", func() -> void:
			if fresh.is_empty(): out.text = "“Laat me eerst een nieuwe foto zien, dan bespreek ik het met de chirurg.”"; return
			if not may_operate(s):
				out.text = "“Bij een kind lukt dit meestal zonder operatie. Eerst goed vastzetten en controleren.”" if s.fracture.child() else "“Ik wil eerst proberen hem recht te zetten.”" if s.fracture.dorsal > 10.0 else "“Nee, dit staat goed genoeg. Hier is een operatie niet nodig.”"
				s.log_event("overleg", "Overleg met arts: " + out.text); return
			g.operate_fracture(); close.call()))
	if s.summary.rigid_present or s.compartment > 0.4:
		v.add_child(UiKit.button("Spoed: laat de chirurg meteen komen", func() -> void:
			s.log_event("overleg", "Met spoed de chirurg gebeld.", {"spoed": true})
			if s.compartment > 0.45:
				out.text = "“Goed dat je belt. De patiënt gaat nu naar de operatiekamer.”"; s.cast.remove_all(); s.finish_cast(); s.compartment *= 0.15; s.constriction = 0.0; g.actor.sync_state()
			else: out.text = "“Dank je. Op basis hiervan is er nu geen reden voor een ingreep, maar goed dat je het meldt.”"))
	var more: Button = UiKit.button("Meer weten? Uitleg en waar die vandaan komt", func() -> void: pass, true, false); v.add_child(more); var box: VBoxContainer = UiKit.vbox(4); box.size_flags_vertical = Control.SIZE_EXPAND_FILL; box.visible = false; v.add_child(box); more.toggled.connect(func(on: bool) -> void: box.visible = on); var ref: VBoxContainer = UiKit.scroll(box); var leg: bool = g.state().profile.leg
	for k: String in GameDatabase.references():
		if k.begins_with("_"): continue
		var d: Dictionary = GameDatabase.references()[k]
		if String(d["bij"]) == ("arm" if leg else "leg"): continue
		ref.add_child(UiKit.label(Words.fit(d["gewoon"], leg) if d["bij"] == "" else String(d["gewoon"]), 18, UiKit.TXT, true)); ref.add_child(UiKit.label({"bron": "Uit onderzoek of een richtlijn: ", "vereenvoudigd": "Versimpeld: ", "fictief": "Bedacht voor het spel: "}[d["status"]] + String(d["bron"]), 14, STATUS_COL[d["status"]], true))
	return u["root"]

## Gesprek: links waar je over begint, onderin wat de patient zegt en hoe jij daarop reageert.
static func dialogue(g: Game, close: Callable) -> Control:
	var s: PatientState = g.state(); var d: PatientDialogue = g.dialogue; var c: Control = Control.new(); c.theme = UiKit.theme(); c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: PanelContainer = UiKit.panel(c, Rect2(560, 760, 1320, 230)); box.add_child(UiKit.PinBottom.new()); var bv: VBoxContainer = UiKit.vbox(8); box.add_child(bv); var look: Label = UiKit.label(d.look(), 16, UiKit.DIM); bv.add_child(look)
	var said: Label = UiKit.label("%s kijkt je aan." % s.case_def.patient_name, 25, UiKit.TXT, true); bv.add_child(said); var answers: VBoxContainer = UiKit.vbox(6); bv.add_child(answers)
	var p: PanelContainer = UiKit.panel(c, Rect2(40, 120, 480, 870)); var v: VBoxContainer = UiKit.vbox(); p.add_child(v); var h: HBoxContainer = UiKit.hbox(); v.add_child(h); var tt: Label = UiKit.label("Gesprek", 26, UiKit.ACC); tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(tt); h.add_child(UiKit.button("Klaar (Esc)", close)); var list: VBoxContainer = UiKit.scroll(v)
	var self_ref: Array[Callable] = [Callable(), Callable()]   # 0 = tonen, 1 = lijst opnieuw opbouwen
	var item: Callable = func(t: String, done: bool, cb: Callable) -> void:
		var b: Button = UiKit.button(("✓ " if done else "") + t, cb); b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; b.custom_minimum_size.x = 420; b.add_theme_font_size_override("font_size", 18); list.add_child(b)
	self_ref[0] = func(r: Dictionary, mine: String) -> void:
		if r.is_empty(): return
		if mine != "": g.bench.minutes += float(r.get("minutes", 0.6))
		said.text = "“%s”" % r["reply"]; look.text = d.look(); g.voice.speak(r["reply"], g.actor, s); g.actor.gesture(r.get("head", ""))
		if r.get("mood", "") != "": g.actor.mood(r["mood"])
		if r.get("doe", "") == "vuist": g.actor.make_fist()
		UiKit.clear(answers)
		if not d.pending.is_empty():
			var ops: Array = d.pending["opties"]
			for i: int in ops.size():
				var b: Button = UiKit.button("%d.  %s" % [i + 1, Words.fit(ops[i]["z"], s.profile.leg)], func() -> void: _reply(g, i, self_ref)); b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; b.custom_minimum_size.x = 1240; b.add_theme_font_size_override("font_size", 19); b.shortcut = _digit(i); b.shortcut_in_tooltip = false; answers.add_child(b)
	self_ref[1] = func() -> void:
		UiKit.clear(list); var last: String = ""
		for t: Dictionary in g.topics():
			if t["group"] != last: last = t["group"]; list.add_child(UiKit.label(last, 18, UiKit.DIM))
			item.call(PatientDialogue.WATER_SAY if t.get("instruct", "") == "droog_houden" and s.cast.state.waterproof else t["say"], d.asked.has(t["id"]), func() -> void: self_ref[0].call(d.ask(t), t["say"]); self_ref[1].call_deferred())
		list.add_child(UiKit.label("Persoonlijk", 18, UiKit.DIM))
		for x: Dictionary in d.small_talk(): item.call(x["z"], false, func() -> void: self_ref[0].call(d.chat(x), x["z"]); self_ref[1].call_deferred())
		item.call("Heeft u zelf nog vragen?" if not d.check("kind") else "Wil jij nog iets vragen?", false, func() -> void:
			var q: Dictionary = d.own_question(true); self_ref[0].call(q if not q.is_empty() else {"reply": "Nee, ik weet voorlopig genoeg." if not d.check("kind") else "Nee hoor.", "head": "nee"}, "vraag"))
		for k: String in PatientDialogue.GESTURES: item.call(PatientDialogue.GESTURES[k], d.asked.has("g_" + k), func() -> void:
			if k == "wijzen": g.actor.point_at_pain()
			elif k == "water": g.sfx.play("water", Vector3.INF, -4.0)
			elif k == "schouder": g.sfx.play("stof", Vector3.INF, -6.0)
			self_ref[0].call(d.gesture(k), k); self_ref[1].call_deferred())
	c.ready.connect(func() -> void: self_ref[1].call(); self_ref[0].call(d.opening(), ""), CONNECT_ONE_SHOT)
	c.tree_exited.connect(func() -> void: self_ref.fill(Callable()); d.pending = {}, CONNECT_ONE_SHOT); return c

## Na jouw reactie kan de patient zelf met een vraag komen.
static func _reply(g: Game, i: int, ui: Array[Callable]) -> void:
	var d: PatientDialogue = g.dialogue
	if d.pending.is_empty() or i >= (d.pending["opties"] as Array).size(): return
	var show: Callable = ui[0]; show.call(d.respond(i), "antwoord"); var q: Dictionary = d.own_question()
	if q.is_empty(): return
	var pend: Dictionary = d.pending; d.pending = {}
	await g.get_tree().create_timer(2.6).timeout
	if g.view_name != "praten" or not d.pending.is_empty() or not ui[0].is_valid(): d.asked.erase(pend["id"]); return
	d.pending = pend; ui[0].call(q, "")

static func _digit(i: int) -> Shortcut:
	var k: InputEventKey = InputEventKey.new(); k.keycode = (KEY_1 + i) as Key; var s: Shortcut = Shortcut.new(); s.events = [k]; return s

static func debrief(g: Game, d: Dictionary, close: Callable) -> Control:
	var all: Dictionary = d; var parts: Array = d.get("delen", []); var pick: int = int(d.get("kies", 0))
	if not parts.is_empty(): d = parts[pick]
	var u: Dictionary = UiKit.screen("Nabespreking  ·  %s" % all["name"] + ("  ·  samen %d%%" % int(float(all["samen"]) * 100.0) if not parts.is_empty() else ""), close); var b: HBoxContainer = u["body"]; var l: VBoxContainer = UiKit.vbox(); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_child(l)
	if not parts.is_empty():
		var tabs: HBoxContainer = UiKit.hbox(8); l.add_child(tabs)
		for i: int in parts.size(): tabs.add_child(UiKit.button("%s  %d%%" % [parts[i]["deel"], int(float(parts[i]["total"]) * 100.0)], func() -> void: all["kies"] = i; g.open_view("debrief", all), true, i == pick))
	d["name"] = all["name"]
	var tot: float = d["total"]; var s_: LimbProfile = d["profile"]
	var hd: HBoxContainer = UiKit.hbox(24); l.add_child(hd); hd.add_child(UiKit.ring(tot, UiKit.GOOD if tot >= 0.65 else UiKit.WARN)); var hv: VBoxContainer = UiKit.vbox(4); hv.alignment = BoxContainer.ALIGNMENT_CENTER; hd.add_child(hv); hv.add_child(UiKit.label("Sterk gedaan" if tot >= 0.8 else "Goed op weg" if tot >= 0.65 else "Hier valt nog winst te halen", 30)); var weak: Dictionary = {}
	for i: Dictionary in d["items"]:
		if weak.is_empty() or float(i["score"]) < float(weak["score"]): weak = i
	hv.add_child(UiKit.label(("Geslaagd voor het examen." if tot >= 0.65 else "Niet geslaagd voor het examen.") if g.session.mode == Session.Mode.EXAM else "Hieronder zie je waar de score vandaan komt." if weak.is_empty() or float(weak["score"]) > 0.8 else "Let de volgende keer vooral op: %s" % String(weak["cat"]).to_lower().trim_suffix("?"), 19, UiKit.DIM)); var v: VBoxContainer = UiKit.scroll(l)
	for i: Dictionary in d["items"]:
		var cd: VBoxContainer = UiKit.card(v, Color(0, 0, 0, 0), 12); var h: HBoxContainer = UiKit.hbox(16); var n: Label = UiKit.label(i["cat"], 19); n.custom_minimum_size.x = 250; h.add_child(n); h.add_child(UiKit.bar(i["score"], 260, UiKit.GOOD if float(i["score"]) > 0.65 else UiKit.WARN if float(i["score"]) > 0.35 else UiKit.BAD)); cd.add_child(h); cd.add_child(UiKit.label(i["text"], 17, UiKit.DIM, true))
	var r: VBoxContainer = UiKit.vbox(); r.custom_minimum_size.x = 640; b.add_child(r); r.add_child(UiKit.head("Wat er is ontstaan, en waardoor", "triangle-alert")); var rv: VBoxContainer = UiKit.scroll(r); var comp: Dictionary = d["complications"]
	if comp.is_empty(): rv.add_child(UiKit.label("Geen complicaties.", 19))
	for k: String in comp: rv.add_child(UiKit.label("%s (dag %d)" % [Words.fit(ComplicationEngine.label(k, s_.leg), s_.leg), int(float(comp[k]["start"]) / 24.0) + 1], 20, UiKit.WARN)); rv.add_child(UiKit.label(Words.fit(comp[k]["oorzaak"], s_.leg), 17, UiKit.DIM, true))
	r.add_child(UiKit.label("Waar zat de meeste druk? (blauw = weinig, rood = veel)", 20, UiKit.ACC)); var gr: GridContainer = GridContainer.new(); gr.columns = 5; r.add_child(gr); gr.add_child(UiKit.label("", 14))
	var pk: PackedFloat32Array = d["peak"]
	for q: String in s_.quadrants(): gr.add_child(UiKit.label(q, 15, UiKit.DIM))
	for sg: int in s_.segments().size():
		var sn: Label = UiKit.label(s_.segments()[sg], 15, UiKit.DIM); sn.custom_minimum_size.x = 170; gr.add_child(sn)
		for q: int in 4:
			var cell: ColorRect = ColorRect.new(); cell.custom_minimum_size = Vector2(106, 22); var x: float = clampf(pk[sg * 4 + q], 0.0, 1.0); cell.color = Color.from_hsv(0.58 * (1.0 - x), 0.75, 0.35 + 0.5 * x); gr.add_child(cell)
	r.add_child(UiKit.label("Tijdlijn", 20, UiKit.ACC)); var tv: VBoxContainer = UiKit.scroll(r)
	for e: Dictionary in d["timeline"]: tv.add_child(UiKit.label("Dag %d  ·  %s" % [int(float(e["h"]) / 24.0) + 1, e["text"]], 16, UiKit.TXT, true))
	r.add_child(UiKit.label("Scores en modellen zijn fictief en niet klinisch gevalideerd. Bedoeld om van te leren, niet voor echte patiëntenzorg.", 16, UiKit.DIM, true)); return u["root"]

static func menu(g: Game) -> Control:
	var c: Control = Control.new(); c.theme = UiKit.theme(); c.set_anchors_preset(Control.PRESET_FULL_RECT); var p: PanelContainer = UiKit.panel(c, Rect2(110, 90, 640, 0)); var v: VBoxContainer = UiKit.vbox(12); p.add_child(v); (p.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(30)
	var th: HBoxContainer = UiKit.hbox(16); v.add_child(th); th.add_child(UiKit.pic("bandage", 54)); var tv: VBoxContainer = UiKit.vbox(0); th.add_child(tv); tv.add_child(UiKit.label("Gipskamer Simulator", 40)); tv.add_child(UiKit.label("Om van te leren, niet voor echte patiëntenzorg.", 17, UiKit.DIM)); v.add_child(HSeparator.new())
	if g.guard.crashed() and not g.playing: UiKit.card(v, UiKit.WARN).add_child(UiKit.label("Het spel is de vorige keer niet goed afgesloten bij: %s. Het start nu in een venster met laag beeld. Loopt dat goed, zet het beeld dan bij Instellingen weer hoger." % g.guard.last_step, 17, UiKit.WARN, true))
	if g.playing: v.add_child(UiKit.primary("play", "Verder spelen", g.resume)); v.add_child(UiKit.icon_button("save", "Opslaan", g.save_game))
	if SaveSystem.exists("sessie"): v.add_child(UiKit.icon_button("folder-open", "Opgeslagen spel laden", g.load_game))
	v.add_child(UiKit.label("Nieuw spel", 17, UiKit.DIM))
	var info: PackedStringArray = ["Een drukke dag; jij kiest wie eerst gaat", "Zelf patiënten kiezen, alles vrij", "Begin hier: met uitleg en hulp in beeld", "Zonder hulp, met een eindcijfer"]; var ic: PackedStringArray = ["calendar-days", "infinity", "graduation-cap", "award"]
	for i: int in [2, 0, 1, 3]:
		var b: Button = UiKit.icon_button(ic[i], "%s\n%s" % [Session.MODE_NAMES[i], info[i]], func() -> void: g.new_game(i as Session.Mode)); b.add_theme_constant_override("icon_max_width", 34); b.add_theme_constant_override("h_separation", 18)
		if i == 2 and not g.playing: UiKit.fill(b, UiKit.FILL, UiKit.FILL.lightened(0.14))
		v.add_child(b)
		if i != 2: continue
		var z: Button = UiKit.icon_button("triangle-alert", "Zware val\nEén patiënt met meerdere gewonde armen en benen", func() -> void: g.new_game(Session.Mode.TRAINING, true)); z.add_theme_constant_override("icon_max_width", 34); z.add_theme_constant_override("h_separation", 18); v.add_child(z)
	v.add_child(HSeparator.new()); v.add_child(UiKit.icon_button("settings", "Instellingen: beeld, geluid en besturing", func() -> void: g.open_view("instellingen")))
	v.add_child(UiKit.icon_button("log-out", "Afsluiten", func() -> void: g.get_tree().quit())); return c

## Behandelkeuze: alle opties naast elkaar, met eigenschappen maar zonder oordeel.
static func treatment(g: Game, close: Callable) -> Control:
	var u: Dictionary = UiKit.screen("Behandeling kiezen voor %s" % g.state().case_def.patient_name, close); var v: VBoxContainer = UiKit.scroll(u["body"]); v.add_child(UiKit.label("Jij beslist op basis van je onderzoek en de röntgenfoto's. Je kunt later nog wisselen zolang het verband niet af is.", 18, UiKit.DIM, true)); var grid: GridContainer = GridContainer.new(); grid.columns = 3; grid.add_theme_constant_override("h_separation", 14); grid.add_theme_constant_override("v_separation", 14); v.add_child(grid)
	var top: Control = _shapes(g); v.add_child(top); v.move_child(top, 1)
	for id: StringName in TreatmentPlan.order(g.state().profile.leg):
		var d: Dictionary = TreatmentPlan.PLANS[id]; var p: PanelContainer = PanelContainer.new(); p.custom_minimum_size = Vector2(530, 236); p.add_theme_stylebox_override("panel", UiKit.box(UiKit.CARD, 12, 18, UiKit.ACC if g.bench.plan == id else UiKit.LINE)); grid.add_child(p); var w: VBoxContainer = UiKit.vbox(5); p.add_child(w)
		w.add_child(UiKit.label(Words.fit(d["naam"], g.state().profile.leg), 24)); w.add_child(UiKit.label(d["soort"], 16, UiKit.DIM)); _pro(w, "check", UiKit.GOOD, d["plus"]); _pro(w, "x", UiKit.WARN, d["min"]); var n: int = int(g.session.stock.get(String(id), 0)); var sp: Control = Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; w.add_child(sp)
		var b: Button = UiKit.icon_button("chevron-right", "Kiezen" + ("" if id == &"geen" else "   (%d op voorraad)" % n), func() -> void: g.close_view(); g.bench.choose_plan(id)); b.disabled = id != &"geen" and n <= 0; w.add_child(b)
	return u["root"]

static func _pro(w: Node, ic: String, col: Color, t: String) -> void:
	var h: HBoxContainer = UiKit.hbox(8); w.add_child(h); var i: TextureRect = UiKit.pic(ic, 18, col); i.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; h.add_child(i); h.add_child(UiKit.label(t, 17, UiKit.TXT, true))

## Vorm van het gips: hoe ver het doorloopt en of de duim meedoet.
static func _shapes(g: Game) -> Control:
	var st: PatientState = g.state(); var leg: bool = st.profile.leg; var free: bool = st.cast.state.is_empty(); var box: VBoxContainer = UiKit.vbox(6); var row: HBoxContainer = UiKit.hbox(10); box.add_child(row)
	row.add_child(UiKit.label("Vorm van gips of spalk:", 19, UiKit.ACC)); var about: Label = UiKit.label("", 16, UiKit.DIM, true); box.add_child(about)
	var tell: Callable = func() -> void: about.text = String(TreatmentPlan.SHAPES[("lang" if st.profile.long else "kort") + ("_been" if leg else "")][1]) + ("" if leg else " " + String(TreatmentPlan.SHAPES["duim" if g.bench.with_thumb else "vrij"][1])) + ("" if free else " De lengte ligt vast zolang er verband om zit.")
	var len_g: ButtonGroup = ButtonGroup.new()
	for lang: bool in [false, true]:
		var b: Button = UiKit.button(TreatmentPlan.SHAPES[("lang" if lang else "kort") + ("_been" if leg else "")][0], func() -> void: g.bench.set_shape(lang); tell.call(), true, st.profile.long == lang); b.button_group = len_g; b.disabled = not free; row.add_child(b)
	if not leg:
		var gap: Control = Control.new(); gap.custom_minimum_size.x = 30; row.add_child(gap); var th_g: ButtonGroup = ButtonGroup.new()
		for on: bool in [false, true]:
			var b: Button = UiKit.button(TreatmentPlan.SHAPES["duim" if on else "vrij"][0], func() -> void: g.bench.with_thumb = on; tell.call(), true, g.bench.with_thumb == on); b.button_group = th_g; b.disabled = st.cast.state.thumb_fixed(); row.add_child(b)
	var row2: HBoxContainer = UiKit.hbox(10); box.add_child(row2); row2.add_child(UiKit.label("Vulling" + (" en zool:" if leg else ":"), 19, UiKit.ACC)); var about2: Label = UiKit.label("", 16, UiKit.DIM, true); box.add_child(about2)
	var tell2: Callable = func() -> void: about2.text = String(TreatmentPlan.EXTRAS["water" if g.bench.with_water else "gewoon"][1]) + (" " + String(TreatmentPlan.EXTRAS["zool" if g.bench.with_sole else "geen_zool"][1]) if leg else "")
	var wg: ButtonGroup = ButtonGroup.new()
	for on: bool in [false, true]:
		var b: Button = UiKit.button(TreatmentPlan.EXTRAS["water" if on else "gewoon"][0], func() -> void: g.bench.with_water = on; tell2.call(), true, g.bench.with_water == on); b.button_group = wg; b.disabled = not free; row2.add_child(b)
	if leg:
		var gap2: Control = Control.new(); gap2.custom_minimum_size.x = 30; row2.add_child(gap2); var sg: ButtonGroup = ButtonGroup.new()
		for on: bool in [false, true]:
			var b: Button = UiKit.button(TreatmentPlan.EXTRAS["zool" if on else "geen_zool"][0], func() -> void: g.bench.with_sole = on; tell2.call(), true, g.bench.with_sole == on); b.button_group = sg; b.disabled = st.cast.state.sole; row2.add_child(b)
	tell2.call(); tell.call(); return box
