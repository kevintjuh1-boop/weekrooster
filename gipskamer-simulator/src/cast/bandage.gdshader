shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Verbandlaag. COLOR: r = laagdikte (mm/8), g = spanning, b = vocht/niet uitgehard, a = scherpe deuk. UV = meters langs omtrek/as.
uniform vec4 base_color : source_color = vec4(1.0);
uniform int weave = 0; // 0 tricot, 1 watten, 2 kalkgips, 3 kunststof, 4 zwachtel, 5 spalk
uniform float alpha_cut = 0.03;
uniform float fade = 0.0;
varying float th;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return vn(p) * 0.5 + vn(p * 2.1) * 0.25 + vn(p * 4.3) * 0.125 + vn(p * 8.7) * 0.06; }
float height(vec2 uv) {
	vec2 q = uv * 1000.0; // mm
	if (weave == 0) { return 0.5 + 0.5 * sin(q.x * 3.1) * (0.7 + 0.3 * sin(q.y * 2.2)); }
	if (weave == 1) { return fbm(q * 0.45) + 0.35 * fbm(q * vec2(0.2, 1.6)); }
	if (weave == 2) { return 0.35 * fbm(q * 0.5) + 0.10 * (sin(q.x * 3.4) * sin(q.y * 3.4)); }
	if (weave == 3) { vec2 g = q / vec2(2.1, 1.7); g.x += 0.5 * step(1.0, mod(g.y, 2.0)); vec2 f = abs(fract(g) - 0.5); return smoothstep(0.18, 0.42, max(f.x, f.y)) + 0.15 * sin(q.x * 9.0 + q.y * 7.0); }
	if (weave == 4) { return 0.5 + 0.35 * sin(q.y * 2.6 + 0.8 * sin(q.x * 0.9)) + 0.2 * sin(q.x * 4.0); }
	return 0.3 * fbm(q * 0.6) + 0.06 * sin(q.x * 3.0) * sin(q.y * 3.0);
}
void vertex() { th = COLOR.r * 8.0; TANGENT = normalize(cross(NORMAL, vec3(0.0, 1.0, 0.0)) + vec3(1e-4)); BINORMAL = normalize(cross(NORMAL, TANGENT)); }
void fragment() {
	if (th < alpha_cut) discard;
	if (fade > 0.0 && fract(dot(floor(FRAGCOORD.xy), vec2(0.5, 0.25))) < fade) discard;
	float e = 0.00012;
	float lod = clamp(1.4 - length(fwidth(UV)) * 1400.0, 0.0, 1.0);
	float h = height(UV); float hx = height(UV + vec2(e, 0.0)); float hy = height(UV + vec2(0.0, e));
	float st = weave == 3 ? 0.55 : weave == 1 ? 0.8 : weave == 2 || weave == 5 ? 0.35 : 0.5;
	vec3 dx = dFdx(VERTEX); vec3 dy = dFdy(VERTEX); vec2 ux = dFdx(UV); vec2 uy = dFdy(UV);
	vec3 T = normalize(dx * uy.y - dy * ux.y + vec3(1e-9)); vec3 B2 = normalize(-dx * uy.x + dy * ux.x + vec3(1e-9));
	vec3 n = NORMAL; n = normalize(n - (T * (hx - h) + B2 * (hy - h)) * st * lod * 1.1); NORMAL = n;
	// randen van overlappende slagen: dikteverschil geeft een zichtbare lijn
	float edge = clamp(fwidth(th) / (length(fwidth(UV)) * 1000.0 + 1e-4) * 1.6, 0.0, 1.0);
	vec3 c = base_color.rgb * mix(1.0, 0.72 + 0.34 * h, lod * (weave == 3 ? 1.0 : 0.6)); c *= 1.0 - edge * 0.34;
	c *= 0.94 + 0.10 * fbm(UV * 60.0);
	float wet = COLOR.b;
	if (weave == 2 || weave == 5) c = mix(c, c * vec3(0.80, 0.81, 0.80), wet);
	c *= 1.0 - COLOR.a * 0.25;
	ALBEDO = c; ROUGHNESS = mix(weave == 3 ? 0.55 : 0.93, weave == 2 || weave == 5 ? 0.28 : 0.4, wet * (weave >= 2 && weave != 4 ? 1.0 : 0.0)); SPECULAR = 0.35;
	AO = 1.0 - edge * 0.3; BACKLIGHT = weave <= 1 ? vec3(0.12) : vec3(0.0);
}
