shader_type spatial;
render_mode cull_disabled;
// Onderdelen van de walker. UV in meters (x = omtrek vanaf de achterkant, y = lengte), COLOR.r = schaduw in naden.
// kind: 0 = harde schaal, 1 = gewatteerde voering, 2 = geweven band, 3 = rubber loopzool, 4 = schuim tussenzool, 5 = klittenlip, 6 = canvas, 7 = zwart schuimrubber met korrel, 8 = klittenlip van gladde stof
uniform int kind = 0;
uniform vec3 col : source_color = vec3(0.3);
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float half_w = 0.021;      // halve bandbreedte
uniform vec2 vent = vec2(0.0);     // begin en eind van de luchtsleuven langs de lengte
uniform float vent_u = 0.034;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.55); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float slot(vec2 q, vec2 h, float r) { vec2 d = abs(q) - h + r; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r; }
float vents(vec2 u) {
	if (vent.y <= vent.x) return 1.0;
	float per = 0.030; float n = floor((vent.y - vent.x) / per); float k = clamp(floor((u.y - vent.x) / per), 0.0, n - 1.0); float y = u.y - vent.x - (k + 0.5) * per;
	float x = abs(u.x) - vent_u; return slot(vec2(x, y + x * 0.35), vec2(0.0155, 0.0048), 0.0047);
}
float height(vec2 u) {
	if (kind == 0) { float d = vents(u); return smoothstep(0.0, 0.0035, d) * 0.0011 + noise(u * 2600.0) * 0.000035; }
	if (kind == 1) { float a = abs(fract(u.y / 0.034) - 0.5) * 0.034; return (1.0 - exp(-a * a / 0.000022)) * 0.0011 + noise(u * 60.0) * 0.0005; }
	if (kind == 2) { float e = half_w - abs(u.x); return (0.5 + 0.5 * sin((u.x + u.y * 0.55) * 4200.0)) * 0.00010 + (0.5 + 0.5 * sin(u.y * 5200.0)) * 0.00010 + smoothstep(0.0, 0.0022, e) * 0.0004; }
	if (kind == 3) { float g = abs(fract((u.y + abs(u.x) * 0.45) / 0.0135) - 0.5) * 0.0135; return smoothstep(0.0011, 0.0024, g) * 0.0022 + noise(u * 900.0) * 0.00006; }
	if (kind == 7) return noise(u * 620.0) * 0.00042 + noise(u * 1500.0) * 0.00012;
	if (kind == 8) return (0.5 + 0.5 * sin(u.y * 4200.0)) * 0.00008 + smoothstep(0.0, 0.0022, half_w - abs(u.x)) * 0.0005 + noise(u * 120.0) * 0.0003;
	if (kind == 6) return (max(sin(u.x * 5200.0) * sin(u.y * 2600.0), 0.0) + 0.6 * max(-sin(u.x * 5200.0) * sin(u.y * 2600.0), 0.0)) * 0.00022 + noise(u * 45.0) * 0.0009;
	if (kind == 4) return noise(u * 1500.0) * 0.00005;
	if (kind == 9) return noise(vec2(u.x * 2200.0, u.y * 60.0)) * 0.00003;
	return hash(floor(u * 1400.0)) * 0.00022 + smoothstep(0.0, 0.0016, half_w - abs(u.x)) * 0.0005;
}
varying vec3 ao;
// scharnierbrace: UV2.x = hoeveel dit punt meedraait om het gewricht
uniform vec3 rom_p = vec3(0.0);
uniform vec3 rom_x = vec3(1.0, 0.0, 0.0);
uniform float rom_a = 0.0;
vec3 turn(vec3 v, float a) { float c = cos(a), s = sin(a); return v * c + cross(rom_x, v) * s + rom_x * dot(rom_x, v) * (1.0 - c); }
void vertex() {
	ao = COLOR.rgb;
	if (rom_a != 0.0 && UV2.x > 0.0) { float a = rom_a * UV2.x; VERTEX = rom_p + turn(VERTEX - rom_p, a); NORMAL = turn(NORMAL, a); TANGENT = turn(TANGENT, a); }
}
void fragment() {
	vec2 u = UV; if (kind == 0 && vents(u) < 0.0) discard;
	float e = max(0.00025, length(fwidth(u)) * 0.5); float h0 = height(u); vec2 g = vec2(height(u + vec2(e, 0.0)) - h0, height(u + vec2(0.0, e)) - h0) / e;
	float fade = clamp(0.0016 / e, 0.0, 1.0); g *= mix(0.25, 1.0, fade); vec3 c = col; float r = 0.5; float sp = 0.5;
	if (kind == 0) { c *= 0.93 + 0.12 * noise(u * 34.0); float d = vents(u); c *= mix(0.62, 1.0, smoothstep(0.0, 0.0024, d)); r = 0.40 + 0.10 * noise(u * 55.0) + 0.04 * noise(u * 700.0); }
	else if (kind == 1) { vec4 f = texture(weave, u / 0.045); g += (f.xy * 2.0 - 1.0) * vec2(-0.5, -0.5); c *= 0.40 + 1.2 * f.b; c *= mix(0.55, 1.0, smoothstep(0.0, 0.0009, h0)); r = 0.95; sp = 0.2; RIM = 0.25; RIM_TINT = 0.6; }
	else if (kind == 2) { c *= 0.75 + 0.5 * (0.5 + 0.5 * sin((u.x + u.y * 0.55) * 4200.0)) * fade; float s = abs(half_w - abs(u.x) - 0.0036); float st = (1.0 - smoothstep(0.0003, 0.0007, s)) * step(0.35, fract(u.y / 0.0038)); c = mix(c, vec3(0.30), st * 0.45 * fade); r = 0.78; sp = 0.35; }
	else if (kind == 3) { r = 0.86; sp = 0.3; c *= 0.85 + 0.3 * noise(u * 70.0); }
	else if (kind == 7) { r = 0.62; sp = 0.45; c *= 0.75 + 0.5 * noise(u * 620.0); }
	else if (kind == 8) { r = 0.62; sp = 0.35; c *= 0.86 + 0.2 * noise(u * 260.0); RIM = 0.2; RIM_TINT = 0.6; }
	else if (kind == 6) { c *= mix(1.0, 0.70 + 0.6 * abs(sin(u.x * 5200.0) * sin(u.y * 2600.0)), fade) * (0.85 + 0.3 * noise(u * 60.0)); r = 0.88; sp = 0.3; RIM = 0.2; RIM_TINT = 0.5; }
	else if (kind == 4) { r = 0.66; sp = 0.35; c *= 0.94 + 0.1 * noise(u * 50.0); }
	else if (kind == 9) { METALLIC = 0.85; r = 0.34 + 0.12 * noise(vec2(u.x * 2600.0, u.y * 40.0)); sp = 0.6; c *= 0.92 + 0.12 * noise(vec2(u.x * 3800.0, u.y * 30.0)); }
	else { c *= 0.7 + 0.6 * hash(floor(u * 1400.0)) * fade; r = 0.9; sp = 0.2; }
	ALBEDO = c * ao; ROUGHNESS = r; SPECULAR = sp; NORMAL_MAP = vec3(clamp(-g * 0.7, -1.0, 1.0) * vec2(1.0, -1.0) * 0.5 + 0.5, 1.0);
}
