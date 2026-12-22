shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Verbandlaag. De bovenste slag wordt per beeldpunt teruggezocht in lap_tex, zodat het weefsel met de band meeloopt en elke bandrand scherp is.
// COLOR: r = laagdikte (mm/8), g = spanning, b = nat/niet uitgehard, a = vingerdeuk. UV = (omtrek 0..1, meters langs het ledemaat).
uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D weave_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lap_tex : filter_nearest, repeat_disable;   // R hartlijn (m), G volgorde (omwentelingen), B zaagsnede
uniform float tile = 0.036;
uniform float circ = 0.2;          // gemiddelde omtrek (m)
uniform float half_w = 0.0375;
uniform float lap_dir = 1.0;
uniform vec2 t_range = vec2(0.0, 0.3);
uniform float alpha_cut = 0.03;
uniform float fade = 0.0;
uniform float lapped = 0.0;
uniform float edge_mm = 0.7;       // hoogte van een bandrand
uniform float contrast = 0.5;      // diepte tussen de garens
uniform float rough = 0.6;
uniform float rough_wet = 0.3;
uniform float relief = 1.0;
uniform float gap = 0.0;           // spreidopening (m)
uniform float mottling = 0.04;
uniform float fold = 0.0;          // 1 = teruggeslagen kous, rolt onder het gips
uniform float wetness = 1.0;       // 1 = net aangebracht, 0 = uitgehard
varying float th;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void vertex() { th = COLOR.r * 8.0; }
void fragment() {
	if (th < alpha_cut) discard;
	if (fade > 0.0 && fract(dot(floor(FRAGCOORD.xy), vec2(0.5, 0.25))) < fade) discard;
	ivec2 sz = textureSize(lap_tex, 0); float cf = UV.x * float(sz.x); float rf = (UV.y - t_range.x) / (t_range.y - t_range.x) * float(sz.y - 1);
	int c0 = int(floor(cf)); int r0 = int(floor(rf)); float best = -1.0; float v = UV.y; float u = UV.x; float shade = 9.0;
	float cut_edge = 9.0;
	{ float fr = fract(rf); float fc = fract(cf); int ra = clamp(r0, 0, sz.y - 1); int rb = min(ra + 1, sz.y - 1); int ca = (c0 + sz.x) % sz.x; int cb = (c0 + 1) % sz.x;
	if (mix(mix(texelFetch(lap_tex, ivec2(ca, ra), 0).a, texelFetch(lap_tex, ivec2(cb, ra), 0).a, fc), mix(texelFetch(lap_tex, ivec2(ca, rb), 0).a, texelFetch(lap_tex, ivec2(cb, rb), 0).a, fc), fr) < 0.0) discard; }
	for (int k = 0; k < 2; k++) {
		vec4 cc = texelFetch(lap_tex, ivec2((c0 + k + sz.x) % sz.x, clamp(int(round(rf)), 0, sz.y - 1)), 0);
		if (cc.b > 0.5) { float w = circ / float(sz.x); float d = abs(cf - float(c0 + k)) * (w + gap * 0.5) - gap * 0.5 - 0.0006; cut_edge = min(cut_edge, d); }
	}
	if (cut_edge < 0.0) discard;
	if (lapped > 0.5) {
		for (int a = -1; a < 3; a++) for (int k = 0; k < 2; k++) {
			vec4 q = texelFetch(lap_tex, ivec2((c0 + k + sz.x) % sz.x, clamp(r0 + a, 0, sz.y - 1)), 0);
			if (q.r < -0.9) continue;
			float o = q.g + lap_dir * (cf - float(c0 + k)) / float(sz.x); float d = half_w - abs(UV.y - q.r);
			if (d > 0.0) { if (o > best) { best = o; v = UV.y - q.r; } }
		}
		if (best < 0.0) discard;
		for (int a = -2; a < 4; a++) {   // slag die hier net overheen ligt: schaduwlijn langs zijn rand
			vec4 q = texelFetch(lap_tex, ivec2((c0 + sz.x) % sz.x, clamp(r0 + a, 0, sz.y - 1)), 0);
			if (q.r > -0.9 && q.g > best + 0.25) shade = min(shade, abs(UV.y - q.r) - half_w);
		}
		u = best * lap_dir;
	}
	float sx = UV2.x; vec2 st = vec2(u * circ, v * sx) / tile; vec2 gx = dFdx(UV) * vec2(circ, sx) / tile; vec2 gy = dFdy(UV) * vec2(circ, sx) / tile;
	if (abs(gx.x) > 8.0) gx.x = 0.0; if (abs(gy.x) > 8.0) gy.x = 0.0;
	vec4 w = textureGrad(weave_tex, st, gx, gy);
	vec2 n2 = (w.xy * 2.0 - 1.0) * relief;
	float near = clamp(1.25 - max(length(gx), length(gy)) * 9.0, 0.0, 1.0);
	float edge = lapped > 0.5 ? half_w - abs(v) : 1.0;
	n2.y += sign(v) * exp(-pow(edge / 0.0007, 2.0)) * edge_mm * 0.9;
	n2.y *= 1.0; n2.x *= lap_dir;
	vec3 dx = dFdx(VERTEX); vec3 dy = dFdy(VERTEX); vec2 ux = dFdx(UV); vec2 uy = dFdy(UV);
	vec3 T = dx * uy.y - dy * ux.y; vec3 B2 = -dx * uy.x + dy * ux.x; float det = sign(ux.x * uy.y - ux.y * uy.x);
	vec3 n = NORMAL; T = normalize(T * det - n * dot(T * det, n) + vec3(1e-9)); B2 = normalize(B2 * det - n * dot(B2 * det, n) + vec3(1e-9));
	n = normalize(n * sqrt(max(0.05, 1.0 - dot(n2, n2) * 0.5)) + T * n2.x + B2 * n2.y); NORMAL = n;
	float hgt = mix(0.62, w.b, near); float yarn = mix(0.85, w.a, near);
	float under = exp(-max(shade, 0.0) / 0.0012) * step(shade, 1.0);
	float ao = mix(1.0, 0.45 + 0.75 * hgt, contrast) * mix(1.0, 0.55 + 0.45 * yarn, contrast) * (1.0 - 0.42 * under * min(1.0, edge_mm * 1.4)) * (1.0 - 0.30 * smoothstep(0.0025, 0.0, cut_edge));
	vec3 c = base_color.rgb; float lum = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, c * 0.62 + vec3(0.30) * (0.4 + lum), contrast * 0.30 * smoothstep(0.72, 1.0, w.b) * near);   // garentoppen vangen licht
	c *= 1.0 - mottling + 2.0 * mottling * (0.65 * vn(vec2(u * circ, v) * 55.0) + 0.35 * vn(vec2(u * circ, UV.y) * 190.0));
	float wet = COLOR.b * wetness; c = mix(c, c * 0.80, wet * step(alpha_cut, 0.41) * step(0.2, alpha_cut)); c *= 1.0 - COLOR.a * 0.25;
	if (fold > 0.5) { ao *= 1.0 - 0.55 * smoothstep(0.05, 0.95, COLOR.g); ao *= mix(0.62, 1.0, smoothstep(0.4, 1.9, th)); float pl = vn(vec2(UV.x * circ * 230.0, UV.y * 26.0)); ao *= 0.93 + 0.12 * pl; }   // schaduw in de naad, fijne plooitjes in de rol
	ALBEDO = c * ao; AO = ao; AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = clamp(mix(rough, rough_wet, wet) + (1.0 - hgt) * 0.18, 0.05, 1.0); SPECULAR = 0.42;
	BACKLIGHT = alpha_cut < 0.1 ? vec3(0.10) : vec3(0.0);
}
