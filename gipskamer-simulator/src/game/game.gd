class_name Game
extends Node3D
## Regie: wereld, speler, patienten, consulten en schermen.

var settings: GameSettings = GameSettings.new()
var session: Session
var hospital: Hospital
var env: WorldEnv
var player: PlayerController
var hud: Hud
var bench: Workbench
var sfx: Sfx
var radiology: RadiologySystem
var actor: PatientActor
var doctor: Character
var visitors: Array[Character] = []
var parent: Character                       ## ouder die met een kind meekomt
var seats: Dictionary = {}                 ## patient-index -> {who, seat}: zichtbare wachtenden
var dialogue: PatientDialogue
var view: Control
var view_name: String = ""
var playing: bool = false
var busy: bool = false
var in_bench: bool = false
var voice: VoiceBank
var _body: StaticBody3D
var _arm: StaticBody3D
var _menu_cam: Camera3D
var _armrest: Node3D
var _armrest_x: float = 0.0
var _armrest_z: float = 0.0
var _legrest: Node3D
var _goal_clock: float = 0.0
var guard: StartGuard = StartGuard.new()
var auto_quality: AutoQuality = AutoQuality.new()
var ready_done: bool = false
var loading: LoadingScreen

## Opstarten in stappen: na elke stap krijgt het venster de beurt, anders meldt Windows dat het spel niet reageert.
func _ready() -> void:
	set_process(false); set_process_unhandled_input(false); set_process_input(false); loading = LoadingScreen.new(); add_child(loading); guard.begin(); loading.stepped.connect(guard.mark); await loading.breathe(true); await loading.breathe(true)
	_input_map(); settings.load_file()
	if guard.crashed(): StartGuard.make_safe(settings); settings.save_file()
	settings.apply_window(); await loading.step("Modellen en texturen laden...", 0.02); await loading.load_files(0.02, 0.55); GameDatabase.materials(); GameDatabase.aids(); GameDatabase.params()   # vooraf: achtergrondtaken mogen niets van schijf laden
	_menu_cam = Camera3D.new(); _menu_cam.fov = 58.0; add_child(_menu_cam); _menu_cam.look_at_from_position(Vector3(2.1, 1.65, -2.0), Vector3(5.3, 0.95, -5.6)); _menu_cam.current = true
	await loading.step("Ziekenhuis inrichten...", 0.58); hospital = Hospital.new(); add_child(hospital); await hospital.build(loading)
	await loading.step("Licht instellen...", 0.72); env = WorldEnv.new(); add_child(env); env.tier = _tier_arg(int(settings.v["beeld/niveau"])); env.build(hospital)
	await loading.step("Geluid klaarzetten...", 0.80); sfx = Sfx.new(); add_child(sfx); voice = VoiceBank.new(); add_child(voice); UiKit.on_click = func() -> void: sfx.play("knop", Vector3.INF, -4.0)
	hospital.door_moved.connect(func(p: Vector3, opening: bool) -> void: if playing: sfx.play("deur_open" if opening else "deur_dicht", p, -8.0, 0.03))
	player = PlayerController.new(); add_child(player); player.position = hospital.marker("mk_spawn") + Vector3(0, 0.05, 0); player.face(PI * 0.0, -0.1); _menu_cam.current = true
	await loading.step("Werkplek klaarzetten...", 0.84); bench = Workbench.new(); add_child(bench); await loading.breathe(); hud = Hud.new(); add_child(hud); hud.setup(self); await loading.breathe(); radiology = RadiologySystem.new(); add_child(radiology)
	player.focus_changed.connect(func(l: String) -> void: hud.cross.label = l); player.interacted.connect(_interact); player.footstep.connect(func() -> void: sfx.play("stap%d" % (randi() % 6), player.global_position, -9.0, 0.08))
	bench.finding.connect(hud.add_finding); bench.message.connect(hud.notify_text); bench.speech.connect(_speech); bench.changed.connect(func() -> void: if in_bench: hud.options())
	await loading.step("Mensen binnenlaten...", 0.88); await _people(); _colliders()
	if not OS.get_cmdline_user_args().has("vlug"): await _warm_up()
	await loading.step("Instellingen toepassen...", 0.97); _load_settings(); sfx.loop("ruimte", true, -14.0)
	_armrest = hospital.find_child("prop_gipstafel*", true, false) as Node3D
	if _armrest != null: _armrest_x = _armrest.position.x; _armrest_z = _armrest.position.z
	_make_legrest(); open_view("menu"); set_process(true); set_process_unhandled_input(true); set_process_input(true); ready_done = true; guard.mark("In het menu"); await loading.finish()

## Beensteun: verstelbaar kussen onder de knie, zodat onderbeen en voet rondom vrij zijn.
func _make_legrest() -> void:
	_legrest = Node3D.new(); add_child(_legrest); _legrest.visible = false
	var part: Callable = func(m: Mesh, at: Vector3, mat: String) -> void:
		var n: MeshInstance3D = MeshInstance3D.new(); n.mesh = m; n.position = at; n.material_override = MaterialLibrary.get_material(mat); _legrest.add_child(n)
	var c: CapsuleMesh = CapsuleMesh.new(); c.radius = 0.045; c.height = 0.24; part.call(c, Vector3.ZERO, "vinyl"); (_legrest.get_child(0) as Node3D).rotation.z = PI * 0.5
	var b: BoxMesh = BoxMesh.new(); b.size = Vector3(0.22, 0.02, 0.09); part.call(b, Vector3(0, -0.045, 0), "steel")
	var y: CylinderMesh = CylinderMesh.new(); y.top_radius = 0.016; y.bottom_radius = 0.016; y.height = 0.40; part.call(y, Vector3(0, -0.24, 0), "steel")
	var f: CylinderMesh = CylinderMesh.new(); f.top_radius = 0.15; f.bottom_radius = 0.16; f.height = 0.02; part.call(f, Vector3(0, -0.45, 0), "steel")

