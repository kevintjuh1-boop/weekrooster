shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Huid met subsurface scattering, porien en toestandsafhankelijke veranderingen op het ledemaat.
// COLOR = (t, cos, sin, masker) uit Blender; zone_tex = 5 segmenten x 4 kwadranten (R roodheid, G blaar, B maceratie, A druk).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D zone_tex : filter_linear, repeat_disable;
uniform sampler2D heat_tex : filter_linear, repeat_disable;
uniform sampler2D cover_tex : filter_linear, repeat_enable;
uniform float cover_on = 0.0;
uniform vec2 pull = vec2(9.0, 9.0);   // kous die nu wordt aangetrokken: van (bovenrand) tot (onderrand)
uniform vec4 tint : source_color = vec4(1.0);
uniform float limb_span = 0.4;
uniform float t_wrist = 0.185;
uniform float t_end = 0.27;
uniform float t0 = 0.015;
uniform vec4 seg_t = vec4(0.06, 0.115, 0.163, 0.203);
uniform float leg = 0.0;
uniform float hematoma = 0.0;
uniform float pallor = 0.0;
uniform float blanch = 0.0;
uniform vec3 blanch_dir = vec3(0.0);
uniform float heat_on = 0.0;
uniform float ghost = 0.0;
varying vec4 limb;
varying vec3 opos;

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vnoise(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y), mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { limb = COLOR; opos = vec3(UV * 40.0, 0.0); }
void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb * tint.rgb;
	float t = limb.r * limb_span; float th = atan(limb.b * 2.0 - 1.0, limb.g * 2.0 - 1.0);
	float on = smoothstep(0.02, 0.05, t);
	if (cover_on > 0.5 && heat_on < 0.5 && limb.r > 0.001 && limb.a > 0.5 && t > t0 && t < t_end && ((t > pull.x && t < pull.y) || texture(cover_tex, vec2(fract(th / 6.2831853), clamp((t - t0) / (t_end + 0.006 - t0), 0.004, 0.996))).r > 0.5)) discard;
	vec3 np = vec3(t * 90.0, cos(th) * 2.4, sin(th) * 2.4);
	float n = vnoise(np * 1.3) * 0.6 + vnoise(np * 3.1) * 0.4;
	float wrist = exp(-pow((t - t_wrist + 0.012) / mix(0.045, 0.075, leg), 2.0)) * on;
	float bruise = clamp(hematoma * wrist * smoothstep(0.25, 0.75, n + 0.25 * cos(th - mix(2.4, 1.6, leg))) * 1.7, 0.0, 1.0);
	a = mix(a, a * mix(vec3(0.52, 0.36, 0.62), vec3(0.72, 0.70, 0.38), smoothstep(0.55, 0.9, n) * 0.6), bruise);
	float seg = dot(step(seg_t, vec4(t)), vec4(1.0));
	float u = fract(th / 6.2831853 + 0.125);
	vec4 z = texture(zone_tex, vec2(u, (seg + 0.5) / 5.0)) * on * step(t, t_end + 0.01);
	float spot = smoothstep(0.45, 0.8, vnoise(np * 1.9 + 3.0));
	a = mix(a, a * vec3(1.12, 0.56, 0.52), clamp(z.r * (0.35 + 0.65 * spot), 0.0, 1.0));
	float bl = clamp(z.g * smoothstep(0.62, 0.78, vnoise(np * 2.6 + 9.0)), 0.0, 1.0);
	a = mix(a, vec3(0.86, 0.62, 0.50), bl * 0.7);
	a = mix(a, vec3(0.88, 0.85, 0.80), z.b * 0.55 * (0.5 + 0.5 * n));
	float fingers = smoothstep(t_end - 0.01, t_end + 0.03, t) * step(0.001, limb.r);
	a = mix(a, vec3(dot(a, vec3(0.33))) * vec3(0.93, 0.96, 1.06), pallor * fingers * 0.75);
	a = mix(a, vec3(0.95, 0.88, 0.82) * (dot(a, vec3(0.33)) * 1.5), blanch * smoothstep(0.018, 0.004, distance(VERTEX, blanch_dir)));
	float heat = texture(heat_tex, vec2(th / 6.2831853, clamp((t - t0) / (t_end + 0.006 - t0), 0.0, 1.0))).r;
	vec3 hc = clamp(vec3(heat * 3.0 - 0.6, 1.6 - abs(heat * 3.4 - 1.3), 1.4 - heat * 4.0), 0.0, 1.0);
	a = mix(a, hc, heat_on * on * step(t, t_end) * 0.85);
	float pores = vnoise(vec3(UV * 1500.0, 1.0));
	ALBEDO = a; ROUGHNESS = clamp(0.52 + (pores - 0.5) * 0.22 - bl * 0.35 - z.b * 0.12, 0.1, 1.0); SPECULAR = 0.42;
	SSS_STRENGTH = 0.32; EMISSION = hc * heat_on * on * step(t, t_end) * 0.25;
	if (ghost > 0.0) { if (fract(dot(floor(FRAGCOORD.xy), vec2(0.5, 0.25)) + 0.1) < ghost * on * smoothstep(0.0, 0.03, t)) discard; }
}
