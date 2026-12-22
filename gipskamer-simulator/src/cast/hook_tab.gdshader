shader_type spatial;
render_mode cull_disabled;
// Klittenlip: langwerpig met ronde einden, licht glanzend geweven bovenkant.
uniform vec3 col : source_color = vec3(0.10, 0.27, 0.52);
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.55); }
float box(vec2 q, vec2 h, float r) { vec2 d = abs(q) - h + r; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r; }
float shape(vec2 m) { return box(m, vec2(19.5, 51.0), 13.0); }   // langwerpig met ronde einden, in millimeters
void fragment() {
	vec2 m = vec2((UV.x - 0.5) * 58.0, (UV.y - 0.5) * 104.0); float d = shape(m); if (d > 0.0) discard;
	vec2 g = floor(m / 0.62); float h = hash(g); float fade = clamp(0.62 / max(0.001, length(fwidth(m))), 0.0, 1.0); float rim = smoothstep(-1.4, -0.1, d); float along = 0.5 + 0.5 * sin(m.y * 7.0);
	ALBEDO = mix(col * mix(1.0, 0.86 + 0.28 * h, fade), col * 1.35, rim * 0.6) * mix(1.0, 0.90 + 0.14 * along, fade); ROUGHNESS = mix(0.72, 0.5, rim); SPECULAR = 0.4;
}
