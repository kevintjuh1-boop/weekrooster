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
var dialogue: PatientDialogue
var view: Control
var view_name: String = ""
var playing: bool = false
var busy: bool = false
var in_bench: bool = false
var _body: StaticBody3D
var _arm: StaticBody3D
var _menu_cam: Camera3D
var _armrest: Node3D
var _armrest_x: float = 0.0
var _legrest: Node3D
var _goal_clock: float = 0.0
var ready_done: bool = false
var loading: LoadingScreen

## Opstarten in stappen: na elke stap krijgt het venster de beurt, anders meldt Windows dat het spel niet reageert.
func _ready() -> void:
	set_process(false); set_process_unhandled_input(false); set_process_input(false); loading = LoadingScreen.new(); add_child(loading); await loading.breathe(true); await loading.breathe(true)
	_input_map(); settings.load_file(); await loading.step("Modellen en texturen laden...", 0.02); await loading.load_files(0.02, 0.55)
	_menu_cam = Camera3D.new(); _menu_cam.fov = 58.0; add_child(_menu_cam); _menu_cam.look_at_from_position(Vector3(2.1, 1.65, -2.0), Vector3(5.3, 0.95, -5.6)); _menu_cam.current = true
	await loading.step("Ziekenhuis inrichten...", 0.58); hospital = Hospital.new(); add_child(hospital); await hospital.build(loading)
	await loading.step("Licht instellen...", 0.72); env = WorldEnv.new(); add_child(env); env.tier = _tier_arg(int(settings.v["beeld/niveau"])); env.build(hospital)
	await loading.step("Geluid klaarzetten...", 0.80); sfx = Sfx.new(); add_child(sfx)
	hospital.door_moved.connect(func(p: Vector3) -> void: if playing: sfx.play("deur", p, -6.0))
	player = PlayerController.new(); add_child(player); player.position = hospital.marker("mk_spawn") + Vector3(0, 0.05, 0); player.face(PI * 0.0, -0.1); _menu_cam.current = true
	await loading.step("Werkplek klaarzetten...", 0.84); bench = Workbench.new(); add_child(bench); await loading.breathe(); hud = Hud.new(); add_child(hud); hud.setup(self); await loading.breathe(); radiology = RadiologySystem.new(); add_child(radiology)
	player.focus_changed.connect(func(l: String) -> void: hud.prompt.text = "[E]  " + l if l != "" else ""); player.interacted.connect(_interact); player.footstep.connect(func() -> void: sfx.play("stap%d" % (randi() % 4), player.global_position, -10.0))
	bench.finding.connect(hud.add_finding); bench.message.connect(hud.notify_text); bench.speech.connect(_speech); bench.changed.connect(func() -> void: if in_bench: hud.options())
	await loading.step("Mensen binnenlaten...", 0.88); await _people(); _colliders(); await loading.step("Instellingen toepassen...", 0.97); _load_settings(); sfx.loop("ruimte", true, -22.0)
	_armrest = hospital.find_child("prop_gipstafel*", true, false) as Node3D
	if _armrest != null: _armrest_x = _armrest.position.x
	_make_legrest(); open_view("menu"); set_process(true); set_process_unhandled_input(true); set_process_input(true); ready_done = true; await loading.finish()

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

func _people() -> void:
	doctor = _person(&"arts_yilmaz", "mk_arts", false); _tag(doctor, "arts", "Overleggen met dokter Yilmaz", 1.6); await loading.breathe(true)
	visitors.append(_person(&"bezoeker_joost", "mk_bezoeker1", true)); await loading.breathe(true); visitors.append(_person(&"bezoeker_mevr_bos", "mk_bezoeker2", true))

func _person(m: StringName, mk: String, sit_down: bool) -> Character:
	var c: Character = Character.new(); add_child(c); c.load_model(m); c.global_transform = hospital.markers.get(mk, Transform3D.IDENTITY)
	if sit_down: c.sit()
	else: c.stand()
	c.look_target = player.cam; return c

