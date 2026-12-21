#[raygen]
#version 460
#extension GL_EXT_ray_tracing : require
layout(location = 0) rayPayloadEXT vec4 hit;   // x afstand (<0 = mis), y driehoek
layout(set = 0, binding = 0) uniform accelerationStructureEXT scene;
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(set = 0, binding = 2) uniform sampler2D normal_tex;
layout(set = 0, binding = 3, rgba16f) uniform restrict writeonly image2D out_diffuse;   // rgb kaatslicht/omgeving, a = afstand
layout(set = 0, binding = 4, rgba16f) uniform restrict writeonly image2D out_spec;      // rgb reflectie, a = gewicht
layout(set = 0, binding = 5, std430) restrict readonly buffer Tris { vec4 tri[]; };     // xyz normaal, w ingepakte kleur (negatief = lichtgevend)
layout(set = 0, binding = 6, std140) uniform Data { mat4 inv_proj; mat4 cam; vec4 lights[24]; vec4 cfg; } d; // cfg: aantal lampen, frame, straallengte, stralen

uint seed;
float rnd() { seed = seed * 747796405u + 2891336453u; uint w = ((seed >> ((seed >> 28u) + 4u)) ^ seed) * 277803737u; return float((w >> 22u) ^ w) / 4294967295.0; }
vec3 unpack_col(float v) { uint c = uint(abs(v)); return vec3(c >> 16u, (c >> 8u) & 255u, c & 255u) / 255.0; }

bool trace(vec3 o, vec3 dir, float len, out float t, out uint id) {
	hit = vec4(-1.0); traceRayEXT(scene, gl_RayFlagsOpaqueEXT, 0xFF, 0, 0, 0, o, 0.002, dir, len, 0);
	t = hit.x; id = floatBitsToUint(hit.y); return hit.x > 0.0;
}
// Belichting op een geraakt punt: de lampen met een schaduwstraal naar een willekeurig gekozen lamp
vec3 shade(vec3 p, vec3 dir, uint id) {
	vec4 tr = tri[id]; vec3 col = unpack_col(tr.w);
	if (tr.w < 0.0) return col * 2.2;
	vec3 n = dot(tr.xyz, dir) > 0.0 ? -tr.xyz : tr.xyz; vec3 l = vec3(0.30);
	int cnt = int(d.cfg.x); float best = 0.0; vec3 lp = vec3(0.0);
	for (int i = 0; i < cnt; i++) { vec3 v = d.lights[i].xyz - p; float r2 = dot(v, v); float e = max(dot(n, normalize(v)), 0.0) / (1.0 + r2) * d.lights[i].w; if (e > best) { best = e; lp = d.lights[i].xyz; } }
	if (best > 0.01) { vec3 v = lp - p; float t; uint k; float dist = length(v); if (!trace(p + n * 0.01, v / dist, dist - 0.12, t, k)) l += best * 1.6; }
	return col * l;
}
void main() {
	ivec2 px = ivec2(gl_LaunchIDEXT.xy); ivec2 size = imageSize(out_diffuse);
	if (any(greaterThanEqual(px, size))) return;
	vec2 uv = (vec2(px) + 0.5) / vec2(size); float z = textureLod(depth_tex, uv, 0.0).r;
	vec4 nr = textureLod(normal_tex, uv, 0.0); vec3 nv = nr.xyz * 2.0 - 1.0;
	if (z <= 0.0 || dot(nv, nv) < 0.2) { imageStore(out_diffuse, px, vec4(1.0, 1.0, 1.0, 1000.0)); imageStore(out_spec, px, vec4(0.0)); return; }
	vec4 vp = d.inv_proj * vec4(uv * 2.0 - 1.0, z, 1.0); vec3 v = vp.xyz / vp.w; vec3 p = (d.cam * vec4(v, 1.0)).xyz;
	vec3 n = normalize(mat3(d.cam) * nv);
	float rough = nr.w; if (rough > 0.5) rough = 1.0 - rough; rough /= (127.0 / 255.0);
	vec3 eye = normalize(p - d.cam[3].xyz); seed = uint(px.x) * 1973u + uint(px.y) * 9277u + uint(d.cfg.y) * 26699u;
	float bias = 0.004 + length(v) * 0.0012; vec3 o = p + n * bias;
	vec3 up = abs(n.y) < 0.99 ? vec3(0, 1, 0) : vec3(1, 0, 0); vec3 tx = normalize(cross(up, n)); vec3 ty = cross(n, tx);
	int rays = int(d.cfg.w); vec3 sum = vec3(0.0); float t; uint id;
	for (int i = 0; i < rays; i++) {
		float a = 6.2831853 * rnd(); float r = sqrt((float(i) + rnd()) / float(rays)); vec3 dir = normalize(tx * cos(a) * r + ty * sin(a) * r + n * sqrt(max(0.0, 1.0 - r * r)));
		if (trace(o, dir, d.cfg.z, t, id)) { float k = t / d.cfg.z; sum += mix(min(shade(o + dir * t, dir, id), vec3(1.0)), vec3(1.0), k * k); } else sum += vec3(1.0);
	}
	imageStore(out_diffuse, px, vec4(sum / float(rays), length(v)));
	vec4 sp = vec4(0.0);
	if (rough < 0.55) {
		vec3 h = normalize(n + (vec3(rnd(), rnd(), rnd()) * 2.0 - 1.0) * rough * rough * 0.5); vec3 dir = reflect(eye, h); if (dot(dir, n) <= 0.0) dir = reflect(eye, n);
		float f = (0.04 + 0.96 * pow(1.0 - max(dot(-eye, n), 0.0), 5.0)) * smoothstep(0.55, 0.2, rough);
		vec3 c = vec3(0.55, 0.62, 0.68); if (trace(o, dir, 30.0, t, id)) c = shade(o + dir * t, dir, id);
		sp = vec4(c, f);
	}
	imageStore(out_spec, px, sp);
}

#[closest_hit]
#version 460
#extension GL_EXT_ray_tracing : require
layout(location = 0) rayPayloadInEXT vec4 hit;
hitAttributeEXT vec2 bary;
void main() { hit = vec4(gl_HitTEXT, uintBitsToFloat(uint(gl_PrimitiveID)), bary); }

#[miss]
#version 460
#extension GL_EXT_ray_tracing : require
layout(location = 0) rayPayloadInEXT vec4 hit;
void main() { hit = vec4(-1.0); }
