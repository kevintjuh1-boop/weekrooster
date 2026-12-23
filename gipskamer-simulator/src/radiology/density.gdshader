shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Telt materiaaldikte langs de straal op: achtervlak +z, voorvlak -z. R = weke delen, G = bot, B = gips (in cm).
uniform vec3 weight = vec3(0.0);
uniform float shrink = 0.0;
uniform float grain = 0.0;
uniform float z_center = 0.9;
uniform mat4 moved = mat4(1.0);
uniform float blend_from = -1.0;      // >=0: huid; deel distaal van de breuk beweegt mee
uniform mat4 upper = mat4(1.0);         // stand van bovenarm of bovenbeen bij een gebogen elleboog of knie
uniform float upper_on = 0.0;
uniform vec4 keep = vec4(0.0);        // alleen huid binnen deze bol (midden, straal): romp en ander been horen niet op de foto
uniform float limb_span = 0.4;
uniform float weave = 0.0;
uniform float t_min = 0.03;
uniform vec4 plate = vec4(0.0);       // groeischijf bij een kind: vlak (richting, afstand); kraakbeen laat straling door
uniform float plate_on = 0.0;
uniform vec4 dent = vec4(0.0);        // deukbreuk: vlak waar de botwand uitpuilt
uniform float dent_mm = 0.0;
uniform vec4 squash = vec4(0.0);      // alles voorbij dit vlak wordt platgedrukt: telt niet mee, en het oppervlak blijft gesloten
varying vec3 lp; varying vec4 lc;
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y), mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() {
	lp = VERTEX; lc = COLOR; VERTEX -= NORMAL * shrink;
	if (dent_mm > 0.0) { float a = (dot(lp, dent.xyz) - dent.w) / 0.0032; VERTEX += NORMAL * dent_mm * 0.001 * exp(-a * a); }
	if (upper_on > 0.5 && COLOR.r * limb_span < 0.004) VERTEX = (upper * vec4(VERTEX, 1.0)).xyz;
	if (blend_from >= 0.0) { float t = COLOR.r * limb_span; VERTEX = mix(VERTEX, (moved * vec4(VERTEX, 1.0)).xyz, smoothstep(blend_from - 0.02, blend_from + 0.012, t)); }
	if (dot(squash.xyz, squash.xyz) > 0.5) VERTEX -= squash.xyz * max(dot(VERTEX, squash.xyz) - squash.w, 0.0);
}
void fragment() {
	if (keep.w > 0.0 && distance(lp, keep.xyz) > keep.w) discard;
	if (blend_from >= 0.0 && lc.r * limb_span < t_min && t_min > 0.0) discard;
	float z = (-VERTEX.z - z_center) * 100.0 * (FRONT_FACING ? -1.0 : 1.0);
	float g = 1.0;
	if (grain > 0.0) g += grain * ((vn(lp * 1500.0) * 0.8 + vn(lp * vec3(2600.0, 1500.0, 2600.0)) + vn(lp * 500.0) * 0.5) / 2.3 - 0.5) * 2.0;
	if (weave > 0.0) g += weave * sin(UV.x * 2900.0) * sin(UV.y * 3300.0) * 0.4;
	if (plate_on > 0.0) { float a = (dot(lp, plate.xyz) - plate.w + (vn(lp * 260.0) - 0.5) * 0.0024) / 0.00085; g *= 1.0 - plate_on * exp(-a * a); }
	ALBEDO = weight * z * g; ALPHA = 1.0;
}