func _place_legrest() -> void:
	var on: bool = actor != null and state() != null and state().profile.leg and actor._leg_k > 0.97 and actor.sitting
	if on and not _legrest.visible:
		var k: Vector3 = actor.global_transform * (actor.pose.pos("lowerleg01." + state().profile.side) + Vector3(0, 0, -0.02)); _legrest.global_position = k - Vector3(0, 0.112, 0); _legrest.rotation.y = actor.rotation.y
		if actor.lying: _legrest.global_position.y = 0.777 + (k.y - 0.055 - 0.777) * 0.5; _legrest.scale = Vector3(1.0, maxf(0.6, (k.y - 0.055 - 0.777) / 0.09), 1.6)
		else: _legrest.scale = Vector3.ONE
		for i: int in range(1, 4): (_legrest.get_child(i) as Node3D).visible = not actor.lying
		for i: int in range(2, 4): (_legrest.get_child(i) as Node3D).position.y = -0.055 - (_legrest.position.y - 0.065) * 0.5 if i == 2 else 0.01 - _legrest.position.y
		((_legrest.get_child(2) as MeshInstance3D).mesh as CylinderMesh).height = _legrest.position.y - 0.065
	_legrest.visible = on

## Opstartoptie: -- niveau=0..3 (gaat voor de opgeslagen instelling)
func _tier_arg(d: int) -> int:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("niveau="): return int(a.get_slice("=", 1))
	return d

func _input_map() -> void:
	for k: Array in [["forward", KEY_W, KEY_UP], ["back", KEY_S, KEY_DOWN], ["left", KEY_A, KEY_LEFT], ["right", KEY_D, KEY_RIGHT], ["run", KEY_SHIFT, 0], ["interact", KEY_E, 0]]:
		if not InputMap.has_action(k[0]):
			InputMap.add_action(k[0])
			for c: int in [k[1], k[2]]:
				if c != 0:
					var e: InputEventKey = InputEventKey.new(); e.physical_keycode = c as Key; InputMap.action_add_event(k[0], e)

## Laat de videokaart alles een keer tekenen achter het laadscherm. Anders staat het spel stil bij de eerste patient of de eerste rol gips.
func _warm_up() -> void:
	await loading.step("Beeld voorbereiden (dit duurt de eerste keer het langst)...", 0.92)
	var home: Transform3D = _menu_cam.global_transform; var eye: Vector3 = hospital.marker("mk_spawn") + Vector3(0, 1.65, 0)
	for a: float in [0.0, 1.57, 3.14, 4.71]: _menu_cam.global_transform = Transform3D(Basis(Vector3.UP, a), eye); await loading.breathe(true)
	_menu_cam.global_transform = home
	for id: StringName in [&"henk_mulder", Session.CASES[Session.CASES.size() - 1]] as Array[StringName]:
		var s: PatientState = PatientState.create(GameDatabase.patient_case(id), 1); var a: PatientActor = PatientActor.new(); add_child(a); a.setup(s)
		a.global_position = _menu_cam.global_position - _menu_cam.global_basis.z * 2.2 - Vector3(0, 1.0, 0); a.set_process(false)
		var parts: Array[Node] = a.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return (m as MeshInstance3D).visible)
		for m: Node in parts: (m as MeshInstance3D).visible = false
		for m: Node in parts: (m as MeshInstance3D).visible = true; await loading.breathe(true)
		var p: LimbProfile = s.profile
		if id == &"henk_mulder":
			for mat: StringName in [&"tricot", &"watten", &"kunststof", &"kalkgips", &"softcast", &"zwachtel"] as Array[StringName]:
				s.cast.place_splint(mat, 0.0, 1.5, p.t0 + 0.05, p.t_mcp - 0.02, 0.0); a.cast_view.rebuild_all(); await loading.breathe(true)
		a.queue_free(); await loading.breathe(true)

func _people() -> void:
	doctor = _person(&"arts_yilmaz", "mk_arts", false); _tag(doctor, "arts", "Overleggen met dokter Yilmaz", 1.6); await loading.breathe(true)
	visitors.append(_person(&"bezoeker_joost", "mk_bezoeker1", true)); await loading.breathe(true); visitors.append(_person(&"bezoeker_mevr_bos", "mk_bezoeker2", true))

func _person(m: StringName, mk: String, sit_down: bool, outfit: Dictionary = {}, hair: Color = Color(0, 0, 0, 0)) -> Character:
	var c: Character = Character.new(); add_child(c); c.set_manner(hash([m, mk])); c.outfit = outfit; c.hair_own = hair; c.cloth_tint = PatientActor.tint_of(m); c.load_model(m); c.global_transform = hospital.markers.get(mk, Transform3D.IDENTITY)
	if sit_down: c.sit()
	else: c.stand()
	c.look_target = player.cam; return c

func _tag(n: Node3D, id: String, text: String, h: float) -> StaticBody3D:
	var b: StaticBody3D = StaticBody3D.new(); b.collision_layer = 2; b.collision_mask = 0; b.set_meta("interact", id); b.set_meta("label", text); var s: CollisionShape3D = CollisionShape3D.new(); var c: CapsuleShape3D = CapsuleShape3D.new(); c.radius = 0.24; c.height = h; s.shape = c; s.position.y = h * 0.5; b.add_child(s); n.add_child(b); return b

func _colliders() -> void:
	_body = _tag(self, "praten", "Praten", 1.0); _arm = StaticBody3D.new(); _arm.collision_layer = 2; _arm.collision_mask = 0; _arm.set_meta("interact", "arm"); _arm.set_meta("label", "Arm onderzoeken en behandelen"); var s: CollisionShape3D = CollisionShape3D.new(); var b: BoxShape3D = BoxShape3D.new(); b.size = Vector3(0.22, 0.20, 0.42); s.shape = b; _arm.add_child(s); add_child(_arm); _body.position.y = -50.0; _arm.position.y = -50.0

func _lid(i: int) -> StaticBody3D:
	var b: StaticBody3D = StaticBody3D.new(); b.collision_layer = 2; b.collision_mask = 0; b.set_meta("interact", "lid_%d" % i); var s: CollisionShape3D = CollisionShape3D.new(); var x: BoxShape3D = BoxShape3D.new(); x.size = Vector3(0.20, 0.22, 0.26); s.shape = x; b.add_child(s); add_child(b); return b

func state() -> PatientState:
	return session.patients[session.current] if session != null and session.current >= 0 else null

func topics() -> Array[Dictionary]:
	var k: String = session.visit.kind; var r: Array[Dictionary] = []
	for p: String in (["intake", "behandeling"] if k == "intake" else ["spoed"] if k == "spoed" else ["controle"]):
		for t: Dictionary in dialogue.topics(p):
			if not r.has(t): r.append(t)
	return r

