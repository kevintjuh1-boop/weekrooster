class_name SaveSystem
extends RefCounted
## Versie-beheerde opslag als JSON in user://saves.

const VERSION: int = 1
const DIR: String = "user://saves"

static func path(slot: String) -> String:
	return "%s/%s.json" % [DIR, slot]

static func save(slot: String, session: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f: FileAccess = FileAccess.open(path(slot) + ".tmp", FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify({"version": VERSION, "session": session}, "", false, true)); f.close()
	return DirAccess.rename_absolute(path(slot) + ".tmp", path(slot))

static func exists(slot: String) -> bool:
	return FileAccess.file_exists(path(slot))

static func restore(slot: String) -> Dictionary:
	if not exists(slot):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path(slot)))
	if not (d is Dictionary) or int((d as Dictionary).get("version", 0)) != VERSION:
		push_warning("Opslagbestand onleesbaar of van een andere versie: " + slot)
		return {}
	return d["session"]
