shader_type spatial;
render_mode cull_disabled;
// Gewatteerde band: vier bolle banen met een genaaide gleuf ertussen, fijn gebreide stof. UV in meters, UV2.x = 1 op de zijkant, UV2.y = plaats over de breedte.
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 col = vec3(0.0085, 0.0120, 0.042);   // lineair
varying vec3 tint;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.55); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float dent(vec2 q) { return noise(q * vec2(16.0, 120.0) + 3.0) * 0.5 + noise(q * vec2(70.0, 45.0)) * 0.5; }
void vertex() { tint = COLOR.rgb; }
void fragment() {
	vec2 u = UV; float px = length(fwidth(u)); float fine = clamp(0.0005 / max(px, 1e-6), 0.0, 1.0); vec4 f = texture(weave, u / 0.030); vec2 g = (f.xy * 2.0 - 1.0) * 0.55; vec3 c = col * (0.42 + 1.05 * f.b); float r = 0.93;
	if (UV2.x < 0.5) {
		float b = fract(UV2.y * 4.0); float x = b * 2.0 - 1.0; float inner = step(0.05, UV2.y) * step(UV2.y, 0.95);
		g.x += sign(x) * pow(abs(x), 3.0) * 0.95; float gl = 1.0 - smoothstep(0.72, 0.99, abs(x)); c *= mix(0.40, 1.0, gl) * (1.0 + 0.30 * (1.0 - x * x));   // gleuf donker, baan bol
		float st = step(0.90, abs(x)) * step(0.45, fract(u.y / 0.0032)) * inner; c = mix(c, col * 1.9, st * 0.55 * fine);   // steken in de gleuf
		float d0 = dent(u); g -= vec2(dent(u + vec2(0.0015, 0.0)) - d0, dent(u + vec2(0.0, 0.0015)) - d0) * 2.0; c *= 0.88 + 0.24 * d0;
	}
	float ribs = sin(u.x * 5600.0); g.x += cos(u.x * 5600.0) * 0.35 * fine; g.y += cos(u.y * 3900.0 + ribs) * 0.25 * fine; c *= mix(1.0, 0.84 + 0.22 * ribs, fine);
	ALBEDO = c * tint; ROUGHNESS = r; SPECULAR = 0.25; RIM = 0.12; RIM_TINT = 0.6; NORMAL_MAP = vec3(clamp(g, -1.0, 1.0) * 0.5 + 0.5, 1.0); NORMAL_MAP_DEPTH = 0.9;
}
