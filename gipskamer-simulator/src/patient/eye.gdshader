shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Oog. Het model heeft een los, doorzichtig hoornvlies dat naar een lege hoek van de textuur wijst; dat wordt niet getekend.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
void fragment() {
	if (distance(UV, vec2(0.936, 0.934)) < 0.066) discard;
	vec3 a = texture(albedo_tex, UV).rgb;
	float r = min(distance(UV, vec2(0.7075, 0.298)), distance(UV, vec2(0.2905, 0.7075))); float iris = smoothstep(0.121, 0.113, r); float l = dot(a, vec3(0.3, 0.59, 0.11));
	a = mix(a * vec3(0.98, 0.95, 0.93), mix(vec3(l), a, 0.62) * 1.25 + vec3(0.012, 0.008, 0.004) * iris, iris);   // iris natuurlijker van kleur, oogwit iets warmer
	a *= mix(1.0, 0.45, smoothstep(0.15, 0.30, r));   // schaduw naar de oogleden toe
	ALBEDO = a; ROUGHNESS = mix(0.16, 0.05, iris); SPECULAR = 0.6; CLEARCOAT = 0.9; CLEARCOAT_ROUGHNESS = 0.02;
}
