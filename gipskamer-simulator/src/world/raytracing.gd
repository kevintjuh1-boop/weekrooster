class_name RayTracing
extends CompositorEffect
## Hardware-raytracing (raytracing-pijplijn; ray query staat in Godot 4.7.1 nooit aan): omgevingsschaduw met kleurkaatsing en reflecties van de vaste ziekenhuisgeometrie.
## Bewegende personen staan niet in de stralenstructuur; zij krijgen SSAO en gewone schaduwen.

const COLORS_EMIT: PackedStringArray = ["light_panel"]
var _rd: RenderingDevice
var _verts: PackedByteArray
var _tris: PackedByteArray
var _count: int = 0
var _lights: PackedFloat32Array = PackedFloat32Array()
var _light_n: int = 0
var _vb: RID
var _tb: RID
var _ub: RID
var _blas: RID
var _tlas: RID
var _s1: RID
var _s2: RID
var _p1: RID
var _p2: RID
var _samp: RID
var _sbt: RID
var _tex: Array[RID] = []
var _size: Vector2i = Vector2i.ZERO
var _frame: int = 0
var rays: int = 4
var debug: float = 0.0   ## 1 kaatslicht, 2 reflectie, 3 ongefilterd, 4 normaal
var failed: String = ""
var frames_done: int = 0

func _init() -> void:
	effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT; needs_normal_roughness = true; access_resolved_color = true; access_resolved_depth = true; enabled = false

func set_enabled_rt(on: bool) -> void:
	enabled = on and failed == ""

## Verzamelt driehoeken op de hoofdthread; de GPU-structuur wordt op de renderthread gebouwd.
func gather(meshes: Array[MeshInstance3D], lights: Array[Light3D]) -> void:
	var v: PackedVector3Array = PackedVector3Array(); var t: PackedVector4Array = PackedVector4Array()
	for m: MeshInstance3D in meshes:
		for s: int in m.mesh.get_surface_count():
			var mat: StandardMaterial3D = m.get_active_material(s) as StandardMaterial3D
			if mat == null or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
			var a: Array = m.mesh.surface_get_arrays(s); var p: PackedVector3Array = m.global_transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array); var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(p.size()))
			var c: Color = mat.albedo_color; var pk: float = float((int(clampf(c.r, 0, 1) * 255) << 16) | (int(clampf(c.g, 0, 1) * 255) << 8) | int(clampf(c.b, 0, 1) * 255))
			if mat.emission_enabled: pk = -maxf(pk, 1.0)
			for i: int in range(0, idx.size() - 2, 3):
				var x: Vector3 = p[idx[i]]; var y: Vector3 = p[idx[i + 1]]; var z: Vector3 = p[idx[i + 2]]; var n: Vector3 = (z - x).cross(y - x).normalized(); v.append(x); v.append(y); v.append(z); t.append(Vector4(n.x, n.y, n.z, pk))
	_count = v.size(); _verts = v.to_byte_array(); _tris = t.to_byte_array(); _lights.clear()
	for l: Light3D in lights:
		if _light_n >= 24: break
		_lights.append_array([l.global_position.x, l.global_position.y, l.global_position.z, l.light_energy]); _light_n += 1
	_lights.resize(96); RenderingServer.call_on_render_thread(_build)

func _build() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null or not _rd.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE): failed = "geen ondersteuning"; return
	_s1 = _rd.shader_create_from_spirv((load("res://src/world/rt.glsl") as RDShaderFile).get_spirv()); _s2 = _rd.shader_create_from_spirv((load("res://src/world/rt_mix.glsl") as RDShaderFile).get_spirv())
	if not _s1.is_valid() or not _s2.is_valid(): failed = "shader"; return
	var ps: RDPipelineShader = RDPipelineShader.new(); ps.shader = _s1; var hg: RDHitGroup = RDHitGroup.new(); hg.closest_hit_shader = ps
	_p1 = _rd.raytracing_pipeline_create([ps] as Array[RDPipelineShader], [ps] as Array[RDPipelineShader], [hg] as Array[RDHitGroup], 1)
	if not _p1.is_valid(): failed = "pijplijn"; return
	_sbt = _rd.hit_sbt_create(_p1, 1); var rng: int = _rd.hit_sbt_range_alloc(_sbt, 1); _rd.hit_sbt_range_update(_sbt, rng, 0, PackedInt32Array([0])); _p2 = _rd.compute_pipeline_create(_s2)
	_vb = _rd.vertex_buffer_create(_verts.size(), _verts, RenderingDevice.BUFFER_CREATION_DEVICE_ADDRESS_BIT | RenderingDevice.BUFFER_CREATION_ACCELERATION_STRUCTURE_BUILD_INPUT_READ_ONLY_BIT); _tb = _rd.storage_buffer_create(_tris.size(), _tris); _ub = _rd.uniform_buffer_create(128 + 384 + 16)
	var g: RDAccelerationStructureGeometry = RDAccelerationStructureGeometry.new(); g.vertex_buffer = _vb; g.vertex_count = _count; g.vertex_stride = 12; g.vertex_format = RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT; g.flags = RenderingDevice.ACCELERATION_STRUCTURE_GEOMETRY_OPAQUE_BIT
	_blas = _rd.blas_create([g] as Array[RDAccelerationStructureGeometry], RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT); _tlas = _rd.tlas_create(1, RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT)
	if not _blas.is_valid() or not _tlas.is_valid(): failed = "stralenstructuur"; return
	_rd.blas_build(_blas); var i: RDAccelerationStructureInstance = RDAccelerationStructureInstance.new(); i.blas = _blas; i.hit_sbt_range = rng; i.flags = RenderingDevice.ACCELERATION_STRUCTURE_INSTANCE_TRIANGLE_FACING_CULL_DISABLE_BIT; _rd.tlas_build(_tlas, [i] as Array[RDAccelerationStructureInstance])
	var ss: RDSamplerState = RDSamplerState.new(); _samp = _rd.sampler_create(ss); _verts.clear(); _tris.clear()