func _tag(n: Node3D, id: String, text: String, h: float) -> StaticBody3D:
	var b: StaticBody3D = StaticBody3D.new(); b.collision_layer = 2; b.collision_mask = 0; b.set_meta("interact", id); b.set_meta("label", text); var s: CollisionShape3D = CollisionShape3D.new(); var c: CapsuleShape3D = CapsuleShape3D.new(); c.radius = 0.24; c.height = h; s.shape = c; s.position.y = h * 0.5; b.add_child(s); n.add_child(b); return b

func _colliders() -> void:
	_body = _tag(self, "praten", "Praten", 1.0); _arm = StaticBody3D.new(); _arm.collision_layer = 2; _arm.collision_mask = 0; _arm.set_meta("interact", "arm"); _arm.set_meta("label", "Arm onderzoeken en behandelen"); var s: CollisionShape3D = CollisionShape3D.new(); var b: BoxShape3D = BoxShape3D.new(); b.size = Vector3(0.22, 0.20, 0.42); s.shape = b; _arm.add_child(s); add_child(_arm); _body.position.y = -50.0; _arm.position.y = -50.0

func state() -> PatientState:
	return session.patients[session.current] if session != null and session.current >= 0 else null

func topics() -> Array[Dictionary]:
	var k: String = session.visit.kind; var r: Array[Dictionary] = []
	for p: String in (["intake", "behandeling"] if k == "intake" else ["spoed"] if k == "spoed" else ["controle"]):
		for t: Dictionary in dialogue.topics(p):
			if not r.has(t): r.append(t)
	return r

# ------------------------------------------------------------------ sessie
func new_game(m: Session.Mode) -> void:
	_drop_actor(); session = Session.create(m, int(Time.get_unix_time_from_system()) % 99991)
	match m:
		Session.Mode.TRAINING: session.add_patient(Session.CASES[session.seed_value % Session.CASES.size()], session.seed_value, 0.0, true)
		Session.Mode.CAREER:
			var o: int = session.seed_value % 3   # om en om een arm en een been
			for i: int in 4: session.add_patient(Session.CASES[(o + i / 2) % 3 + (i % 2) * Session.ARM_CASES], session.seed_value + i, 1.25 * i, true)
		Session.Mode.SANDBOX:
			for i: int in Session.CASES.size(): session.add_patient(Session.CASES[i], session.seed_value + i, 0.25 * i, true)
		Session.Mode.EXAM: session.add_patient(Session.CASES[session.seed_value % Session.CASES.size()], session.seed_value, 0.0, true)
	bench.training = m == Session.Mode.TRAINING or m == Session.Mode.SANDBOX; playing = true; close_view(); player.position = hospital.marker("mk_spawn") + Vector3(0, 0.05, 0); player.face(0.0, -0.12); call_next(true)

func call_next(skip: bool = false) -> void:
	var a: Session.Appointment = session.next_appointment()
	if a == null or busy: return
	close_view(); busy = true
	if a.at > session.now + 0.02 and not skip:
		var early: Session.Appointment = session.travel(a.at)
		if early != null: a = early
		await hud.blackout(("De telefoon gaat: %s heeft klachten.\n" % session.patients[a.patient].case_def.patient_name.get_slice(" ", 0) if early != null else "") + Session.clock_text(maxf(session.now, a.at)), func() -> void: if early != null: sfx.play("telefoon"))
	session.start_visit(a); _spawn_patient(); busy = false; save_game(true)

