class_name Hud
extends CanvasLayer
## Altijd zichtbare laag: richtpunt, aanwijzing, klok, doelen, ondertitels, werkbankpaneel.

const EXAM_NAMES: Dictionary = {"Inspectie": "Kijken", "Palpatie": "Voelen en drukken", "Capillaire refill": "Doorbloeding (druk op vingertop)", "Kleur en temperatuur": "Kleur en warmte", "Sensibiliteit": "Gevoel", "Motoriek": "Zelf bewegen", "Passief strekken": "Vingers voorzichtig strekken", "Gewrichtsfunctie": "Hoe ver beweegt het?", "Pijnscore": "Pijncijfer vragen"}
var root: Control
var cross: Reticle
var clock: Label
var goals: VBoxContainer
var goals_panel: PanelContainer
var sub: Label
var sub_box: PanelContainer
var toast: Label
var fade: ColorRect
var fade_text: Label
var bench_ui: Control
var tool_opts: VBoxContainer
var log_box: VBoxContainer
var hint: Label
var tension_bar: ProgressBar
var tension_text: Label
var cure_bar: ProgressBar
var metrics: Label
var undo_button: Button
var steps: HBoxContainer
var steps_panel: PanelContainer
var fps: Label
var _sub_t: float = 0.0
var _toast_t: float = 0.0
var game: Game
var _tool_buttons: Dictionary = {}

var _names: Dictionary = {}

func _leg() -> bool: return game.session != null and game.state() != null and game.state().profile.leg

func setup(g: Game) -> void:
	game = g; root = Control.new(); root.theme = UiKit.theme(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root)
	cross = Reticle.new(); root.add_child(cross); cross.setup(g)
	clock = UiKit.label("", 20); clock.position = Vector2(1330, 26); clock.size = Vector2(560, 30); clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _shadow(clock); root.add_child(clock)
	goals_panel = UiKit.panel(root, Rect2(28, 28, 400, 60), Color(0.05, 0.08, 0.10, 0.72)); goals_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; goals = UiKit.vbox(5); goals_panel.add_child(goals)
	sub_box = UiKit.panel(root, Rect2(560, 780, 800, 56), Color(0.02, 0.03, 0.04, 0.78)); sub_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; sub = UiKit.label("", 24, UiKit.TXT, true); sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; sub_box.add_child(sub); sub_box.visible = false
	toast = UiKit.label("", 22, UiKit.WARN, true); toast.position = Vector2(510, 60); toast.size = Vector2(900, 60); toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _shadow(toast); root.add_child(toast)
	fps = UiKit.label("", 16, UiKit.DIM); fps.position = Vector2(1780, 1046); _shadow(fps); fps.visible = false; root.add_child(fps)
	_bench(); fade = ColorRect.new(); fade.color = Color(0, 0, 0, 0); fade.set_anchors_preset(Control.PRESET_FULL_RECT); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(fade)
	fade_text = UiKit.label("", 34); fade_text.set_anchors_preset(Control.PRESET_FULL_RECT); fade_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; fade_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; fade_text.modulate.a = 0.0; root.add_child(fade_text)

func _shadow(l: Label) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9)); l.add_theme_constant_override("shadow_offset_x", 1); l.add_theme_constant_override("shadow_offset_y", 2); l.add_theme_constant_override("shadow_outline_size", 5)

