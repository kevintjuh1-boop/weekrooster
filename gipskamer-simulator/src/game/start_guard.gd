class_name StartGuard
extends RefCounted
## Onthoudt waar het spel mee bezig is. Blijft het bestand staan, dan is het spel de vorige keer vastgelopen of afgesloten door Windows;
## de volgende start gebeurt dan met laag beeld in een venster, en de speler hoort bij welke stap het misging.

const FILE: String = "user://bezig.txt"
var file: String = FILE
var active: bool = DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().is_empty()   ## niet tijdens tests
var last_step: String = ""        ## stap waarbij het de vorige keer misging, "" = netjes afgesloten

func begin() -> void:
	if not active: return
	last_step = FileAccess.get_file_as_string(file).strip_edges() if FileAccess.file_exists(file) else ""
	mark("Opstarten")

func mark(step: String) -> void:
	if not active: return
	print("STAP %.1f s: %s" % [Time.get_ticks_msec() / 1000.0, step])   # komt in het logbestand
	var f: FileAccess = FileAccess.open(file, FileAccess.WRITE)
	if f != null: f.store_string(step); f.close()

func done() -> void:
	if active and FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))

func crashed() -> bool: return last_step != ""

## Veilige stand: licht voor de videokaart en altijd met de muis te sluiten.
static func make_safe(s: GameSettings) -> void:
	s.v["beeld/niveau"] = 0; s.v["beeld/venster"] = 2; s.v["beeld/resolutie"] = 0; s.v["beeld/schaal"] = 1.0; s.v["beeld/vsync"] = true; s.v["beeld/max_fps"] = 60