func _u(type: int, b: int, ids: Array[RID]) -> RDUniform:
	var u: RDUniform = RDUniform.new(); u.uniform_type = type as RenderingDevice.UniformType; u.binding = b
	for r: RID in ids: u.add_id(r)
	return u

func _proj_bytes(p: Projection) -> PackedFloat32Array:
	var r: PackedFloat32Array = PackedFloat32Array()
	for c: int in 4: r.append_array([p[c].x, p[c].y, p[c].z, p[c].w])
	return r

func _render_callback(_t: int, data: RenderData) -> void:
	if _rd == null or failed != "" or not _tlas.is_valid(): return
	var b: RenderSceneBuffersRD = data.get_render_scene_buffers() as RenderSceneBuffersRD; var sd: RenderSceneData = data.get_render_scene_data()
	if b == null or not b.has_texture(&"forward_clustered", &"normal_roughness"): return
	var size: Vector2i = b.get_internal_size()
	if size.x == 0 or size.x < 400: return
	if size != _size:
		for r: RID in _tex: _rd.free_rid(r)
		_tex.clear(); _size = size; var f: RDTextureFormat = RDTextureFormat.new(); f.width = size.x; f.height = size.y; f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		for k: int in 2: _tex.append(_rd.texture_create(f, RDTextureView.new()))
	_frame += 1; var u: PackedFloat32Array = _proj_bytes(sd.get_cam_projection().inverse()); u.append_array(_proj_bytes(Projection(sd.get_cam_transform()))); u.append_array(_lights); u.append_array([_light_n, _frame % 1024, 2.4, rays]); var ub: PackedByteArray = u.to_byte_array(); _rd.buffer_update(_ub, 0, ub.size(), ub)
	var nt: RID = b.get_texture(&"forward_clustered", &"normal_roughness"); var S: int = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; var I: int = RenderingDevice.UNIFORM_TYPE_IMAGE
	var set1: RID = UniformSetCacheRD.get_cache(_s1, 0, [_u(RenderingDevice.UNIFORM_TYPE_ACCELERATION_STRUCTURE, 0, [_tlas]), _u(S, 1, [_samp, b.get_depth_layer(0)]), _u(S, 2, [_samp, nt]), _u(I, 3, [_tex[0]]), _u(I, 4, [_tex[1]]), _u(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 5, [_tb]), _u(RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, 6, [_ub])])
	var set2: RID = UniformSetCacheRD.get_cache(_s2, 0, [_u(S, 0, [_samp, _tex[0]]), _u(S, 1, [_samp, _tex[1]]), _u(S, 2, [_samp, nt]), _u(I, 3, [b.get_color_layer(0)])])
	var gx: int = (size.x + 7) / 8; var gy: int = (size.y + 7) / 8
	var l: int = _rd.raytracing_list_begin(); _rd.raytracing_list_bind_raytracing_pipeline(l, _p1); _rd.raytracing_list_bind_uniform_set(l, set1, 0); _rd.raytracing_list_trace_rays(l, 0, _sbt, size.x, size.y, 1); _rd.raytracing_list_end()
	var pc: PackedByteArray = PackedFloat32Array([0.85, debug, 0.0, 0.0]).to_byte_array()
	l = _rd.compute_list_begin(); _rd.compute_list_bind_compute_pipeline(l, _p2); _rd.compute_list_bind_uniform_set(l, set2, 0); _rd.compute_list_set_push_constant(l, pc, pc.size()); _rd.compute_list_dispatch(l, gx, gy, 1); _rd.compute_list_end(); frames_done += 1
