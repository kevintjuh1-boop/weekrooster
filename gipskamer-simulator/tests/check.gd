extends SceneTree
func _init() -> void:
	var n: int = 0
	var bad: int = 0
	for d: String in ["res://src/core", "res://src/data", "res://src/game", "res://src/world", "res://src/patient", "res://src/cast", "res://src/ui", "res://src/render", "res://tests"]:
		for f: String in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				var s: GDScript = load(d + "/" + f)
				n += 1
				if s == null or not s.can_instantiate() and not s.is_abstract():
					bad += 1; printerr("FOUT ", d, "/", f)
	print("OK " if bad == 0 else "FOUT ", n, " scripts, ", bad, " fouten")
	quit(bad)
