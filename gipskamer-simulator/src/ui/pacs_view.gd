class_name PacsView
extends Control
## Rontgenfoto's bekijken in gewone taal: zoomen, schuiven, meten, oordelen en vergelijken met eerdere foto's.

signal closed
signal request_image(view: String, area: String)

class Pane extends ColorRect:
	var rec: Dictionary = {}
	var mat: ShaderMaterial
	var zoom: float = 1.0
	var pan: Vector2 = Vector2.ZERO
	var level: float = 0.5
	var width_v: float = 1.0
	var marks: Array[Dictionary] = []
	var pts: Array[Vector2] = []
	var owner_view: PacsView
	var _drag: int = 0
	func _ready() -> void:
		clip_contents = true; mouse_filter = Control.MOUSE_FILTER_STOP; color = Color.BLACK; custom_minimum_size = Vector2(620, 775)
	func show_image(r: Dictionary) -> void:
		rec = r; marks.clear(); pts.clear(); zoom = 1.0; pan = Vector2.ZERO
		if r.is_empty(): material = null; queue_redraw(); return
		mat = RadiologySystem.film_material(RadiologySystem.load_texture(r), float(absi(hash(r["file"])) % 997) * 0.01); material = mat; push()
	func push() -> void:
		if mat != null:
			mat.set_shader_parameter("zoom", zoom); mat.set_shader_parameter("pan", pan); mat.set_shader_parameter("level", level); mat.set_shader_parameter("width", width_v); mat.set_shader_parameter("invert", 1.0 if owner_view.inverted else 0.0)
		(get_child(0) as Control).queue_redraw() if get_child_count() > 0 else queue_redraw()
	func to_uv(p: Vector2) -> Vector2: return (p / size - Vector2(0.5, 0.5)) / zoom + Vector2(0.5, 0.5) - pan
	func to_px(u: Vector2) -> Vector2: return ((u + pan - Vector2(0.5, 0.5)) * zoom + Vector2(0.5, 0.5)) * size
	func mm(a: Vector2, b: Vector2) -> float:
		var d: Vector2 = (b - a) * Vector2(float(RadiologySystem.SIZE.x) / float(RadiologySystem.SIZE.y), 1.0) * RadiologySystem.area_height(owner_view.state.profile, rec.get("gebied", "")); return d.length() * 1000.0
	func _gui_input(e: InputEvent) -> void:
		if rec.is_empty(): return
		if e is InputEventMouseButton:
			var b: InputEventMouseButton = e
			if b.pressed and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: zoom = clampf(zoom * (1.12 if b.button_index == MOUSE_BUTTON_WHEEL_UP else 0.893), 1.0, 7.0); push()
			elif b.button_index == MOUSE_BUTTON_RIGHT: _drag = 2 if b.pressed else 0
			elif b.button_index == MOUSE_BUTTON_LEFT:
				_drag = 1 if b.pressed and owner_view.mode == "schuiven" else 0
				if b.pressed and owner_view.mode in ["hoek", "afstand"]:
					pts.append(to_uv(b.position)); var need: int = 4 if owner_view.mode == "hoek" else 2
					if pts.size() == need:
						marks.append({"k": owner_view.mode, "p": pts.duplicate()}); pts.clear(); owner_view.measured(self, marks[-1])
					push()
		elif e is InputEventMouseMotion and _drag > 0:
			var m: InputEventMouseMotion = e
			if _drag == 1: pan += m.relative / size / zoom
			else: level = clampf(level + m.relative.y * 0.002, 0.05, 1.2); width_v = clampf(width_v + m.relative.x * 0.003, 0.1, 2.0)
			push()
	func angle_of(m: Dictionary) -> float:
		var p: Array = m["p"]; var k: Vector2 = Vector2(float(RadiologySystem.SIZE.x) / RadiologySystem.SIZE.y, 1.0); var a: float = rad_to_deg(absf((((p[1] as Vector2) - p[0]) * k).angle_to(((p[3] as Vector2) - p[2]) * k))); return minf(a, 180.0 - a)

