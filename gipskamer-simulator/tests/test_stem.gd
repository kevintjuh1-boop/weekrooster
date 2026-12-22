extends SceneTree
## Heeft alles wat patiënten zeggen een opname? Speelt willekeurige gesprekken door (headless) en telt de zinnen zonder stem.
func _initialize() -> void:
	await process_frame; var r: RandomNumberGenerator = RandomNumberGenerator.new(); r.seed = 5; var bad: int = 0; var n: int = 0; var miss: Dictionary = {}
	for q: int in 240:
		var ids: Array = Identity.data()["personen"].keys(); var id: StringName = StringName(ids[q % ids.size()]); var sd: int = r.randi() % 90000; var s: PatientState
		if id in HeavyFall.PEOPLE and q % 3 == 0: var ls: PackedStringArray = HeavyFall.limbs(sd); s = HeavyFall.create(id, sd, ls[0], ls)
		else: s = PatientState.create(CaseGenerator.generate(GameDatabase.patient_case(id), sd), sd)
		for k: String in ["pain", "trust", "anxiety", "sleep", "perfusion", "sens_median", "finger_mobility", "neck_strain", "looseness", "wetness", "adherence"]: s.set(k, r.randf())
		for visit: String in ["intake", "gipscontrole"]:
			var d: PatientDialogue = PatientDialogue.new(s); d.visit = visit; var said: PackedStringArray = PackedStringArray()
			for t: Dictionary in d.data["topics"]:
				said.append(d.ask(t)["reply"])
				if not d.pending.is_empty(): said.append(d.respond(r.randi() % (d.pending["opties"] as Array).size())["reply"])
			var o: Dictionary = d.opening(); if not o.is_empty(): said.append(o["reply"]); said.append(d.respond(r.randi() % 3)["reply"])
			for i: int in 4: var w: Dictionary = d.own_question(true); if not w.is_empty(): said.append(w["reply"]); said.append(d.respond(0)["reply"])
			for g: String in PatientDialogue.GESTURES: said.append(d.gesture(g)["reply"])
			for b: String in ["tricot", "watten", "gips"]: var w: Dictionary = d.bench_remark(b); if not w.is_empty(): said.append(w["reply"]); said.append(d.respond(0)["reply"])
			for x: Dictionary in d.small_talk(): said.append(d.chat(x)["reply"])
			said.append(Triage.says(s)); var v: String = VoiceBank.voice_of(s.case_def.id)
			for t: String in said:
				for z: String in VoiceBank.split(t):
					n += 1
					if not VoiceBank.index(v).has(VoiceBank.key(z)): bad += 1; miss["%s | %s" % [v, z]] = true
	for m: String in miss.keys().slice(0, 25): print("  ZONDER ", m)
	var play: AudioStreamOggVorbis = null
	for v: String in ["v", "m"]:
		var e: Array = VoiceBank.index(v).values()[-1]; var f: FileAccess = FileAccess.open(VoiceBank.DIR + v + ".bin", FileAccess.READ); f.seek(int(e[0])); play = AudioStreamOggVorbis.load_from_buffer(f.get_buffer(int(e[1])))
		if play == null or absf(play.get_length() - float(e[2])) > 0.1: bad += 1; print("  FOUT opname ", v)
	print("stem: %d zinnen, %d verschillende zonder opname: %s" % [n, miss.size(), "GESLAAGD" if bad == 0 else "FOUTEN"]); quit(0 if bad == 0 else 1)
