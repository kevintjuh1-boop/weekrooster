class_name Wardrobe
extends RefCounted
## Kleding per persoon: stof, kleur en patroon. Zelfde zaad = zelfde kleren.

const TOPS: Array[Array] = [[&"jersey", [0, 1, 2, 4], 4], [&"melange", [0, 4], 2], [&"tricotage", [0, 1, 2], 3], [&"popeline", [0, 1, 3], 3], [&"fleece", [0, 4], 2], [&"ribfluweel", [0], 1]]   ## stof, patronen, gewicht
const LOWS: Array[Array] = [[&"denim", 4], [&"denim_licht", 2], [&"ribfluweel", 2], [&"popeline", 2], [&"melange", 2]]
const COLORS: Array[Color] = [Color(0.045, 0.075, 0.16), Color(0.42, 0.055, 0.05), Color(0.07, 0.20, 0.13), Color(0.60, 0.58, 0.52), Color(0.055, 0.06, 0.065), Color(0.62, 0.35, 0.05), Color(0.10, 0.27, 0.36), Color(0.34, 0.14, 0.22), Color(0.32, 0.36, 0.30), Color(0.55, 0.24, 0.17), Color(0.22, 0.33, 0.52), Color(0.70, 0.68, 0.64), Color(0.45, 0.32, 0.40), Color(0.19, 0.20, 0.23)]
const KIDS: Array[Color] = [Color(0.70, 0.42, 0.03), Color(0.05, 0.33, 0.44), Color(0.55, 0.08, 0.07), Color(0.12, 0.38, 0.14), Color(0.48, 0.16, 0.42), Color(0.10, 0.18, 0.50), Color(0.66, 0.25, 0.30)]
const TROUSERS: Array[Color] = [Color(0.05, 0.055, 0.065), Color(0.24, 0.19, 0.13), Color(0.09, 0.11, 0.16), Color(0.16, 0.17, 0.13), Color(0.30, 0.29, 0.27), Color(0.15, 0.09, 0.08)]
const DENIMS: Dictionary = {&"denim": [Color(0.035, 0.055, 0.115), Color(0.05, 0.085, 0.17), Color(0.03, 0.033, 0.04)], &"denim_licht": [Color(0.13, 0.20, 0.32), Color(0.20, 0.27, 0.37)]}
const TILE: float = 0.27   ## breedte van de gescande lap in meters

static var _sizes: Dictionary = {}

static func pick(seed_value: int, child: bool = false) -> Dictionary:
	var r: RandomNumberGenerator = RandomNumberGenerator.new(); r.seed = hash("kleding/%d" % seed_value); var t: Array = _weighted(TOPS, r); var l: Array = _weighted(LOWS, r); var pal: Array[Color] = KIDS if child else COLORS
	var a: int = r.randi() % pal.size(); var b: int = (a + 1 + r.randi() % (pal.size() - 1)) % pal.size(); var pats: Array = t[1]
	var low: Color = DENIMS[l[0]][r.randi() % (DENIMS[l[0]] as Array).size()] if DENIMS.has(l[0]) else TROUSERS[r.randi() % TROUSERS.size()]
	return {"top": t[0], "kleur": pal[a], "kleur2": pal[b], "patroon": pats[r.randi() % pats.size()] if r.randf() < (0.7 if child else 0.4) else 0, "broek": l[0], "broekkleur": low}

## Kleren van een patient: iedere dag dat die terugkomt iets anders aan.
static func of(s: PatientState) -> Dictionary:
	return pick(s.person_seed() + int(s.hours / 24.0) * 7919, s.fracture.child())

static func _weighted(a: Array[Array], r: RandomNumberGenerator) -> Array:
	var sum: int = 0
	for x: Array in a: sum += int(x[-1])
	var k: int = r.randi() % sum
	for x: Array in a:
		k -= int(x[-1])
		if k < 0: return x
	return a[0]

static func material(model: StringName, base: Texture2D, w: Dictionary) -> ShaderMaterial:
	model = HeavyFall.base_model(model)
	var dir: String = "res://assets/textures/kleding/"
	if _sizes.is_empty(): _sizes = JSON.parse_string(FileAccess.get_file_as_string(dir + "maten.json"))
	var z: Dictionary = _sizes.get(String(model), {"top": 1.4, "broek": 1.5}); var m: ShaderMaterial = ShaderMaterial.new(); m.shader = load("res://src/patient/cloth.gdshader")
	m.set_shader_parameter("base_tex", base); m.set_shader_parameter("zone_tex", load(dir + String(model) + ".png")); m.set_shader_parameter("fold_tex", load(dir + "%s_normal.jpg" % z.get("plooi", "outfit_female_casualsuit01")))
	m.set_shader_parameter("top_tex", load("res://assets/textures/stof/%s.png" % w["top"])); m.set_shader_parameter("low_tex", load("res://assets/textures/stof/%s.png" % w["broek"])); m.set_shader_parameter("rep", Vector2(float(z["top"]), float(z["broek"])) / TILE)
	m.set_shader_parameter("belt", 1.0 if z.get("riem", false) else 0.0); m.set_shader_parameter("top_col", w["kleur"]); m.set_shader_parameter("top_col2", w["kleur2"]); m.set_shader_parameter("low_col", w["broekkleur"]); m.set_shader_parameter("pattern", w["patroon"]); return m
