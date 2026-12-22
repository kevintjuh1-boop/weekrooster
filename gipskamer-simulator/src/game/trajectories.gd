class_name Trajectories
extends RefCounted
## Reproduceerbare behandeltrajecten. Gebruikt exact dezelfde handelingen als de speler in 3D.

const LIST: Dictionary = {
	"A": "Zorgvuldig: goed gepolsterd, gemodelleerd, volledige instructies",
	"B": "Te strak: dunne polstering, hoge spanning, geen alarminstructie",
	"C": "Te los: dikke polstering, niet gemodelleerd, patiënt belast de arm",
	"D": "Mitella zonder begeleiding: goed gips, maar continu dragen en niet oefenen"}

## Wikkelt spiraalsgewijs van t_a naar t_b met gegeven overlap (0..0.9).
static func wind(cs: CastLayerSystem, mat: StringName, width_cm: float, t_a: float, t_b: float, overlap: float, tension: float, hour: float, wobble: float = 0.0, color: int = 0) -> CastLayerSystem.Stroke:
	var s: CastLayerSystem.Stroke = cs.begin_stroke(mat, width_cm, t_a, 0.0, hour, color)
	var adv: float = width_cm * 0.01 * (1.0 - overlap)
	var turns: float = absf(t_b - t_a) / adv
	cs.advance(s, TAU, 0.0, tension)
	var n: int = int(turns * 24.0)
	for i: int in n:
		cs.advance(s, TAU / 24.0, (t_b - t_a) / n, clampf(tension + wobble * sin(i * 0.7), 0.0, 1.0))
	cs.advance(s, TAU, 0.0, tension)
	return s

static func record_quality(s: PatientState) -> void:
	var m: PressureSimulation.Summary = s.refresh_summary()
	s.log_event("gipskwaliteit", "Gipsverband aangelegd (%s)." % ["rondom" if m.circular else "niet rondom"], {"pad": m.pad_mean, "pad_min": m.pad_min_prominence, "tension": m.tension_mean, "cv": m.rigid_cv, "dents": m.dents, "mold": m.mold_index, "length": m.length_score, "distal": m.distal_limit, "proximal": m.proximal_limit, "rigid": m.rigid_mean, "circular": m.circular, "soort": InjuryLibrary.treatment(s.cast.state)})

static func apply_cast(s: PatientState, key: String) -> void:
	var p: LimbProfile = s.profile
	var c: CastLayerSystem = s.cast
	if p.leg: _apply_leg(s, key); return
	var a: float = p.t0 + 0.012 if p.long else p.t_wrist * 0.22 + 0.02; var b: float = p.t_mcp - 0.030
	c.pull_stockinette(&"tricot", a - 0.015, p.t_mcp - 0.004, s.hours)
	match key:
		"B":
			wind(c, &"watten", 10.0, a + 0.05, b - 0.05, 0.05, 0.75, s.hours)
			wind(c, &"kunststof", 7.5, a + 0.03, b - 0.02, 0.5, 0.88, s.hours, 0.1)
			c.mold(p.t_fracture + 0.015, p.theta0 + 0.2, 1.6, true)
		"C":
			for k: int in 3:
				wind(c, &"watten", 10.0, a + 0.05, b - 0.05, 0.55, 0.12, s.hours)
			wind(c, &"kunststof", 7.5, a + 0.04, b - 0.03, 0.3, 0.08, s.hours)
		_:
			wind(c, &"watten", 7.5, a + 0.035, b - 0.03, 0.5, 0.25, s.hours)
			wind(c, &"watten", 7.5, p.t_wrist - 0.01, p.t_wrist + 0.01, 0.3, 0.25, s.hours)
			wind(c, &"kunststof", 7.5, a + 0.045, b - 0.03, 0.55, 0.33, s.hours, 0.04)
			for i: int in 4:
				c.mold(p.t_fracture + 0.018, p.theta0, 0.5, false); c.mold(p.t_fracture - 0.03, p.theta0 + PI, 0.5, false); c.mold(p.t_fracture - (0.06 if p.shaft else 0.09), p.theta0, 0.45, false)
	c.cure_step(30.0)
	s.finish_cast(); record_quality(s)

