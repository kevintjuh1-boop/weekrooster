class_name PatientState
extends RefCounted
## De WERKELIJKE interne toestand van de patient. De speler ziet deze nooit direct;
## alleen ClinicalAssessment vertaalt hem (met onzekerheid) naar bevindingen.

const FLOATS: PackedStringArray = ["hours", "pain", "edema", "perfusion", "sens_median", "sens_ulnar", "sens_radial", "motor", "compartment", "macerat",
	"finger_mobility", "wrist_mobility", "shoulder_mobility", "atrophy", "comfort", "sleep", "self_care", "stairs", "adherence", "anxiety", "trust", "neck_strain",
	"wetness", "settle", "support", "looseness", "constriction", "hematoma", "analgesia", "functional_recovery", "contact_drive", "aid_hours", "fixed_hours", "joint_hours", "crutch_cm", "joint_mobility", "thumb_mobility", "burden", "rom_hours", "rom_over"]

var case_def: PatientCase
var seed_value: int = 0
var limb_key: String = ""           ## bij een zware val: welk ledemaat dit is (HeavyFall.LIMBS)
var group_seed: int = 0
var group_limbs: PackedStringArray = PackedStringArray()
var burden: float = 0.0             ## extra belasting doordat een ander ledemaat niet meedoet (krukken met een zere arm)
var generated: bool = false         ## casus is met CaseGenerator uit seed_value gemaakt
var start_hour: float = 10.0        ## kloktijd bij binnenkomst

var hours: float = 2.0              ## uren sinds trauma
var pain: float = 0.6
var edema: float = 0.28
var perfusion: float = 1.0
var sens_median: float = 1.0
var sens_ulnar: float = 1.0
var sens_radial: float = 1.0
var motor: float = 1.0
var compartment: float = 0.0
var macerat: float = 0.0
var finger_mobility: float = 0.9
var wrist_mobility: float = 0.5
var shoulder_mobility: float = 1.0
var atrophy: float = 0.0
var comfort: float = 0.5
var sleep: float = 0.6
var self_care: float = 0.6
var stairs: float = 0.0                ## 1 = heeft de trap geoefend met krukken
var adherence: float = 0.6
var anxiety: float = 0.4
var trust: float = 0.5
var neck_strain: float = 0.0
var wetness: float = 0.0
var settle: float = 0.0
var support: float = 0.0
var looseness: float = 1.0
var constriction: float = 0.0
var hematoma: float = 0.35
var analgesia: float = 0.0
var functional_recovery: float = 0.0
var contact_drive: float = 0.0
var aid_hours: float = 0.0
var crutch_cm: float = 0.0            ## afwijking van de greephoogte t.o.v. de pols (0 = goed afgesteld)
var joint_mobility: float = 1.0      ## elleboog (arm) of knie (been); alleen een lang gips zet die vast
var thumb_mobility: float = 1.0
var fixed_hours: float = 0.0         ## uren met een hard verband om
var rom_hours: float = 0.0           ## uren met een scharnierbrace
var rom_over: float = 0.0            ## waarvan ruimer ingesteld dan de arts had afgesproken
var joint_hours: float = 0.0            ## waarvan met elleboog of knie erbij

var skin_dose: PackedFloat32Array = PackedFloat32Array()
var zone_pressure: PackedFloat32Array = PackedFloat32Array()
var zone_peak: PackedFloat32Array = PackedFloat32Array()   ## hoogste druk per zone in het hele traject (nabespreking)
var skin_stage: PackedByteArray = PackedByteArray()      ## 0 gaaf,1 roodheid,2 irritatie,3 blaar,4 drukplek
var fracture: FractureSystem
var profile: LimbProfile
var cast: CastLayerSystem
var aid: StringName = &""
var instructions: Dictionary = {}      ## sleutel -> begrip 0..1
var complications: Dictionary = {}     ## naam -> {start, ernst, oorzaak}
var timeline: Array[Dictionary] = []
var images: Array[Dictionary] = []
var traits: Dictionary = {}
var summary: PressureSimulation.Summary
var _summary_rev: int = -1

static func create(c: PatientCase, s: int) -> PatientState:
	var p: PatientState = PatientState.new()
	p.case_def = c; p.seed_value = s
	p._load_profile(c.fracture.kind == "breuk" and InjurySites.high(c.fracture.site))   # dan onderzoek je ook elleboog of knie zelf
	p.cast = CastLayerSystem.new(p.profile, CastState.new(p.profile.nt * p.profile.na))
	p.fracture = FractureSystem.from_definition(c.fracture)
	p.skin_dose.resize(LimbProfile.ZONE_COUNT); p.zone_pressure.resize(LimbProfile.ZONE_COUNT); p.zone_peak.resize(LimbProfile.ZONE_COUNT); p.skin_stage.resize(LimbProfile.ZONE_COUNT)
	for k: String in ["skin_fragility", "bone_quality", "anxiety", "pain_sensitivity", "conscientiousness", "health_literacy", "activity_drive"]:
		p.traits[k] = clampf(float(c.get(k)) + SimUtil.noise(s, "trait/" + k) * 0.08, 0.02, 0.98)
	p.anxiety = p.traits["anxiety"]; p.adherence = p.traits["conscientiousness"]
	p.pain = (0.45 if p.fracture.is_fracture() else 0.16 + 0.38 * c.fracture.soft_tissue) + 0.3 * float(p.traits["pain_sensitivity"])
	p.perfusion = 1.0 - p.kink()
	p.refresh_summary()
	return p