func _bench() -> void:
	bench_ui = Control.new(); bench_ui.set_anchors_preset(Control.PRESET_FULL_RECT); bench_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; bench_ui.visible = false; root.add_child(bench_ui)
	var p: PanelContainer = UiKit.panel(bench_ui, Rect2(28, 28, 340, 1020)); var v: VBoxContainer = UiKit.vbox(6); p.add_child(v); var pb: Button = UiKit.button("Behandeling kiezen", func() -> void: game.open_view("behandeling")); (pb as Button).add_theme_stylebox_override("normal", UiKit.box(Color(0.10, 0.42, 0.42), 8, 12)); v.add_child(pb); v.add_child(UiKit.label("Handelingen", 20, UiKit.ACC)); var grp: ButtonGroup = ButtonGroup.new()
	var names: Array = [[Workbench.Tool.EXAM, "Onderzoeken"], [Workbench.Tool.TRICOT, "Kous aantrekken"], [Workbench.Tool.WRAP, "Wikkelen"], [Workbench.Tool.SPLINT, "Spalk aanleggen"], [Workbench.Tool.THUMB, "Duim inwikkelen"], [Workbench.Tool.SOLE, "Loopzool eronder"], [Workbench.Tool.BRACE, "Brace omdoen"], [Workbench.Tool.MOLD, "Aandrukken in vorm"], [Workbench.Tool.FOLD, "Randen omslaan"], [Workbench.Tool.TRIM, "Rand inkorten"], [Workbench.Tool.SAW, "Gips zagen"], [Workbench.Tool.SPREAD, "Spleet wijder maken"], [Workbench.Tool.REMOVE, "Verband verwijderen"], [Workbench.Tool.AID, "Mitella en hulpmiddelen"]]
	for n: Array in names:
		var b: Button = UiKit.button(n[1], func() -> void: game.bench.set_tool(n[0]), true, n[0] == Workbench.Tool.EXAM); b.button_group = grp; b.add_theme_font_size_override("font_size", 16)
		for st: String in ["normal", "hover", "pressed"]:
			var bx: StyleBoxFlat = (UiKit.theme().get_stylebox(st, "Button") as StyleBoxFlat).duplicate(); bx.content_margin_top = 5; bx.content_margin_bottom = 5; b.add_theme_stylebox_override(st, bx)
		v.add_child(b); _tool_buttons[n[0]] = b; _names[n[0]] = n[1]
	v.add_child(HSeparator.new()); tool_opts = UiKit.scroll(v)
	undo_button = UiKit.button("Ongedaan maken (Ctrl+Z)", func() -> void: game.bench.undo()); v.add_child(undo_button)
	v.add_child(UiKit.button("Klaar, terug (Esc)", func() -> void: game.close_bench()))
	steps_panel = UiKit.panel(bench_ui, Rect2(400, 858, 1070, 60), Color(0.05, 0.08, 0.10, 0.85)); steps = UiKit.hbox(8); steps_panel.add_child(steps); steps_panel.visible = false
	var r: PanelContainer = UiKit.panel(bench_ui, Rect2(1500, 70, 392, 700)); var w: VBoxContainer = UiKit.vbox(6); r.add_child(w); w.add_child(UiKit.label("Bevindingen", 22, UiKit.ACC)); log_box = UiKit.scroll(w); metrics = UiKit.label("", 16, UiKit.DIM, true); w.add_child(metrics)
	var b2: PanelContainer = UiKit.panel(bench_ui, Rect2(400, 940, 1070, 80)); b2.mouse_filter = Control.MOUSE_FILTER_IGNORE; var h: VBoxContainer = UiKit.vbox(4); b2.add_child(h); hint = UiKit.label("", 18, UiKit.TXT, true); h.add_child(hint)
	var g: HBoxContainer = UiKit.hbox(14); h.add_child(g); tension_text = UiKit.label("Spanning", 16, UiKit.DIM); g.add_child(tension_text); tension_bar = UiKit.bar(0.3, 220); g.add_child(tension_bar); g.add_child(UiKit.label("Uitharding", 16, UiKit.DIM)); cure_bar = UiKit.bar(0.0, 220); g.add_child(cure_bar)
	cover_box = UiKit.hbox(10); g.add_child(cover_box); cover_text = UiKit.label("Bedekt", 16, UiKit.DIM); cover_text.custom_minimum_size.x = 100; cover_box.add_child(cover_text); cover_bar = UiKit.bar(0.0, 220); cover_box.add_child(cover_bar)

## Stappenbalk van de gekozen behandeling; stappen zijn aanklikbaar en worden afgevinkt.
func _steps() -> void:
	UiKit.clear(steps); var b: Workbench = game.bench; steps_panel.visible = b.plan != &""; undo_button.disabled = not b.can_undo()
	if b.plan == &"" or game.state() == null: return
	var d: Dictionary = TreatmentPlan.PLANS[b.plan]; steps.add_child(UiKit.label(b.plan_name(), 18, UiKit.ACC)); var nx: String = b.next_step()
	for s: String in TreatmentPlan.steps(b.plan, b.with_thumb, b.with_water, b.with_sole):
		var x: Button = UiKit.button(("✓ " if TreatmentPlan.done(s, b.plan, game.state().cast) else "") + String(TreatmentPlan.STEP_NAMES[s]), func() -> void: b.go_step(s)); x.focus_mode = Control.FOCUS_NONE; x.add_theme_font_size_override("font_size", 17)
		if s == nx: x.add_theme_stylebox_override("normal", UiKit.box(Color(0.13, 0.46, 0.46), 8, 10))
		steps.add_child(x)

func bench_mode(on: bool) -> void:
	bench_ui.visible = on; goals_panel.visible = not on
	if on: UiKit.clear(log_box); _metric_rev = -1; options()

