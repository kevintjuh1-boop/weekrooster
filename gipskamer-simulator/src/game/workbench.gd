class_name Workbench
extends Node3D
## Handelingen aan de arm: onderzoeken, wikkelen, spalken, modelleren, zagen, spreiden, verwijderen en hulpmiddelen aanleggen.
## Alles loopt via een muisstraal op het 3D-oppervlak; de uitkomst volgt uit de beweging van de speler.

signal finding(f: ClinicalAssessment.Finding)
signal message(text: String)
signal speech(text: String, seconds: float)
signal changed

enum Tool { EXAM, TRICOT, WRAP, SPLINT, MOLD, FOLD, TRIM, SAW, SPREAD, REMOVE, AID, BRACE, SOLE }
const EXAMS: PackedStringArray = ["Inspectie", "Palpatie", "Capillaire refill", "Kleur en temperatuur", "Sensibiliteit", "Motoriek", "Passief strekken", "Gewrichtsfunctie", "Pijnscore"]
const HINTS: Dictionary = {
	Tool.EXAM: "Klik op de plek die je wilt onderzoeken. Bij doorbloeding: vingertop indrukken, vasthouden en loslaten.",
	Tool.TRICOT: "Klik bij de knokkels en trek de kous richting de elleboog.",
	Tool.WRAP: "Houd de linkermuisknop vast: de rol draait vanzelf rond. Beweeg de muis langs de arm om hem te sturen. Loslaten = stoppen. Muiswiel: spanning.",
	Tool.SPLINT: "Klik op de handrug en sleep richting de elleboog om de spalk neer te leggen.",
	Tool.MOLD: "Druk rustig op het zachte gips, net naast de breuk. Shift = puntig drukken (geeft deuken!).",
	Tool.FOLD: "Klik op het gips om de kous over de randen terug te slaan.",
	Tool.TRIM: "Klik op de plek waar je de rand wilt inkorten.",
	Tool.SAW: "Houd ingedrukt en trek de zaag in de lengte over het gips.",
	Tool.SPREAD: "Sleep opzij om de gezaagde spleet met de spreider te openen.",
	Tool.REMOVE: "Klik om het verband te verwijderen. Hard gips moet eerst aan twee kanten open.",
	Tool.SOLE: "Klik onder de voet om de loopzool vast te zetten.",
	Tool.BRACE: "Klik op de pols om hem om te doen.",
	Tool.AID: "Pak een gele stip en sleep die naar een groene ring. In de buurt loslaten is genoeg. Doe dat met beide uiteinden."}

var actor: PatientActor
var state: PatientState
var session: Session
var sfx: Sfx
var cam: Camera3D
var active: bool = false
var tool: Tool = Tool.EXAM
var exam: String = "Inspectie"
var material: StringName = &"watten"
var width: float = 7.5
var tension: float = 0.3
var training: bool = true
var assist: bool = true                 ## wikkelhulp (instelling)
var pace: float = 1.0                   ## wikkeltempo (instelling)
var color: int = 0                      ## kleur van kunststofgips
var brace_id: StringName = &"brace"
var plan: StringName = &""              ## gekozen behandeling (TreatmentPlan)
var with_water: bool = false            ## waterdichte vulling
var with_sole: bool = false             ## loopzool onder het gips
var with_thumb: bool = false:           ## gekozen vorm: duim mee in het gips (een been heeft geen duim)
	set(v): with_thumb = v and not (state != null and state.profile.leg)
var roll_left: float = 0.0              ## meters verband op de rol
var hands: Dictionary = {}
var minutes: float = 0.0                ## bestede consulttijd
var sling: SlingView
var pointer: Vector3 = Vector3(0, 0, -1)

var _yaw: float = 0.25
var _pitch: float = 0.62
var _dist: float = 0.52
var _focus: Vector3
var _orbit: bool = false
var _down: bool = false
var _mouse: Vector2
var _stroke: CastLayerSystem.Stroke
var _front: bool = true
var _edge: bool = false
var _dir: float = 0.0
var _roll: Node3D
var _tools: Dictionary = {}
var _tool_node: Node3D
var _saw_side: float = 0.0            ## kant waar de steel van de zaag heen wijst; wisselt niet tijdens het snijden
var _light: OmniLight3D
var _t_start: float
var _th_start: float
var _last_t: float
var _mold_clock: float = 0.0
var _press_finger: int = -1
var _blanch: float = 0.0
var _blanch_time: float = 1.0
var _blanch_finger: int = 2
var _drag_corner: int = -1
var _rings: Array[MeshInstance3D] = []
var _grips: Array[MeshInstance3D] = []   ## gele stip op een uiteinde dat nog los is, ook zichtbaar als de arm ervoor zit
var _dust: GPUParticles3D
var _fist: float = 0.0
var _new_rigid: bool = false
var _tension_now: float = 0.3
var _still: float = 0.0
var _spin: float = 0.0
var _swish_at: float = 0.0             ## rad (wikkelen) of m (kous) tot de volgende veeg
var _t_low_old: float = 0.0
var _slide: float = 0.0
var _holder: String = "R"
var _t_low: float = 0.0
var _dirty: bool = false
var _undo: Array[Dictionary] = []
var roll_view: RollView
var _roll_turn: float = 0.0             ## hoek van de rol om zijn eigen as
var _run: float = 0.0                   ## afgerolde lengte (m), voor het weefsel
var _grip_in: float = 0.0               ## 0..1: handen gaan van klaarstaan naar wikkelen
var _shown_guides: String = ""
var covered: float = 0.0                ## deel van het doelgebied dat dik genoeg bedekt is
var _cover_clock: float = 0.0

func setup(a: PatientActor, s: Session, fx: Sfx) -> void:
	_seat_z = INF; _yaw = 0.25; _pitch = 0.62; _dist = 0.52; _focus = Vector3.ZERO; actor = a; state = a.state; session = s; sfx = fx; plan = &""; with_thumb = a.state.cast.state.thumb_fixed(); with_water = a.state.cast.state.waterproof; with_sole = a.state.cast.state.sole; _undo.clear(); _dirty = false
	if cam == null:
		cam = Camera3D.new(); cam.fov = 42.0; cam.near = 0.02; add_child(cam)
		_light = OmniLight3D.new(); _light.omni_range = 1.4; _light.light_energy = 0.22; _light.light_color = Color(1, 0.97, 0.92); _light.shadow_enabled = false; _light.visible = false; add_child(_light)
		for h: String in ["L", "R"]:
			var r: HandRig = HandRig.new(); add_child(r); r.setup(h); hands[h] = r
		var t: Node3D = (load("res://assets/models/tools.glb") as PackedScene).instantiate()
		for c: Node in t.get_children():
			t.remove_child(c); c.owner = null; _tools[String(c.name)] = c; add_child(c); (c as Node3D).visible = false
			for i: int in (c as MeshInstance3D).mesh.get_surface_count():
				(c as MeshInstance3D).set_surface_override_material(i, _tool_material((c as MeshInstance3D).mesh.surface_get_material(i).resource_name))
		if _tools.has("zaag"): (_tools["zaag"] as Node).queue_free()
		var sw: SawView = SawView.new(); sw.visible = false; add_child(sw); _tools["zaag"] = sw
		for i: int in 2:
			var ring: MeshInstance3D = MeshInstance3D.new(); var tm: TorusMesh = TorusMesh.new(); tm.inner_radius = 0.028; tm.outer_radius = 0.034; ring.mesh = tm
			var rm: StandardMaterial3D = StandardMaterial3D.new(); rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rm.albedo_color = Color(0.2, 1.0, 0.7, 0.8); rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; rm.no_depth_test = true; ring.material_override = rm; ring.visible = false; add_child(ring); _rings.append(ring)
		_make_dust(); roll_view = RollView.new(); add_child(roll_view)
	sling = null
	if state.aid != &"":
		_make_sling(state.aid, true)

func _tool_material(n: String) -> Material:
	var m: Material = MaterialLibrary.get_material(n)
	if m is StandardMaterial3D and (m as StandardMaterial3D).uv1_world_triplanar:
		m = m.duplicate(); (m as StandardMaterial3D).uv1_world_triplanar = false
	return m

func _make_dust() -> void:
	_dust = GPUParticles3D.new(); _dust.amount = 60; _dust.lifetime = 0.8; _dust.emitting = false; _dust.local_coords = false
	var p: ParticleProcessMaterial = ParticleProcessMaterial.new(); p.direction = Vector3(0, 1, 0); p.spread = 45.0; p.initial_velocity_min = 0.1; p.initial_velocity_max = 0.45; p.gravity = Vector3(0, -0.9, 0); p.scale_min = 0.4; p.scale_max = 1.0; _dust.process_material = p
	var q: QuadMesh = QuadMesh.new(); q.size = Vector2(0.0022, 0.0022); var m: StandardMaterial3D = StandardMaterial3D.new(); m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.albedo_color = Color(0.9, 0.9, 0.88, 0.7); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; q.material = m; _dust.draw_pass_1 = q; add_child(_dust)

func open() -> void:
	active = true; cam.current = true; _light.visible = true; set_tool(Tool.EXAM)

func close() -> void:
	_release(); active = false; _light.visible = false; _hide_tools(); actor.set_heatmap(false); actor.set_layers(0)
	for h: String in hands:
		(hands[h] as HandRig).hide_hand()
	finish_cast()
	if sling != null and not (sling.attached[0] and sling.attached[1]):
		remove_aid()
	if state.profile.leg: _sit_again()
	actor.set_arm(PatientActor.ArmPose.SLING if state.aid != &"" and not state.profile.leg else PatientActor.ArmPose.REST_TABLE)

func finish_cast() -> void:
	if _new_rigid:
		_new_rigid = false; state.cast.cure_step(60.0); state.finish_cast(); Trajectories.record_quality(state); _undo.clear(); actor.sync_state(false)
	elif _dirty: state.finish_cast()
	_dirty = false