# ------------------------------------------------------------------ sessie
func new_game(m: Session.Mode, fall: bool = false) -> void:
	guard.mark("Nieuw spel: " + Session.MODE_NAMES[m]); _drop_actor(); busy = false; session = Session.create(m, int(Time.get_unix_time_from_system()) % 99991)
	match m:
		Session.Mode.TRAINING:
			if fall: session.add_fall(HeavyFall.PEOPLE[session.seed_value % HeavyFall.PEOPLE.size()], session.seed_value, 0.0)
			else: session.add_patient(Session.CASES[session.seed_value % Session.CASES.size()], session.seed_value, 0.0, true)
		Session.Mode.CAREER:
			session.fill_day()
		Session.Mode.SANDBOX:
			for i: int in Session.CASES.size(): session.add_patient(Session.CASES[i], session.seed_value + i, 0.25 * i, true)
			session.add_fall(HeavyFall.PEOPLE[session.seed_value % HeavyFall.PEOPLE.size()], session.seed_value + 77, 2.25)
		Session.Mode.EXAM: session.add_patient(Session.CASES[session.seed_value % Session.CASES.size()], session.seed_value, 0.0, true)
	bench.training = m == Session.Mode.TRAINING or m == Session.Mode.SANDBOX; playing = true; close_view(); player.position = hospital.marker("mk_spawn") + Vector3(0, 0.05, 0); player.face(0.0, -0.12); _clear_seats()
	if m == Session.Mode.CAREER: _fill_seats(3); open_view("balie")
	else: call_next(true)

## Wachtenden zitten echt in de wachtkamer. Hooguit max_new erbij per keer, dat scheelt haperen.
const SEATS: Array[Array] = [[2, Vector3(1.28, 0, 0)], [1, Vector3(0, 0, -1.24)], [2, Vector3(-1.28, 0, 0)], [1, Vector3(0, 0, 1.24)], [2, Vector3(1.92, 0, 0)], [2, Vector3(0.64, 0, 0)]]

func _clear_seats() -> void:
	for i: int in seats: (seats[i]["who"] as Node).queue_free()
	seats.clear()

func _fill_seats(max_new: int = 1) -> void:
	if session == null: return
	var want: Array[int] = []
	for a: Session.Appointment in session.waiting(bench.minutes / 60.0):
		if session.patients[a.patient].limb_key == "": want.append(a.patient)   # een zware val ligt op de spoedeisende hulp
	for i: int in seats.keys():
		if not want.has(i): (seats[i]["who"] as Node).queue_free(); seats.erase(i)
	for i: int in want:
		if seats.has(i) or max_new <= 0: continue
		var used: Array = seats.values().map(func(d: Dictionary) -> int: return d["seat"]); var n: int = 0
		while used.has(n): n += 1
		if n >= SEATS.size(): return
		max_new -= 1; var s: PatientState = session.patients[i]; var c: Character = _person(s.case_def.model, "mk_bezoeker%d" % int(SEATS[n][0]), true, Wardrobe.of(s), Identity.hair(s.case_def, s.person_seed()) if s.generated else Color(0, 0, 0, 0)); c.position += SEATS[n][1] as Vector3
		for m: String in c.meshes:
			if m in ["skelet"] or s.profile.bone_map.has(m) or m.begins_with("spieren"): (c.meshes[m] as MeshInstance3D).visible = false
		c.expression["pijn"] = clampf(s.pain - 0.25, 0.0, 0.9); c.expression["zorgen"] = clampf(s.anxiety - 0.1, 0.0, 0.8); _tag(c, "wacht_%d" % i, "Vraag hoe het gaat met %s" % s.case_def.patient_name.get_slice(" ", 0), 1.15); seats[i] = {"who": c, "seat": n}

## Ouder loopt mee met een kind en blijft naast de stoel staan.
func _spawn_parent(s: PatientState, seat: Vector3, sx: float) -> void:
	if parent != null: parent.queue_free(); parent = null
	visitors[0].visible = s.case_def.parent_model != &"bezoeker_joost"
	if s.case_def.parent == "": return
	parent = Character.new(); add_child(parent)
	if s.case_def.parent_model == &"ouder_karin": parent.cloth_tint = Color(0.36, 0.46, 0.44); parent.hair_tint = Color(0.50, 0.36, 0.30)
	parent.outfit = Wardrobe.pick(s.seed_value + 5); parent.load_model(s.case_def.parent_model); parent.stand(); parent.look_target = actor; parent.position = Vector3(4.55, 0, 3.4); var p: Character = parent
	parent.walk([Vector3(4.2, 0, 0.9), Vector3(4.2, 0, -1.6), Vector3(seat.x - 0.95 * sx, 0, seat.z + 0.9), Vector3(seat.x - 0.92 * sx, 0, seat.z + 0.12)] as Array[Vector3])
	parent.arrived.connect(func() -> void: if is_instance_valid(p): create_tween().tween_property(p, "rotation:y", p.rotation.y + angle_difference(p.rotation.y, 0.35 * sx), 0.6), CONNECT_ONE_SHOT)

func call_next(skip: bool = false, chosen: Session.Appointment = null) -> void:
	var a: Session.Appointment = chosen if chosen != null else session.next_appointment()
	if a == null or busy: return
	close_view(); busy = true; var mine: Session = session
	if a.at > session.now + 0.02 and not skip:
		var early: Session.Appointment = session.travel(a.at)
		if early != null: a = early
		await hud.blackout(("De telefoon gaat: %s heeft klachten.\n" % session.patients[a.patient].case_def.patient_name.get_slice(" ", 0) if early != null else "") + Session.clock_text(maxf(session.now, a.at)), func() -> void: if early != null: sfx.play("telefoon"))
	if session != mine: return
	session.start_visit(a)
	if session.limbs(session.current).size() > 1 or state().limb_key != "":
		await _load_limbs()
		if session != mine: return
		await hud.blackout("De ambulancedienst brengt %s binnen." % state().case_def.patient_name if a.kind == "intake" else "%s wordt met een rolstoel binnengebracht." % state().case_def.patient_name, func() -> void: if session == mine: _spawn_patient(); seat_now(), 1.4)
		if session != mine: return
		_speech(_greeting(), 3.5)
	else: _spawn_patient()
	busy = false; save_game(true)

var _limb_models: Array[Resource] = []

