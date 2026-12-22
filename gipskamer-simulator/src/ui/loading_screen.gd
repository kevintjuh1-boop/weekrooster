class_name LoadingScreen
extends CanvasLayer
## Laadscherm. Laadt zware bestanden op achtergrondthreads, zodat het venster blijft reageren.

const DIRS: PackedStringArray = ["res://assets/models", "res://assets/textures", "res://assets/audio", "res://src/cast", "res://src/patient", "res://src/radiology"]
const MAX_FRAME_MS: int = 24            ## zoveel werk per beeldje voordat het venster weer aan de beurt is
signal stepped(text: String)
var _bar: ProgressBar
var _text: Label
var _keep: Array[Resource] = []         ## vasthouden: anders laadt een patient later opnieuw van schijf
var _tick: int = 0

func _ready() -> void:
	layer = 100; var c: ColorRect = ColorRect.new(); c.color = Color(0.045, 0.075, 0.095); c.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(c)
	var v: VBoxContainer = UiKit.vbox(18); v.set_anchors_preset(Control.PRESET_CENTER); v.grow_horizontal = Control.GROW_DIRECTION_BOTH; v.grow_vertical = Control.GROW_DIRECTION_BOTH; v.theme = UiKit.theme(); c.add_child(v)
	v.add_child(UiKit.label("Gipskamer Simulator 3D", 46)); _bar = UiKit.bar(0.0, 620.0); v.add_child(_bar); _text = UiKit.label("Laden...", 20, UiKit.DIM); v.add_child(_text)
	v.add_child(UiKit.label("De eerste keer duurt langer: je videokaart bereidt dan het beeld voor.", 17, UiKit.DIM))

func step(text: String, part: float) -> void:
	_text.text = text; _bar.value = part; stepped.emit(text); await breathe(true)

## Geeft het venster de beurt als dit beeldje al lang genoeg bezig is.
func breathe(force: bool = false) -> void:
	if force or Time.get_ticks_msec() - _tick > MAX_FRAME_MS:
		await get_tree().process_frame
		_tick = Time.get_ticks_msec()

func _files(dir: String, out: PackedStringArray) -> void:
	for f: String in ResourceLoader.list_directory(dir):
		if f.ends_with("/"): _files(dir.path_join(f.trim_suffix("/")), out)
		elif f.contains("_arm_") or f.contains("_been_"): continue   # zware val: pas laden als die patiënt er is
		elif f.get_extension() in ["glb", "png", "jpg", "wav", "ogg", "gdshader"]: out.append(dir.path_join(f))

func load_files(from: float, to: float) -> void:
	var all: PackedStringArray = PackedStringArray()
	for d: String in DIRS: _files(d, all)
	var wait: PackedStringArray = PackedStringArray(); var next: int = 0
	while next < all.size() or not wait.is_empty():
		while next < all.size() and wait.size() < 6:
			if ResourceLoader.load_threaded_request(all[next]) == OK: wait.append(all[next])
			next += 1
		for i: int in range(wait.size() - 1, -1, -1):
			var st: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(wait[i])
			if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
			if st == ResourceLoader.THREAD_LOAD_LOADED: _keep.append(ResourceLoader.load_threaded_get(wait[i]))
			wait.remove_at(i); await breathe()
		_bar.value = lerpf(from, to, float(_keep.size()) / maxi(1, all.size())); await breathe(true)

func finish() -> void:
	await breathe(true); _bar.value = 1.0; var t: Tween = create_tween(); t.tween_property(get_child(0), "modulate:a", 0.0, 0.35); t.tween_callback(hide)
