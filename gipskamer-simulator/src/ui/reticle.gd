class_name Reticle
extends Control
## Richtpunt in het midden van het beeld, plus stippen op de plekken waar je iets kunt doen.
## Klein wit punt = niets; ring met tekst = hier kun je op E drukken. Aan de werkplek: een ring om de muis.

const TEAL: Color = Color(0.35, 0.95, 0.88)
const DARK: Color = Color(0, 0, 0, 0.55)

var game: Game
var label: String = ""
var _k: float = 0.0        ## 0 = rust, 1 = iets in het vizier
var _on: float = 0.0       ## aan de werkplek: muis is op het lichaamsdeel
var _font: Font

func setup(g: Game) -> void:
	game = g; set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; _font = ThemeDB.fallback_font

func _process(delta: float) -> void:
	_k = move_toward(_k, 1.0 if label != "" else 0.0, delta * 8.0)
	_on = move_toward(_on, 1.0 if game.in_bench and game.bench.pointer.z >= 0.0 else 0.0, delta * 8.0); queue_redraw()

func _ring(c: Vector2, r: float, col: Color, w: float) -> void:
	draw_arc(c, r, 0.0, TAU, 40, Color(DARK, DARK.a * col.a), w + 3.0, true); draw_arc(c, r, 0.0, TAU, 40, col, w, true)

func _tag(c: Vector2, t: String, size: int, col: Color) -> void:
	var s: Vector2 = _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size); var r: Rect2 = Rect2(c - Vector2(s.x * 0.5 + 14, size * 0.5 + 7), s + Vector2(28, 14 + size - s.y))
	draw_style_box(UiKit.box(Color(0.03, 0.05, 0.07, 0.78 * col.a), 10, 0), r); draw_string(_font, Vector2(c.x - s.x * 0.5, c.y + size * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw() -> void:
	if game == null or not game.playing or game.view != null: return
	if game.in_bench:
		var m: Vector2 = get_local_mouse_position(); if game.hud.over_panel(m): return
		_ring(m, lerpf(9.0, 15.0, _on), Color(1, 1, 1, 0.55).lerp(TEAL, _on), 2.0); draw_circle(m, 2.5, Color.WHITE.lerp(TEAL, _on)); return
	var c: Vector2 = size * 0.5
	for h: Dictionary in game.hotspots():
		var a: float = h["a"]
		if a <= 0.0 or label == h["label"]: continue
		var p: Vector2 = game.player.cam.unproject_position(h["at"]) * size / game.player.cam.get_viewport().get_visible_rect().size
		_ring(p, 9.0, Color(1, 1, 1, 0.75 * a), 2.0); draw_circle(p, 3.5, Color(TEAL, a)); _tag(p + Vector2(0, -28), h["kort"], 17, Color(1, 1, 1, 0.92 * a))
	draw_circle(c, 5.5, DARK); draw_circle(c, 3.5, Color.WHITE.lerp(TEAL, _k))
	if _k > 0.0: _ring(c, lerpf(8.0, 20.0, _k), Color(TEAL, _k), 3.0); _tag(c + Vector2(0, 54), "E   " + label if label != "" else "", 24, Color(1, 1, 1, _k if label != "" else 0.0))