## Modellen van een zware val pas nu laden, op de achtergrond, zodat het beeld blijft bewegen.
func _load_limbs() -> void:
	var want: PackedStringArray = PackedStringArray()
	for i: int in session.limbs(session.current): want.append("res://assets/models/%s.glb" % session.patients[i].case_def.model)
	_limb_models.clear(); hud.notify_text("De patiënt komt eraan...")
	for p: String in want: ResourceLoader.load_threaded_request(p)
	for p: String in want:
		while ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: await get_tree().process_frame
		_limb_models.append(ResourceLoader.load_threaded_get(p))

func _show_mates() -> void:
	var o: Array[PatientState] = []
	_others.clear()
	for i: int in session.limbs(session.current):
		if i != session.current: o.append(session.patients[i]); _others.append(i)
	for i: int in o.size():
		if i >= _lids.size(): _lids.append(_lid(i))
		_lids[i].set_meta("kort", HeavyFall.NAMES[o[i].limb_key]); _lids[i].set_meta("label", "%s onderzoeken en behandelen" % HeavyFall.NAMES[o[i].limb_key])
	if not o.is_empty(): actor.set_mates(o)

## Verder met een ander gewond ledemaat van dezelfde patient.
func switch_limb(i: int) -> void:
	if busy or actor == null or i == session.current or not session.same(i, session.current): return
	var was: bool = in_bench; var v: String = view_name; var min_: float = bench.minutes; var asked: Dictionary = dialogue.asked
	if v != "": close_view()
	if was: close_bench()
	bench.finish_cast(); session.switch_limb(i); guard.mark("Ander ledemaat: " + String(HeavyFall.NAMES[state().limb_key])); _spawn_patient(); seat_now(); bench.minutes = min_; dialogue.asked = asked
	if was: open_bench()
	if v != "": open_view(v)
	hud.notify_text("Je bent nu bezig met: %s." % String(HeavyFall.NAMES[state().limb_key]).to_lower())

## Wie een vers of vastgezet been heeft, kan niet op de stoel zitten en ligt op het behandelbed.
var _bed: bool = false

func _needs_bed(s: PatientState) -> bool:
	if s.limb_key != "": return session.limbs(session.current).any(func(i: int) -> bool: return session.patients[i].profile.leg)
	return s.profile.leg and (s.pain > 0.42 or s.profile.long)

func _spot() -> Vector3: return hospital.marker("mk_bed" if _bed else "mk_patient")

func _spawn_patient() -> void:
	guard.mark("Patiënt binnenroepen: " + state().case_def.patient_name); _drop_actor(); var s: PatientState = state(); actor = PatientActor.new(); add_child(actor); actor.setup(s); _show_mates(); actor.look_target = player.cam; actor.strained.connect(_on_strained); dialogue = PatientDialogue.new(s); dialogue.visit = session.visit.kind; bench.setup(actor, session, sfx); bench.minutes = 0.0; hospital.walkers = [player, actor]; _fill_seats(0)
	_bed = _needs_bed(s); var seat: Vector3 = _spot(); var sx: float = 1.0 if s.profile.side == "L" else -1.0
	var kid: bool = s.fracture.child()
	if _armrest != null: _armrest.position.x = seat.x + (0.31 if kid else 0.40) * sx if _armrest_x > 1.0 else _armrest_x; _armrest.position.z = _armrest_z - (0.13 if kid else 0.0)
	if _armrest != null: _armrest.visible = not s.profile.leg and not _bed
	_arm.set_meta("label", Words.fit("Arm onderzoeken en behandelen", s.profile.leg)); actor.stand(); actor.position = Vector3(4.2, 0, 2.6)
	if _bed: actor.walk([Vector3(4.2, 0, 0.4), Vector3(4.2, 0, -1.9), Vector3(2.75, 0, -2.9), seat + Vector3(0.80, 0, 0.10)] as Array[Vector3])
	else: actor.walk([Vector3(4.2, 0, 0.4), Vector3(4.2, 0, -2.0), Vector3(seat.x - 0.55 * sx, 0, seat.z + 1.15), Vector3(seat.x - 0.12 * sx, 0, seat.z + 0.62)] as Array[Vector3])
	hud.say("%s komt binnen: %s." % [s.case_def.patient_name, Session.VISITS[session.visit.kind].to_lower()], 3.0)
	actor.arrived.connect(_seat_patient, CONNECT_ONE_SHOT); _spawn_parent(s, seat, sx)
	if parent != null: hospital.walkers.append(parent)
	var ev: Array = s.timeline.filter(func(e: Dictionary) -> bool: return e["kind"] == "volgorde")
	if bench.training and not ev.is_empty() and float(ev[-1]["h"]) >= s.hours - 0.01 and not ev[-1]["data"]["goed"]: hud.notify_text("Let op: in de wachtkamer zit iemand met dringender klachten.")

## Eerst op de rand van het bed, dan draaien en achterover tegen de leuning.
func _to_bed() -> void:
	var a: PatientActor = actor; var b: Vector3 = _spot(); var t: Tween = create_tween(); t.tween_property(a, "rotation:y", a.rotation.y + angle_difference(a.rotation.y, PI * 0.5), 0.6)
	t.tween_callback(func() -> void: a.lying = false; a.seat_h = Character.BED_HIP; a.transition(a.sit)); t.parallel().tween_property(a, "position", b + Vector3(0.22, 0, 0.10), 1.0); t.tween_interval(0.35)
	t.tween_callback(func() -> void: a.lying = true; a.transition(a.sit)); t.parallel().tween_property(a, "position", b, 1.0); t.parallel().tween_property(a, "rotation:y", 0.0, 1.0)
	t.tween_callback(func() -> void: a.set_arm(PatientActor.ArmPose.REST_TABLE); _speech(_greeting(), 3.5))

func _from_bed() -> void:
	var a: PatientActor = actor; var b: Vector3 = _spot(); var t: Tween = create_tween()
	t.tween_callback(func() -> void: a.lying = false; a.seat_h = Character.BED_HIP; a.transition(a.sit)); t.parallel().tween_property(a, "position", b + Vector3(0.22, 0, 0.10), 1.0); t.parallel().tween_property(a, "rotation:y", PI * 0.5, 1.0); t.tween_interval(0.25)
	t.tween_callback(func() -> void: a.seat_h = 0.565; a.transition(a.stand)); t.parallel().tween_property(a, "position", b + Vector3(0.80, 0, 0.10), 1.0)
	await t.finished

