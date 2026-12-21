extends SceneTree
## Genereert de .tres-bestanden vanuit een centrale tabel: godot --headless -s tests/make_resources.gd
func _init() -> void:
	var K: Dictionary = MaterialDefinition.Kind
	var rows: Array = [
		# id, naam, kind, breedtes, dikte, demping, stijfheid, uitharding(min), elasticiteit, modelleerbaar, kleur, tool, voorraad, info
		[&"tricot", "Tricot (kous)", K.STOCKINETTE, [7.5], 0.5, 0.35, 0.0, 0.0, 0.2, false, Color(0.93, 0.92, 0.88), &"rol_tricot", 20, "Huidbeschermende onderlaag. Over de arm trekken; duimgat vrijlaten."],
		[&"watten", "Synthetische watten", K.PADDING, [7.5, 10.0], 0.85, 1.0, 0.0, 0.0, 0.55, false, Color(0.96, 0.96, 0.95), &"rol_watten", 30, "Polstering. Ongeveer half overlappend wikkelen, extra aandacht voor uitstekend bot."],
		[&"kalkgips", "Gipsverband (kalk)", K.RIGID, [8.0, 10.0], 0.75, 0.0, 0.85, 14.0, 0.8, true, Color(0.94, 0.94, 0.92), &"rol_gips", 24, "Goed te modelleren; relatief zwaar; mag niet nat worden."],
		[&"kunststof", "Kunststofgips", K.RIGID, [5.0, 7.5], 0.8, 0.0, 1.0, 7.0, 1.0, true, Color(0.16, 0.36, 0.62), &"rol_kunststof", 24, "Licht en sterk; hardt snel uit; strak wikkelen telt zwaar door in de druk."],
		[&"softcast", "Softcast", K.RIGID, [5.0, 7.5], 0.8, 0.0, 0.42, 8.0, 0.75, true, Color(0.82, 0.70, 0.30), &"rol_softcast", 16, "Blijft enigszins flexibel; minder steun, meer comfort."],
		[&"spalk", "Gipsspalk", K.SPLINT, [8.0, 10.0], 4.2, 0.0, 0.85, 12.0, 0.4, true, Color(0.95, 0.95, 0.93), &"spalk", 16, "Niet-circulair: laat ruimte voor zwelling. Vastzetten met elastische zwachtel."],
		[&"zwachtel", "Elastische zwachtel", K.ELASTIC, [8.0], 0.45, 0.1, 0.0, 0.0, 1.0, false, Color(0.86, 0.76, 0.62), &"rol_zwachtel", 24, "Fixeert een spalk. Gelijkmatig, niet te strak."],
		[&"brace", "Polsbrace", K.BRACE, [8.0], 3.0, 0.7, 0.35, 0.0, 0.35, false, Color(0.12, 0.13, 0.15), &"spalk", 6, "Afneembaar; minder steun dan gips."]]
	for r: Array in rows:
		var m: MaterialDefinition = MaterialDefinition.new()
		m.id = r[0]; m.display_name = r[1]; m.kind = r[2]; m.widths_cm = PackedFloat32Array(r[3]); m.ply_mm = r[4]; m.cushioning = r[5]; m.stiffness = r[6]; m.cure_minutes = r[7]; m.elasticity = r[8]; m.moldable = r[9]; m.color = r[10]; m.tool_mesh = r[11]; m.stock_start = r[12]; m.info = r[13]
		ResourceSaver.save(m, "res://data/materials/%s.tres" % r[0])
	var A: Array = [
		[&"mitella", "Mitella (driekante doek)", 0.62, 0.7, 0.75, 0.75, 0.22, 0.16, ["Ondersteunt de hele onderarm", "Houdt de hand hoger bij lopen"], ["Knoop en doek drukken in de nek", "Nodigt uit tot stilhouden van de schouder"]],
		[&"sling", "Sling", 0.5, 0.75, 0.55, 0.7, 0.18, 0.14, ["Snel om te doen", "Druk beter verdeeld"], ["Hand hangt vaak lager dan de elleboog", "Schouder beweegt minder"]],
		[&"schouderimmobilizer", "Schouderimmobilizer", 0.45, 0.9, 0.4, 1.0, 0.3, 0.3, ["Zeer stabiel bij schouderletsel"], ["Bij polsletsel meestal meer beperking dan nodig", "Onhandig bij slapen en aankleden"]],
		[&"collar_cuff", "Collar and cuff", 0.55, 0.4, 0.85, 0.6, 0.2, 0.12, ["Licht", "Elleboog blijft vrij"], ["Smalle band: veel druk in de nek", "Weinig steun voor een zwaar gips"]]]
	for r: Array in A:
		var a: AidDefinition = AidDefinition.new()
		a.id = r[0]; a.display_name = r[1]; a.elevation = r[2]; a.arm_support = r[3]; a.neck_load = r[4]; a.shoulder_restriction = r[5]; a.sleep_discomfort = r[6]; a.adl_penalty = r[7]; a.pros = PackedStringArray(r[8]); a.cons = PackedStringArray(r[9])
		ResourceSaver.save(a, "res://data/aids/%s.tres" % r[0])
	ResourceSaver.save(SimParameters.new(), "res://data/sim_parameters.tres")
	var f: FractureDefinition = FractureDefinition.new()
	f.id = &"radius_distaal_dorsaal"; f.display_name = "Distale radiusfractuur, extra-articulair, dorsaal gekanteld"
	ResourceSaver.save(f, "res://data/fractures/radius_distaal_dorsaal.tres")
	var c: PatientCase = PatientCase.new()
	c.id = &"ria_van_dijk"; c.patient_name = "Ria van Dijk"; c.birth_date = "14-03-1964"; c.age = 62; c.sex = "vrouw"; c.occupation = "Bibliothecaresse (32 uur)"; c.social = "Woont alleen, bovenwoning; dochter in de buurt"
	c.handedness = "rechts"; c.mechanism = "Vanochtend uitgegleden op een natte stoep en op de uitgestrekte linkerhand gevallen."
	c.history = PackedStringArray(["Hypertensie", "Overgang op 50e"]); c.medication = PackedStringArray(["Amlodipine"]); c.allergies = "Pleisters (roodheid)"
	c.fracture = load("res://data/fractures/radius_distaal_dorsaal.tres"); c.dialogue_file = "res://data/dialogue/ria_van_dijk.json"
	ResourceSaver.save(c, "res://data/cases/ria_van_dijk.tres")
	print("resources geschreven"); quit()
