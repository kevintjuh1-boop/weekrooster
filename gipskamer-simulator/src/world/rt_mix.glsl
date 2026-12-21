#[compute]
#version 450
// Ruisfilter (randen blijven scherp) en samenvoegen met het beeld.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D diff_tex;
layout(set = 0, binding = 1) uniform sampler2D spec_tex;
layout(set = 0, binding = 2) uniform sampler2D normal_tex;
layout(set = 0, binding = 3, rgba16f) uniform restrict image2D color_img;
layout(push_constant, std430) uniform P { float strength; float a; float b; float c; } pc;
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy); ivec2 size = imageSize(color_img);
	if (any(greaterThanEqual(px, size))) return;
	vec4 c0 = texelFetch(diff_tex, px, 0); if (c0.a > 900.0) return;
	vec3 n0 = texelFetch(normal_tex, px, 0).xyz * 2.0 - 1.0; if (dot(n0, n0) < 0.2) return; n0 = normalize(n0); vec3 acc = vec3(0.0); vec4 sp = vec4(0.0); float w = 0.0; float ws = 0.0;
	for (int y = -3; y <= 3; y++) for (int x = -3; x <= 3; x++) {
		ivec2 q = clamp(px + ivec2(x, y) * 2, ivec2(0), size - 1); vec4 s = texelFetch(diff_tex, q, 0); vec3 n = normalize(texelFetch(normal_tex, q, 0).xyz * 2.0 - 1.0 + 1e-5);
		float g = exp(-float(x * x + y * y) / 7.0) * pow(max(dot(n0, n), 0.0), 24.0) * exp(-abs(s.a - c0.a) / (0.02 * c0.a + 0.002)); acc += s.rgb * g; w += g;
		if (abs(x) < 3 && abs(y) < 3) { sp += texelFetch(spec_tex, clamp(px + ivec2(x, y) * 2, ivec2(0), size - 1), 0) * g; ws += g; }
	}
	vec3 gi = w > 1e-4 ? acc / w : c0.rgb; sp = ws > 1e-4 ? sp / ws : vec4(0.0);
	vec4 col = imageLoad(color_img, px); vec3 lit = col.rgb * mix(vec3(1.0), gi, pc.strength);
	if (pc.a > 0.5) { imageStore(color_img, px, vec4(pc.a < 1.5 ? gi : pc.a < 2.5 ? sp.rgb * sp.a : pc.a < 3.5 ? c0.rgb : n0 * 0.5 + 0.5, 1.0)); return; }   // controlebeelden
	imageStore(color_img, px, vec4(mix(lit, sp.rgb, clamp(sp.a, 0.0, 1.0)), col.a));
}