func _seat_patient() -> void:
	if _bed: _to_bed(); return
	var seat: Vector3 = hospital.marker("mk_patient"); var t: Tween = create_tween(); t.tween_property(actor, "rotation:y", actor.rotation.y + angle_difference(actor.rotation.y, 0.0), 0.5)
	t.tween_callback(func() -> void: actor.transition(actor.sit)); t.parallel().tween_property(actor, "position", seat, 0.9)
	t.tween_callback(func() -> void: actor.set_arm(PatientActor.ArmPose.SLING if state().aid != &"" and not state().profile.leg else PatientActor.ArmPose.REST_TABLE)); t.tween_callback(func() -> void: if state() != null: _speech(_greeting(), 3.5))

## Zet de patient direct in de stoel (laden, tests).
func seat_now() -> void:
	if parent != null: var sx: float = 1.0 if state().profile.side == "L" else -1.0; parent._path.clear(); parent.stand(); parent.position = hospital.marker("mk_patient") + Vector3(-0.92 * sx, 0, 0.12); parent.rotation.y = 0.35 * sx
	actor._path.clear(); actor.position = _spot(); actor.lying = _bed; actor.rotation.y = 0.0; actor._trans = 1.0; actor.sit(); actor.set_arm(PatientActor.ArmPose.SLING if state().aid != &"" and not state().profile.leg else PatientActor.ArmPose.REST_TABLE, true)

func _greeting() -> String:
	var s: PatientState = state()
	if s.limb_key != "" and session.visit.kind == "intake": return "“Voorzichtig... Het doet overal pijn. Ik weet niet eens wat het ergste is.”" if s.group_limbs.size() > 1 else "“Wat een klap was dat. Voorzichtig, alstublieft.”"
	if session.visit.kind == "intake" and s.fracture.child(): return ["“Hoi. Gaat het pijn doen?”", "“Hallo. Ik ben best wel dapper, hoor.”", "“Krijg ik gips? Mag ik een kleur kiezen?”"][s.seed_value % 3]
	if session.visit.kind == "intake": return ["“Goedemorgen. Ik hoop dat het meevalt.”", "“Hallo. Ik ben bang dat er iets gebroken is.”", "“Dag. Het doet flink zeer, maar misschien stel ik me aan.”", "“Goedendag. Ik weet niet of ik hier wel moet zijn.”"][s.seed_value % 4]
	if s.contact_drive > 0.5: return "“Fijn dat ik zo snel mocht komen. Het gaat niet goed.”"
	return "“Dag, daar ben ik weer.”" if s.trust > 0.4 else "“Hallo. Ik hoop dat het vandaag beter gaat.”"

func _drop_actor() -> void:
	if voice != null: voice.hush()
	if in_bench: close_bench()
	_others.clear()
	if actor != null: actor.queue_free(); actor = null
	if parent != null: parent.queue_free(); parent = null; visitors[0].visible = true
	bench.sling = null; bench.actor = null; hospital.walkers = [player]; _body.position.y = -50.0; _arm.position.y = -50.0

func finish_visit() -> void:
	if session.visit == null or busy: return
	var mine: Session = session; close_view(); bench.finish_cast(); busy = true; var i: int = session.current; var s: PatientState = state(); var followup: bool = session.open_appointments().any(func(a: Session.Appointment) -> bool: return session.same(a.patient, i) and a != session.visit); var dur: float = clampf(bench.minutes / 60.0, 0.25, 2.0)
	actor.set_arm(PatientActor.ArmPose.SLING); _speech("Dank je wel. %s" % ("Tot de volgende keer." if followup else "Ik red me verder wel."), 2.5); session.end_visit(dur); actor.moves.stop()
	if s.limb_key != "":
		await get_tree().create_timer(1.6).timeout; await hud.blackout("%s wordt opgehaald." % s.case_def.patient_name, func() -> void: if session == mine: _drop_actor())
		if session != mine: return
		_limb_models.clear(); _after_visit(i, followup); return
	if actor.lying: await _from_bed()
	else: actor.transition(actor.stand); await get_tree().create_timer(1.1).timeout
	if session != mine: return
	if is_instance_valid(actor) and actor.crutches == null and s.trust > 0.35: actor.moves.wave(); await get_tree().create_timer(1.9).timeout   # gedag zeggen
	if session != mine: return
	if not is_instance_valid(actor): _after_visit(i, followup); return
	actor.walk([Vector3(2.75, 0, -2.9) if _bed else Vector3(3.5, 0, -3.4), Vector3(4.2, 0, -2.0), Vector3(4.2, 0, 0.4)] as Array[Vector3]); var gone: PatientActor = actor
	if parent != null: parent.walk([Vector3(3.9, 0, -3.0), Vector3(4.5, 0, -1.8), Vector3(4.4, 0, 0.8)] as Array[Vector3])
	await get_tree().create_timer(3.5).timeout
	if session != mine: return
	if actor == gone: _drop_actor()
	_after_visit(i, followup)

func _after_visit(i: int, followup: bool) -> void:
	busy = false
	if not followup and session.leave_without_plan(i) == null:
		var d: Dictionary = session.close_patient(i); save_game(true); open_view("debrief", d)
	else: save_game(true); open_view("balie")

func reduce_fracture() -> void:
	var s: PatientState = state(); busy = true
	await hud.blackout(Words.fit("Dokter Yilmaz verdooft de breuk en zet de pols.", s.profile.leg), func() -> void:
		s.fracture.reduce(s.case_def.reduction_quality, s.hours); s.pain = SimUtil.sat(s.pain * 0.6); s.perfusion = maxf(s.perfusion, minf(1.0, s.perfusion + GameDatabase.params().fracture_kink)) if s.constriction < 0.3 else s.perfusion; s.log_event("overleg", "De arts heeft het bot rechtgezet, met verdoving."); bench.minutes += 20.0; actor.sync_state(), 1.6)
	busy = false; hud.notify_text("De breuk is gezet. Maak een controlefoto en kies hoe je hem vastzet.")

## Operatie: de chirurg zet het bot vast. Daarna is het verband eraf en kiest de speler opnieuw.
func operate_fracture() -> void:
	var s: PatientState = state(); busy = true
	await hud.blackout("De patiënt gaat naar de operatiekamer.\nDe chirurg zet het bot vast.", func() -> void:
		s.cast.remove_all(); s.finish_cast(); s.fracture.operate(s.hours); s.pain = SimUtil.sat(s.pain * 0.8); s.edema = SimUtil.sat(s.edema + 0.08); s.constriction = 0.0; s.log_event("operatie", "Geopereerd: het bot is vastgezet met een plaat, schroeven of pennen."); bench.minutes += 90.0; actor.apply_profile(); actor.sync_state(), 2.4)
	busy = false; hud.notify_text("De operatie is goed gegaan. Maak een controlefoto en geef het verband dat nu past.")

