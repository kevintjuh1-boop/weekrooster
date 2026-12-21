class_name MaterialLibrary
extends RefCounted
## Koppelt materiaalnamen uit Blender aan PBR-materialen.
## Zoekt eerst CC0-scans in assets/textures/<set>/ (color|normal|roughness|ao), anders een procedureel materiaal.

## naam -> [textureset, tegelgrootte (m), kleurtint, ruwheid, metaal, normaalsterkte]
const TABLE: Dictionary = {
	"wall": ["wall", 1.6, Color(0.93, 0.94, 0.92), 0.85, 0.0, 0.35], "wall_accent": ["wall", 1.6, Color(0.34, 0.55, 0.58), 0.7, 0.0, 0.3],
	"floor": ["floor", 2.0, Color(0.80, 0.84, 0.84), 0.32, 0.0, 0.25], "ceiling": ["ceiling", 1.2, Color(0.95, 0.95, 0.94), 0.95, 0.0, 0.6],
	"skirting": ["plastic", 0.6, Color(0.30, 0.36, 0.38), 0.5, 0.0, 0.2], "wood": ["wood", 1.0, Color(1, 1, 1), 0.5, 0.0, 0.5],
	"white_lam": ["plastic", 0.8, Color(0.90, 0.91, 0.91), 0.38, 0.0, 0.12], "steel": ["metal", 0.7, Color(0.80, 0.82, 0.84), 0.32, 1.0, 0.25], "dark_metal": ["plastic", 0.4, Color(0.07, 0.075, 0.08), 0.45, 0.0, 0.25],
	"vinyl": ["leather", 0.5, Color(0.10, 0.34, 0.42), 0.42, 0.0, 0.5], "vinyl2": ["leather", 0.5, Color(0.5, 0.2, 0.16), 0.42, 0.0, 0.5], "fabric": ["fabric", 0.35, Color(0.30, 0.42, 0.55), 0.95, 0.0, 0.9], "curtain": ["fabric", 0.5, Color(0.55, 0.76, 0.76), 0.95, 0.0, 0.5],
	"plastic_white": ["plastic", 0.4, Color(0.88, 0.88, 0.86), 0.4, 0.0, 0.2], "plastic_grey": ["plastic", 0.4, Color(0.42, 0.44, 0.46), 0.45, 0.0, 0.25], "plastic_blue": ["plastic", 0.4, Color(0.08, 0.27, 0.56), 0.4, 0.0, 0.2],
	"plastic_red": ["plastic", 0.4, Color(0.64, 0.06, 0.05), 0.4, 0.0, 0.2], "plastic_yellow": ["plastic", 0.4, Color(0.86, 0.64, 0.10), 0.45, 0.0, 0.2], "rubber": ["plastic", 0.3, Color(0.04, 0.04, 0.045), 0.85, 0.0, 0.3],
	"paper": ["paper", 0.5, Color(0.95, 0.94, 0.90), 0.9, 0.0, 0.3], "cardboard": ["cardboard", 0.6, Color(1, 1, 1), 0.9, 0.0, 0.5], "gauze": ["gauze", 0.12, Color(0.95, 0.94, 0.90), 0.95, 0.0, 1.0], "plaster": ["plaster", 0.3, Color(0.95, 0.95, 0.93), 0.85, 0.0, 0.6],
	"fiberglass": ["gauze", 0.08, Color(0.16, 0.38, 0.66), 0.55, 0.0, 1.0], "leaf": ["paper", 0.3, Color(0.13, 0.34, 0.10), 0.5, 0.0, 0.3], "soil": ["cardboard", 0.2, Color(0.22, 0.15, 0.10), 1.0, 0.0, 1.0], "ceramic": ["", 1.0, Color(0.94, 0.95, 0.95), 0.12, 0.0, 0.0],
	"door": ["wood", 1.2, Color(0.62, 0.78, 0.80), 0.45, 0.0, 0.25], "terrazzo": ["terrazzo", 0.9, Color(0.95, 0.94, 0.92), 0.25, 0.0, 0.15], "poster_a": ["paper", 0.7, Color(0.80, 0.86, 0.92), 0.6, 0.0, 0.1], "foam": ["fabric", 0.2, Color(0.32, 0.52, 0.74), 1.0, 0.0, 0.5]}

static var _cache: Dictionary = {}
static var _maps: Dictionary = {}

static func get_material(n: String) -> Material:
	if _cache.has(n):
		return _cache[n]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.resource_name = n
	match n:
		"glass":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(0.82, 0.93, 0.95, 0.14); m.roughness = 0.04; m.metallic_specular = 0.9; m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"screen":
			m.albedo_color = Color(0.01, 0.015, 0.02); m.roughness = 0.12
		"light_panel":
			m.albedo_color = Color.WHITE; m.emission_enabled = true; m.emission = Color(1.0, 0.97, 0.92); m.emission_energy_multiplier = 3.2
		_:
			if TABLE.has(n):
				var t: Array = TABLE[n]
				var tex: Dictionary = texture_set(t[0]) if t[0] != "" else {}
				m.albedo_color = t[2]; m.roughness = t[3]; m.metallic = t[4]
				m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE / float(t[1]); m.uv1_triplanar_sharpness = 6.0
				if tex.has("color"):
					m.albedo_texture = tex["color"]
				if tex.has("normal") and t[5] > 0.0:
					m.normal_enabled = true; m.normal_texture = tex["normal"]; m.normal_scale = t[5]
				if tex.has("roughness"):
					m.roughness_texture = tex["roughness"]; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; m.roughness = minf(1.0, float(t[3]) * 1.5)
				if tex.has("ao"):
					m.ao_enabled = true; m.ao_texture = tex["ao"]; m.ao_light_affect = 0.3
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[n] = m
	return m

static func texture_set(set_name: String) -> Dictionary:
	if _maps.has(set_name):
		return _maps[set_name]
	var r: Dictionary = {}
	for k: String in ["color", "normal", "roughness", "ao"]:
		for ext: String in ["jpg", "png"]:
			var f: String = "res://assets/textures/%s/%s.%s" % [set_name, k, ext]
			if ResourceLoader.exists(f):
				r[k] = load(f); break
	_maps[set_name] = r
	return r
