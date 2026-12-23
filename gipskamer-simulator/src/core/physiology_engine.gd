class_name PhysiologyEngine
extends RefCounted
## Vaste tijdstap, dus onafhankelijk van framerate en volledig reproduceerbaar.

const DT: float = 0.25   ## uur

static func natural_edema(h: float, soft: float) -> float:
	var prm: SimParameters = GameDatabase.params()
	var a: float = 0.58 + 0.55 * soft
	var f: float = pow(SimUtil.sat(h / prm.edema_peak_hours), 0.55) if h < prm.edema_peak_hours else exp(-(h - prm.edema_peak_hours) / prm.edema_decay_hours)
	return a * f

static func step(s: PatientState) -> void:
	var prm: SimParameters = GameDatabase.params()
	var dt: float = DT
	var sm: PressureSimulation.Summary = s.refresh_summary()
	var b: ImmobilizationSystem.Behaviour = ImmobilizationSystem.behaviour(s)
	var st: CastState = s.cast.state
	s.hours += dt
	if sm.hard: s.fixed_hours += dt
	if sm.hard and sm.joint_fixed: s.joint_hours += dt
	var d: float = s.day()

	# --- gips: uitharden, zetten van polstering, vocht
	if sm.present:
		s.cast.cure_step(dt * 60.0)
		s.settle = minf(0.45, s.settle + prm.pad_settle_per_day * dt / 24.0)
		if fmod(s.hours, 24.0) < dt:
			var wet_risk: float = 0.20 * (1.0 - s.instruct("droog_houden") * s.adherence) - 0.07
			if st.waterproof: s.wetness = maxf(s.wetness, 0.10 + 0.40 * (1.0 - s.instruct("droog_houden") * s.adherence))   # doucht gewoon; zonder uitleg droogt het niet goed na
			elif SimUtil.noise(s.seed_value, "wet/%d" % int(d)) * 0.5 + 0.5 < wet_risk:
				s.wetness = SimUtil.sat(s.wetness + 0.55); s.log_event("thuis", "Het gips is nat geworden bij het douchen.")
		s.wetness = maxf(0.0, s.wetness - dt / (14.0 if st.waterproof else 60.0))
	else:
		s.wetness = 0.0

	# --- oedeem
	var mean_c: float = s.constriction
	var target: float = natural_edema(s.hours, s.case_def.fracture.soft_tissue) * (1.0 + prm.elevation_effect * (0.5 - b.elevation) * 2.0 - prm.exercise_effect * b.exercise + 0.35 * SimUtil.over(mean_c, 0.3))
	target *= 1.0 + 0.07 * SimUtil.noise(s.seed_value, "edema")
	s.edema = clampf(s.edema + (target - s.edema) * dt / 9.0, 0.0, 1.4)

	# --- druk per zone
	var seg: PackedFloat32Array = PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
	for z: int in LimbProfile.ZONE_COUNT:
		var p: float = PressureSimulation.zone_pressure(sm, z, s.edema, st.edema_at_application, s.settle, st.split_gap_mm)
		s.zone_pressure[z] = p; s.zone_peak[z] = maxf(s.zone_peak[z], p); seg[z / 4] += p * 0.25
		var peak: float = PressureSimulation.zone_peak(sm, z, p)
		var tol: float = prm.skin_tolerance * (1.15 - 0.4 * float(s.traits["skin_fragility"])) * (1.0 - 0.3 * s.macerat)
		var dose: float = s.skin_dose[z]
		var e: float = SimUtil.over(peak, tol)
		s.skin_dose[z] = clampf(dose + (e * prm.skin_dose_rate if e > 0.0 else -prm.skin_recovery * (0.35 + 0.65 * s.perfusion)) * dt, 0.0, 1.2)
		var x: float = s.skin_dose[z]
		s.skin_stage[z] = 4 if x > 0.72 else 3 if x > 0.46 else 2 if x > 0.24 else 1 if x > 0.08 else 0
	s.constriction = maxf(maxf(seg[2], seg[3]), seg[4])
	s.looseness = PressureSimulation.looseness(sm, s.edema, st.edema_at_application, s.settle, st.split_gap_mm) if sm.present else 1.0
	s.support = PressureSimulation.support(sm, s.looseness, st.cure, s.wetness * (0.2 if st.waterproof else 1.0), s.fracture.callus)
	var rom: StringName = RomBrace.kind_of(st); var free: float = RomBrace.freedom(st)
	if rom != &"":
		s.support = RomBrace.support(s, rom); s.rom_hours += dt
		if RomBrace.excess(rom, st, s.day()) > 1.0: s.rom_over += dt
	if s.profile.site == &"schouder": s.support = 0.62 if s.aid in [&"mitella", &"draagband"] and b.aid_worn else 0.06   # hier helpt alleen de arm laten hangen in een doek
	s.macerat = SimUtil.sat(s.macerat + ((s.wetness * 0.022) if sm.present else -0.02) * dt - 0.0015 * dt)

	# --- circulatie, compartiment, zenuwen
	var cdt: float = SimUtil.over(s.constriction + s.edema * 0.12, prm.compartment_tolerance * (prm.shin_compartment if s.profile.shaft and s.profile.leg else 1.0))
	s.compartment = clampf(s.compartment + (cdt * prm.compartment_rate * 2.2 if cdt > 0.0 else -0.05) * dt, 0.0, 1.0)
	s.perfusion = clampf(1.0 - s.kink() - 1.25 * SimUtil.over(s.constriction, prm.perfusion_tolerance) - 0.35 * SimUtil.over(s.compartment, 0.5), 0.1, 1.0)
	var lg: bool = s.profile.leg   # been: voetzool, buitenrand en wreef; de zenuw onder de knie loopt vlak over het bot
	s.sens_median = _nerve(s.sens_median, maxf(s.zone_pressure[(4 if lg else 3) * 4 + 2], seg[3]) + s.edema * 0.08 + s.compartment * 0.3, dt)
	s.sens_ulnar = _nerve(s.sens_ulnar, maxf(s.zone_pressure[3 * 4 + 3], s.zone_pressure[4 * 4 + 3]) + s.compartment * 0.2, dt)
	s.sens_radial = _nerve(s.sens_radial, maxf(s.zone_pressure[1], s.zone_pressure[16]) if lg else maxf(s.zone_pressure[3 * 4 + 1], s.zone_pressure[2 * 4 + 1]), dt)
	s.motor = clampf(minf(s.sens_median, s.sens_ulnar) * 0.55 + 0.45 - s.compartment * 0.35, 0.0, 1.0)

	# --- fractuur
	s.fracture.step(dt, d, s.support, b.stress, float(s.traits["bone_quality"]), SimUtil.noise(s.seed_value, "load/%d" % int(d * 4.0)))
	s.hematoma = SimUtil.sat((0.35 + 0.5 * s.case_def.fracture.soft_tissue) * (minf(1.0, s.hours / 60.0) if s.hours < 60.0 else exp(-(s.hours - 60.0) / 170.0)) + (0.12 if s.hours < 10.0 else 0.0))

	# --- pijn, slaap, comfort
	var skin_max: float = 0.0
	for x: float in s.skin_dose:
		skin_max = maxf(skin_max, x)
	s.analgesia = 0.30 * (0.45 + 0.55 * s.instruct("pijnstilling") * s.adherence)
	var move_pain: float = (1.0 if s.fracture.is_fracture() else 0.12 + 0.55 * s.case_def.fracture.soft_tissue) * (1.0 - s.fracture.callus) * (1.0 - 0.72 * s.support) * (0.42 + 0.4 * b.stress)
	var raw: float = (0.17 if s.fracture.is_fracture() else 0.10) * (1.0 - s.fracture.callus) + move_pain + s.edema * 0.22 + SimUtil.over(s.constriction, 0.22) * 0.75 + skin_max * 0.38 + s.compartment * 0.75 + (0.16 if s.fracture.is_fracture() and not s.fracture.reduced and d < 2.0 else 0.0)
	var pt: float = SimUtil.sat(raw * (0.68 + 0.6 * float(s.traits["pain_sensitivity"])) * (1.0 + 0.2 * s.anxiety) - s.analgesia * (1.0 - s.compartment * 0.8))
	s.pain = lerpf(s.pain, pt, SimUtil.sat(dt / 1.5))
	var a: AidDefinition = GameDatabase.aid(s.aid) if s.aid != &"" else null
	if a != null and b.aid_worn:
		s.aid_hours += dt
		s.neck_strain = SimUtil.sat(s.neck_strain + a.neck_load * dt * 0.012 * (SimUtil.sat(absf(s.crutch_cm) / 7.0) * 5.0 if s.profile.leg else 1.0) - (0.004 * dt if s.profile.leg else 0.0))
	else:
		s.neck_strain = maxf(0.0, s.neck_strain - 0.012 * dt)
	var itch: float = (0.05 if st.waterproof else 0.12) if sm.present and d > 6.0 else 0.0
	s.comfort = lerpf(s.comfort, SimUtil.sat(1.0 - s.pain * 0.7 - s.neck_strain * 0.25 - s.wetness * 0.3 - itch - (0.10 if sm.hard and sm.joint_fixed else 0.0) - (0.08 if sm.distal_limit > 0.004 and sm.present else 0.0)), dt / 8.0)
	if b.asleep:
		s.sleep = lerpf(s.sleep, SimUtil.sat(1.0 - s.pain * 0.85 - s.anxiety * 0.2 - (a.sleep_discomfort if a != null and b.aid_worn else 0.0)), dt / 10.0)

	# --- functie
	var k: float = prm.stiffness_per_day * dt / 24.0
	var block: float = 0.8 if sm.present and sm.distal_limit > 0.002 else 0.0
	var use: float = b.exercise if sm.hard else maxf(b.exercise, 0.5 * s.fracture.callus)   # zonder gips oefent gewoon gebruik de vingers
	s.finger_mobility = clampf(s.finger_mobility + k * (use * 3.2 * (1.0 - block) - 1.0 - s.edema * 1.1 - s.pain * 0.7 - block * 1.4), 0.15, 1.0)
	if rom == &"rom_enkel":   # hoe meer de enkel mag bewegen, hoe minder stijf
		s.wrist_mobility = clampf(s.wrist_mobility + k * (sqrt(free) * 2.4 * (0.4 + b.exercise) - 0.7), 0.18, 1.0); s.atrophy = SimUtil.sat(s.atrophy + prm.atrophy_per_day * dt / 24.0 * (0.7 - free))
	elif sm.hard and rom == &"":
		s.wrist_mobility = maxf(0.18, s.wrist_mobility - k * 0.9)
		s.atrophy = SimUtil.sat(s.atrophy + prm.atrophy_per_day * dt / 24.0 * (1.2 - 0.6 * b.exercise) * (0.7 if st.sole else 1.0))
	else:
		s.wrist_mobility = minf(1.0 - 0.35 * s.fracture.malalignment(), s.wrist_mobility + k * (0.9 if sm.rigid_present else 1.5) * s.fracture.callus * (0.4 + b.exercise))
		s.atrophy = maxf(0.0, s.atrophy - prm.atrophy_per_day * 0.7 * dt / 24.0 * s.fracture.callus)
	s.shoulder_mobility = clampf(s.shoulder_mobility + k * ((-1.5 * a.shoulder_restriction if a != null and b.aid_worn else 0.35) + b.shoulder_exercise * 1.5 * (0.4 if a != null and b.aid_worn else 1.0)), 0.3, 1.0)

	# lang gips of duimgips: ook het gewricht dat meedoet wordt stijf; daarna komt het langzaam terug
	var far: bool = sm.hard and sm.joint_fixed or rom in [&"rom_knie", &"rom_elleboog"] and free < 0.05; var thumb: bool = sm.hard and st.thumb_fixed()
	s.joint_mobility = maxf(0.35, s.joint_mobility - k * 0.8) if far else clampf(s.joint_mobility + k * (sqrt(free) * 2.4 * (0.4 + b.exercise) - 0.6), 0.35, 1.0) if rom in [&"rom_knie", &"rom_elleboog"] else minf(1.0, s.joint_mobility + k * (0.8 + b.exercise))
	s.thumb_mobility = maxf(0.35, s.thumb_mobility - k * 0.8) if thumb else minf(1.0, s.thumb_mobility + k * (0.8 + b.exercise))

	# --- gedrag en beleving
	s.anxiety = clampf(lerpf(s.anxiety, SimUtil.sat(float(s.traits["anxiety"]) * (1.25 - s.trust * 0.7) + s.pain * 0.3 - s.instruct("alarmsignalen") * 0.12), dt / 24.0), 0.0, 1.0)
	s.adherence = lerpf(s.adherence, SimUtil.sat(0.22 + 0.42 * float(s.traits["conscientiousness"]) + 0.32 * s.trust + 0.12 * float(s.traits["health_literacy"]) - 0.12 * (1.0 - s.comfort) - 0.004 * d), dt / 24.0)
	s.self_care = lerpf(s.self_care, SimUtil.sat(0.92 + (0.07 * s.stairs if s.aid == &"krukken" else 0.0) - s.pain * 0.5 - (a.adl_penalty if a != null and b.aid_worn else 0.0) - (0.18 if sm.rigid_present else 0.0) - (0.12 if far else 0.0) - (0.08 if thumb else 0.0) - (1.0 - s.joint_mobility) * 0.15 - (1.0 - s.thumb_mobility) * 0.12 - (1.0 - s.finger_mobility) * 0.3), dt / 12.0)
	s.functional_recovery = SimUtil.sat(s.fracture.callus * (0.34 * s.wrist_mobility + 0.26 * s.finger_mobility + 0.12 * s.shoulder_mobility + 0.18 * (1.0 - s.atrophy) + 0.10 * (1.0 - s.pain)) - 0.22 * s.fracture.malalignment())

	# --- aandrang om contact op te nemen (de patient interpreteert klachten zelf)
	var alarm: float = maxf(maxf(1.0 - s.perfusion, (1.0 - minf(s.sens_median, minf(s.sens_ulnar, s.sens_radial))) * 0.95), maxf(s.compartment, SimUtil.over(s.pain, 0.5) * 1.5))
	alarm = maxf(alarm, skin_max * 0.75)
	var known: float = s.instruct("alarmsignalen")
	s.contact_drive = SimUtil.sat(alarm * (0.62 + 0.75 * known + 0.18 * float(s.traits["anxiety"])))

