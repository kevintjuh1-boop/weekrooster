class_name GameDatabase
extends RefCounted
## Laadt alle Resources (materialen, hulpmiddelen, casussen, parameters) en medische referenties.

static var _mat: Dictionary = {}
static var _aid: Dictionary = {}
static var _params: SimParameters
static var _refs: Dictionary = {}

static func _load_dir(path: String) -> Dictionary:
	var r: Dictionary = {}
	for f: String in ResourceLoader.list_directory(path):
		if f.ends_with(".tres"):
			var res: Resource = load(path + "/" + f)
			r[res.get("id")] = res
	return r

static func materials() -> Dictionary:
	if _mat.is_empty():
		_mat = _load_dir("res://data/materials")
	return _mat

static func material(id: StringName) -> MaterialDefinition:
	return materials()[id]

static func aids() -> Dictionary:
	if _aid.is_empty():
		_aid = _load_dir("res://data/aids")
	return _aid

static func aid(id: StringName) -> AidDefinition:
	return aids().get(id)

static func params() -> SimParameters:
	if _params == null:
		_params = load("res://data/sim_parameters.tres")
	return _params

static func patient_case(id: StringName) -> PatientCase:
	return load("res://data/cases/%s.tres" % id)

## MedicalReferenceDatabase: regel -> {tekst, status, bron}
static func references() -> Dictionary:
	if _refs.is_empty():
		_refs = JSON.parse_string(FileAccess.get_file_as_string("res://data/medical_references.json"))
	return _refs
