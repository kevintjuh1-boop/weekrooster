shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Kleding: vorm, naden en plooien uit het model, daaroverheen een gescande stof op ware grootte, in een vrij te kiezen kleur.
uniform sampler2D base_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D fold_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D zone_tex : filter_linear, repeat_disable;
uniform sampler2D top_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D low_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 top_col : source_color = vec3(0.5);
uniform vec3 top_col2 : source_color = vec3(0.5);
uniform vec3 low_col : source_color = vec3(0.1, 0.14, 0.25);
uniform vec2 rep = vec2(5.0);        // herhalingen per uv-eenheid: bovenstuk, broek
uniform int pattern = 0;             // 0 effen, 1 strepen, 2 brede band op de borst, 3 ruit, 4 kleurvlak schouders
uniform float grow = 0.005;
uniform float belt = 0.0;            // 1 = een geheel: de riem zit in dezelfde lap
uniform float use_detail = 1.0;
void vertex() { VERTEX += NORMAL * grow; }
void fragment() {
	vec3 z = texture(zone_tex, UV).rgb; float gw = fwidth(z.g) + 0.004; float top = belt > 0.5 ? smoothstep(0.5 - gw, 0.5 + gw, z.g) : step(0.5, z.g);
	vec4 a = texture(top_tex, UV * rep.x), b = texture(low_tex, UV * rep.y); vec4 f = mix(b, a, top);
	float mean_l = dot(textureLod(base_tex, UV, 5.0).rgb, vec3(0.33)) + 0.004; float d = clamp(dot(texture(base_tex, UV).rgb, vec3(0.33)) / mean_l, 0.35, 1.7);
	vec3 col = mix(low_col, top_col, top); float w = fwidth(z.r) * 1.5 + 0.002;
	if (top > 0.5) {
		if (pattern == 1) { float s = abs(fract(z.r * 13.0) - 0.5); col = mix(top_col2, col, smoothstep(0.16 - w * 9.0, 0.16 + w * 9.0, s)); }
		else if (pattern == 2) col = mix(col, top_col2, smoothstep(0.56 - w, 0.56 + w, z.r) * (1.0 - smoothstep(0.70 - w, 0.70 + w, z.r)));
		else if (pattern == 3) { vec2 q = UV * rep.x * 5.0; float g = (step(0.5, fract(q.x)) + step(0.5, fract(q.y))) * 0.5; col = mix(col, top_col2, g); }
		else if (pattern == 4) col = mix(col, top_col2, smoothstep(0.66 - w, 0.66 + w, z.r));
	}
	float strap = belt * smoothstep(0.27 - gw, 0.27 + gw, z.g) * (1.0 - top); col = mix(col, vec3(0.055, 0.030, 0.018), strap); f = mix(f, vec4(0.5, 0.5, 0.5, 0.55), strap);
	ALBEDO = col * (f.b * 2.0) * mix(1.0, d, use_detail);
	ROUGHNESS = clamp(f.a * 1.05, 0.55, 1.0); SPECULAR = 0.25;
	vec2 n = texture(fold_tex, UV).xy * 2.0 - 1.0; vec2 m = f.xy * 2.0 - 1.0;
	vec2 t = n * 1.1 + m * 0.85; NORMAL_MAP = vec3(t * 0.5 + 0.5, 1.0); NORMAL_MAP_DEPTH = 1.0;
	RIM = 0.25; RIM_TINT = 0.7;
	BACKLIGHT = ALBEDO * 0.06;
}
