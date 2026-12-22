class_name GameSettings
extends RefCounted
## Instellingen voor beeld, geluid en besturing. Een tabel met standaardwaarden; opslaan, laden en toepassen op een plek.

const FILE: String = "user://instellingen.cfg"
const DEFAULTS: Dictionary = {
	"beeld/niveau": 1, "beeld/venster": 0, "beeld/resolutie": 2, "beeld/schaal": 1.0, "beeld/vsync": true, "beeld/max_fps": 0, "beeld/helderheid": 1.0, "beeld/gezichtsveld": 72.0, "beeld/toon_fps": false, "beeld/automatisch": true,
	"geluid/algemeen": 0.9, "geluid/effecten": 0.9, "geluid/stemmen": 0.9, "geluid/omgeving": 0.7, "geluid/dempen": false,
	"besturing/gevoeligheid": 0.0022, "besturing/omkeren": false, "besturing/hulp": true, "besturing/tempo": 1.0}
const WINDOWS: PackedStringArray = ["Volledig scherm (randloos)", "Volledig scherm (exclusief)", "Venster"]
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const FPS: PackedInt32Array = [0, 30, 60, 90, 120, 144]
var v: Dictionary = DEFAULTS.duplicate()
var file: String = FILE

func load_file() -> void:
	var c: ConfigFile = ConfigFile.new()
	if c.load(file) != OK: return
	for k: String in DEFAULTS:
		var x: Variant = c.get_value(k.get_slice("/", 0), k.get_slice("/", 1), DEFAULTS[k])
		if typeof(x) == typeof(DEFAULTS[k]) or (x is float and DEFAULTS[k] is int) or (x is int and DEFAULTS[k] is float): v[k] = type_convert(x, typeof(DEFAULTS[k]))
	if not c.has_section_key("beeld", "automatisch"): v["beeld/niveau"] = mini(int(v["beeld/niveau"]), 1)   # versie 6 en ouder begonnen te zwaar
	if c.has_section_key("muis", "gevoeligheid") and not c.has_section_key("besturing", "gevoeligheid"): v["besturing/gevoeligheid"] = float(c.get_value("muis", "gevoeligheid"))

func save_file() -> void:
	var c: ConfigFile = ConfigFile.new()
	for k: String in v: c.set_value(k.get_slice("/", 0), k.get_slice("/", 1), v[k])
	c.save(file)

func reset(section: String) -> void:
	for k: String in DEFAULTS:
		if k.begins_with(section + "/"): v[k] = DEFAULTS[k]

func apply_audio() -> void:
	Sfx.ensure_buses()
	for a: Array in [["Master", "algemeen"], ["Effecten", "effecten"], ["Stemmen", "stemmen"], ["Omgeving", "omgeving"]]:
		var i: int = AudioServer.get_bus_index(a[0]); var x: float = v["geluid/" + String(a[1])]; AudioServer.set_bus_volume_db(i, linear_to_db(maxf(x * x, 0.00001))); AudioServer.set_bus_mute(i, x <= 0.001 or (a[0] == "Master" and bool(v["geluid/dempen"])))

func apply_window() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().size() > 0: return   # tests en opstartopties bepalen hun eigen venster
	match int(v["beeld/venster"]):
		0: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		1: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED); var s: Vector2i = SIZES[clampi(int(v["beeld/resolutie"]), 0, SIZES.size() - 1)]; var scr: Rect2i = DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
			s = s.min(scr.size); DisplayServer.window_set_size(s); DisplayServer.window_set_position(scr.position + (scr.size - s) / 2)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v["beeld/vsync"] else DisplayServer.VSYNC_DISABLED)

func apply_picture(g: Game) -> void:
	Engine.max_fps = int(v["beeld/max_fps"]); var vp: Viewport = g.get_viewport(); var s: float = clampf(float(v["beeld/schaal"]), 0.5, 1.0); vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if s < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR; vp.scaling_3d_scale = s
	g.env.env.adjustment_brightness = v["beeld/helderheid"]; g.player.cam.fov = v["beeld/gezichtsveld"]; g.hud.fps.visible = v["beeld/toon_fps"]

func apply_controls(g: Game) -> void:
	g.player.sensitivity = v["besturing/gevoeligheid"]; g.player.invert_y = v["besturing/omkeren"]; g.bench.assist = v["besturing/hulp"]; g.bench.pace = v["besturing/tempo"]

func apply_all(g: Game, tier: int) -> void:
	apply_audio(); apply_window(); g.env.apply(tier); apply_picture(g); apply_controls(g)
