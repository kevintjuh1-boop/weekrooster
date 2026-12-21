shader_type canvas_item;
// Van dikte naar beeld: verzwakking (Beer-Lambert, vereenvoudigde coefficienten), strooiing, ruis en venster.
uniform sampler2D dens : filter_linear, repeat_disable;
uniform float level = 0.5;
uniform float width = 1.0;
uniform float invert = 0.0;
uniform vec2 pan = vec2(0.0);
uniform float zoom = 1.0;
uniform vec4 collim = vec4(0.05, 0.03, 0.95, 0.97);
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p + seed, vec2(12.9898, 78.233))) * 43758.5453); }
float att(vec2 uv) { vec3 d = max(texture(dens, uv).rgb * vec3(9.0, 4.0, 3.0), 0.0); return d.r * 0.20 + d.g * 0.92 + d.b * 0.34; }
void fragment() {
	vec2 uv = (UV - 0.5) / zoom + 0.5 - pan; vec2 px = vec2(1.0 / 1024.0, 1.0 / 1280.0);
	float a = att(uv) * 0.4; float s = 0.0;
	for (int i = 0; i < 8; i++) { float an = float(i) * 0.7854; vec2 o = vec2(cos(an), sin(an)); a += att(uv + o * px * 1.1) * 0.075; s += att(uv + o * px * 26.0) * 0.125; }
	float I = exp(-a); float sc = exp(-s) * 0.10 + 0.02;                // strooistraling vermindert contrast
	float e = -log(mix(I, 1.0, sc));
	e += (a - s) * 0.10;                                                 // randversterking zoals digitale verwerking
	vec2 q = floor(uv / px); float n = (h(q) + h(q + 7.0) + h(q + 13.0) + h(q + 29.0) - 2.0) * 0.5;
	e += n * 0.035 * exp(a * 0.35);
	float v = (1.0 - exp(-e * 0.82)) * 1.06;
	v = clamp((v - level) / max(width, 0.05) + 0.5, 0.0, 1.0);
	v = v * v * (3.0 - 2.0 * v) * 0.45 + v * 0.55;
	float in_ = step(collim.x, uv.x) * step(uv.x, collim.z) * step(collim.y, uv.y) * step(uv.y, collim.w);
	v = mix(0.012, v * 0.96 + 0.02, in_); v = mix(v, 1.0 - v, invert);
	COLOR = vec4(vec3(v) * vec3(0.98, 1.0, 1.02), 1.0);
}
