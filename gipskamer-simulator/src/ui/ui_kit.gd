class_name UiKit
extends RefCounted
## Gedeelde stijl en bouwstenen voor alle schermen.

const BG: Color = Color(0.050, 0.078, 0.110, 0.94)
const BG2: Color = Color(0.066, 0.098, 0.135, 0.98)
const CARD: Color = Color(0.105, 0.150, 0.200)
const LINE: Color = Color(1, 1, 1, 0.09)
const ACC: Color = Color(0.30, 0.83, 0.77)
const FILL: Color = Color(0.07, 0.47, 0.47)
const GOOD: Color = Color(0.45, 0.85, 0.52)
const WARN: Color = Color(1.0, 0.73, 0.36)
const BAD: Color = Color(1.0, 0.47, 0.43)
const TXT: Color = Color(0.95, 0.97, 0.98)
const DIM: Color = Color(0.70, 0.77, 0.82)
static var _theme: Theme
static var on_click: Callable

static func box(c: Color, r: int = 10, pad: int = 14, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); s.set_content_margin_all(pad); s.anti_aliasing = true
	if border.a > 0.0: s.border_color = border; s.set_border_width_all(1)
	return s

static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t: Theme = Theme.new(); t.default_font_size = 20; t.default_font = font("Inter-Regular"); t.set_font("font", "Button", font("Inter-Medium"))
	t.set_stylebox("panel", "PanelContainer", box(BG, 16, 20, LINE))
	for k: Array in [["normal", Color(0.125, 0.178, 0.232)], ["hover", Color(0.165, 0.250, 0.310)], ["pressed", FILL], ["disabled", Color(0.09, 0.12, 0.15, 0.7)], ["focus", Color(0, 0, 0, 0)]]:
		var b: StyleBoxFlat = box(k[1], 10, 11, ACC if k[0] in ["focus", "hover"] else Color(ACC, 0.6) if k[0] == "pressed" else LINE); b.content_margin_left = 16; b.content_margin_right = 16
		for kind: String in ["Button", "OptionButton"]: t.set_stylebox(k[0], kind, b)
	t.set_color("font_color", "Button", TXT); t.set_color("font_hover_color", "Button", Color.WHITE); t.set_color("font_disabled_color", "Button", Color(0.48, 0.55, 0.60)); t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_color", "Label", TXT); t.set_color("default_color", "RichTextLabel", TXT)
	t.set_stylebox("background", "ProgressBar", box(Color(1, 1, 1, 0.10), 5, 0)); t.set_stylebox("fill", "ProgressBar", box(ACC, 5, 0))
	t.set_constant("separation", "VBoxContainer", 10); t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("h_separation", "Button", 12); t.set_constant("icon_max_width", "Button", 22); t.set_color("icon_disabled_color", "Button", Color(1, 1, 1, 0.35)); t.set_color("icon_normal_color", "Button", Color(1, 1, 1, 0.85))
	t.set_stylebox("panel", "PopupMenu", box(BG2, 10, 10, LINE)); t.set_stylebox("hover", "PopupMenu", box(FILL, 8, 6)); t.set_constant("v_separation", "PopupMenu", 12); t.set_stylebox("panel", "TooltipPanel", box(BG2, 8, 10, LINE)); t.set_font_size("font_size", "TooltipLabel", 17)
	var ln: StyleBoxLine = StyleBoxLine.new(); ln.color = LINE; ln.thickness = 1; t.set_stylebox("separator", "HSeparator", ln); t.set_stylebox("normal", "LineEdit", box(Color(0, 0, 0, 0.28), 8, 10, LINE))
	t.set_stylebox("panel", "TabContainer", box(Color(1, 1, 1, 0.025), 12, 14, LINE))
	for k: Array in [["tab_selected", FILL], ["tab_unselected", Color(0.125, 0.178, 0.232)], ["tab_hovered", Color(0.165, 0.250, 0.310)]]:
		var b: StyleBoxFlat = box(k[1], 10, 12); b.content_margin_left = 28; b.content_margin_right = 28; b.corner_radius_bottom_left = 0; b.corner_radius_bottom_right = 0; t.set_stylebox(k[0], "TabContainer", b)
	t.set_constant("side_margin", "TabContainer", 0); t.set_font("font", "TabContainer", font("Inter-Medium")); t.set_color("font_selected_color", "TabContainer", Color.WHITE); t.set_color("font_unselected_color", "TabContainer", DIM)
	t.set_stylebox("slider", "HSlider", box(Color(1, 1, 1, 0.14), 4, 4)); t.set_stylebox("grabber_area", "HSlider", box(FILL, 4, 4)); t.set_stylebox("grabber_area_highlight", "HSlider", box(ACC, 4, 4))
	t.set_stylebox("scroll", "VScrollBar", box(Color(1, 1, 1, 0.04), 4, 4)); t.set_stylebox("grabber", "VScrollBar", box(Color(1, 1, 1, 0.22), 4, 4)); t.set_stylebox("grabber_highlight", "VScrollBar", box(ACC, 4, 4)); t.set_stylebox("grabber_pressed", "VScrollBar", box(ACC, 4, 4))
	_theme = t; return t