static func _nerve(v: float, p: float, dt: float) -> float:
	var prm: SimParameters = GameDatabase.params()
	var e: float = SimUtil.over(p, prm.nerve_tolerance)
	return clampf(v + (-e * prm.nerve_dose_rate if e > 0.0 else prm.nerve_recovery) * dt, 0.0, 1.0)

## Samen oefenen in de gipskamer: klein effect, een keer per bezoek. Te vroeg oefenen doet pijn. Getallen zijn bedacht (zie nieuwe_plekken_getallen).
static func practise(s: PatientState) -> Dictionary:
	var kid: bool = s.fracture.child(); var early: bool = s.fracture.is_fracture() and not s.fracture.operated and s.fracture.callus < 0.5
	if early:
		s.pain = SimUtil.sat(s.pain + 0.10); s.trust = SimUtil.sat(s.trust - 0.04); s.log_event("oefenen", "Te vroeg geoefend: de breuk is nog niet vast en het deed pijn.", {"vroeg": true})
		return {"ok": false, "zegt": "Au! Dat doet echt pijn." if kid else "Au, dat voelt helemaal niet goed."}
	var before: float = s.wrist_mobility; var again: bool = s.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "oefenen" and float(e["h"]) >= s.hours - 3.0)
	if not again:
		s.wrist_mobility = minf(1.0, s.wrist_mobility + 0.02); s.finger_mobility = minf(1.0, s.finger_mobility + 0.02); s.joint_mobility = minf(1.0, s.joint_mobility + 0.02); s.thumb_mobility = minf(1.0, s.thumb_mobility + 0.02)
		s.trust = SimUtil.sat(s.trust + 0.03); s.adherence = SimUtil.sat(s.adherence + 0.04); s.log_event("oefenen", "Samen geoefend: rustig buigen en strekken, niet door de pijn heen.")
	return {"ok": true, "zegt": ("Het voelt raar, een beetje stijf." if kid else "Het is nog behoorlijk stijf, maar het lukt.") if before < 0.7 else "Dat gaat al best goed."}