func _on_strained() -> void: sfx.play("pijn1", actor.head_point(), -14.0)

## Rustig samen buigen en strekken. De patient laat zien hoe ver het gaat.
## Traplopen met krukken op een oefentrap in de gang. De speler geeft de aanwijzingen.
var stair_set: StairPractice
var _stair_back: Transform3D

func stairs_begin() -> void:
	var s: PatientState = state()
	if s == null or busy or actor == null or actor.crutches == null or stair_set != null: return
	if absf(s.crutch_cm) > 4.0: hud.notify_text("Zet de krukken eerst op de goede hoogte. Op de trap is dat extra belangrijk."); return
	busy = true; var me: Session = session
	await hud.blackout("Naar de oefentrap op de gang", func() -> void:
		if session != me or actor == null or not in_bench: return
		_stair_back = actor.global_transform; actor.grip = 1.0; actor.grip_goal = 1.0; stair_set = StairPractice.new(); add_child(stair_set); stair_set.position = Vector3(8.2, 0, 0.38); stair_set.rotation.y = PI * 0.5
		stair_set.begin(actor); stair_set.stepped.connect(_stair_step); stair_set.finished.connect(_stair_done); bench._focus = Vector3.ZERO; bench._yaw = 2.55; bench._pitch = 0.16; bench._dist = 2.7; hud.options())
	busy = false
	if stair_set != null: _speech("Oei, de trap. Thuis moet ik er ook een op.", 2.6)

func _stair_step(ok: bool) -> void:
	bench.minutes += 0.4; hud.options()
	if ok: sfx.play("stap%d" % (Engine.get_process_frames() % 6), actor.global_position, -6.0); return
	actor.react(0.7); sfx.play("pijn%d" % (Engine.get_process_frames() % 2), actor.head_point(), -4.0); state().trust = SimUtil.sat(state().trust - 0.03)
	hud.notify_text("Zo komt het gewicht op het zere been. Omlaag gaan eerst de krukken en het zere been." if stair_set.down else "Zo komt het gewicht op het zere been. Omhoog gaat eerst het goede been.")

func _stair_done(wrong: int) -> void:
	var s: PatientState = state(); s.stairs = 1.0; s.anxiety = SimUtil.sat(s.anxiety - 0.08); s.trust = SimUtil.sat(s.trust + 0.05); bench.minutes += 3.0
	s.log_event("traplopen", "Traplopen met krukken geoefend%s." % (", zonder fouten" if wrong == 0 else ", %d keer verbeterd" % wrong), {"fouten": wrong}); hud.options()
	_speech("Dat durf ik thuis ook wel." if wrong < 2 else "Even goed onthouden: omhoog eerst mijn goede been.", 2.8); hud.notify_text("Goed gedaan. Omhoog: goede been eerst. Omlaag: krukken en zere been eerst.")

func stairs_end() -> void:
	if stair_set == null or busy: return
	busy = true; await hud.blackout("Terug naar de gipskamer", _stairs_away); busy = false

func _stairs_away() -> void:
	if stair_set == null: return
	stair_set.queue_free(); remove_child(stair_set); stair_set = null
	if actor != null: actor.stairs = null; actor.global_transform = _stair_back; actor.stand(); bench._focus = Vector3.ZERO; bench._pitch = 0.05; bench._yaw = 0.5; bench._dist = 1.45
	if in_bench: hud.options()

func practise() -> void:
	var s: PatientState = state()
	if s == null or busy or actor == null: return
	if not actor.moves.bare(): hud.notify_text("Oefenen kan pas als verband en hulpmiddel eraf zijn."); return
	if actor.moves.practising(): return
	var r: Dictionary = PhysiologyEngine.practise(s); bench.minutes += 3.0
	if not r["ok"]: actor.react(0.8); sfx.play("pijn1", actor.head_point(), -4.0); _speech(r["zegt"], 2.4); hud.notify_text("Te vroeg: laat een verse breuk eerst vastgroeien."); return
	actor.moves.practice(func() -> void: _speech(r["zegt"], 2.6)); hud.notify_text("Rustig heen en weer. Stop waar het pijn gaat doen.")

func take_image(v: String, area: String = "") -> void:
	if busy: return
	busy = true; sfx.play("rontgen"); await radiology.acquire(state(), v, SimUtil.noise(state().seed_value, "pos%d" % state().images.size()) * 4.0, area); bench.minutes += 3.0; busy = false
	if view is PacsView: (view as PacsView).refresh()

# ------------------------------------------------------------------ schermen
func _interact(id: String, _n: Node) -> void:
	if busy: return
	sfx.play("klik", Vector3.INF, -12.0)
	if id.begins_with("lid_"):
		var l: int = int(id.trim_prefix("lid_"))
		if state() != null and actor != null and l < _others.size(): switch_limb(_others[l]); open_bench()
		return
	if id.begins_with("wacht_"):
		var i: int = int(id.get_slice("_", 1)); var w: PatientState = session.patients[i]; hud.say("%s: %s" % [w.case_def.patient_name.get_slice(" ", 0), Triage.says(w)], maxf(4.0, voice.speak(Triage.says(w), seats[i]["who"], w) if seats.has(i) else 0.0)); hud.notify_text(Triage.signs_text(w))
		return
	var need: bool = id in ["pacs", "epd", "pacs_rontgen", "praten", "arm", "arts", "kar_materialen", "zaag", "hulpmiddelen"]
	if need and state() == null:
		hud.notify_text("Er is nu geen patiënt binnen. Roep de volgende op via de dagplanning."); open_view("balie"); return
	if id in ["arm", "kar_materialen", "zaag", "hulpmiddelen"]:
		if not actor.sitting: hud.notify_text("Laat de patiënt eerst gaan zitten."); return
		open_bench(); if id == "zaag": bench.set_tool(Workbench.Tool.SAW)
		elif id == "hulpmiddelen": bench.set_tool(Workbench.Tool.AID)
		elif id == "kar_materialen": bench.set_tool(Workbench.Tool.WRAP)
	else: open_view(id)