func set_tool(t: Tool) -> void:
	if not is_instance_valid(actor) or state == null: return   # patiënt is net vertrokken
	_release(); tool = t; _hide_tools(); _orbit = false
	if t != Tool.EXAM and actor.moves.practising(): actor.moves.stop()
	if state.profile.leg: _leg_tool(t)
	elif t == Tool.AID:
		_pitch = 0.12; _yaw = 0.0; _dist = 1.05; actor.set_arm(PatientActor.ArmPose.SLING)
	else:
		if sling != null and t != Tool.EXAM:
			remove_aid()
		if _dist > 0.8:
			_dist = 0.52; _pitch = 0.62; _yaw = 0.25
		actor.set_arm(PatientActor.ArmPose.SLING if sling != null else PatientActor.ArmPose.REST_TABLE if t == Tool.EXAM else PatientActor.ArmPose.RAISED)
	if t == Tool.WRAP:
		_roll = _tools.get(String(GameDatabase.material(material).tool_mesh)); roll_left = 0.0
	var n: String = {Tool.SAW: "zaag", Tool.TRIM: "schaar", Tool.REMOVE: "schaar", Tool.SPREAD: "spreider", Tool.SPLINT: "spalk"}.get(t, "microfilament" if t == Tool.EXAM and exam == "Sensibiliteit" else "")
	_tool_node = _tools.get(n)
	changed.emit()

func _hide_tools() -> void:
	for k: String in _tools:
		(_tools[k] as Node3D).visible = false
	_roll = null; _tool_node = null; _saw_side = 0.0; _shown_guides = ""
	if roll_view != null: roll_view.hide_all()
	for h: String in hands:
		(hands[h] as HandRig).hide_hand()
	for r: MeshInstance3D in _rings + _grips:
		r.visible = false
	if sfx != null:
		sfx.stop_loops()

