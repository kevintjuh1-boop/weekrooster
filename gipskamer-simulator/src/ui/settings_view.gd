class_name SettingsView
extends RefCounted
## Instellingenmenu met drie tabbladen. Iedere wijziging werkt direct en wordt meteen bewaard.

static func build(g: Game, close: Callable) -> Control:
	var u: Dictionary = UiKit.screen("Instellingen", close); var tabs: TabContainer = TabContainer.new(); tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL; (u["body"] as HBoxContainer).add_child(tabs)
	var s: GameSettings = g.settings
	var pic: Callable = func() -> void: s.apply_picture(g)
	var win: Callable = func() -> void: s.apply_window()
	var b: VBoxContainer = _tab(tabs, "Beeld")
	_choice(b, s, "beeld/niveau", "Beeldkwaliteit", WorldEnv.TIERS, func() -> void: g.env.apply(int(s.v["beeld/niveau"])); s.apply_picture(g))
	b.add_child(UiKit.label(g.env.rt_status(), 16, UiKit.DIM, true))
	_choice(b, s, "beeld/venster", "Weergave", GameSettings.WINDOWS, win)
	var sizes: PackedStringArray = []
	for z: Vector2i in GameSettings.SIZES: sizes.append("%d × %d" % [z.x, z.y])
	_choice(b, s, "beeld/resolutie", "Venstergrootte (alleen in venster)", sizes, win)
	_slider(b, s, "beeld/schaal", "Renderschaal (lager = sneller)", 0.5, 1.0, 0.05, "%d%%", 100.0, pic)
	_check(b, s, "beeld/vsync", "Verticale synchronisatie", win)
	var f: PackedStringArray = []
	for x: int in GameSettings.FPS: f.append("Onbeperkt" if x == 0 else "%d per seconde" % x)
	_choice(b, s, "beeld/max_fps", "Maximaal aantal beelden", f, pic, GameSettings.FPS)
	_slider(b, s, "beeld/helderheid", "Helderheid", 0.6, 1.5, 0.05, "%d%%", 100.0, pic); _slider(b, s, "beeld/gezichtsveld", "Gezichtsveld", 55.0, 95.0, 1.0, "%d°", 1.0, pic); _check(b, s, "beeld/automatisch", "Beeld vanzelf lichter maken als het traag loopt", pic); _check(b, s, "beeld/toon_fps", "Beelden per seconde tonen", pic)
	var a: VBoxContainer = _tab(tabs, "Geluid"); var au: Callable = func() -> void: s.apply_audio()
	_slider(a, s, "geluid/algemeen", "Algemeen volume", 0.0, 1.0, 0.05, "%d%%", 100.0, au); _slider(a, s, "geluid/effecten", "Effecten (gips, zaag, deuren)", 0.0, 1.0, 0.05, "%d%%", 100.0, au, func() -> void: g.sfx.play("pakken"))
	_slider(a, s, "geluid/stemmen", "Stemmen", 0.0, 1.0, 0.05, "%d%%", 100.0, au, func() -> void: g.sfx.play("pijn1")); _slider(a, s, "geluid/omgeving", "Omgeving", 0.0, 1.0, 0.05, "%d%%", 100.0, au); _check(a, s, "geluid/dempen", "Alle geluid dempen", au)
	var c: VBoxContainer = _tab(tabs, "Besturing"); var co: Callable = func() -> void: s.apply_controls(g)
	_slider(c, s, "besturing/gevoeligheid", "Muisgevoeligheid", 0.0006, 0.005, 0.0001, "%d%%", 100.0 / 0.0022, co); _check(c, s, "besturing/omkeren", "Verticale muis omkeren", co)
	_check(c, s, "besturing/hulp", "Wikkelhulp", co); c.add_child(UiKit.label("Met wikkelhulp draait de rol vanzelf gelijkmatig rond en stuur jij alleen waar hij heen gaat. Zonder hulp wikkel je volledig zelf met de muis.", 16, UiKit.DIM, true)); _slider(c, s, "besturing/tempo", "Wikkeltempo", 0.5, 1.6, 0.1, "%d%%", 100.0, co)
	for k: Array in [["beeld", b], ["geluid", a], ["besturing", c]]:
		(k[1] as VBoxContainer).add_child(HSeparator.new()); (k[1] as VBoxContainer).add_child(UiKit.button("Standaardwaarden herstellen", func() -> void: s.reset(k[0]); s.save_file(); s.apply_all(g, int(s.v["beeld/niveau"])); g.open_view("instellingen")))
	return u["root"]

static func _tab(t: TabContainer, n: String) -> VBoxContainer:
	var m: MarginContainer = MarginContainer.new(); m.name = n; m.add_theme_constant_override("margin_left", 24); m.add_theme_constant_override("margin_top", 18); m.add_theme_constant_override("margin_right", 24); t.add_child(m); var v: VBoxContainer = UiKit.scroll(m); v.add_theme_constant_override("separation", 14); return v

static func _row(p: VBoxContainer, text: String) -> HBoxContainer:
	var h: HBoxContainer = UiKit.hbox(16); p.add_child(h); var l: Label = UiKit.label(text, 20); l.custom_minimum_size.x = 460; h.add_child(l); return h

static func _choice(p: VBoxContainer, s: GameSettings, k: String, text: String, items: PackedStringArray, cb: Callable, values: PackedInt32Array = PackedInt32Array()) -> void:
	var o: OptionButton = OptionButton.new(); o.custom_minimum_size.x = 380; o.name = k.replace("/", "_"); _row(p, text).add_child(o)
	for i: String in items: o.add_item(i)
	o.selected = maxi(0, values.find(int(s.v[k]))) if values.size() > 0 else clampi(int(s.v[k]), 0, items.size() - 1)
	o.item_selected.connect(func(i: int) -> void: s.v[k] = values[i] if values.size() > 0 else i; cb.call(); s.save_file())

static func _slider(p: VBoxContainer, s: GameSettings, k: String, text: String, lo: float, hi: float, st: float, fmt: String, mul: float, cb: Callable, done: Callable = Callable()) -> void:
	var h: HBoxContainer = _row(p, text); var x: HSlider = HSlider.new(); x.min_value = lo; x.max_value = hi; x.step = st; x.value = s.v[k]; x.custom_minimum_size = Vector2(380, 30); x.name = k.replace("/", "_"); h.add_child(x); var l: Label = UiKit.label(fmt % roundi(float(s.v[k]) * mul), 18, UiKit.DIM); h.add_child(l)
	x.value_changed.connect(func(y: float) -> void: s.v[k] = y; l.text = fmt % roundi(y * mul); cb.call())
	x.drag_ended.connect(func(_c: bool) -> void:
		s.save_file()
		if done.is_valid(): done.call())

static func _check(p: VBoxContainer, s: GameSettings, k: String, text: String, cb: Callable) -> void:
	var c: CheckButton = CheckButton.new(); c.button_pressed = s.v[k]; c.name = k.replace("/", "_"); _row(p, text).add_child(c); c.toggled.connect(func(on: bool) -> void: s.v[k] = on; cb.call(); s.save_file())
