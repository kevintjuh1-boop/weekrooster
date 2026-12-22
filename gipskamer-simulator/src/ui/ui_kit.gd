class_name UiKit
extends RefCounted
## Gedeelde stijl en bouwstenen voor alle schermen.

const BG: Color = Color(0.055, 0.085, 0.105, 0.93)
const BG2: Color = Color(0.10, 0.145, 0.17, 0.96)
const ACC: Color = Color(0.22, 0.74, 0.72)
const WARN: Color = Color(0.98, 0.66, 0.28)
const BAD: Color = Color(0.95, 0.40, 0.36)
const TXT: Color = Color(0.90, 0.94, 0.95)
const DIM: Color = Color(0.60, 0.68, 0.71)
static var _theme: Theme
static var on_click: Callable

static func box(c: Color, r: int = 10, pad: int = 14, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); s.set_content_margin_all(pad); s.anti_aliasing = true
	if border.a > 0.0: s.border_color = border; s.set_border_width_all(1)
	return s

static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t: Theme = Theme.new(); t.default_font_size = 20
	t.set_stylebox("panel", "PanelContainer", box(BG, 12, 18, Color(1, 1, 1, 0.07)))
	for k: Array in [["normal", Color(0.14, 0.20, 0.23)], ["hover", Color(0.18, 0.30, 0.33)], ["pressed", Color(0.13, 0.46, 0.46)], ["disabled", Color(0.10, 0.12, 0.13, 0.7)], ["focus", Color(0, 0, 0, 0)]]:
		var b: StyleBoxFlat = box(k[1], 8, 10, ACC if k[0] == "focus" else Color(1, 1, 1, 0.06)); b.content_margin_left = 16; b.content_margin_right = 16; t.set_stylebox(k[0], "Button", b)
	t.set_color("font_color", "Button", TXT); t.set_color("font_hover_color", "Button", Color.WHITE); t.set_color("font_disabled_color", "Button", Color(0.45, 0.5, 0.52)); t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_color", "Label", TXT); t.set_color("default_color", "RichTextLabel", TXT)
	t.set_stylebox("background", "ProgressBar", box(Color(0, 0, 0, 0.45), 5, 0)); t.set_stylebox("fill", "ProgressBar", box(ACC, 5, 0))
	t.set_constant("separation", "VBoxContainer", 10); t.set_constant("separation", "HBoxContainer", 10)
	_theme = t; return t

static func label(text: String, size: int = 20, col: Color = TXT, wrap: bool = false) -> Label:
	var l: Label = Label.new(); l.text = text; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func button(text: String, cb: Callable, toggle: bool = false, on: bool = false) -> Button:
	var b: Button = Button.new(); b.text = text; b.toggle_mode = toggle; b.button_pressed = on; b.focus_mode = Control.FOCUS_NONE if toggle else Control.FOCUS_ALL; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.pressed.connect(func() -> void: if on_click.is_valid(): on_click.call())
	b.pressed.connect(cb); return b

static func vbox(sep: int = 10) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new(); v.add_theme_constant_override("separation", sep); v.mouse_filter = Control.MOUSE_FILTER_PASS; return v

static func hbox(sep: int = 10) -> HBoxContainer:
	var v: HBoxContainer = HBoxContainer.new(); v.add_theme_constant_override("separation", sep); v.mouse_filter = Control.MOUSE_FILTER_PASS; return v

static func panel(parent: Control, r: Rect2, col: Color = BG) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new(); p.add_theme_stylebox_override("panel", box(col, 12, 18, Color(1, 1, 1, 0.07))); p.position = r.position; p.custom_minimum_size = r.size; p.size = r.size; parent.add_child(p); return p

static func scroll(parent: Node) -> VBoxContainer:
	var s: ScrollContainer = ScrollContainer.new(); s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; parent.add_child(s)
	var v: VBoxContainer = vbox(8); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.add_child(v); return v

static func bar(v: float, w: float = 200.0, col: Color = ACC) -> ProgressBar:
	var b: ProgressBar = ProgressBar.new(); b.max_value = 1.0; b.step = 0.001; b.value = v; b.show_percentage = false; b.custom_minimum_size = Vector2(w, 10); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.add_theme_stylebox_override("fill", box(col, 5, 0)); return b

static func clear(n: Node) -> void:
	for c: Node in n.get_children():
		n.remove_child(c); c.queue_free()

static func screen(title: String, close_cb: Callable) -> Dictionary:
	var c: Control = Control.new(); c.theme = theme(); c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg: ColorRect = ColorRect.new(); bg.color = Color(0.02, 0.035, 0.045, 0.72); bg.set_anchors_preset(Control.PRESET_FULL_RECT); c.add_child(bg)
	var p: PanelContainer = panel(c, Rect2(110, 60, 1700, 960), BG2); var v: VBoxContainer = vbox(14); p.add_child(v)
	var h: HBoxContainer = hbox(); v.add_child(h); var l: Label = label(title, 30); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(l); h.add_child(button("Sluiten  (Esc)", close_cb))
	var body: HBoxContainer = hbox(18); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(body)
	return {"root": c, "body": body, "title": l}