func _spawn_patient() -> void:
	_drop_actor(); var s: PatientState = state(); actor = PatientActor.new(); add_child(actor); actor.setup(s); actor.look_target = player.cam; dialogue = PatientDialogue.new(s); bench.setup(actor, session, sfx); bench.minutes = 0.0; hospital.walkers = [player, actor]
	var seat: Vector3 = hospital.marker("mk_patient"); var sx: float = 1.0 if s.profile.side == "L" else -1.0
	if _armrest != null: _armrest.position.x = seat.x + 0.40 * sx if _armrest_x > 1.0 else _armrest_x
	if _armrest != null: _armrest.visible = not s.profile.leg
	_arm.set_meta("label", Words.fit("Arm onderzoeken en behandelen", s.profile.leg)); actor.stand(); actor.position = Vector3(4.2, 0, 2.6); actor.walk([Vector3(4.2, 0, 0.4), Vector3(4.2, 0, -2.0), Vector3(seat.x - 0.55 * sx, 0, seat.z + 1.15), Vector3(seat.x - 0.12 * sx, 0, seat.z + 0.62)] as Array[Vector3])
	hud.say("%s komt binnen: %s." % [s.case_def.patient_name, Session.VISITS[session.visit.kind].to_lower()], 3.0)
	actor.arrived.connect(_seat_patient, CONNECT_ONE_SHOT)

func _seat_patient() -> void:
	var seat: Vector3 = hospital.marker("mk_patient"); var t: Tween = create_tween(); t.tween_property(actor, "rotation:y", actor.rotation.y + angle_difference(actor.rotation.y, 0.0), 0.5)
	t.tween_callback(func() -> void: actor.transition(actor.sit)); t.parallel().tween_property(actor, "position", seat, 0.9)
	t.tween_callback(func() -> void: actor.set_arm(PatientActor.ArmPose.SLING if state().aid != &"" and not state().profile.leg else PatientActor.ArmPose.REST_TABLE)); t.tween_callback(func() -> void: if state() != null: hud.say(_greeting(), 3.5); actor.say(2.5))

## Zet de patient direct in de stoel (laden, tests).
func seat_now() -> void:
	actor._path.clear(); actor.position = hospital.marker("mk_patient"); actor.rotation.y = 0.0; actor._trans = 1.0; actor.sit(); actor.set_arm(PatientActor.ArmPose.SLING if state().aid != &"" and not state().profile.leg else PatientActor.ArmPose.REST_TABLE, true)

func _greeting() -> String:
	var s: PatientState = state()
	if session.visit.kind == "intake": return ["“Goedemorgen. Ik hoop dat het meevalt.”", "“Hallo. Ik ben bang dat er iets gebroken is.”", "“Dag. Het doet flink zeer, maar misschien stel ik me aan.”", "“Goedendag. Ik weet niet of ik hier wel moet zijn.”"][s.seed_value % 4]
	if s.contact_drive > 0.5: return "“Fijn dat ik zo snel mocht komen. Het gaat niet goed.”"
	return "“Dag, daar ben ik weer.”" if s.trust > 0.4 else "“Hallo. Ik hoop dat het vandaag beter gaat.”"

func _drop_actor() -> void:
	if in_bench: close_bench()
	if actor != null: actor.queue_free(); actor = null
	bench.sling = null; bench.actor = null; hospital.walkers = [player]; _body.position.y = -50.0; _arm.position.y = -50.0

func finish_visit() -> void:
	if session.visit == null or busy: return
	close_view(); bench.finish_cast(); busy = true; var i: int = session.current; var s: PatientState = state(); var followup: bool = session.open_appointments().any(func(a: Session.Appointment) -> bool: return a.patient == i and a != session.visit); var dur: float = clampf(bench.minutes / 60.0, 0.25, 2.0)
	var late: float = maxf(0.0, session.now - session.visit.at)
	if late > 0.5: s.trust = SimUtil.sat(s.trust - 0.05 * late)
	actor.set_arm(PatientActor.ArmPose.SLING); actor.say(1.5); hud.say("“Dank je wel. %s”" % ("Tot de volgende keer." if followup else "Ik red me verder wel."), 2.5); session.end_visit(dur); actor.transition(actor.stand); await get_tree().create_timer(1.1).timeout
	actor.walk([Vector3(3.5, 0, -3.4), Vector3(4.2, 0, -2.0), Vector3(4.2, 0, 0.4)] as Array[Vector3]); var gone: PatientActor = actor
	await get_tree().create_timer(3.5).timeout
	if actor == gone: _drop_actor()
	busy = false
	if not followup and session.leave_without_plan(i) == null:
		var d: Dictionary = session.close_patient(i); save_game(true); open_view("debrief", d)
	else: save_game(true); open_view("balie")