func open_view(id: String, data: Dictionary = {}) -> void:
	if view != null: view.queue_free(); view = null
	view_name = id; player.active = false; bench.set_process_unhandled_input(false); sfx.stop_loops(); var c: Callable = close_view
	match id:
		"instellingen": view = SettingsView.build(self, func() -> void: open_view("menu")); _menu_cam.current = not playing
		"behandeling": view = Views.treatment(self, c)
		"menu": view = Views.menu(self); _menu_cam.current = not playing
		"pacs", "pacs_rontgen":
			var p: PacsView = PacsView.new(); p.setup(state(), id == "pacs_rontgen" or bench.training, session.mode != Session.Mode.EXAM); p.closed.connect(close_view); p.request_image.connect(take_image); view = p
		"epd": view = Views.dossier(self, c)
		"balie", "arts_pc": view = Views.planning(self, c)
		"voorraad": view = Views.stock(self, c)
		"arts": view = Views.consult(self, c)
		"praten": hud.end_ask(); view = Views.dialogue(self, c); _face_patient()
		"debrief": view = Views.debrief(self, data, func() -> void: open_view("balie"))
	hud.root.add_child(view); hud.root.move_child(view, hud.fade.get_index()); hud.goals_panel.visible = false; hud.limb_bar(id in ["arts", "pacs", "pacs_rontgen", "epd", "behandeling"])
	if hud._limbs != null and id != "": hud._limbs.position.y = 14.0; hud.root.move_child(hud._limbs, hud.fade.get_index())

func close_view() -> void:
	if view != null: view.queue_free(); view = null
	view_name = ""; hud.limb_bar(in_bench); bench.set_process_unhandled_input(true); hud.goals_panel.visible = not in_bench
	if playing and not in_bench: player.cam.current = true; player.active = true

func resume() -> void: close_view()

func open_bench() -> void:
	guard.mark("Aan de werkplek")
	in_bench = true; player.active = false; bench.open(); actor.moves.quiet = true; actor.look_target = bench.cam; hud.bench_mode(true)

func close_bench() -> void:
	if not in_bench: return
	_stairs_away(); in_bench = false; hud.end_ask(); dialogue.pending = {}; bench.close(); actor.moves.quiet = false; actor.look_target = player.cam; hud.bench_mode(false); player.cam.current = true; player.active = true

## Kijk de patient aan bij een gesprek; het gezicht komt rechts van de vragenlijst.
func _face_patient() -> void:
	if in_bench: return
	var h: Vector3 = actor.head_point() - player.cam.global_position; var y: float = atan2(-h.x, -h.z) + 0.10; var p: float = atan2(h.y, Vector2(h.x, h.z).length()) - 0.05; var y0: float = player._yaw; var p0: float = player._pitch; var f0: float = player.cam.fov
	var t: Tween = create_tween(); t.tween_method(func(k: float) -> void: player.face(lerp_angle(y0, y, k), lerpf(p0, p, k)); player.cam.fov = lerpf(f0, 34.0, k), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	view.tree_exited.connect(func() -> void: t.kill(); player.cam.fov = 72.0, CONNECT_ONE_SHOT)

## Plekken waar je iets kunt doen, voor de stippen in beeld. a = zichtbaarheid.
func hotspots() -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	if actor == null or busy or not is_instance_valid(actor) or state() == null or not actor.sitting: return r
	for e: Array in [[_body, actor.head_point() + Vector3(0, 0.20, 0), "Praten"], [_arm, _arm.global_position + Vector3(0, 0.12, 0), HeavyFall.NAMES[state().limb_key] if state().limb_key != "" else "Been" if state().profile.leg else "Arm"]]:
		var at: Vector3 = e[1]; var d: float = at.distance_to(player.cam.global_position)
		if not player.cam.is_position_behind(at): r.append({"at": at, "kort": e[2], "label": (e[0] as Node).get_meta("label"), "a": smoothstep(4.5, 3.2, d) * smoothstep(0.5, 0.9, d)})
	for i: int in _others.size():
		var at: Vector3 = _lids[i].global_position + Vector3(0, 0.12, 0); var d: float = at.distance_to(player.cam.global_position)
		if not player.cam.is_position_behind(at): r.append({"at": at, "kort": String(_lids[i].get_meta("kort")), "label": _lids[i].get_meta("label"), "a": smoothstep(4.5, 3.2, d) * smoothstep(0.5, 0.9, d)})
	return r

var _lids: Array[StaticBody3D] = []
var _others: Array[int] = []           ## sessienummers van de andere gewonde ledematen

func _place_lids() -> void:
	for i: int in _lids.size(): _lids[i].global_position = actor.mate_point(i) if actor != null and i < actor.mates.size() else Vector3(0, -50, 0)

var _remark_t: float = 14.0

## Tijdens het aanleggen zegt de patient af en toe iets waarop je kunt antwoorden.
func _remarks(delta: float) -> void:
	if not in_bench or view != null or session.mode == Session.Mode.EXAM: return
	_remark_t -= delta
	if _remark_t > 0.0: return
	if hud.talk_box != null: hud.end_ask(); dialogue.pending = {}; _remark_t = 16.0; return   # niet geantwoord
	var step: String = "tricot" if bench.tool == Workbench.Tool.TRICOT else ("watten" if bench.material == &"watten" else "gips" if bench.material != &"zwachtel" else "") if bench.tool == Workbench.Tool.WRAP and bench._stroke == null and state().cast.state.layers.size() > 0 else ""
	var q: Dictionary = dialogue.bench_remark(step) if step != "" else {}
	if q.is_empty(): _remark_t = 3.0; return
	_speech(q["reply"], 4.0); _remark_t = 14.0; hud.ask(dialogue.pending["opties"], func(i: int) -> void:
		var a: Dictionary = dialogue.respond(i); _speech(a["reply"], 2.8); actor.gesture(a["head"]); _remark_t = 22.0
		if a["mood"] != "": actor.mood(a["mood"]))

func _speech(t: String, sec: float) -> void:
	if actor == null or state() == null: return
	t = Words.fit(t.replace("“", "").replace("”", ""), state().profile.leg); hud.say("“%s”" % t, maxf(sec, voice.speak(t, actor, state())))

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		if view != null:
			if view_name == "instellingen": open_view("menu")
			elif view_name != "menu" or playing: close_view()
		elif in_bench: close_bench()
		elif playing: open_view("menu")
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if actor != null and is_instance_valid(actor):
		_body.global_position = actor.global_position + (Vector3(0, 1.05, -0.22) if actor.lying and actor.sitting else Vector3(0, 0.45, 0) if actor.sitting else Vector3(0, 0.5, 0)); _arm.global_position = actor.limb.global_transform * state().profile.axis_point(state().profile.t_wrist) if state() != null else Vector3(0, -50, 0)
		if state() != null: _body.set_meta("label", "Praten met " + state().case_def.patient_name)
	_place_lids()
	if session != null: hud.clock.text = "%s   ·   %s" % [Session.MODE_NAMES[session.mode], Session.clock_text(session.now + bench.minutes / 60.0)]
	_remarks(delta); _watch_speed(delta); _goal_clock -= delta; _place_legrest()
	if _goal_clock < 0.0 and playing: _goal_clock = 0.7; _goals(); _tick_seats()

## Bijwerken als je niet aan het gipsen bent; wie ver weg zit hoeft niet te bewegen.
func _tick_seats() -> void:
	if in_bench: return
	_fill_seats()
	for i: int in seats: var c: Character = seats[i]["who"]; var near: bool = c.global_position.distance_to(player.global_position) < 11.0; c.visible = near or not player.active; c.set_process(near)

func _goals() -> void:
	var s: PatientState = state()
	if s == null and not busy and session.waiting().size() > 1: hud.set_goals("%d mensen in de wachtkamer" % session.waiting().size(), [["Kijk in de wachtkamer wie er het slechtst aan toe is", false], ["Roep die als eerste binnen via de dagplanning (balie)", false]]); return
	if s == null: hud.set_goals("Geen patiënt binnen", [["Open de dagplanning bij de balie of artsenkamer (E)", false], ["Of druk op Esc voor het menu", false]] if not busy else []); return
	if session.mode == Session.Mode.EXAM: hud.set_goals("Examen: %s" % s.case_def.patient_name, [["Behandel de patiënt en rond het consult af", false]]); return
	var since: float = s.hours - 3.0; var has: Callable = func(k: String) -> bool: return s.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == k and float(e["h"]) >= since)
	var nm: String = "%s: %s" % [s.case_def.patient_name, Session.VISITS[session.visit.kind].to_lower()]; var g: Array = [["Praat met de patiënt", has.call("gesprek")], [Words.fit("Onderzoek de arm", s.profile.leg), has.call("onderzoek")]]
	match session.visit.kind:
		"intake": g.append_array([["Maak en bekijk röntgenfoto's", s.images.size() >= 2], ["Bespreek je conclusie met de arts", has.call("conclusie")], ["Kies en leg de behandeling aan die jij passend vindt", has.call("behandelkeuze")], ["Geef adviezen en laat ze herhalen", s.instructions.size() >= 4]])
		"gipswissel": g.append_array([["Zaag en verwijder het oude gips", has.call("verwijderd")], ["Leg nieuw gips aan", has.call("gipskwaliteit")]])
		"verwijderen": g.append_array([["Zaag en verwijder het gips", not s.summary.rigid_present], ["Test de beweeglijkheid", has.call("onderzoek")]])
		"spoed": g.append_array([["Test doorbloeding, gevoel en beweging", has.call("onderzoek")], ["Overleg met de arts", has.call("overleg")], ["Neem de oorzaak weg", s.constriction < 0.4]])
		_: g.append_array([["Maak een controlefoto", not s.images.is_empty() and float(s.images[-1]["hour"]) >= since]])
	if s.profile.leg and session.visit.kind == "intake": g.append(["Krukken of rolstoel nodig?" if s.group_limbs.size() > 1 else "Krukken nodig? Stel ze af op polshoogte", s.aid != &""])
	if session.limbs(session.current).size() > 1:
		nm += "\nNu: %s" % String(HeavyFall.NAMES[s.limb_key]).to_lower()
		for i: int in _others: var o: PatientState = session.patients[i]; g.append(["Ook behandelen: %s" % String(HeavyFall.NAMES[o.limb_key]).to_lower(), o.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == ("behandelkeuze" if session.visit.kind == "intake" else "onderzoek") and float(e["h"]) >= since)])
	g.append(["Plan vervolg en rond af in het dossier", false]); hud.set_goals(nm, g)

