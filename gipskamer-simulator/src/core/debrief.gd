class_name Debrief
extends RefCounted
## Nabespreking: koppelt handelingen aan gevolgen. Geen enkelvoudig goed/fout, wel een onderbouwd profiel.

static func build(s: PatientState) -> Dictionary:
	var sm: PressureSimulation.Summary = s.refresh_summary()
	var done: Dictionary = {}
	for e: Dictionary in s.timeline:
		if e["kind"] == "onderzoek":
			done[e["data"].get("actie", "")] = int(done.get(e["data"].get("actie", ""), 0)) + 1
	var q: Dictionary = s.timeline.filter(func(e: Dictionary) -> bool: return e["kind"] == "gipskwaliteit").back() if s.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "gipskwaliteit") else {}
	var items: Array[Dictionary] = []
	var add: Callable = func(cat: String, score: float, text: String) -> void: items.append({"cat": cat, "score": clampf(score, 0, 1), "text": Words.fit(text, s.profile.leg)})
	var f: FractureDefinition = s.case_def.fracture; var dg: Array = s.timeline.filter(func(e: Dictionary) -> bool: return e["kind"] == "conclusie")
	add.call("Wat was het?", 0.0 if dg.is_empty() else 1.0 if dg[0]["data"]["juist"] else 0.5 if dg[-1]["data"]["juist"] else 0.1, "Werkelijk letsel: %s. %s" % [f.display_name.to_lower(), "Je hebt geen conclusie vastgelegd." if dg.is_empty() else "Jouw eerste conclusie: %s." % String(dg[0]["data"]["naam"]).to_lower()])
	var j: Dictionary = InjuryLibrary.judge(s); add.call("Keuze van behandeling", j["score"], j["text"])
	var nv: int = 0
	for k: String in ["Sensibiliteit", "Motoriek", "Capillaire refill"]:
		nv += 1 if done.has(k) else 0
	add.call("Onderzoek", nv / 3.0 * 0.6 + (0.2 if done.has("Palpatie") else 0.0) + (0.2 if done.has("Inspectie") else 0.0), "Doorbloeding, gevoel en beweging: %d van de 3 getest." % nv)
	if not q.is_empty() and float(q["data"].get("rigid", 1.0)) > 0.0 and not String(q["data"].get("soort", "")) in ["brace", "walker", "rom_enkel", "rom_knie", "rom_elleboog"]:
		var d: Dictionary = q["data"]
		add.call("Watten", 1.0 - absf(float(d["pad"]) - 2.6) / 2.6, "Watten gemiddeld %.1f mm dik; op de dunste plek boven uitstekend bot %.1f mm." % [d["pad"], d["pad_min"]])
		add.call("Strak of los", 1.0 - absf(float(d["tension"]) - 0.32) / 0.4, "Je wikkelde met gemiddeld %d%% spanning; rond de 30%% is hier het doel." % int(float(d["tension"]) * 100))
		add.call("Gelijkmatigheid", 1.0 - float(d["cv"]), "Verschil in dikte van het gips %d%%; vingerafdrukken %s." % [int(float(d["cv"]) * 100), "aanwezig" if float(d["dents"]) > 0.35 else "niet storend"])
		add.call("Aandrukken", float(d["mold"]), "Steun door aandrukken rond de zere plek: %d%%." % int(float(d["mold"]) * 100))
		add.call("Lengte en randen", float(d["length"]) * (0.5 if float(d["distal"]) > 0.002 else 1.0), "Het gips eindigt %d mm %s de knokkels." % [int(absf(float(d["distal"])) * 1000), "voorbij" if float(d["distal"]) > 0.0 else "vóór"])
	var keys: PackedStringArray = ["alarmsignalen", "hooghouden", "vingers_bewegen", "droog_houden", "niet_belasten", "pijnstilling"]
	var n_i: int = 0; var und: float = 0.0
	for k: String in keys:
		if s.instruct(k) > 0.0:
			n_i += 1; und += s.instruct(k)
	add.call("Adviezen", und / keys.size(), "%d van de %d belangrijkste adviezen gegeven; de patiënt begreep er %d%% van." % [n_i, keys.size(), int(und / maxi(1, n_i) * 100)])
	var esc: bool = s.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "overleg")
	add.call("Samenwerking", 1.0 if esc else 0.3, "Overleg met de arts %s." % ["vastgelegd" if esc else "niet vastgelegd"])
	var line: Array = s.timeline.filter(func(e: Dictionary) -> bool: return e["kind"] == "volgorde"); var late: Array = s.timeline.filter(func(e: Dictionary) -> bool: return e["kind"] == "wachttijd")
	if not line.is_empty() or not late.is_empty():
		var bad: bool = line.any(func(e: Dictionary) -> bool: return not e["data"]["goed"]); var slow: bool = late.any(func(e: Dictionary) -> bool: return int(e["data"]["urgentie"]) == 3 and float(e["data"]["uur"]) > 0.4)
		add.call("Volgorde", 0.15 if slow else 0.45 if bad else 1.0, "Deze patiënt had eerder gemoeten: koude, bleke of dove vingers gaan altijd voor." if slow else "Er zat iemand met dringender klachten te wachten toen je deze patiënt riep." if bad else "Je riep deze patiënt op een goed moment binnen.")
	add.call("Herstel", s.functional_recovery, "Aan het eind kan de patiënt weer ongeveer %d%%; polsbeweging %d%%%s." % [int(s.functional_recovery * 100), int(s.wrist_mobility * 100), "; het bot staat nog %d° scheef" % int(s.fracture.tilt(s.profile)) if s.fracture.is_fracture() else ""])
	add.call("Vertrouwen", s.trust, "Vertrouwen van de patiënt: %d%%." % int(s.trust * 100))
	var tot: float = 0.0
	for i: Dictionary in items:
		tot += float(i["score"])
	return {"items": items, "total": tot / items.size(), "complications": s.complications, "timeline": s.timeline, "peak": s.zone_peak, "profile": s.profile}