static func font(n: String) -> Font: return load("res://assets/ui/%s.otf" % n) as Font

static func icon(n: String) -> Texture2D: return load("res://assets/ui/icons/%s.svg" % n) as Texture2D

## Los pictogram in een kleur.
static func pic(n: String, size: float = 24.0, col: Color = ACC) -> TextureRect:
	var t: TextureRect = TextureRect.new(); t.texture = icon(n); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.custom_minimum_size = Vector2(size, size); t.modulate = col; t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; return t

## Knop met pictogram ervoor.
static func icon_button(ic: String, text: String, cb: Callable, toggle: bool = false, on: bool = false) -> Button:
	var b: Button = button(text, cb, toggle, on); b.icon = icon(ic); return b

## De knop die je hier meestal nodig hebt.
static func primary(ic: String, text: String, cb: Callable) -> Button:
	var b: Button = icon_button(ic, text, cb); fill(b, FILL, FILL.lightened(0.14)); b.add_theme_font_override("font", font("Inter-SemiBold")); return b

static func fill(b: Button, c: Color, h: Color, pad: int = 13) -> void:
	for k: Array in [["normal", c], ["hover", h], ["pressed", c.darkened(0.15)]]:
		var s: StyleBoxFlat = box(k[1], 10, pad, Color(ACC, 0.45)); s.content_margin_left = 16; s.content_margin_right = 16; b.add_theme_stylebox_override(k[0], s)

## Kopje boven een blok.
static func head(text: String, ic: String, size: int = 22) -> HBoxContainer:
	var h: HBoxContainer = hbox(10); h.add_child(pic(ic, size + 2)); h.add_child(label(text, size, ACC)); return h

## Kaart: rustig vlak dat bij elkaar hoort. mark = gekleurde streep links.
static func card(parent: Node, mark: Color = Color(0, 0, 0, 0), pad: int = 14) -> VBoxContainer:
	var p: PanelContainer = PanelContainer.new(); var s: StyleBoxFlat = box(CARD, 10, pad, LINE); p.mouse_filter = Control.MOUSE_FILTER_PASS
	if mark.a > 0.0: s.set_border_width_all(0); s.border_width_left = 4; s.border_color = mark
	p.add_theme_stylebox_override("panel", s); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; parent.add_child(p); var v: VBoxContainer = vbox(3); p.add_child(v); return v

## Houdt de onderrand van het paneel erboven op zijn plek; het paneel groeit naar boven mee met de tekst.
class PinBottom extends Node:
	var y: float = 990.0
	func _process(_d: float) -> void:
		var p: Control = get_parent() as Control; p.size.y = 0.0; p.position.y = y - p.size.y

## Ring met een score in het midden.
class Ring extends Control:
	var v: float = 0.0
	var col: Color = ACC
	func _draw() -> void:
		var c: Vector2 = size * 0.5; var r: float = minf(c.x, c.y) - 8.0; draw_arc(c, r, 0.0, TAU, 96, Color(1, 1, 1, 0.10), 12.0, true); draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * maxf(v, 0.001), 96, col, 12.0, true)
		var f: Font = UiKit.font("InterDisplay-SemiBold"); var t: String = "%d%%" % int(v * 100.0); var w: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x; draw_string(f, c + Vector2(-w * 0.5, 13), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, TXT)

static func ring(v: float, col: Color) -> Ring:
	var r: Ring = Ring.new(); r.v = v; r.col = col; r.custom_minimum_size = Vector2(132, 132); return r

static func label(text: String, size: int = 20, col: Color = TXT, wrap: bool = false) -> Label:
	var l: Label = Label.new(); l.text = text; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size >= 28: l.add_theme_font_override("font", font("InterDisplay-SemiBold"))
	elif col == ACC or size >= 24: l.add_theme_font_override("font", font("Inter-SemiBold"))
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
	var p: PanelContainer = PanelContainer.new(); p.add_theme_stylebox_override("panel", box(col, 16, 20, LINE)); p.position = r.position; p.custom_minimum_size = r.size; p.size = r.size; parent.add_child(p); return p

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
	var bg: ColorRect = ColorRect.new(); bg.color = Color(0.015, 0.025, 0.04, 0.78); bg.set_anchors_preset(Control.PRESET_FULL_RECT); c.add_child(bg)
	var p: PanelContainer = panel(c, Rect2(110, 60, 1700, 960), BG2); var v: VBoxContainer = vbox(14); p.add_child(v)
	var h: HBoxContainer = hbox(); v.add_child(h); var l: Label = label(title, 30); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(l); h.add_child(icon_button("x", "Sluiten  (Esc)", close_cb)); v.add_child(HSeparator.new())
	var body: HBoxContainer = hbox(18); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(body)
	return {"root": c, "body": body, "title": l}