func _load_profile(extended: bool) -> void:
	profile = LimbProfile.load_model(case_def.model, extended)
	profile.set_break(case_def.fracture)

## Kort (onderarm/onderbeen) of lang (over elleboog/knie). Kan alleen zolang er niets om zit.
func set_long(on: bool) -> bool:
	if on == profile.long: return true
	if not cast.state.is_empty(): return false
	_load_profile(on); cast.profile = profile; cast.remove_all(); refresh_summary(); return profile.long == on

func refresh_summary() -> PressureSimulation.Summary:
	if _summary_rev != cast.revision or summary == null:
		summary = PressureSimulation.summarize(profile, cast); _summary_rev = cast.revision
	return summary

## Een ernstig scheef, sterk gezwollen botuiteinde kan een bloedvat afknijpen tot het is rechtgezet.
func kink() -> float:
	var f: FractureDefinition = case_def.fracture
	if not fracture.is_fracture() or InjurySites.has(f.site) or fracture.reduced or f.dorsal_angulation < 23.0 or f.soft_tissue < 0.55: return 0.0
	return GameDatabase.params().fracture_kink * minf(1.0, 0.8 + (f.dorsal_angulation - 23.0) * 0.05)

## Een breuk in dit handwortelbotje is op de eerste foto's vaak nog niet te zien; na ruim een week wel, doordat de breukrand oplost.
func occult() -> bool:
	return fracture.is_fracture() and &"scafoid" in [profile.site, profile.extra_site] and hours < 9.0 * 24.0 and InjuryLibrary.roll(seed_value, "verborgen") < 0.75

## Kleding, loopje en dergelijke horen bij de persoon, niet bij het ledemaat.
func person_seed() -> int: return seed_value if limb_key == "" else group_seed

func day() -> float:
	return hours / 24.0

func clock() -> float:
	return fposmod(start_hour + hours - 2.0, 24.0)

func log_event(kind: String, text: String, data: Dictionary = {}) -> void:
	timeline.append({"h": hours, "kind": kind, "text": Words.fit(text, profile != null and profile.leg), "data": data})

func instruct(key: String) -> float:
	return float(instructions.get(key, 0.0))

func worst_skin() -> int:
	var w: int = 0
	for x: int in skin_stage:
		w = maxi(w, x)
	return w

func finish_cast() -> void:
	cast.state.edema_at_application = edema
	cast.state.applied_hour = hours
	settle = 0.0; wetness = 0.0
	refresh_summary()

func to_dict() -> Dictionary:
	var f: Dictionary = {}
	for k: String in FLOATS:
		f[k] = get(k)
	return {"limb": limb_key, "gseed": group_seed, "limbs": Array(group_limbs), "case": String(case_def.id), "seed": seed_value, "gen": generated, "gv": 2, "inj": String(case_def.fracture.injury), "start": start_hour, "f": f, "dose": SimUtil.pack_f32(skin_dose), "zp": SimUtil.pack_f32(zone_pressure), "zpk": SimUtil.pack_f32(zone_peak), "stage": SimUtil.pack_u8(skin_stage),
		"fracture": fracture.to_dict(), "cast": cast.state.to_dict(), "long": profile.long, "aid": String(aid), "instr": instructions, "compl": complications, "timeline": timeline, "images": images, "traits": traits}

static func from_dict(d: Dictionary) -> PatientState:
	if String(d.get("limb", "")) != "": return _fill(HeavyFall.create(StringName(d["case"]), int(d["gseed"]), d["limb"], PackedStringArray(d["limbs"])), d)
	var c: PatientCase = GameDatabase.patient_case(StringName(d["case"]))
	if d.get("gen", false):
		c = CaseGenerator.generate(c, int(d["seed"]), String(d["inj"]) if d.has("gv") else "oud")
	var p: PatientState = PatientState.create(c, int(d["seed"]))
	p.generated = d.get("gen", false); return _fill(p, d)

static func _fill(p: PatientState, d: Dictionary) -> PatientState:
	p.start_hour = d["start"]
	for k: String in FLOATS:
		if d["f"].has(k): p.set(k, float(d["f"][k]))
	p.skin_dose = SimUtil.unpack_f32(d["dose"]); p.zone_pressure = SimUtil.unpack_f32(d["zp"]); p.zone_peak = SimUtil.unpack_f32(d["zpk"]) if d.has("zpk") else p.zone_pressure.duplicate(); p.skin_stage = SimUtil.unpack_u8(d["stage"])
	p.skin_dose.resize(LimbProfile.ZONE_COUNT); p.zone_pressure.resize(LimbProfile.ZONE_COUNT); p.zone_peak.resize(LimbProfile.ZONE_COUNT)   # oudere opslag kent minder zones
	p.skin_stage.resize(LimbProfile.ZONE_COUNT); p.set_long(d.get("long", false))
	p.fracture.load_dict(d["fracture"]); p.cast.state = CastState.from_dict(d["cast"]); p.cast.revision += 1
	p.aid = StringName(d["aid"]); p.instructions = d["instr"]; p.complications = d["compl"]; p.traits = d["traits"]
	p.timeline.assign(d["timeline"]); p.images.assign(d["images"])
	p.refresh_summary()
	return p
