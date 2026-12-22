extends SceneTree
## Verzamelt alle zinnen die een patiënt kan zeggen, per stem.  godot --headless -s tests/make_voice_lines.gd -- <uit.json> [startgetallen per persoon]
var lines: Dictionary = {"v": {}, "m": {}}

func _initialize() -> void:
	await process_frame; var a: PackedStringArray = OS.get_cmdline_user_args(); var many: int = int(a[1]) if a.size() > 1 else 3000; var talk: Dictionary = PatientDialogue.talk()
	for id: String in Identity.data()["personen"]:
		var sex: String = VoiceBank.voice_of(StringName(id)); var base: PatientCase = GameDatabase.patient_case(StringName(id)); var spots: Dictionary = {}; var raw: Dictionary = {}; var own: Dictionary = {}
		_gather(JSON.parse_string(FileAccess.get_file_as_string(base.dialogue_file)), raw); _gather(talk["vervolg"], raw); _gather(talk["vraag"], raw); _gather(talk["bank"], raw); _gather(talk["praat"].get(id, []), raw)
		for t: String in _fixed(): raw[t] = true
		for s: int in many:
			var c: PatientCase = CaseGenerator.generate(base, s, ""); own[c.story] = true
			for l: String in c.lines.values(): own[l] = true
			_spot(c, s, spots)
		if StringName(id) in HeavyFall.PEOPLE:
			for f: String in ["sanne_de_wit", "daan_visser"]: _gather(JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/%s.json" % f)), raw)
			for k: Dictionary in PatientDialogue.NEUTRAL.values():
				for t: String in k.values(): raw[t] = true
			for s: int in many / 3:
				var ls: PackedStringArray = HeavyFall.limbs(s)
				for l: String in ls: var c: PatientCase = HeavyFall.make(StringName(id), s, l, ls); own[c.story] = true; _spot(c, s, spots)
		for t: String in own: raw[t] = true
		for p: LimbProfile in spots.values():
			for t: String in raw: _add(sex, Words.place(Words.fit(t, p.leg), p))
		print("STEM ", id, " ", sex, " plekken ", spots.size(), " teksten ", raw.size(), " -> v ", lines["v"].size(), " m ", lines["m"].size())
	var f: FileAccess = FileAccess.open(a[0], FileAccess.WRITE); f.store_string(JSON.stringify({"v": lines["v"].values(), "m": lines["m"].values()}, " ")); f.close(); quit()

func _spot(c: PatientCase, s: int, spots: Dictionary) -> void:
	var k: String = "%s %s %s" % [c.fracture.bone in [&"fibula", &"tibia"], c.fracture.site if c.fracture.kind == "breuk" else &"", c.fracture.extra if c.fracture.kind == "breuk" else &""]
	if not spots.has(k): spots[k] = PatientState.create(c, s).profile

## Alles wat de patient zegt: antwoorden, misverstanden, reacties en wat hij later terugzegt. Niet wat de speler zegt.
func _gather(x: Variant, to: Dictionary) -> void:
	if x is Array:
		for e: Variant in x: _gather(e, to)
	elif x is Dictionary:
		for k: String in x:
			if x[k] is String:
				if k in ["text", "confused", "a", "later", "tekst"]: to[x[k]] = true
			else: _gather(x[k], to)

func _add(sex: String, t: String) -> void:
	for z: String in VoiceBank.split(t):
		var k: String = VoiceBank.key(z)
		if k != "": lines[sex][k] = z

## Vaste zinnen uit de code: regels waarin een patient iets zegt.
var _fix: PackedStringArray = PackedStringArray()
func _fixed() -> PackedStringArray:
	if not _fix.is_empty(): return _fix
	var lit: RegEx = RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	for f: String in ["res://src/game/game.gd", "res://src/game/workbench.gd", "res://src/core/patient_dialogue.gd", "res://src/core/physiology_engine.gd", "res://src/core/triage.gd", "res://src/ui/views.gd"]:
		var inside: bool = false
		for l: String in FileAccess.get_file_as_string(f).split("\n"):
			if l.begins_with("func ") or l.begins_with("static func "): inside = "_greeting" in l or "func says" in l or "func gesture" in l or "func opening" in l
			if not (inside or "speech.emit(" in l or "_speech(" in l or "\"zegt\"" in l or "reply = (" in l or "Dank je wel" in l or "ik weet voorlopig genoeg" in l or "WATER_SAY; t" in l): continue
			for m: RegExMatch in lit.search_all(l):
				var t: String = m.get_string(1).replace("“", "").replace("”", "").strip_edges()
				if t.length() < 4 or not t[-1] in [".", "!", "?"] and not "%s" in t: continue
				if "%d" in t:
					for n: int in 11: _fix.append(t % n)
				else: _fix.append(t.replace("%s", ""))
	return _fix