func options() -> void:
	_steps()
	UiKit.clear(tool_opts); var b: Workbench = game.bench; (_tool_buttons[Workbench.Tool.THUMB] as Button).visible = not _leg(); (_tool_buttons[Workbench.Tool.SOLE] as Button).visible = _leg()
	for k: int in _tool_buttons: (_tool_buttons[k] as Button).set_pressed_no_signal(k == b.tool); (_tool_buttons[k] as Button).text = ("Krukken" if k == Workbench.Tool.AID else "Brace of walker omdoen" if k == Workbench.Tool.BRACE else _names[k]) if _leg() else _names[k]
	hint.text = Workbench.HINTS[b.tool] if b.assist or b.tool != Workbench.Tool.WRAP else "Houd de linkermuisknop vast en beweeg op en neer over de arm: de rol gaat voorlangs en achterlangs. Schuif opzij om te vorderen. Muiswiel: spanning."; var g: ButtonGroup = ButtonGroup.new()
	if _leg():
		hint.text = {Workbench.Tool.TRICOT: "Klik bij de tenen en trek de kous over de hiel naar de knie.", Workbench.Tool.WRAP: "Houd de linkermuisknop vast: de rol draait vanzelf rond. Beweeg de muis langs voet en been om hem te sturen. Loslaten = stoppen. Muiswiel: spanning.", Workbench.Tool.SPLINT: "Klik op de voet en sleep over de hiel naar de knie. De spalk komt onder de voet en achter het been.", Workbench.Tool.AID: "Sleep omhoog of omlaag (of muiswiel) tot de grijze greep op polshoogte zit. Klik daarna op Meegeven.", Workbench.Tool.BRACE: "Klik op de enkel om hem om te doen."}.get(b.tool, Words.fit(hint.text, true))
	if game.state() != null and game.state().profile.long: hint.text = hint.text.replace("de elleboog", "de bovenarm").replace("de knie", "het bovenbeen")
	var add: Callable = func(t: String, on: bool, cb: Callable) -> void:
		var x: Button = UiKit.button(t, cb, true, on); x.button_group = g; x.add_theme_font_size_override("font_size", 17); tool_opts.add_child(x)
	match b.tool:
		Workbench.Tool.EXAM:
			for e: String in Workbench.EXAMS: add.call(Words.fit(EXAM_NAMES[e], _leg()), b.exam == e, func() -> void: b.exam = e; b.set_tool(Workbench.Tool.EXAM))
		Workbench.Tool.WRAP:
			tool_opts.add_child(UiKit.label("Materiaal", 16, UiKit.ACC))
			for id: StringName in [&"watten", &"kunststof", &"kalkgips", &"softcast", &"zwachtel"]:
				var m: MaterialDefinition = GameDatabase.material(id)
				add.call("%s  (%d)" % [m.display_name, int(game.session.stock.get(String(id), 0))], b.material == id, func() -> void: b.material = id; b.width = m.widths_cm[0] if not m.widths_cm.has(b.width) else b.width; b.set_tool(Workbench.Tool.WRAP))
			tool_opts.add_child(UiKit.label("Breedte", 16, UiKit.ACC)); var wr: HBoxContainer = UiKit.hbox(6); tool_opts.add_child(wr); var wg: ButtonGroup = ButtonGroup.new()
			for w: float in GameDatabase.material(b.material).widths_cm:
				var x: Button = UiKit.button("%s cm" % str(w).trim_suffix(".0"), func() -> void: b.width = w; b.set_tool(Workbench.Tool.WRAP), true, is_equal_approx(b.width, w)); x.button_group = wg; x.add_theme_font_size_override("font_size", 16); wr.add_child(x)
			if b.material in [&"kunststof", &"softcast"]:
				tool_opts.add_child(UiKit.label("Kleur: %s" % CastView.COLOR_NAMES[b.color], 16, UiKit.ACC)); var cr: GridContainer = GridContainer.new(); cr.columns = 7; cr.add_theme_constant_override("h_separation", 5); cr.add_theme_constant_override("v_separation", 5); tool_opts.add_child(cr)
				for i: int in CastView.COLORS.size():
					var q: Button = Button.new(); q.custom_minimum_size = Vector2(34, 34); q.tooltip_text = CastView.COLOR_NAMES[i]; q.focus_mode = Control.FOCUS_NONE
					for st: String in ["normal", "hover", "pressed"]:
						var sb: StyleBoxFlat = UiKit.box(CastView.COLORS[i].lightened(0.12), 17, 0, Color.WHITE if i == b.color else Color(1, 1, 1, 0.2)); sb.set_border_width_all(3 if i == b.color else 1); q.add_theme_stylebox_override(st, sb)
					q.pressed.connect(func() -> void: b.color = i; b.set_tool(Workbench.Tool.WRAP)); cr.add_child(q)
		Workbench.Tool.BRACE:
			for id: StringName in ([&"brace", &"walker"] if _leg() else [&"brace"]) as Array:
				add.call("%s  (%d)" % [("Walker" if id == &"walker" else "Enkelbrace" if _leg() else "Polsbrace"), int(game.session.stock.get(String(id), 0))], b.brace_id == id, func() -> void: b.brace_id = id; b.set_tool(Workbench.Tool.BRACE))
		Workbench.Tool.AID when _leg():
			var kr: AidDefinition = GameDatabase.aid(&"krukken"); add.call(kr.display_name, game.state().aid == &"krukken", func() -> void: b.start_aid(&"krukken")); tool_opts.add_child(UiKit.label("+ %s\n− %s" % [kr.pros[0], kr.cons[0]], 14, UiKit.DIM, true))
			if game.state().aid == &"krukken":
				var up: HBoxContainer = UiKit.hbox(6); tool_opts.add_child(up); up.add_child(UiKit.button("Korter", func() -> void: b._crutch_raw = game.state().crutch_cm; b._slide_crutch(-2.5))); up.add_child(UiKit.button("Langer", func() -> void: b._crutch_raw = game.state().crutch_cm; b._slide_crutch(2.5)))
				tool_opts.add_child(UiKit.button("Meegeven", func() -> void: b.give_crutches())); tool_opts.add_child(UiKit.button("Krukken terugzetten", func() -> void: b.remove_aid(); b.set_tool(Workbench.Tool.EXAM)))
		Workbench.Tool.AID:
			for id: StringName in GameDatabase.aids():
				var a: AidDefinition = GameDatabase.aid(id)
				if a.limb == "leg": continue
				add.call(a.display_name, b.sling != null and b.sling.aid == id, func() -> void: b.start_aid(id)); tool_opts.add_child(UiKit.label("+ %s\n− %s" % [a.pros[0], a.cons[0]], 14, UiKit.DIM, true))
			tool_opts.add_child(UiKit.button("Hulpmiddel afdoen", func() -> void: b.remove_aid()))
	if b._new_rigid and game.state().cast.state.cure < 1.0:
		tool_opts.add_child(UiKit.button("Wachten tot het hard is", func() -> void: game.state().cast.cure_step(30.0); b.minutes += 8.0; b._rebuild()))
	if b.training:
		tool_opts.add_child(UiKit.label("Opleiding", 16, UiKit.ACC)); var h: Button = UiKit.button("Drukkaart (fictief)", func() -> void: pass, true, false); h.toggled.connect(func(on: bool) -> void: game.actor.set_heatmap(on)); tool_opts.add_child(h)
		var o: OptionButton = OptionButton.new(); tool_opts.add_child(o)
		for t: String in ["Laag: huid", "Laag: spieren", "Laag: botten"]: o.add_item(t)
		o.item_selected.connect(func(i: int) -> void: game.actor.set_layers(i))