class Overlay extends Control:
	var pane: Pane
	func _draw() -> void:
		var f: Font = UiKit.font("Inter-Medium")
		if pane.rec.is_empty():
			draw_string(f, Vector2(0, size.y * 0.5), "Kies links een foto", HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, UiKit.DIM); return
		draw_rect(Rect2(0, 0, size.x, 62), Color(0, 0, 0, 0.62)); draw_rect(Rect2(0, size.y - 38, size.x, 38), Color(0, 0, 0, 0.62))
		draw_string(f, Vector2(14, 28), pane.owner_view.patient_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.8, 0.9, 1))
		draw_string(f, Vector2(14, 52), "%s   %s   zoom %.1f×" % [RadiologySystem.view_name(pane.rec["view"], pane.owner_view.state.profile.leg, pane.rec.get("gebied", "")), pane.owner_view.when(pane.rec), pane.zoom], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.7, 0.8, 0.9))
		draw_string(f, Vector2(14, size.y - 13), "SIMULATIEBEELD: berekend uit een 3D-model, geen echte patiënt", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.WARN)
		draw_string(f, Vector2(size.x - 60, 110), pane.owner_view.side_mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1, 0.9))
		for m: Dictionary in pane.marks:
			var p: Array = m["p"]; var c: Color = UiKit.ACC
			if m["k"] == "afstand":
				draw_line(pane.to_px(p[0]), pane.to_px(p[1]), c, 2.0, true); draw_string(f, pane.to_px(p[1]) + Vector2(8, -6), "%.1f mm" % pane.mm(p[0], p[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c)
			else:
				draw_line(pane.to_px(p[0]), pane.to_px(p[1]), c, 2.0, true); draw_line(pane.to_px(p[2]), pane.to_px(p[3]), c, 2.0, true); draw_string(f, pane.to_px(p[3]) + Vector2(8, -6), "%.0f°" % pane.angle_of(m), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, c)
		if pane.owner_view.show_where:
			var q0: Vector2 = pane.to_px(RadiologySystem.focus_uv(pane.owner_view.state.profile, pane.rec.get("gebied", ""), pane.rec["view"], pane.rec["cast"])); var rad: float = (0.036 if pane.owner_view.state.profile.shaft else 0.021) / RadiologySystem.height(pane.owner_view.state.profile) * size.y * pane.zoom
			draw_arc(q0, rad, 0.0, TAU, 64, UiKit.WARN, 2.5, true); draw_string(f, q0 + Vector2(rad + 10, 6), "Kijk hier", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiKit.WARN)
		for q: Vector2 in pane.pts: draw_circle(pane.to_px(q), 4.0, UiKit.WARN)

var state: PatientState
var mode: String = "schuiven"
var inverted: bool = false
var show_where: bool = false
var _help: Label
var patient_line: String
var side_mark: String
var panes: Array[Pane] = []
var target: int = 0
var _list: VBoxContainer
var _note: Label
var area: String = ""                  ## gebied voor de volgende foto

## Ander gebied: de richting van de foto heet daar soms anders.
func _pick_area(k: String, shots: Dictionary) -> void:
	area = k
	for v: String in shots: (shots[v] as Button).text = RadiologySystem.view_name(v, state.profile.leg, k)

func setup(s: PatientState, can_request: bool, can_help: bool = true) -> void:
	state = s; set_anchors_preset(Control.PRESET_FULL_RECT); side_mark = s.profile.side
	patient_line = "%s   %s" % [s.case_def.patient_name, s.case_def.birth_date]
	var u: Dictionary = UiKit.screen("Röntgenfoto's  ·  " + patient_line, func() -> void: closed.emit()); add_child(u["root"]); var body: HBoxContainer = u["body"]
	var l: VBoxContainer = UiKit.vbox(); l.custom_minimum_size.x = 340; body.add_child(l)
	l.add_child(UiKit.head("Foto's", "scan-line")); _list = UiKit.scroll(l); (_list.get_parent() as Control).custom_minimum_size.y = 150
	if can_request:
		l.add_child(UiKit.label("Nieuwe foto maken", 18, UiKit.DIM))
		area = RadiologySystem.home(s.profile); var ar: HBoxContainer = HBoxContainer.new(); l.add_child(ar); var ag: ButtonGroup = ButtonGroup.new(); var names: Dictionary = RadiologySystem.areas(s.profile.leg); var shots: Dictionary = {}
		for k: String in names:
			var ab: Button = UiKit.button(names[k], func() -> void: _pick_area(k, shots), true, k == area); ab.button_group = ag; _small(ab); ar.add_child(ab)
		var vr: HBoxContainer = HBoxContainer.new(); l.add_child(vr)
		for v: String in RadiologySystem.VIEWS:
			var vb: Button = UiKit.button(RadiologySystem.view_name(v, s.profile.leg, area), func() -> void: request_image.emit(v, area)); UiKit.fill(vb, UiKit.FILL.darkened(0.25), UiKit.FILL, 10); _small(vb); vr.add_child(vb); shots[v] = vb
	else: l.add_child(UiKit.label("Nieuwe foto's maak je op de röntgenafdeling.", 16, UiKit.DIM, true))
	for i: int in 2:
		var v2: VBoxContainer = UiKit.vbox(6); body.add_child(v2); var p: Pane = Pane.new(); p.owner_view = self; v2.add_child(p); panes.append(p)
		var o: Overlay = Overlay.new(); o.pane = p; o.set_anchors_preset(Control.PRESET_FULL_RECT); o.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(o)
		var sel: Button = UiKit.button("Beeld %d kiezen" % (i + 1), func() -> void: target = i); v2.add_child(sel)
	# gereedschap onder de lijst
	l.add_child(UiKit.label("Gereedschap", 18, UiKit.DIM)); var g: GridContainer = GridContainer.new(); g.columns = 3; l.add_child(g); var grp: ButtonGroup = ButtonGroup.new()
	for m: String in ["schuiven", "hoek", "afstand"]:
		var b: Button = UiKit.button({"schuiven": "Schuiven", "hoek": "Hoe scheef?", "afstand": "Hoe lang?"}[m], func() -> void: mode = m, true, m == mode); b.button_group = grp; _small(b); g.add_child(b)
	var iv: Button = UiKit.icon_button("contrast", "Omkeren", func() -> void:
		inverted = not inverted
		for p: Pane in panes: p.push()); _small(iv); g.add_child(iv)
	var wi: Button = UiKit.icon_button("eraser", "Wissen", func() -> void:
		for p: Pane in panes:
			p.marks.clear(); p.pts.clear(); p.push()); _small(wi); g.add_child(wi)
	if can_help:
		l.add_child(UiKit.icon_button("target", "Laat zien waar ik moet kijken", func() -> void:
			show_where = not show_where
			for p: Pane in panes: p.push()))
	l.add_child(UiKit.label("Wat zie jij?", 18, UiKit.DIM)); var o2: OptionButton = OptionButton.new(); l.add_child(o2)
	for t: String in ["Kies...", "Gebroken, het bot staat goed", "Gebroken, het bot staat scheef", "Gebroken tot in het gewricht", "Ik zie geen breuk"]: o2.add_item(t)
	o2.item_selected.connect(func(i: int) -> void:
		if i > 0:
			state.log_event("classificatie", "Jouw oordeel over de foto: %s." % o2.get_item_text(i), {"keuze": i, "juist": i == expected()}); _note.text = "Genoteerd. Bespreek het straks met de arts.")
	_note = UiKit.label("Muiswiel: inzoomen. Rechtermuisknop slepen: lichter of donkerder.", 16, UiKit.DIM, true); l.add_child(_note); _help = UiKit.label("", 17, UiKit.TXT, true); l.add_child(_help); refresh()

func _small(b: Button) -> void:
	b.add_theme_font_size_override("font_size", 15); b.alignment = HORIZONTAL_ALIGNMENT_CENTER; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_theme_constant_override("h_separation", 5); b.add_theme_constant_override("icon_max_width", 16)
	for k: String in ["normal", "hover", "pressed"]:
		var x: StyleBoxFlat = (b.get_theme_stylebox(k) if b.has_theme_stylebox_override(k) else UiKit.theme().get_stylebox(k, "Button")).duplicate(); x.content_margin_left = 6; x.content_margin_right = 6; b.add_theme_stylebox_override(k, x)

func expected() -> int:
	return 4 if not state.fracture.is_fracture() else 3 if state.case_def.fracture.intra_articular else 1 if absf(state.case_def.fracture.dorsal_angulation) < 8.0 else 2

func explain(r: Dictionary) -> void:
	if _help != null and not r.is_empty(): _help.text = Words.xray_help(r["view"], state.profile.leg, state.fracture.child(), state.profile.shaft, state.profile.site) if r.get("gebied", "") == "" else String(Words.AREA_HELP[r["gebied"]])

func when(r: Dictionary) -> String:
	return "dag %d%s" % [int(float(r["hour"]) / 24.0) + 1, ", in gips" if r["cast"] else ""]

func refresh(show_last: bool = true) -> void:
	UiKit.clear(_list)
	for i: int in range(state.images.size() - 1, -1, -1):
		var r: Dictionary = state.images[i]
		_list.add_child(UiKit.button("%s, %s · %s" % [RadiologySystem.areas(state.profile.leg)[r.get("gebied", "") if r.get("gebied", "") != "" else RadiologySystem.home(state.profile)], RadiologySystem.view_name(r["view"], state.profile.leg, r.get("gebied", "")).to_lower(), when(r)], func() -> void: panes[target].show_image(r); target = 1 - target; explain(r)))
	if state.images.is_empty(): _list.add_child(UiKit.label("Nog geen foto's.", 18, UiKit.DIM))
	elif show_last:
		var n: int = state.images.size(); panes[0].show_image(state.images[n - 2 if n > 1 else 0]); panes[1].show_image(state.images[n - 1] if n > 1 else {}); explain(state.images[n - 1])

func measured(p: Pane, m: Dictionary) -> void:
	var t: String = "%.0f graden" % p.angle_of(m) if m["k"] == "hoek" else "%.1f mm" % p.mm(m["p"][0], m["p"][1]); _note.text = "Meting vastgelegd: %s." % t
	state.log_event("meting", "Gemeten op de foto %s: %s." % [RadiologySystem.view_name(p.rec["view"], state.profile.leg, p.rec.get("gebied", "")).to_lower(), t], {"soort": m["k"]})
