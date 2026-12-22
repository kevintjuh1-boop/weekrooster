shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
// Haar uit losse plukjes. COLOR = (toon per plukje, 0 wortel .. 1 punt, -, -). UV.y = 0 bij de punt.
uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color = vec4(0.2, 0.12, 0.06, 1.0);
varying vec3 opos;
void vertex() { opos = VERTEX; TANGENT = normalize(cross(NORMAL, vec3(0.013, 1.0, 0.021))); BINORMAL = normalize(cross(NORMAL, TANGENT)); }
void fragment() {
	vec4 s = texture(strands, UV); float d = textureQueryLod(strands, UV).x;
	float a = s.a * (1.0 + max(0.0, d) * 0.28);   // op afstand dun haar niet laten verdwijnen
	if (COLOR.b > 0.5) { float h = fract(sin(dot(floor(opos * vec3(2600.0, 1100.0, 2600.0)), vec3(12.9898, 78.233, 37.719))) * 43758.5453); a = smoothstep(0.0, 0.25, UV.x * 1.25 - h * 0.75); s = vec4(0.30); }
	float tone = mix(0.62, 1.30, COLOR.r) * mix(0.62, 1.22, s.r);
	vec3 c = tint.rgb * tone * mix(0.42, 1.0, smoothstep(0.0, 0.45, COLOR.g));   // donkerder bij de wortel
	c = mix(c, c * vec3(1.14, 1.02, 0.90) + 0.004, COLOR.g * 0.6);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 n = normalize(NORMAL); if (n.z < 0.0) n = normalize(n - vec3(0.0, 0.0, n.z * 1.2)); NORMAL = n;
	ALBEDO = c; ROUGHNESS = 0.46; SPECULAR = 0.32; ANISOTROPY = 0.45; BACKLIGHT = c * 0.35;
	ALPHA = clamp(a, 0.0, 1.0); ALPHA_SCISSOR_THRESHOLD = 0.34; ALPHA_ANTIALIASING_EDGE = 0.25; ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(strands, 0));
}
