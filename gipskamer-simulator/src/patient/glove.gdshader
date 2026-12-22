shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Hand en onderarm van de speler. COLOR.r * 0,4 m = afstand vanaf de pols; daarvoor zit de handschoen, erna de blote onderarm.
uniform sampler2D skin_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 glove : source_color = vec3(0.36, 0.33, 0.52);
uniform float cuff = 0.062;
varying float t;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void vertex() { t = COLOR.r * 0.4; VERTEX += NORMAL * (0.0011 * smoothstep(cuff + 0.006, cuff - 0.004, t)); }
void fragment() {
	float edge = cuff + (vn(UV * 60.0) - 0.5) * 0.003; float on = 1.0 - smoothstep(edge - 0.0006, edge + 0.0006, t); float bead = exp(-pow((t - edge + 0.0022) / 0.0014, 2.0));
	float w = vn(UV * 210.0) * 0.6 + vn(UV * 90.0) * 0.4;
	vec3 s = texture(skin_tex, UV).rgb; s *= 1.0 - 0.35 * smoothstep(0.007, 0.0, t - edge) * (1.0 - on);
	ALBEDO = mix(s, glove * (0.90 + 0.16 * w + 0.25 * bead), on); ROUGHNESS = mix(0.55, 0.40 + 0.12 * w, on); SPECULAR = mix(0.35, 0.55, on); SSS_STRENGTH = mix(0.25, 0.05, on); RIM = 0.22 * on; RIM_TINT = 0.6;
}