func reduce_fracture() -> void:
	var s: PatientState = state(); busy = true
	await hud.blackout(Words.fit("Dokter Yilmaz verdooft de breuk en zet de pols.", s.profile.leg), func() -> void:
		s.fracture.reduce(s.case_def.reduction_quality, s.hours); s.pain = SimUtil.sat(s.pain * 0.6); s.log_event("overleg", "De arts heeft het bot rechtgezet, met verdoving."); bench.minutes += 20.0; actor.sync_state(), 1.6)
	busy = false; hud.notify_text("De breuk is gezet. Maak een controlefoto en kies hoe je hem vastzet.")

func take_image(v: String) -> void:
	if busy: return
	busy = true; sfx.play("rontgen"); await radiology.acquire(state(), v, SimUtil.noise(state().seed_value, "pos%d" % state().images.size()) * 4.0); bench.minutes += 3.0; busy = false
	if view is PacsView: (view as PacsView).refresh()

# ------------------------------------------------------------------ schermen
func _interact(id: String, _n: Node) -> void:
	if busy: return
	sfx.play("klik", Vector3.INF, -12.0)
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
	view_name = id; player.active = false; bench.set_process_unhandled_input(false); sfx.loop("wikkel", false); sfx.loop("zaag", false); var c: Callable = close_view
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
		"praten": view = Views.dialogue(self, c)
		"debrief": view = Views.debrief(self, data, func() -> void: open_view("balie"))
	hud.root.add_child(view); hud.root.move_child(view, hud.fade.get_index()); hud.goals_panel.visible = false; hud.cross.visible = false

func close_view() -> void:
	if view != null: view.queue_free(); view = null
	view_name = ""; bench.set_process_unhandled_input(true); hud.goals_panel.visible = not in_bench; hud.cross.visible = not in_bench
	if playing and not in_bench: player.cam.current = true; player.active = true

func resume() -> void: close_view()

func open_bench() -> void:
	in_bench = true; player.active = false; bench.open(); actor.look_target = bench.cam; hud.bench_mode(true)

func close_bench() -> void:
	if not in_bench: return
	in_bench = false; bench.close(); actor.look_target = player.cam; hud.bench_mode(false); player.cam.current = true; player.active = true

func _speech(t: String, sec: float) -> void:
	hud.say("“%s”" % t, sec); actor.say(sec)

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
		_body.global_position = actor.global_position + (Vector3(0, 0.45, 0) if actor.sitting else Vector3(0, 0.5, 0)); _arm.global_position = actor.limb.global_transform * state().profile.axis_point(state().profile.t_wrist) if state() != null else Vector3(0, -50, 0)
		if state() != null: _body.set_meta("label", "Praten met " + state().case_def.patient_name)
	if session != null: hud.clock.text = "%s   ·   %s" % [Session.MODE_NAMES[session.mode], Session.clock_text(session.now + bench.minutes / 60.0)]
	_goal_clock -= delta; _place_legrest()
	if _goal_clock < 0.0 and playing: _goal_clock = 0.7; _goals()

func _goals() -> void:
	var s: PatientState = state()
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
	if s.profile.leg and session.visit.kind == "intake": g.append(["Krukken nodig? Stel ze af op polshoogte", s.aid == &"krukken"])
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
	_drop_actor(); session = Session.from_dict(d["session"]); playing = true; bench.training = session.mode in [Session.Mode.TRAINING, Session.Mode.SANDBOX]; var v: int = int(d["visit"]); close_view()
	if v >= 0: session.visit = session.agenda[v]; session.current = int(d["current"]); _spawn_patient(); seat_now()
	else: open_view("balie")

func _load_settings() -> void:
	settings.apply_all(self, _tier_arg(int(settings.v["beeld/niveau"])))
