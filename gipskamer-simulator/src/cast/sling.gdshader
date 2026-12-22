shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Doek en band van mitella, sling en draagband. UV in meters langs de stof, UV2 van rand tot rand (0..1).
// weave: xy = weefselrichting, z = lichtheid, w = ruwheid (zelfde opbouw als de kledingstoffen).
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 col : source_color = vec3(0.9, 0.86, 0.76);
uniform vec3 trim_col : source_color = vec3(0.8, 0.76, 0.66);
uniform vec3 thread : source_color = vec3(0.95, 0.93, 0.88);
uniform float tile = 0.09;           // breedte van een stofmonster in meters
uniform float width_m = 0.36;        // breedte van de lap
uniform float hem = 0.012;           // omgenaaide zoom of biesband
uniform float crease = 1.0;          // vouwen uit de verpakking en kleine kreukels
uniform float bump = 0.9;
uniform float through = 0.12;
varying vec3 tint;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.55); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float relief(vec2 q) { return noise(q * vec2(26.0, 9.0)) * 0.6 + noise(q * vec2(70.0, 31.0) + 7.0) * 0.28; }
void vertex() { tint = COLOR.rgb; }
void fragment() {
	vec4 f = texture(weave, UV / tile); vec2 n = f.xy * 2.0 - 1.0; float e = min(UV2.x, 1.0 - UV2.x) * width_m;
	float px = max(fwidth(e), 0.0002); float band = 1.0 - smoothstep(hem - px, hem + px, e);
	// stiksel: korte steken net binnen de rand van de zoom
	float d = abs(e - hem * 0.82); float along = fract(UV.y / 0.0042); float st = (1.0 - smoothstep(0.0003, 0.0003 + px, d)) * smoothstep(0.12, 0.2, along) * (1.0 - smoothstep(0.72, 0.82, along)) * step(0.0005, hem);
	st *= clamp(0.0022 / px, 0.0, 1.0);
	vec3 c = mix(col, trim_col, band) * (0.35 + f.b * 1.3) * tint; float lines = 1.0 - smoothstep(0.0, 0.0022 + px, abs(e - hem)) * 1.0; c *= 1.0 - lines * 0.22;
	c = mix(c, thread, st * 0.6);
	vec2 q = UV; float r0 = relief(q); vec2 g = vec2(relief(q + vec2(0.002, 0.0)) - r0, relief(q + vec2(0.0, 0.002)) - r0) * crease * 2.6;
	c *= 1.0 - crease * 0.10 * (0.6 - r0);
	ALBEDO = c; ROUGHNESS = clamp(f.a * 1.05, 0.6, 1.0); SPECULAR = 0.25; RIM = 0.2; RIM_TINT = 0.7;
	vec2 t = n * bump - g; NORMAL_MAP = vec3(clamp(t, -1.0, 1.0) * 0.5 + 0.5, 1.0); NORMAL_MAP_DEPTH = 1.0;
	BACKLIGHT = c * through;
}