func add_finding(f: ClinicalAssessment.Finding) -> void:
	var v: VBoxContainer = UiKit.vbox(1); v.add_child(UiKit.label("%s · %s" % [Words.fit(EXAM_NAMES.get(f.action, f.action), _leg()), f.place], 15, UiKit.DIM, true)); v.add_child(UiKit.label(f.text, 18, UiKit.WARN if f.abnormal else UiKit.TXT, true)); log_box.add_child(v); log_box.move_child(v, 0)

## Ligt dit punt op een paneel van de werkplek? Dan hoort er de gewone muis.
func over_panel(m: Vector2) -> bool:
	if talk_box != null and talk_box.visible and talk_box.get_global_rect().has_point(m): return true
	for c: Node in bench_ui.get_children():
		if c is PanelContainer and (c as Control).visible and (c as Control).get_global_rect().has_point(m): return true
	return false

var talk_box: PanelContainer
var _talk_done: Callable

## Vraag van de patient tijdens het werk, met korte antwoorden (klik of cijfertoets). Verdwijnt vanzelf.
func ask(ops: Array, done: Callable) -> void:
	end_ask(); _talk_done = done; talk_box = UiKit.panel(root, Rect2(560, 690, 800, 40), Color(0.02, 0.05, 0.07, 0.85)); root.move_child(talk_box, fade.get_index()); var v: VBoxContainer = UiKit.vbox(6); talk_box.add_child(v)
	for i: int in ops.size():
		var b: Button = UiKit.button("%d.  %s" % [i + 1, Words.fit(ops[i]["z"], _leg())], func() -> void: var f: Callable = _talk_done; end_ask(); f.call(i)); b.focus_mode = Control.FOCUS_NONE; b.shortcut = Views._digit(i); b.shortcut_in_tooltip = false; b.add_theme_font_size_override("font_size", 18); v.add_child(b)
	talk_box.reset_size(); talk_box.position.y = 770.0 - talk_box.get_combined_minimum_size().y