# ------------------------------------------------------------------ opslag
func save_game(silent: bool = false) -> void:
	if session == null: return
	if session.visit != null and not silent: bench.finish_cast()
	var d: Dictionary = {"session": session.to_dict(), "visit": session.agenda.find(session.visit), "current": session.current}
	if SaveSystem.save("sessie", d) == OK:
		if not silent: hud.notify_text("Spel opgeslagen."); close_view()
	else: hud.notify_text("Opslaan is mislukt.")

func load_game() -> void:
	var d: Dictionary = SaveSystem.restore("sessie")
	if d.is_empty(): hud.notify_text("Het opgeslagen spel kon niet worden geladen."); return
	_drop_actor(); _clear_seats(); busy = false; session = Session.from_dict(d["session"]); playing = true; bench.training = session.mode in [Session.Mode.TRAINING, Session.Mode.SANDBOX]; var v: int = int(d["visit"]); close_view()
	if v >= 0: session.visit = session.agenda[v]; session.current = int(d["current"])
	if v >= 0 and state().limb_key != "":
		busy = true; var mine: Session = session; await _load_limbs()
		if session != mine: return   # intussen een ander spel begonnen
		busy = false
	if v >= 0: _spawn_patient(); seat_now()
	else: open_view("balie")

func _exit_tree() -> void:
	guard.done()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: guard.done()

## Loopt het beeld traag, dan een stap lichter. Uit te zetten bij Instellingen.
func _watch_speed(delta: float) -> void:
	if not settings.v["beeld/automatisch"] or not playing or view_name != "" or not DisplayServer.window_is_focused(): auto_quality.rest = AutoQuality.REST; return
	match auto_quality.tick(delta, env.tier, float(settings.v["beeld/schaal"])):
		"niveau": settings.v["beeld/niveau"] = env.tier - 1; env.apply(env.tier - 1)
		"schaal": settings.v["beeld/schaal"] = maxf(0.6, float(settings.v["beeld/schaal"]) - 0.15)
		_: return
	settings.apply_picture(self); settings.save_file(); hud.notify_text("Het beeld liep traag; de beeldkwaliteit is een stapje lager gezet.")

func _load_settings() -> void:
	settings.apply_all(self, _tier_arg(int(settings.v["beeld/niveau"])))