## Onderbeengips: van twee vingers onder het knobbeltje tot net voor de tenen, extra watten op enkelknobbels en hiel.
static func _apply_leg(s: PatientState, key: String) -> void:
	var p: LimbProfile = s.profile; var c: CastLayerSystem = s.cast; var a: float = p.t0 + 0.03; var b: float = p.t_mcp - 0.05
	c.pull_stockinette(&"tricot", a - 0.01, p.t_mcp - 0.004, s.hours)
	match key:
		"B":
			wind(c, &"watten", 10.0, a + 0.05, b, 0.05, 0.75, s.hours); wind(c, &"kunststof", 10.0, a + 0.06, b - 0.01, 0.5, 0.88, s.hours, 0.1); c.mold(p.t_fracture + 0.015, p.theta0 + 0.2, 1.6, true)
		"C":
			for k: int in 3: wind(c, &"watten", 10.0, a + 0.05, b, 0.55, 0.12, s.hours)
			wind(c, &"kunststof", 10.0, a + 0.06, b - 0.01, 0.3, 0.08, s.hours)
		_:
			wind(c, &"watten", 10.0, a + 0.05, b + 0.002, 0.5, 0.25, s.hours); wind(c, &"watten", 10.0, p.t_wrist - 0.02, p.t_wrist + 0.02, 0.3, 0.25, s.hours)
			for k: int in 2: wind(c, &"kunststof", 10.0, a + 0.06, b - 0.006, 0.55, 0.33, s.hours, 0.04)   # been: een extra laag voor stevigheid
			for i: int in 4: c.mold(p.t_fracture + 0.030, p.theta0, 0.5, false); c.mold(p.t_fracture - 0.03, p.theta0 + PI, 0.5, false); c.mold(p.t_fracture - 0.12, p.theta0, 0.45, false)
	c.cure_step(30.0); s.finish_cast(); record_quality(s)

static func instruct(s: PatientState, keys: Array, understanding: float) -> void:
	for k: String in keys:
		s.instructions[k] = understanding

static func start(key: String, case_def: PatientCase, seed_value: int) -> PatientState:
	var s: PatientState = PatientState.create(case_def, seed_value)
	s.fracture.reduce(case_def.reduction_quality, s.hours); s.log_event("overleg", "De arts heeft het bot rechtgezet, met verdoving.")
	s.hours += 1.0
	apply_cast(s, key)
	match key:
		"A":
			s.trust = 0.75; s.aid = &"krukken" if s.profile.leg else &"mitella"
			instruct(s, ["alarmsignalen", "hooghouden", "vingers_bewegen", "schouder_bewegen", "droog_houden", "niet_belasten", "pijnstilling", "hulpmiddel_kort"], 0.95)
		"B":
			s.trust = 0.45; instruct(s, ["droog_houden"], 0.6)
		"C":
			s.trust = 0.5; instruct(s, ["alarmsignalen", "droog_houden"], 0.7)
		"D":
			s.trust = 0.55; s.aid = &"krukken" if s.profile.leg else &"mitella"; s.crutch_cm = 10.0 if s.profile.leg else 0.0
			instruct(s, ["alarmsignalen", "droog_houden", "niet_belasten"], 0.8)
	return s

static func report(s: PatientState) -> Dictionary:
	return {"uur": s.hours, "dorsaal": snappedf(s.fracture.dorsal, 0.01), "pijn": snappedf(s.pain, 0.001), "oedeem": snappedf(s.edema, 0.001), "constr": snappedf(s.constriction, 0.001), "perf": snappedf(s.perfusion, 0.001), "med": snappedf(s.sens_median, 0.001), "comp": snappedf(s.compartment, 0.001), "huid": s.worst_skin(),
		"los": snappedf(s.looseness, 0.001), "steun": snappedf(s.support, 0.001), "vinger": snappedf(s.finger_mobility, 0.001), "schouder": snappedf(s.shoulder_mobility, 0.001), "nek": snappedf(s.neck_strain, 0.001), "herstel": snappedf(s.functional_recovery, 0.001), "drive": snappedf(s.contact_drive, 0.001), "callus": snappedf(s.fracture.callus, 0.001), "compl": s.complications.keys()}