func end_ask() -> void:
	if talk_box != null: talk_box.queue_free(); talk_box = null

func say(t: String, sec: float) -> void:
	sub.text = Words.fit(t, _leg()); sub_box.visible = true; _sub_t = sec + 0.6

func notify_text(t: String) -> void:
	toast.text = Words.fit(t, _leg()); _toast_t = 4.0

var _goal_key: String = ""
func set_goals(title: String, items: Array) -> void:
	var key: String = title + str(items)
	if key == _goal_key: return
	_goal_key = key
	UiKit.clear(goals); goals.add_child(UiKit.label(title, 19, UiKit.ACC, true))
	for i: Array in items: goals.add_child(UiKit.label(("✓  " if i[1] else "○  ") + i[0], 17, UiKit.DIM if i[1] else UiKit.TXT, true))
	pass

func blackout(text: String, mid: Callable, hold: float = 0.9) -> void:
	fade_text.text = text; var t: Tween = create_tween(); t.set_parallel(true); t.tween_property(fade, "color:a", 1.0, 0.45); t.tween_property(fade_text, "modulate:a", 1.0, 0.45); t.set_parallel(false); t.tween_interval(0.05); t.tween_callback(mid); t.tween_interval(hold); t.set_parallel(true); t.tween_property(fade, "color:a", 0.0, 0.6); t.tween_property(fade_text, "modulate:a", 0.0, 0.5)
	await t.finished

func _process(d: float) -> void:
	if fps.visible and Engine.get_process_frames() % 15 == 0: fps.text = "%d beelden/s" % Engine.get_frames_per_second()
	_sub_t -= d; _toast_t -= d; goals_panel.size.y = 0.0; sub_box.size.y = 0.0
	if _sub_t < 0.0: sub_box.visible = false
	toast.modulate.a = clampf(_toast_t, 0.0, 1.0)
	if bench_ui.visible and game.state() != null:
		var b: Workbench = game.bench; var show_t: float = b._tension_now if b._stroke != null else b.tension; tension_bar.value = show_t; tension_text.text = "Spanning %d%%" % int(show_t * 100); (tension_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = UiKit.BAD if show_t > 0.7 else UiKit.WARN if show_t > 0.5 or show_t < 0.12 else UiKit.ACC
		cure_bar.value = game.state().cast.state.cure if game.state().cast.has_rigid() else 0.0; cover_box.visible = b.tool == Workbench.Tool.WRAP; cover_bar.value = b.covered; cover_text.text = "Bedekt %d%%" % int(b.covered * 100)
		if b.training and not b._down and game.state().cast.revision != _metric_rev and Engine.get_process_frames() % 20 == 0: _measure()

var cover_box: HBoxContainer
var cover_bar: ProgressBar
var cover_text: Label
var _metric_rev: int = -1
var _metric_task: int = -1

## De cijfers rechts kosten veel rekenwerk; dat gebeurt op een andere kern.
func _measure() -> void:
	if _metric_task >= 0: return
	var s: PatientState = game.state(); _metric_rev = s.cast.revision; var cs: CastLayerSystem = CastLayerSystem.new(s.profile, s.cast.state.copy()); _metric_task = WorkerThreadPool.add_task(func() -> void: _show_metrics.call_deferred(PressureSimulation.summarize(cs.profile, cs)))

func _exit_tree() -> void:
	if _metric_task >= 0: WorkerThreadPool.wait_for_task_completion(_metric_task); _metric_task = -1

func _show_metrics(m: PressureSimulation.Summary) -> void:
	if _metric_task >= 0: WorkerThreadPool.wait_for_task_completion(_metric_task); _metric_task = -1
	metrics.text = "Watten %.1f mm, dunst boven bot %.1f mm\nGips %.1f mm · aangedrukt %d%%\n%s" % [m.pad_mean, m.pad_min_prominence, m.rigid_mean, int(m.mold_index * 100), "Rand te ver: knokkels zitten vast!" if m.distal_limit > 0.002 and m.rigid_present else ""]
