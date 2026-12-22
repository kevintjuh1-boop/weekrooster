shader_type sky;
// Uitzicht door de ramen (foto rondom). Voor weerspiegelingen binnen telt niet de tuin maar een neutrale, lichte kamer.
uniform sampler2D view_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float energy = 2.7;

void sky() {
	if (AT_CUBEMAP_PASS) {
		float y = EYEDIR.y; vec3 c = mix(vec3(0.20, 0.215, 0.22), vec3(0.52, 0.53, 0.53), smoothstep(-0.7, 0.35, y));
		vec2 p = EYEDIR.xz / max(y, 0.05); vec2 q = abs(fract(p * 0.55) - 0.5);          // lichtbakken in het plafond
		c += vec3(2.2, 2.15, 2.05) * step(0.2, y) * smoothstep(0.30, 0.22, max(q.x * 0.7, q.y * 1.6)); COLOR = c * 0.75;
	} else {
		// foto twee keer rondom en even sterk verkleind in de hoogte: het plein lijkt verder weg en je ziet meer lucht
		vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / TAU * 2.0 + 0.745, clamp(0.5 - asin(clamp(EYEDIR.y, -1.0, 1.0)) / PI * 2.0, 0.02, 0.98));
		COLOR = textureLod(view_tex, uv, 0.0).rgb * energy;
	}
}