# ------------------------------------------------------------------ invoer
func _unhandled_input(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventMouseButton:
		var b: InputEventMouseButton = e
		_mouse = b.position
		match b.button_index:
			MOUSE_BUTTON_RIGHT: _orbit = b.pressed
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if b.pressed:
					var d: float = 1.0 if b.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
					if tool == Tool.AID and state.profile.leg and actor.stairs == null and not b.ctrl_pressed: _crutch_raw = state.crutch_cm; _slide_crutch(d * 2.5)
					elif tool == Tool.WRAP and not b.ctrl_pressed: tension = clampf(tension + d * 0.05, 0.0, 1.0)
					else: _dist = clampf(_dist - d * 0.04, 0.26, 2.8 if actor.stairs != null else 1.5)
			MOUSE_BUTTON_LEFT:
				if b.pressed: _press()
				else: _release()
	elif e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo and (e as InputEventKey).ctrl_pressed and (e as InputEventKey).keycode == KEY_Z: undo()
	elif e is InputEventMouseMotion:
		var m: InputEventMouseMotion = e; _mouse = m.position
		if _orbit:
			_yaw -= m.relative.x * 0.006; _pitch = clampf(_pitch + m.relative.y * 0.005, -0.75, 1.45)
		elif _down and tool == Tool.AID and state.profile.leg and actor.stairs == null: _slide_crutch(-m.relative.y * 0.12)
		elif _down and tool == Tool.SPREAD:
			_spread(m.relative.x * 0.05)

func _local_ray(mouse: Vector2) -> Array[Vector3]:
	var inv: Transform3D = actor.limb.global_transform.affine_inverse(); var o: Vector3 = cam.project_ray_origin(mouse)
	return [inv * o, (inv.basis * cam.project_ray_normal(mouse)).normalized()]

func _hit(mouse: Vector2) -> Vector3:
	var r: Array[Vector3] = _local_ray(mouse); return actor.cast_view.raycast(r[0], r[1])

## Plaats langs de armas onder de muis, ook als de straal net naast de arm valt.
func _axis_t(mouse: Vector2) -> float:
	var q: Array[Vector3] = _local_ray(mouse); return state.profile.ray_t(q[0], q[1])

func _nearest_finger(mouse: Vector2) -> int:
	var o: Vector3 = cam.project_ray_origin(mouse); var d: Vector3 = cam.project_ray_normal(mouse); var best: int = -1; var bd: float = 0.02
	for f: int in range(1, 6):
		var v: Vector3 = actor.fingertip(f) - o; var k: float = (v - d * v.dot(d)).length()
		if k < bd:
			bd = k; best = f
	return best

func _surface(t: float, th: float, lift: float = 0.0) -> Vector3:
	var p: LimbProfile = state.profile; return actor.limb.global_transform * (p.axis_point(t) + p.dir(th, t) * (actor.cast_view.outer_radius(t, th) + lift))

func _normal(th: float, t: float) -> Vector3:
	return (actor.limb.global_basis * state.profile.dir(th, t)).normalized()

## Natuurlijke reikrichting: onderarm van de speler komt van zijn eigen kant.
func _reach(h: String, n: Vector3) -> Vector3:
	var f: Vector3 = cam.global_basis.x * (-0.75 if h == "R" else 0.75) - cam.global_basis.z * 0.7 + cam.global_basis.y * 0.15; return (f - n * f.dot(n)).normalized() - n * 0.12

func _axis(t: float = 0.0) -> Vector3:
	return (actor.limb.global_basis * state.profile.axis_at(t)).normalized()

func _press() -> void:
	_down = true; var h: Vector3 = _hit(_mouse)
	match tool:
		Tool.EXAM: _do_exam(h)
		Tool.TRICOT:
			if (h.z >= 0.0 or _near_arm(_mouse)) and session.use_stock(&"tricot"):
				h.x = _axis_t(_mouse); _snapshot(); _dirty = true
				if h.x < state.profile.t_wrist and not assist:
					message.emit("Begin bij de hand: trek de kous vanaf de knokkels richting de elleboog.")
				_t_start = minf(h.x, state.profile.t_mcp - 0.002) if h.x < state.profile.t_wrist and not assist else state.profile.t_mcp - 0.002; state.cast.pull_stockinette(&"tricot", _t_start - 0.01, _t_start, state.hours); _t_low = _t_start - 0.01; actor.cast_view.queue_all(); sfx.play("stof")
			else: _down = false
		Tool.WRAP: _start_roll()
		Tool.SPLINT:
			if (h.z >= 0.0 or (assist and _near_arm(_mouse))) and session.use_stock(&"spalk"):
				if assist: h = Vector3(minf(_axis_t(_mouse), state.profile.t_mcp - 0.008), PI if state.profile.leg else 0.0 if h.z < 0.0 or cos(h.y) >= 0.0 else PI, 0.0)   # rugzijde of handpalmzijde, recht op de arm
				_snapshot(); _t_start = h.x; _th_start = h.y; _last_t = h.x; state.cast.place_splint(&"spalk", h.y, _splint_w(), h.x - 0.01, h.x + 0.01, state.hours); _new_rigid = true; sfx.play("water"); sfx.play("spalk")
			else: _down = false
		Tool.SAW:
			if h.z >= 0.0:
				_last_t = h.x; _th_start = h.y
				if not "uitleg_zaag" in state.instructions and state.anxiety > 0.35:
					speech.emit("O jee, gaat dat ding niet door mijn huid heen?", 2.6); state.anxiety = SimUtil.sat(state.anxiety + 0.04); state.instructions["uitleg_zaag"] = 0.0
			else: _down = false
		Tool.TRIM:
			if h.z >= 0.0 and not state.cast.state.is_empty():
				_snapshot(); state.cast.trim(h.x, h.x > (state.profile.t0 + state.profile.t1) * 0.5); _rebuild(); sfx.play("schaar"); message.emit("Rand ingekort.")
		Tool.FOLD:
			if state.cast.state.cure > 0.95 and not _new_rigid: message.emit("Het gips is al hard: randen terugslaan kan alleen tijdens het aanleggen.")
			else: _fold()
		Tool.REMOVE: _remove()
		Tool.BRACE:
			if rom_kind() == &"": _put_brace()
			else: _grab_pin()
		Tool.SOLE: _put_sole()
		Tool.AID:
			if state.profile.leg: _down = true
			else: _grab_corner()

func _release() -> void:
	if not _down:
		return
	_down = false; _drag_pin = -1
	match tool:
		Tool.WRAP:
			if _stroke != null and _stroke.turns > 0.2:
				actor.update_cover()
				if _stroke.layer.thumb > 0.0: actor.cast_view._spica(state.cast.state.layers.size() - 1)
			_stroke = null; roll_view.strip.visible = false; covered = coverage(); changed.emit(); _advance_step()
		Tool.TRICOT, Tool.SPLINT:
			if tool == Tool.SPLINT and _with_thumb_layer() and not state.cast.state.is_empty() and state.cast.state.layers[-1].material == &"spalk": state.cast.state.wrap_thumb(state.cast.state.layers[-1], 1.0)
			_rebuild(); _advance_step(); roll_view.sock.visible = false
		Tool.MOLD, Tool.SAW: actor.update_cover(); changed.emit()
		Tool.AID:
			if _drag_corner >= 0 and sling != null:
				if sling.release_corner(_drag_corner, _screen(sling.target_point(_drag_corner)).distance_to(_mouse) < AID_REACH): sfx.play("klittenband" if state.aid == &"draagband" else "stof")
				if sling.attached[0] and sling.attached[1]: _aid_done()
			_drag_corner = -1
	if _press_finger >= 0:
		_blanch_finger = _press_finger; _press_finger = -1
		var f: ClinicalAssessment.Finding = ClinicalAssessment.capillary_refill(state, _finger_name(_blanch_finger)); _blanch_time = f.value; _report(f)
	sfx.loop("zaag", false); sfx.loop("zaag_gips", false); _dust.emitting = false

var _fold_job: int = -1

## Het uitrekenen van de boord duurt even en gebeurt daarom op een andere kern.
func _fold() -> void:
	if _fold_job >= 0: return
	var cs: CastLayerSystem = CastLayerSystem.new(state.profile, state.cast.state.copy()); var at: float = state.hours; var rev: int = state.cast.revision
	_fold_job = WorkerThreadPool.add_task(func() -> void: _folded.call_deferred(cs.fold_edges(at), cs.state, rev))

func _folded(good: bool, made: CastState, rev: int) -> void:
	WorkerThreadPool.wait_for_task_completion(_fold_job); _fold_job = -1
	if state.cast.revision != rev: return   # intussen is er iets anders gebeurd
	if not good: message.emit("Er is geen harde laag met kous eronder om af te werken."); return
	_snapshot(); made.cure = state.cast.state.cure; state.cast.state = made; state.cast.revision += 1; _dirty = true; _rebuild(); sfx.play("stof"); message.emit("Randen afgewerkt met teruggeslagen kous.")

func _exit_tree() -> void:
	if _fold_job >= 0: WorkerThreadPool.wait_for_task_completion(_fold_job); _fold_job = -1

func _rebuild() -> void:
	actor.cast_view.queue_all(); actor.update_cover()
	if state.cast.state.layers.any(func(l: CastState.Layer) -> bool: return l.material in CastView.MODELLED): actor.cast_view.flush()   # het model wordt op de rekenlaag gepast, dus die moet eerst af zijn
	actor._update_walker(); changed.emit()

# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if not active or actor == null:
		return
	minutes += delta / 60.0
	_camera(delta)
	if _new_rigid and state.cast.state.cure < 1.0:
		state.cast.cure_step(delta * 0.1)   # het uitharden is alleen een kleurverandering in de shader
	pointer = _hit(_mouse)
	match tool:
		Tool.WRAP: _wrap(delta)
		Tool.MOLD: _mold(delta)
		Tool.SAW: _saw(delta)
		Tool.TRICOT: _tricot()
		Tool.SPLINT: _splint()
		Tool.EXAM: _exam_visuals(delta)
		Tool.AID: _aid(delta)
		Tool.TRIM, Tool.REMOVE, Tool.SPREAD, Tool.FOLD, Tool.SOLE: _hold_tool()
		Tool.BRACE: _hold_tool(); _rom_pins()
	_blanch = move_toward(_blanch, 1.0 if _press_finger >= 0 else 0.0, delta * (8.0 if _press_finger >= 0 else 1.0 / maxf(0.4, _blanch_time)))
	actor.skin.set_shader_parameter("blanch", _blanch)
	if _blanch > 0.0:
		actor.skin.set_shader_parameter("blanch_dir", cam.global_transform.affine_inverse() * actor.fingertip(_press_finger if _press_finger >= 0 else _blanch_finger))
	if _fist > 0.0:
		_fist -= delta; actor.flex_target = lerpf(0.18, 1.25 * state.finger_mobility, clampf(sin(clampf(_fist / 2.4, 0, 1) * PI) * 1.4, 0, 1))
	else: actor.flex_target = 0.18

func _camera(delta: float) -> void:
	var want: Vector3
	if actor.stairs != null: want = actor.global_transform * Vector3(0, 0.88, 0.05)
	elif tool == Tool.AID and state.profile.leg: want = actor.global_transform * Vector3(0, actor.wrist_height() + 0.02, 0.05)
	elif tool == Tool.AID:
		want = actor.global_transform * (actor.pose.pos("spine02") + Vector3(0, 0.06, 0.08))
	elif tool == Tool.BRACE and rom_view() != null: want = actor.limb.global_transform * rom_view().face
	else:
		want = actor.limb.global_transform * state.profile.axis_point(lerpf(state.profile.t0, state.profile.t1, 0.68 if state.profile.leg else 0.62))
	if _focus == Vector3.ZERO: _focus = want
	_focus = _focus.lerp(want, 1.0 - exp(-delta * 7.0))
	var fwd: float = (actor.stairs.global_rotation.y if actor.stairs != null else actor.global_rotation.y) + _yaw; var d: Vector3 = Vector3(sin(fwd) * cos(_pitch), sin(_pitch), cos(fwd) * cos(_pitch))
	cam.look_at_from_position(_focus + d * _dist, _focus); _light.global_position = _focus + d * _dist * 0.8 + Vector3(0, 0.25, 0); _light.visible = active and actor.stairs == null

func _axis_world(t: float) -> Vector3:
	return actor.limb.global_transform * state.profile.axis_point(t)

func _start_roll() -> void:
	var h: Vector3 = pointer; var m: MaterialDefinition = GameDatabase.material(material)
	if h.z < 0.0 and assist and _near_arm(_mouse): h = Vector3(_axis_t(_mouse), 0.0, 0.0)
	if h.z < 0.0:
		message.emit("Begin met de rol op de arm."); _down = false; return
	if roll_left <= 0.05:
		if not session.use_stock(material):
			message.emit("%s is op. Bestel bij via de voorraad." % m.display_name); _down = false; return
		roll_left = 2.7 if m.kind == MaterialDefinition.Kind.PADDING else 3.6; minutes += 0.4
		if m.cure_minutes > 0.0: sfx.play("water")
		else: sfx.play("pakken")
	_snapshot(); var lim: Vector2 = _wrap_limits(); state.cast.state.waterproof = with_water if material == &"watten" and not state.cast.state.layers.any(func(l: CastState.Layer) -> bool: return l.material == &"watten") else state.cast.state.waterproof; _stroke = state.cast.begin_stroke(material, width, clampf(h.x, lim.x, lim.y) if assist else h.x, h.y, state.hours, color); _front = true; _edge = false; _dir = 0.0; _still = 0.0; _spin = 0.0; _slide = 0.0
	if m.stiffness > 0.0: _new_rigid = true
	_grip_in = 0.0; _thumb_left = 0.0; _since = 0.0; _dirty = true; actor.cast_view.queue_all() if actor.cast_view.nodes.size() > state.cast.state.layers.size() else actor.cast_view._ensure(state.cast.state.layers.size() - 1); roll_view.set_layer_look(material, color, width * 0.01)

## Bereik van de hartlijn van de rol. De hulp houdt hard materiaal achter de knokkels en polstering net daarbuiten.
func _wrap_limits() -> Vector2:
	var p: LimbProfile = state.profile; var half: float = width * 0.005; var soft: bool = GameDatabase.material(material).stiffness <= 0.0
	return Vector2(p.t0 + half + (0.012 if soft else 0.022), p.t_mcp - half - (0.004 if soft else 0.010))

func _near_arm(m: Vector2) -> bool:
	var q: Array[Vector3] = _local_ray(m); var c: Vector3 = state.profile.axis_point(_axis_t(m)); var w: Vector3 = c - q[0]; return (w - q[1] * w.dot(q[1])).length() < (0.13 if state.profile.leg else 0.11)

func _wrap(delta: float) -> void:
	var p: LimbProfile = state.profile; _guides(delta)
	if _stroke == null:
		roll_view.strip.visible = false
		if _roll != null:
			var show: bool = pointer.z >= 0.0 or (assist and _near_arm(_mouse)); _roll.visible = show
			if show: _hold_roll(clampf(_axis_t(_mouse), _wrap_limits().x, _wrap_limits().y) if assist else pointer.x, pointer.y if pointer.z >= 0.0 else 0.0, delta)
			else: (hands["R"] as HandRig).hide_hand(); _support_hand()
		_swish_at = 0.0; return
	if _around_thumb(delta): return
	var step: Vector2 = _guided(delta) if assist else _free(delta); _since += absf(step.x); var moved: float = absf(step.x)
	if moved > 0.0:
		var rad: float = actor.cast_view.outer_radius(_stroke.t, _stroke.theta) + 0.004
		state.cast.advance(_stroke, step.x, step.y, _tension_now); roll_left -= moved * rad; _run += moved * rad; _roll_turn += moved * rad / _roll_r()
		var li: int = state.cast.state.layers.size() - 1; var j1: int = int(_stroke.theta / TAU * p.na); var n: int = int(ceilf(moved / TAU * p.na)) + 3
		actor.cast_view.refresh_layer(li, _stroke.dirty_min - 1, _stroke.dirty_max + 1, j1 - n, j1 + n); _stroke.dirty_min = 9999; _stroke.dirty_max = -1
		if _tension_now > 0.85 and state.pain > 0.3 and randf() < delta * 0.5: actor.react(0.35); speech.emit("Au, dat zit wel erg strak...", 1.6)
		if roll_left <= 0.0:
			if assist and session.use_stock(material):   # met hulp wordt een nieuwe rol vanzelf aangereikt
				roll_left = 2.7 if GameDatabase.material(material).kind == MaterialDefinition.Kind.PADDING else 3.6; minutes += 0.4; sfx.play("pakken"); message.emit("Nieuwe rol gepakt.")
			else: message.emit("De rol is op. Klik opnieuw om een nieuwe rol te pakken."); _release(); return
	_swish_at -= moved   # een zachte veeg per halve slag, zoals de hand die de rol doorgeeft
	if moved > 0.0 and _swish_at <= 0.0: _swish_at = PI; sfx.swish(Sfx.swish_kind(material))
	_hold_roll(_stroke.t, _stroke.theta, delta)

## Wikkelhulp: de rol draait gelijkmatig rond de arm; de muis bepaalt alleen waar hij langs de arm heen gaat.
## Per omwenteling schuift hij hooguit de halve breedte op, zodat iedere slag de vorige voor de helft overlapt.
func _guided(delta: float) -> Vector2:
	var lim: Vector2 = _wrap_limits(); var gap: float = clampf(_axis_t(_mouse), lim.x, lim.y) - _stroke.t; var want: float = 0.0
	if _with_thumb_layer() and _stroke.layer.thumb < 1.0 and _thumb_zone(_stroke.t): gap = 0.0; _still = minf(_still, TAU)   # eerst de duim afmaken, dan pas weer verder
	if absf(gap) > 0.004: want = signf(gap) * minf(1.0, absf(gap) / 0.018); _still = 0.0
	_slide = lerpf(_slide, want, 1.0 - exp(-delta * 12.0))
	if _dir == 0.0: _dir = 1.0
	var go: bool = _still < TAU * 1.15          # aan het begin en eind een volle extra slag, daarna wachten op de speler
	_spin = move_toward(_spin, lerpf(6.5, 11.5, clampf(absf(gap) / 0.07, 0.0, 1.0)) * pace if go else 0.0, delta * (34.0 if go else 40.0)); var dth: float = _spin * delta
	if want == 0.0: _still += dth
	_tension_now = lerpf(_tension_now, tension, 1.0 - exp(-delta * 6.0)); return Vector2(dth * _dir, clampf(_slide * dth / TAU * width * 0.005, -absf(gap), absf(gap)))

## Vrij wikkelen: loodrechte muisbeweging draait de rol om de arm; voorbij de rand gaat hij achterlangs.
func _free(delta: float) -> Vector2:
	var p: LimbProfile = state.profile; var r: Array[Vector3] = _local_ray(_mouse); var o: Vector3 = r[0]; var d: Vector3 = r[1]; var a: Vector3 = p.axis_at(_stroke.t)
	var t_goal: float = clampf(_axis_t(_mouse), p.t0 + width * 0.004, p.t1 - width * 0.003); var c: Vector3 = p.axis_point(_stroke.t)
	var to_cam: Vector3 = o - c; to_cam = (to_cam - a * to_cam.dot(a)).normalized(); var up: Vector3 = a.cross(to_cam)
	var s2: float = (c - o).dot(d); var q: Vector3 = o + d * s2 - c; var rad: float = actor.cast_view.outer_radius(_stroke.t, _stroke.theta) + 0.004; var k: float = q.dot(up) / rad
	if absf(k) > 0.96: _edge = true
	elif _edge and absf(k) < 0.86: _edge = false; _front = not _front
	var phi: float = asin(clampf(k, -1.0, 1.0))
	if _edge: phi = signf(k) * PI * 0.5
	elif not _front: phi = PI - phi
	var v: Vector3 = to_cam * cos(phi) + up * sin(phi); var goal: float = atan2(v.dot(p.radial_at(_stroke.t)), v.dot(p.dorsal_at(_stroke.t))); var dt: float = angle_difference(_stroke.theta, goal)
	if _dir == 0.0 and absf(dt) > 0.12: _dir = signf(dt)
	if dt * _dir <= 0.0: return Vector2.ZERO
	var moved: float = minf(absf(dt), 11.0 * delta); var lim: float = moved / TAU * width * 0.013
	_tension_now = clampf(tension + clampf(moved / maxf(delta, 0.001) / 11.0 - 0.5, 0.0, 0.5) * 0.24, 0.0, 1.0); return Vector2(moved * _dir, clampf(clampf(t_goal - _stroke.t, -1.0, 1.0) * minf(1.0, moved * 1.2), -lim, lim))

func _roll_r() -> float: return lerpf(0.012, 0.027, sqrt(clampf(roll_left / 3.6, 0.0, 1.0) if roll_left > 0.0 else 1.0))

## De rol draait om het ledemaat. Rechts brengt hem voorlangs, links neemt hem achterlangs over; wie vrij is gaat alvast terug.
## Alle posities volgen vloeiend uit de hoek van de rol, zodat er niets verspringt.
func _hold_roll(t: float, th: float, delta: float) -> void:
	var ax: Vector3 = _axis(t); var n: Vector3 = _normal(th, t); var way: float = _dir if _dir != 0.0 else 1.0; var m: Vector3 = _normal(th + PI * 0.5 * way, t); var rr: float = _roll_r(); var lead: float = 0.030 if _stroke != null else 0.0
	var on: Vector3 = _surface(t, th, 0.0008); var at: Vector3 = on + m * lead + n * rr
	if _roll != null:
		var ab: AABB = (_roll as MeshInstance3D).mesh.get_aabb(); var long: int = ab.get_longest_axis_index(); var side: float = ab.size[(long + 1) % 3]
		var ln: Vector3 = Vector3.ZERO; ln[long] = 1.0; var sc: Vector3 = Vector3.ONE * (rr * 2.0 / maxf(side, 0.01)); sc[long] = width * 0.01 / maxf(ab.size[long], 0.01)
		var b: Basis = Basis(ax, _roll_turn * signf(m.cross(n).dot(ax))) * Basis(Quaternion(ln, ax)) * Basis.from_scale(sc)
		_roll.visible = true; _roll.global_transform = Transform3D(b, at - b * ab.get_center())
	if _stroke != null: roll_view.show_strip(on, m, n, ax, lead, width * 0.01, _run)
	var c: Vector3 = _axis_world(t); var to_cam: Vector3 = cam.global_position - c; to_cam = (to_cam - ax * to_cam.dot(ax)).normalized(); var up: Vector3 = _screen_up(ax, to_cam)
	var o: Vector3 = at - c; var dist: float = (o - ax * o.dot(ax)).length(); var phi: float = rad_to_deg(atan2(o.dot(up), o.dot(to_cam)))   # 0 = voor, 90 = boven, 180 = achter
	if phi < -75.0: phi += 360.0
	_grip_in = minf(1.0, _grip_in + delta / 0.35) if _stroke != null else 0.0; var speed: float = lerpf(9.0, 55.0, _grip_in * _grip_in)
	var front: bool = phi <= 100.0; var pr: float = phi; var pl: float = phi; var lift_r: float = 0.0; var lift_l: float = 0.0
	if front: var u: float = smoothstep(0.0, 1.0, (phi + 75.0) / 175.0); pl = lerpf(285.0, 100.0, u); lift_l = sin(u * PI) * 0.045
	else: var u: float = smoothstep(0.0, 1.0, (phi - 100.0) / 185.0); pr = lerpf(100.0, -75.0, u); lift_r = sin(u * PI) * 0.035
	_place_grip("R", c, ax, to_cam, up, pr, clampf(pr, -12.0, 52.0), dist + lift_r, rr, 0.85 if front else 0.5, speed)
	if _stroke != null: _place_grip("L", c, ax, to_cam, up, pl, clampf(pl, 150.0, 222.0), dist + lift_l, rr, 0.5 if front else 0.85, speed)
	else: _support_hand()

func _place_grip(h: String, c: Vector3, ax: Vector3, to_cam: Vector3, up: Vector3, phi: float, wrist: float, dist: float, rr: float, curl: float, speed: float) -> void:
	var a: float = deg_to_rad(phi); var w: float = deg_to_rad(wrist); var n: Vector3 = to_cam * cos(w) + up * sin(w); var f: Vector3 = (-to_cam * sin(w) + up * cos(w)) * (1.0 if h == "R" else -1.0)
	var rig: HandRig = hands[h]; rig.follow = speed; rig.elbow = _elbow(h); rig.curl_goal = curl; rig.thumb_goal = curl * 0.6; rig.place(c + (to_cam * cos(a) + up * sin(a)) * dist + n * (rr + 0.004) - f * 0.004, f, -n, "palm")

## Groene lijnen: tot waar deze laag hoort te lopen. Alleen met wikkelhulp.
func _guides(delta: float) -> void:
	_cover_clock -= delta
	if _cover_clock <= 0.0:
		_cover_clock = 0.3; covered = coverage()
		if _stroke != null: actor.update_cover()
	var k: String = "%s%.1f" % [material, width] if assist and covered < 0.97 else ""
	roll_view.follow()
	if k == _shown_guides: return
	_shown_guides = k
	if k == "": roll_view.hide_guides()
	else: var z: Vector2 = _target(); roll_view.show_guides(actor, z.x, z.y)

func _target() -> Vector2:
	var l: Vector2 = _wrap_limits(); return Vector2(l.x - width * 0.005, l.y + width * 0.005)

## Deel (0..1) van het gebied tussen de lijnen waar genoeg materiaal zit.
func coverage() -> float:
	var ls: Array[CastState.Layer] = []; var d: MaterialDefinition = GameDatabase.material(material); var hard: bool = d.stiffness > 0.0
	for l: CastState.Layer in state.cast.state.layers:
		if not l.fold and (l.material == material or (hard and GameDatabase.material(l.material).stiffness > 0.0)): ls.append(l)
	if ls.is_empty(): return 0.0
	var p: LimbProfile = state.profile; var z: Vector2 = _target(); var need: float = d.ply_mm * (1.8 if hard else 1.4); var n: int = 0; var good: int = 0
	for i: int in range(int(ceilf(p.t_row(z.x + 0.014))), int(p.t_row(z.y - 0.010)) + 1):
		for j: int in range(0, p.na, 3):
			var c: int = i * p.na + j
			if p.thumb_sd[c] < 0.002: continue
			var th: float = 0.0
			for l: CastState.Layer in ls: th += l.thickness[c]
			n += 1; good += 1 if th >= need else 0
	var part: float = 0.0
	for l: CastState.Layer in ls: part = maxf(part, l.thumb)
	return float(good) / maxi(1, n) * (1.0 if not _with_thumb_layer() else 0.85 + 0.15 * part)

## Met hulp gaat het spel vanzelf naar de volgende stap zodra een laag goed zit.
func _advance_step() -> void:
	if not assist or plan == &"": return
	var next: String = ""
	if tool == Tool.TRICOT and not state.cast.state.is_empty():
		if _t_low < state.profile.t0 + 0.075: next = "De kous zit goed."
	elif tool == Tool.WRAP and material == &"watten" and covered >= 0.97: next = "De watten zitten overal goed."
	elif tool == Tool.WRAP and GameDatabase.material(material).stiffness > 0.0 and covered >= 0.97: message.emit("Het gips dekt overal. Nog een laag maakt het steviger; anders kun je het nu aandrukken."); return
	if next == "": return
	var st: String = next_step()
	if st != "": message.emit("%s Volgende stap: %s." % [next, String(TreatmentPlan.STEP_NAMES[st]).to_lower()]); go_step.call_deferred(st)

## Andere hand ondersteunt de vingers van de patient.
func _support_hand() -> void:
	var p: LimbProfile = state.profile; var h: HandRig = hands["L"]; h.follow = 10.0; h.elbow = _elbow("L"); h.curl_goal = 0.35; h.thumb_goal = 0.1
	var palm: Vector3 = actor.limb.global_transform * (p.axis_point(p.t1) + p.axis * 0.118) + _normal(PI, p.t1) * 0.044
	if p.leg: palm = actor.limb.global_transform * (p.axis_point(p.t1) + p.axis_at(p.t1) * 0.035 - p.dorsal_at(p.t1) * 0.030)
	h.place(palm, _reach("L", _normal(0.0, p.t1)), _normal(0.0, p.t1), "palm")

## De opgerolde kous schuift met twee handen omhoog; hij volgt de muis vlot maar nooit met een sprong.
func _tricot() -> void:
	var p: LimbProfile = state.profile
	if not _down:
		roll_view.sock.visible = false
		if pointer.z >= 0.0 or _near_arm(_mouse): _sock_hands(p.t_mcp + 0.012)
		else: (hands["R"] as HandRig).hide_hand(); (hands["L"] as HandRig).hide_hand()
		return
	var goal: float = clampf(_axis_t(_mouse), p.t0 + 0.004, _t_low); var x: float = maxf(goal, lerpf(_t_low, goal, 1.0 - exp(-get_process_delta_time() * 14.0)) - 0.0006)
	x = maxf(x, _t_low - 0.55 * get_process_delta_time())
	if x < _t_low - 0.0002:
		var l: CastState.Layer = state.cast.state.layers[-1]; var li: int = state.cast.state.layers.size() - 1; var ply: float = GameDatabase.material(&"tricot").ply_mm; var a: int = maxi(0, int(ceilf(p.t_row(x)))); var b: int = mini(p.nt - 1, int(p.t_row(_t_low)) + 1)
		for i: int in range(a, b + 1):
			if p.row_t(i) > _t_start: continue
			for c: int in range(i * p.na, (i + 1) * p.na):
				if l.thickness[c] <= 0.0 and p.thumb_sd[c] > -CastLayerSystem.HOLE_MARGIN: l.thickness[c] = ply; l.tension[c] = 0.12
		if _with_thumb_layer() and x < p.thumb_oval.x - p.thumb_oval.z * 1.5: l.thumb = minf(1.0, (p.thumb_oval.x - p.thumb_oval.z * 1.5 - x) / 0.025)   # het losse stukje kous over de duim
		_t_low = x; state.cast.revision += 1; actor.cast_view.queue_layer(li, a - 1, b); _swish_at -= _t_low_old - x if _t_low_old > x else 0.0
		if _swish_at <= 0.0: _swish_at = 0.05; sfx.swish("zacht")
		_t_low_old = x
	actor.skin.set_shader_parameter("cover_on", 1.0); actor.skin.set_shader_parameter("pull", Vector2(_t_low + 0.010, _t_start - 0.010))
	roll_view.show_sock(actor, _t_low, clampf((_t_low - p.t0) / (p.t_mcp - p.t0), 0.0, 1.0) * 0.6 + 0.4); _sock_hands(_t_low)

func _sock_hands(t: float) -> void:
	var c: Vector3 = _axis_world(t); var ax: Vector3 = _axis(t); var to_cam: Vector3 = cam.global_position - c; to_cam = (to_cam - ax * to_cam.dot(ax)).normalized(); var up: Vector3 = _screen_up(ax, to_cam)
	for h: String in ["R", "L"]:   # de een pakt de voorkant, de ander de achterkant
		var ang: float = deg_to_rad(18.0 if h == "R" else 188.0); var n: Vector3 = to_cam * cos(ang) + up * sin(ang); var f: Vector3 = (-to_cam * sin(ang) + up * cos(ang)) * (1.0 if h == "R" else -1.0)
		var rig: HandRig = hands[h]; rig.follow = 26.0; rig.elbow = _elbow(h); rig.curl_goal = 0.42; rig.thumb_goal = 0.45; rig.place(_along(c, n, t) + n * 0.010 - f * 0.03, f, -n, "palm")

## Punt op het buitenoppervlak in wereldrichting n vanaf de hartlijn.
func _along(c: Vector3, n: Vector3, t: float) -> Vector3:
	var p: LimbProfile = state.profile; var d: Vector3 = (actor.limb.global_basis.inverse() * n).normalized(); return c + n * actor.cast_view.outer_radius(t, atan2(d.dot(p.radial_at(t)), d.dot(p.dorsal_at(t))))

func _screen_up(ax: Vector3, to_cam: Vector3) -> Vector3:
	var up: Vector3 = ax.cross(to_cam).normalized(); return up if up.dot(cam.global_basis.y) >= 0.0 else -up

## De speler staat achter de camera: zijn ellebogen zitten links en rechts onder in beeld.
func _elbow(h: String) -> Vector3: return cam.global_transform * Vector3(0.27 if h == "R" else -0.14, -0.40, -_dist * 0.70)

func _splint_w() -> float: return 0.13 if state.profile.leg else 0.08

func _splint() -> void:
	if _tool_node != null: _tool_node.visible = false
	if not _down: return
	var lim: Vector2 = Vector2(state.profile.t0 + 0.012, state.profile.t_mcp - 0.008); var x: float = clampf(_axis_t(_mouse), lim.x, lim.y) if assist else _axis_t(_mouse)
	if absf(x - _last_t) >= 0.004:
		_last_t = x; state.cast.state.layers.pop_back(); state.cast.place_splint(&"spalk", _th_start, _splint_w(), minf(_t_start, _last_t), maxf(_t_start, _last_t), state.hours); actor.cast_view.queue_layer(state.cast.state.layers.size() - 1, 0, state.profile.nt - 1)
	(hands["R"] as HandRig).curl_goal = 0.1; (hands["R"] as HandRig).place(_surface(_last_t, _th_start, 0.006), _reach("R", _normal(_th_start, _last_t)), -_normal(_th_start, _last_t), "palm"); _support_hand()

# ------------------------------------------------------------------ duim
var _thumb_a: float = 0.0
var _thumb_left: float = 0.0           ## radialen die de rol nog om de duim draait voor hij teruggaat naar de hand
var _since: float = 0.0                ## radialen om de hand sinds de vorige keer om de duim

func _with_thumb_layer() -> bool: return with_thumb and not state.profile.leg and (plan == &"" or plan in TreatmentPlan.SHAPED)

func _thumb_zone(t: float) -> bool: return t > state.profile.thumb_oval.x - state.profile.thumb_oval.z * 1.3

## Een rol gaat om en om: een slag om de hand, dan schuin door de plooi om de duim en weer terug. Geeft true zolang hij om de duim draait.
func _around_thumb(delta: float) -> bool:
	if not _with_thumb_layer() or _stroke == null or not _thumb_zone(_stroke.t): return false
	var l: CastState.Layer = _stroke.layer; var li: int = state.cast.state.layers.size() - 1
	if l.thumb >= 1.0: return false
	if _thumb_left <= 0.0:
		if _since < TAU * 0.6 and not (_spin < 0.5 and _still > PI): return false
		_thumb_left = TAU * SpicaMesh.TURNS * 0.5 + 0.01; _since = 0.0; _still = 0.0; actor.cast_view._spica(li)
	var d: float = minf(delta * 8.0 * pace, _thumb_left); _thumb_left -= d; _thumb_a += d; state.cast.state.wrap_thumb(l, l.thumb + d / (TAU * SpicaMesh.TURNS)); state.cast.revision += 1; _dirty = true
	roll_left -= d * 0.018; _run += d * 0.018; _roll_turn += d * 0.9; _swish_at -= d; actor.cast_view.grow_thumb(li); roll_view.strip.visible = false
	if _swish_at <= 0.0: _swish_at = PI; sfx.swish(Sfx.swish_kind(material))
	if l.thumb >= 1.0: _thumb_left = 0.0; message.emit("De duim zit erin; het topje blijft vrij om te bewegen.")
	var f: Array[Vector3] = actor.cast_view.thumb_spot(li, l.thumb, _thumb_a); var rr: float = _roll_r() * 0.8
	if _roll != null:
		var ab: AABB = (_roll as MeshInstance3D).mesh.get_aabb(); var long: int = ab.get_longest_axis_index(); var ln: Vector3 = Vector3.ZERO; ln[long] = 1.0; var sc: Vector3 = Vector3.ONE * (rr * 2.0 / maxf(ab.size[(long + 1) % 3], 0.01)); sc[long] = 0.045 / maxf(ab.size[long], 0.01)
		var b: Basis = Basis(f[1], _roll_turn) * Basis(Quaternion(ln, f[1])) * Basis.from_scale(sc); _roll.visible = true; _roll.global_transform = Transform3D(b, f[0] + f[2] * rr - b * ab.get_center())
	var h: HandRig = hands["R"]; h.follow = 14.0; h.elbow = _elbow("R"); h.curl_goal = 0.8; h.thumb_goal = 0.5; h.place(f[0] + f[2] * rr + cam.global_basis.x * 0.035 + cam.global_basis.z * 0.02, _reach("R", cam.global_basis.z), -cam.global_basis.z, "palm"); _support_hand()
	return true

## Loopzool: een ronde zool onder het harde gips, waarop de patient mag staan.
func _put_sole() -> void:
	if not state.profile.leg or state.cast.rigid_mean() <= 0.0: message.emit("Leg eerst het gips om het been aan; daarna zet je de zool eronder."); return
	if state.cast.state.sole: message.emit("De loopzool zit er al onder."); return
	_snapshot(); state.cast.state.sole = true; with_sole = true; _dirty = true; actor._update_walker(); sfx.play("klittenband"); minutes += 2.0; state.cast.revision += 1
	message.emit("De loopzool zit vast. Leg uit dat staan pas mag als het gips echt hard is."); changed.emit()

## Afneembare polsbrace: in een keer om de pols, met de duim vrij.
func _put_brace() -> void:
	if not state.cast.state.is_empty() and state.cast.rigid_mean() > 0.0: message.emit("Er zit al een hard verband om. Verwijder dat eerst."); return
	if not session.use_stock(brace_id): message.emit("%s is niet op voorraad." % GameDatabase.material(brace_id).display_name); return
	if not state.cast.state.is_empty(): state.cast.remove_all()
	var p: LimbProfile = state.profile; var a: float = p.t_wrist - 0.105; var b: float = p.t_mcp - 0.022
	if brace_id == &"walker": a = p.t0 + 0.035; b = p.t_mcp - 0.004
	elif p.leg: a = p.t_wrist - 0.15; b = p.t_mcp - 0.055
	if RomBrace.KINDS.has(brace_id): _put_rom(); return
	_snapshot(); state.cast.place_splint(brace_id, 0.0, 1.0, a, b, state.hours); state.cast.state.cure = 1.0; _new_rigid = true; _rebuild(); sfx.play("klittenband"); minutes += 2.0
	message.emit("De walker zit om. Controleer of de banden goed aansluiten en de tenen vrij zijn." if brace_id == &"walker" else "De brace zit om. Controleer of hij goed aansluit en de vingers vrij zijn.")

# ------------------------------------------------------------------ scharnierbrace afstellen
var _drag_pin: int = -1
var _rom_last: float = 0.0

func rom_kind() -> StringName: return RomBrace.kind_of(state.cast.state) if state != null else &""
func rom_view() -> RomBraceView: return actor._walker as RomBraceView if is_instance_valid(actor) and actor._walker is RomBraceView else null

func _put_rom() -> void:
	var far: bool = RomBrace.KINDS[brace_id]["lang"]
	if state.profile.long != far and not set_shape(far): return
	var p: LimbProfile = state.profile; _snapshot(); RomBrace.put(state, brace_id); _new_rigid = true; _rebuild(); sfx.play("klittenband"); minutes += 3.0
	_dist = 0.36 if p.leg else 0.34; _pitch = 0.22; _focus_side(); changed.emit()
	message.emit("De brace zit om, maar het scharnier staat nog helemaal open. Sleep de gele en de blauwe pen naar de juiste graden.")

## Kijkt recht op de gradenschijf.
func _focus_side() -> void:
	var v: RomBraceView = rom_view()
	if v == null: return
	var d: Vector3 = (actor.limb.global_basis * v.out).normalized(); _yaw = atan2(d.x, d.z) - actor.global_rotation.y; _pitch = clampf(asin(clampf(d.y, -1.0, 1.0)), -0.2, 1.1)

func _grab_pin() -> void:
	var v: RomBraceView = rom_view(); var best: float = 80.0; _drag_pin = -1
	if v == null: return
	for i: int in 2:
		var d: float = cam.unproject_position(v.pins[i].global_position).distance_to(_mouse)
		if d < best: best = d; _drag_pin = i
	if _drag_pin >= 0: sfx.play("klik")

func _rom_pins() -> void:
	var v: RomBraceView = rom_view()
	if v == null: return
	for l: Label3D in v.tags: l.visible = true
	if _drag_pin < 0 or not _down: return
	var r: Array[Vector3] = _local_ray(_mouse); var deg: float = v.degrees_at(r[0], r[1])
	if not is_nan(deg): set_rom(_drag_pin == 1, deg)

func set_rom(upper: bool, deg: float) -> void:
	var c: CastState = state.cast.state
	if not RomBrace.set_limit(c, upper, deg): return
	sfx.play("klik"); minutes += 0.1
	if rom_view() != null: rom_view().set_limits(c.rom)
	var k: StringName = rom_kind(); var t: String = "%s ingesteld: %s." % [TreatmentPlan.PLANS[k]["naam"], RomBrace.range_text(k, c.rom)]
	if not state.timeline.is_empty() and state.timeline[-1]["kind"] == "scharnier" and is_equal_approx(float(state.timeline[-1]["h"]), state.hours): state.timeline.pop_back()
	state.log_event("scharnier", t, {"van": c.rom.x, "tot": c.rom.y}); changed.emit()

func nudge_rom(upper: bool, dir: float) -> void:
	var c: CastState = state.cast.state; set_rom(upper, (c.rom.y if upper else c.rom.x) + dir * float(RomBrace.KINDS[rom_kind()]["stap"]))

func play_rom() -> void:
	actor.play_rom(); minutes += 0.5
	if RomBrace.excess(rom_kind(), state.cast.state, state.day()) > 20.0 and state.pain > 0.3: speech.emit("Au, zo ver wil hij nog niet!", 2.4); actor.react(0.4)

# ------------------------------------------------------------------ behandelkeuze en ongedaan maken
func choose_plan(id: StringName) -> void:
	if id != plan and not id in TreatmentPlan.SHAPED: with_thumb = false; set_shape(RomBrace.KINDS.has(id) and bool(RomBrace.KINDS[id]["lang"]))
	if not id in TreatmentPlan.WATER: with_water = false
	if not id in TreatmentPlan.SOLED: with_sole = false
	plan = id; state.log_event("behandelkeuze", "Gekozen: %s." % plan_name().to_lower(), {"keuze": String(id), "lang": state.profile.long, "duim": with_thumb, "waterdicht": with_water, "loopgips": with_sole})
	if id == &"geen": set_tool(Tool.EXAM); message.emit("Je kiest voor geen verband. Geef de patiënt duidelijke adviezen mee.")
	else: go_step(next_step())

## Kort of lang gips. Bij lang gips houdt de patiënt elleboog of knie meteen in de goede stand.
func set_shape(extended: bool) -> bool:
	if not state.set_long(extended): return false
	actor.apply_profile(); _undo.clear(); _shown_guides = ""
	if state.profile.leg: _dist = 1.05 if extended else 0.86
	else: _dist = 0.76 if extended else 0.52; _yaw = 1.05 * _side() if extended else 0.25; _pitch = 0.42 if extended else 0.62   # van opzij: dan zie je hand, elleboog en bovenarm
	return true

func plan_name() -> String:
	var n: String = Words.fit(TreatmentPlan.PLANS[plan]["naam"], state.profile.leg)
	if plan in TreatmentPlan.SHAPED: n += ", " + state.profile.side_word() + (" met duim" if with_thumb else "") + (", waterdicht" if with_water else "") + (", loopgips" if with_sole else "")
	return n

func next_step() -> String: return TreatmentPlan.next_step(plan, state.cast, with_thumb, with_water, with_sole)

func go_step(step: String) -> void:
	if not is_instance_valid(actor) or state == null: return   # patiënt is net vertrokken
	match step:
		"zool": set_tool(Tool.SOLE)
		"tricot": set_tool(Tool.TRICOT)
		"watten": material = &"watten"; width = _wide(material); tension = 0.25; set_tool(Tool.WRAP)
		"gips": material = plan if plan in [&"kunststof", &"kalkgips", &"softcast"] else &"kunststof"; width = _wide(material); tension = 0.33; set_tool(Tool.WRAP)
		"zwachtel": material = &"zwachtel"; width = _wide(material); tension = 0.3; set_tool(Tool.WRAP)
		"spalk": set_tool(Tool.SPLINT)
		"modelleren": set_tool(Tool.MOLD)
		"randen": set_tool(Tool.FOLD)
		"brace": brace_id = &"brace"; set_tool(Tool.BRACE)
		"walker": brace_id = &"walker"; set_tool(Tool.BRACE)
		"rom": brace_id = plan; set_tool(Tool.BRACE)

## Breedte die bij het ledemaat past: 7,5 cm voor een arm, 10 cm voor een been.
func _wide(m: StringName) -> float:
	var w: Array = Array(GameDatabase.material(m).widths_cm); var goal: float = 10.0 if state.profile.leg else 7.5; w.sort_custom(func(a: float, b: float) -> bool: return absf(a - goal) < absf(b - goal)); return w[0]

func _snapshot() -> void:
	_undo.append({"cast": state.cast.state.copy(), "rigid": _new_rigid})
	if _undo.size() > 8: _undo.pop_front()

func can_undo() -> bool:
	return not _undo.is_empty()

func undo() -> void:
	if _undo.is_empty() or _down: return
	var u: Dictionary = _undo.pop_back(); state.cast.state = u["cast"]; state.cast.revision += 1; _new_rigid = u["rigid"]; roll_left = 0.0; _rebuild(); sfx.play("pakken"); message.emit("Laatste handeling teruggedraaid.")

func _mold(delta: float) -> void:
	var tip: bool = Input.is_key_pressed(KEY_SHIFT); var h: HandRig = hands["R"]
	if pointer.z < 0.0:
		h.hide_hand(); return
	h.curl_goal = 0.5 if tip else 0.16; h.thumb_goal = 0.1; h.place(_surface(pointer.x, pointer.y, 0.002 if _down else 0.03), _reach("R", _normal(pointer.y, pointer.x)), -_normal(pointer.y, pointer.x), "tip" if tip else "palm"); _support_hand()
	if not _down:
		return
	_mold_clock += delta
	if _mold_clock > 0.07:
		if state.cast.mold(pointer.x, pointer.y, _mold_clock * 1.4, tip):
			var r: int = int(state.profile.t_row(pointer.x)); var j: int = int(roundf(pointer.y / TAU * state.profile.na)); var wd: float = 0.022 if tip else 0.06; var dr: int = int(ceilf(wd / (state.profile.t1 - state.profile.t0) * state.profile.nt)); var dj: int = mini(state.profile.na / 2, int(ceilf(wd / 0.028 / TAU * state.profile.na)))
			for li: int in range(1, state.cast.state.layers.size()): actor.cast_view.queue_layer(li, r - dr, r + dr, j - dj, j + dj)
			if absf(pointer.x - state.profile.t_fracture) < 0.03: actor.react(state.pain * 0.4)
		else: message.emit("Er is geen zacht gips om aan te drukken."); _down = false
		_mold_clock = 0.0

func _saw(delta: float) -> void:
	if _tool_node != null:
		_tool_node.visible = pointer.z >= 0.0 or _down
	if pointer.z < 0.0 and not _down:
		(hands["R"] as HandRig).hide_hand(); return
	var tx: float = _axis_t(_mouse) if _down else pointer.x; var th: float = _th_start if _down else pointer.y; _tool_at(_last_t if _down else tx, th, -0.0025 if _down and state.cast.has_rigid() else 0.010)
	if _down and state.cast.has_rigid():
		var t: float = move_toward(_last_t, tx, 0.09 * delta)
		if absf(t - _last_t) > 0.0004:
			state.cast.saw(_last_t, t, th); var p: LimbProfile = state.profile; var a: int = int(p.t_row(minf(t, _last_t))) - 2; var b: int = int(p.t_row(maxf(t, _last_t))) + 2; var j: int = int(roundf(fposmod(th, TAU) / TAU * p.na))
			for li: int in state.cast.state.layers.size():
				if GameDatabase.material(state.cast.state.layers[li].material).stiffness > 0.0: actor.cast_view.refresh_layer(li, a, b, j - 2, j + 2)
			_last_t = t; minutes += delta * 0.05
		_tool_node.position += Vector3(randf() - 0.5, 0, randf() - 0.5) * 0.0004
		_dust.global_position = _surface(t, th); _dust.emitting = true; sfx.loop("zaag", false); sfx.loop("zaag_gips", true, -4.0, 0.95)
	else: sfx.loop("zaag_gips", false); sfx.loop("zaag", _down, -6.0, 1.05)

func _tool_at(t: float, th: float, lift: float) -> void:
	if _tool_node is SawView:
		var sw: SawView = _tool_node; var out: Vector3 = _normal(th, t); var al: Vector3 = _axis(t); var side: float = al.dot(cam.global_basis.x * 0.75 - cam.global_basis.y * 0.65)
		if _saw_side == 0.0 or (absf(side) > 0.3 and not _down): _saw_side = signf(side + 0.001)
		al *= _saw_side   # steel naar de speler toe, zodat je langs de zaag het blad ziet
		var sd: Vector3 = cam.global_basis.x - al * al.dot(cam.global_basis.x); out = (out + (sd - out * sd.dot(out)) * 0.5).normalized()
		var stem: Vector3 = sw.aim(_surface(t, th, lift), out, al, cam.global_position - _surface(t, th)); sw.visible = true; sw.running = _down
		var lie: float = pow(absf(stem.dot(cam.global_basis.x)), 2.0); var fd: Vector3 = -cam.global_basis.x * 0.55 - cam.global_basis.z * (0.8 - 0.5 * lie) + cam.global_basis.y * 1.1 * lie;   # ligt de zaag dwars, dan grijpt de hand van onderen
		fd = (fd - stem * fd.dot(stem)).normalized(); var pn: Vector3 = (-stem).cross(fd)
		var hr: HandRig = hands["R"]; hr.follow = 24.0; hr.elbow = _elbow("R"); hr.curl_goal = 1.0; hr.thumb_goal = 0.7; hr.place(sw.global_transform * SawView.GRIP - pn * 0.024, fd, pn, "palm"); return
	var n: Vector3 = _normal(th, t); var ax: Vector3 = _axis(t); var dir: Vector3 = (n * 0.55 + cam.global_basis.x * 0.85 + cam.global_basis.y * 0.15).normalized()
	var ab: AABB = (_tool_node as MeshInstance3D).mesh.get_aabb(); var long: int = ab.get_longest_axis_index(); var ln: Vector3 = Vector3.ZERO; ln[long] = 1.0
	var b: Basis = Basis(Quaternion(ln, dir)); var end: Vector3 = ab.get_center(); end[long] = ab.position[long]
	_tool_node.visible = true; _tool_node.global_transform = Transform3D(b, _surface(t, th, lift) - b * end)
	var g: Vector3 = _surface(t, th, lift) + dir * ab.size[long] * 0.6; var h: HandRig = hands["R"]; h.curl_goal = 1.0; h.thumb_goal = 0.7; h.place(g + cam.global_basis.x * 0.018, _reach("R", cam.global_basis.x), -cam.global_basis.x, "palm")
	if h.global_basis.determinant() == 0.0: h.hide_hand()

func _hold_tool() -> void:
	if _tool_node == null:
		return
	_tool_node.visible = pointer.z >= 0.0
	if _tool_node.visible: _tool_at(pointer.x, pointer.y, 0.004)
	else: (hands["R"] as HandRig).hide_hand()

var _crack: int = 0

func _spread(d: float) -> void:
	if absf(d) > 0.0 and Time.get_ticks_msec() - _crack > 900: _crack = Time.get_ticks_msec(); sfx.play("kraak", Vector3.INF, -3.0)
	if state.cast.spread(state.cast.state.split_gap_mm + d):
		actor.cast_view.refresh_rigid()
		if state.cast.state.split_gap_mm > 3.0 and state.constriction > 0.4: speech.emit("Ohh... dat geeft lucht.", 2.0)
	else: message.emit("Zaag het gips eerst over de volle lengte open."); _down = false

func _remove() -> void:
	var c: CastLayerSystem = state.cast
	if c.state.is_empty():
		message.emit("Er zit geen verband om."); return
	if c.rigid_mean() > 0.0 and c.state.cure > 0.5 and c.cut_lines() < 2 and c.has_kind(MaterialDefinition.Kind.RIGID):
		message.emit("Hard gips: zaag eerst twee lijnen in de lengte (nu %d)." % c.cut_lines()); return
	for m: MeshInstance3D in actor.cast_view.nodes:   # losse schaal wordt weggetild
		var g: MeshInstance3D = m.duplicate(); add_child(g); g.global_transform = m.global_transform
		var tw: Tween = create_tween(); tw.tween_property(g, "global_position", g.global_position + _normal(0.0, 0.0) * 0.22 + cam.global_basis.x * 0.3, 0.9).set_trans(Tween.TRANS_CUBIC); tw.tween_callback(g.queue_free)
	state.cast.remove_all(); state.finish_cast(); set_shape(InjurySites.near_joint(state.profile.site) and state.fracture.callus < 0.4); with_thumb = false; with_water = false; with_sole = false; _new_rigid = false; _dirty = false; _undo.clear(); state.log_event("verwijderd", "Verband verwijderd; huid geïnspecteerd."); actor.sync_state(); sfx.play("schaar"); sfx.play("stof"); minutes += 3.0; changed.emit()

# ------------------------------------------------------------------ onderzoek
func _finger_name(f: int) -> String:
	return ["grote teen", "tweede teen", "middelste teen", "vierde teen", "kleine teen"][f - 1] if state.profile.leg else ["duim", "wijsvinger", "middelvinger", "ringvinger", "pink"][f - 1]

func _do_exam(h: Vector3) -> void:
	var f: int = _nearest_finger(_mouse); var p: LimbProfile = state.profile; var z: int = p.zone_of[p.cell(int(p.t_row(clampf(h.x, p.t0, p.t1))), int(fposmod(h.y, TAU) / TAU * p.na) % p.na)] if h.z >= 0.0 else -1
	minutes += 0.5
	match exam:
		"Inspectie":
			if z >= 0: _report(ClinicalAssessment.inspect_skin(state, z))
			elif f > 0: _report(ClinicalAssessment.temperature(state, _finger_name(f)))
		"Palpatie":
			if z >= 0:
				var near: bool = absf(h.x - p.t_fracture) < (0.05 if p.leg else 0.025) if p.shaft else absf(h.x - p.t_fracture) < 0.018 if not p.leg else absf(h.x - p.t_fracture) < 0.028 and absf(angle_difference(h.y, float(p.landmarks["plek van de breuk"]["t_theta"][1]))) < 0.9; var name_l: String = ""
				var spot: String = ""; var sites: Array[StringName] = []
				for x: StringName in [p.site, p.extra_site]:
					if x != &"": sites.append(x)
				if p.site != &"": near = false
				for i: int in sites.size():   # losse breukplekken hebben hun eigen drukpunt
					var q0: Vector2 = p.tender[i]; var big: bool = InjurySites.high(sites[i])
					if absf(h.x - maxf(q0.x, p.t0 + 0.004)) < (0.042 if p.leg else 0.032 if big else 0.016) and (sites[i] == &"schouder" or absf(angle_difference(h.y, q0.y)) < (1.0 if big else 0.9)): near = true; spot = InjurySites.ALL[sites[i]]["plek"]
				for k: String in p.landmarks:
					var q: Array = p.landmarks[k]["t_theta"]; var d: float = Vector2(h.x - float(q[0]), angle_difference(h.y, float(q[1])) * 0.028).length()
					if d < 0.012: name_l = k
				var r: ClinicalAssessment.Finding = ClinicalAssessment.palpate(state, z, near, name_l.begins_with("snuif"), spot)
				if name_l in ["plek van de breuk", "fractuurzone radius"] or spot != "": name_l = ""
				if name_l != "": r.place += " (" + String(Words.SPOTS.get(name_l, name_l)) + ")"
				_report(r)
		"Capillaire refill":
			if f > 0: _press_finger = f
			else: message.emit("Druk op een vingertop.")
		"Kleur en temperatuur": _report(ClinicalAssessment.temperature(state, _finger_name(f) if f > 0 else "vingers"))
		"Sensibiliteit":
			var area: String = "n. medianus" if f in [1, 2, 3] else "n. ulnaris" if f in [4, 5] else ("n. medianus" if z % 4 == 2 else "n. ulnaris" if z % 4 == 1 else "n. radialis") if p.leg and z >= 16 else "n. radialis" if z >= 16 and z % 4 in [0, 1] else ""
			if area != "": _report(ClinicalAssessment.sensibility(state, area))
			else: message.emit("Raak een teen, de voetzool of de wreef aan met het draadje." if p.leg else "Raak een vingertop of de handrug bij de duim aan met het draadje.")
		"Motoriek": _fist = 2.4; _report(ClinicalAssessment.stretch_test(state) if InjurySites.near_joint(state.profile.site) and h.x < p.t_wrist * 0.5 else ClinicalAssessment.motor_test(state, "vuist maken en strekken"))
		"Passief strekken": actor.flex_target = -0.1; _report(ClinicalAssessment.passive_stretch(state))
		"Gewrichtsfunctie": _report(ClinicalAssessment.range_of_motion(state))
		"Pijnscore":
			var n: int = ClinicalAssessment.ask_nrs(state); speech.emit("Een %d, zou ik zeggen." % n, 1.8); state.log_event("onderzoek", "Pijncijfer: %d." % n, {"actie": "Pijnscore"})
			var g: ClinicalAssessment.Finding = ClinicalAssessment.Finding.new(); g.action = "Pijnscore"; g.place = "cijfer van de patiënt"; g.text = "%d van 10." % n; g.abnormal = n >= 6; finding.emit(g)

func _report(f: ClinicalAssessment.Finding) -> void:
	finding.emit(f)
	if f.pain > 0.3:
		actor.react(f.pain); sfx.play("pijn%d" % (randi() % 2), actor.global_position + Vector3(0, 1.2, 0), -4.0 + f.pain * 6.0)
		speech.emit("Au! Daar, ja!" if f.pain > 0.65 else "Dat is gevoelig.", 1.4)
	elif f.action == "Sensibiliteit": speech.emit("Ja, dat voel ik." if f.value > 0.72 else "Raak je me nu aan? Het voelt doof.", 1.5)

func _exam_visuals(_delta: float) -> void:
	var h: HandRig = hands["R"]; var f: int = _press_finger if _press_finger >= 0 else _nearest_finger(_mouse)
	if exam == "Sensibiliteit" and _tool_node != null:
		var at: Vector3 = actor.fingertip(f) if f > 0 else _surface(pointer.x, pointer.y) if pointer.z >= 0.0 else Vector3.INF
		_tool_node.visible = at != Vector3.INF
		if _tool_node.visible:
			var ab: AABB = (_tool_node as MeshInstance3D).mesh.get_aabb(); var l: int = ab.get_longest_axis_index(); var ln: Vector3 = Vector3.ZERO; ln[l] = 1.0; var dir: Vector3 = (Vector3.UP + cam.global_basis.x * 0.6 + cam.global_basis.z * 0.4).normalized(); var b: Basis = Basis(Quaternion(ln, dir)); var e: Vector3 = ab.get_center(); e[l] = ab.position[l]
			_tool_node.global_transform = Transform3D(b, at + dir * (0.004 if _down else 0.03) - b * e)
		return
	if exam in ["Palpatie", "Kleur en temperatuur", "Capillaire refill", "Passief strekken"] and (f > 0 or pointer.z >= 0.0):
		h.curl_goal = 0.42; h.thumb_goal = 0.35
		if f > 0: h.place(actor.fingertip(f) + Vector3(0, 0.012, 0), -_axis(state.profile.t1) * 0.6 + cam.global_basis.x * -0.7, Vector3.DOWN, "tip")
		else: h.place(_surface(pointer.x, pointer.y, 0.001 if _down else 0.022), _reach("R", _normal(pointer.y, pointer.x)) - _normal(pointer.y, pointer.x) * 0.3, -_normal(pointer.y, pointer.x), "tip")
	else: h.hide_hand()

# ------------------------------------------------------------------ hulpmiddelen
func _make_sling(id: StringName, tied: bool) -> void:
	if state.profile.leg: return
	if sling != null:
		sling.queue_free()
	sling = SlingView.create(id); actor.set_arm(PatientActor.ArmPose.SLING, tied); sling.attach(actor, id, tied)

func _leg_tool(t: Tool) -> void:
	if t == Tool.AID:
		_pitch = 0.05; _yaw = 0.5 * _side(); _dist = 1.45
		if state.aid == &"krukken" and actor.sitting: _stand_up()
	else:
		_sit_again()
		if _dist > 1.2 or _dist < 0.6 or absf(_yaw) < 0.6: _dist = 1.05 if state.profile.long else 0.86; _pitch = 0.42; _yaw = 1.12 * _side()
		actor.set_arm(PatientActor.ArmPose.REST_TABLE)

func _side() -> float: return 1.0 if state.profile.side == "L" else -1.0

# ------------------------------------------------------------------ krukken: de patient staat, jij zet de greep op polshoogte
var _seat_z: float = INF
var _off_bed: bool = false
var _crutch_raw: float = 0.0
const HOLE_CM: float = 2.5

func _stand_up() -> void:
	if actor.lying:   # van het bed af, ernaast staan
		if _seat_z == INF: _seat_z = actor.position.x; _off_bed = true
		actor.lying = false; actor.grip = 0.0; actor.grip_goal = 0.0; actor.rise(); create_tween().tween_property(actor, "position:x", _seat_z + 0.85, 1.0); return
	if _seat_z == INF: _seat_z = actor.position.z
	actor.grip = 0.0; actor.grip_goal = 0.0; actor.rise(); create_tween().tween_property(actor, "position:z", _seat_z + 0.42, 0.9)

func _sit_again() -> void:
	if _seat_z == INF or actor.stairs != null: return
	if _off_bed: _off_bed = false; actor.lying = true; create_tween().tween_property(actor, "position:x", _seat_z, 1.0); _seat_z = INF; actor.transition(actor.sit); return
	create_tween().tween_property(actor, "position:z", _seat_z, 0.9); _seat_z = INF; actor.transition(actor.sit)

func _slide_crutch(cm: float) -> void:
	if state.aid != &"krukken": message.emit("Pak eerst de krukken uit de lijst."); return
	var old: float = state.crutch_cm; _crutch_raw = clampf(_crutch_raw + cm, -15.0, 15.0); state.crutch_cm = roundf(_crutch_raw / HOLE_CM) * HOLE_CM; actor.grip_goal = 0.0
	if old != state.crutch_cm: sfx.play("klik")

func give_crutches() -> void:
	actor.grip_goal = 1.0; minutes += 4.0; state.log_event("hulpmiddel", "Krukken afgesteld en meegegeven.", {"cm": state.crutch_cm})
	speech.emit("Zo sta ik goed." if absf(state.crutch_cm) < 2.0 else "Mijn schouders gaan er wel van omhoog." if state.crutch_cm > 0.0 else "Ik moet wel erg voorover leunen.", 2.2)

func start_aid(id: StringName) -> void:
	if state.profile.leg and id == &"rolstoel":
		_sit_again(); state.aid = id; state.crutch_cm = 0.0; actor.loan = false; actor.update_crutches(); state.log_event("hulpmiddel", "Rolstoel geregeld."); minutes += 3.0; speech.emit("Daar kan ik voorlopig wel mee vooruit.", 2.2); return
	if state.profile.leg:
		if actor.mates.any(func(m: PatientActor.Mate) -> bool: return m.state.profile.leg): speech.emit("Op krukken? Maar ik heb aan beide benen iets.", 2.6); message.emit("Met twee gewonde benen kan de patiënt niet op krukken staan. Denk aan een rolstoel."); return
		if actor.mates.size() > 0: message.emit("Let op: op krukken steunt de patiënt ook op de gewonde arm.")
		if state.aid != id:
			state.aid = id; state.crutch_cm = [-10.0, -7.5, 7.5, 10.0][state.seed_value % 4]; state.log_event("hulpmiddel", "Krukken gepakt.")
		_crutch_raw = state.crutch_cm; actor.loan = false; actor.update_crutches(); set_tool(Tool.AID); sfx.play("pakken"); message.emit("Zet de grijze greep op polshoogte, met de armen losjes omlaag. Sleep omhoog of omlaag."); return
	if GameDatabase.aid(id).limb == "leg": return
	remove_aid(); set_tool(Tool.AID); _make_sling(id, false); actor.set_arm(PatientActor.ArmPose.SLING, true); sfx.play("pakken"); message.emit("De band hangt over de andere schouder en schuin over de rug. Leg het ene uiteinde om de onderarm bij de elleboog en het andere om de pols." if id == &"draagband" else "%s ligt onder de onderarm. Breng beide punten naar de hals." % GameDatabase.aid(id).display_name)

func remove_aid() -> void:
	if state.profile.leg:
		if state.aid != &"": state.log_event("hulpmiddel", "%s teruggezet." % GameDatabase.aid(state.aid).display_name); state.aid = &""; actor.update_crutches()
		return
	if sling != null:
		sling.queue_free(); sling = null
	if state.aid != &"":
		state.aid = &""; state.log_event("hulpmiddel", "Hulpmiddel afgedaan.")

const AID_REACH: float = 95.0          ## zo dichtbij (schermpunten) loslaten is raak

func _screen(p: Vector3) -> Vector2: return cam.unproject_position(actor.skeleton.global_transform * p)

func _grab_corner() -> void:
	if sling == null:
		message.emit("Kies eerst een hulpmiddel in de lijst."); return
	var bd: float = 150.0
	for i: int in 2:   # een uiteinde dat al vastzit pak je alleen als je er precies op klikt
		var d: float = _screen(sling.corner[i]).distance_to(_mouse) + (90.0 if sling.attached[i] else 0.0)
		if d < bd:
			bd = d; _drag_corner = i

func _aid(_delta: float) -> void:
	if state.profile.leg: return
	if _grips.is_empty():
		for i: int in 2:
			var g: MeshInstance3D = MeshInstance3D.new(); var sm: SphereMesh = SphereMesh.new(); sm.radius = 0.013; sm.height = 0.026; g.mesh = sm; var gm: StandardMaterial3D = StandardMaterial3D.new(); gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.albedo_color = Color(1.0, 0.78, 0.2, 0.92); gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.no_depth_test = true; gm.render_priority = 10; g.material_override = gm; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(g); _grips.append(g)
	for i: int in 2:
		var on: bool = sling != null and not sling.attached[i]; _grips[i].visible = on
		if on: _grips[i].global_position = actor.skeleton.global_transform * sling.corner[i]
		_rings[i].visible = on
		if on:
			_rings[i].global_position = actor.skeleton.global_transform * sling.target_point(i); _rings[i].look_at(cam.global_position); _rings[i].rotate_object_local(Vector3.RIGHT, PI * 0.5)
			(_rings[i].material_override as StandardMaterial3D).albedo_color = Color(0.2, 1.0, 0.7) if _drag_corner == i else Color(0.2, 0.9, 0.7, 0.45)
	if sling == null:
		return
	var h: HandRig = hands["R"]
	if _drag_corner >= 0 and _down:
		var k: float = (actor.skeleton.global_transform * sling.target_point(_drag_corner) - cam.global_position).dot(-cam.global_basis.z); var c: Vector3 = actor.skeleton.global_transform * sling.corner[_drag_corner]
		var depth: float = lerpf((c - cam.global_position).dot(-cam.global_basis.z), k, 0.25); var at: Vector3 = cam.project_position(_mouse, depth)
		sling.set_corner(_drag_corner, actor.skeleton.global_transform.affine_inverse() * at); h.curl_goal = 0.75; h.thumb_goal = 0.6; h.place(at + cam.global_basis.z * 0.012, cam.global_basis.y * 0.7 - cam.global_basis.x * 0.6, -cam.global_basis.z, "pinch")
	else: h.hide_hand()

func _aid_done() -> void:
	state.aid = sling.aid; state.aid_hours = 0.0; state.log_event("hulpmiddel", "%s aangelegd." % GameDatabase.aid(sling.aid).display_name); minutes += 2.0
	message.emit("%s zit goed. Leg ook uit hoe lang en wanneer het gedragen wordt." % GameDatabase.aid(sling.aid).display_name); speech.emit("Zo hangt hij een stuk rustiger.", 2.0); changed.emit()
