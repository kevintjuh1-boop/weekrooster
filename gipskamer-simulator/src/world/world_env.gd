class_name WorldEnv
extends Node3D
## Licht, belichting en kwaliteitsniveaus. Raytracing wordt alleen aangeboden als de videokaart het ondersteunt.

const TIERS: PackedStringArray = ["Laag", "Midden", "Hoog", "Ultra (raytracing)"]
var tier: int = 2
var env: Environment
var sun: DirectionalLight3D
var we: WorldEnvironment
var hospital: Hospital
var probes: Array[ReflectionProbe] = []
var rt: RayTracing

func build(h: Hospital) -> void:
	hospital = h; we = WorldEnvironment.new(); env = Environment.new(); we.environment = env; add_child(we)
	var sky: Sky = Sky.new(); var pm: ShaderMaterial = ShaderMaterial.new(); pm.shader = load("res://src/world/view_sky.gdshader"); pm.set_shader_parameter("view_tex", load("res://assets/textures/uitzicht/campus.jpg")); sky.sky_material = pm; sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.background_energy_multiplier = 0.9; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.90, 0.95, 1.0); env.ambient_light_energy = 0.34; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.12; env.tonemap_white = 6.0; env.adjustment_enabled = true; env.adjustment_contrast = 1.04; env.adjustment_saturation = 1.08
	env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_bloom = 0.02; env.glow_hdr_threshold = 1.3
	sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-32, 158, 0); sun.light_energy = 2.4; sun.light_color = Color(1.0, 0.93, 0.82); sun.light_angular_distance = 0.6; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 26.0; sun.shadow_bias = 0.03; sun.shadow_normal_bias = 1.2; add_child(sun)
	apply(tier)

func _probes(on: bool) -> void:
	if on == not probes.is_empty(): return
	for p: ReflectionProbe in probes: p.queue_free()
	probes.clear()
	if not on: return
	for r: Array in [[Vector3(4, 1.4, -4.3), Vector3(8.2, 2.9, 6.2)], [Vector3(14, 1.4, 0), Vector3(28.4, 2.9, 2.8)], [Vector3(5, 1.4, 4.3), Vector3(10.2, 2.9, 6.2)]]:
		var p: ReflectionProbe = ReflectionProbe.new(); p.position = r[0]; p.size = r[1]; p.box_projection = true; p.interior = true; p.update_mode = ReflectionProbe.UPDATE_ONCE; p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; p.max_distance = 14.0; add_child(p); probes.append(p)

func rt_available() -> bool:
	var d: RenderingDevice = RenderingServer.get_rendering_device()
	return d != null and d.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE)

func rt_status() -> String:
	return "Raytracing: beschikbaar op deze videokaart." if rt_available() else "Raytracing: niet beschikbaar op deze videokaart; Ultra gebruikt SDFGI en schermreflecties."

func apply(t: int) -> void:
	tier = clampi(t, 0, 3); _probes(tier >= 1)
	env.ssao_enabled = tier >= 1; env.ssao_radius = 0.6; env.ssao_intensity = 1.6; env.ssil_enabled = tier >= 2; env.ssil_intensity = 0.7; env.ssr_enabled = tier >= 2; env.ssr_max_steps = 64 if tier == 2 else 128; env.ssr_fade_out = 1.5
	env.sdfgi_enabled = tier >= 2; env.sdfgi_use_occlusion = true; env.sdfgi_min_cell_size = 0.1; env.sdfgi_cascades = 4; env.sdfgi_energy = 0.9; env.sdfgi_bounce_feedback = 0.45; env.ambient_light_energy = 0.34 if tier < 2 else 0.12
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][tier]; vp.use_taa = tier >= 2; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if tier == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	for l: Light3D in hospital.lights: l.light_size = 0.0 if tier == 0 else 0.35
	RenderingServer.sub_surface_scattering_set_quality([RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_DISABLED, RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_LOW, RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM, RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_HIGH][tier])
	var use_rt: bool = tier == 3 and rt_available()
	if use_rt and rt == null:
		rt = RayTracing.new(); rt.gather(hospital.static_meshes, hospital.lights); var c: Compositor = Compositor.new(); c.compositor_effects = [rt] as Array[CompositorEffect]; we.compositor = c
	if rt != null: rt.set_enabled_rt(use_rt)
	if use_rt:   # stralen vervangen de schermtrucs
		env.ssr_enabled = false; env.ssil_enabled = false; vp.msaa_3d = Viewport.MSAA_DISABLED; _probes(false)
