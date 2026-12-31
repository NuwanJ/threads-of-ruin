shader_type canvas_item;

uniform float taint_intensity : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	if (taint_intensity <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec2 uv = UV;
		vec2 centered = (uv - 0.5) * 2.0;
		float edge_dist = length(centered * vec2(1.0, 0.85));
		float angle = atan(centered.y, centered.x);

		float n1 = vnoise(vec2(angle * 3.5 + TIME * 0.22, edge_dist * 3.0 - TIME * 0.35));
		float n2 = vnoise(vec2(angle * 7.0 - TIME * 0.18, edge_dist * 6.0 - TIME * 0.5));
		float tendril = (n1 * 0.65 + n2 * 0.35);

		float reach = mix(1.02, 0.36, taint_intensity);
		float mask = smoothstep(reach, reach + 0.42, edge_dist + tendril * (0.30 + 0.32 * taint_intensity));
		float pulse = 0.90 + 0.10 * sin(TIME * 2.6 + n1 * 4.0);

		vec3 oily_dark = vec3(0.01, 0.008, 0.02);
		vec3 oily_sheen = vec3(0.14, 0.04, 0.22);
		float sheen_band = smoothstep(0.42, 0.72, tendril) * (1.0 - mask * 0.55);
		vec3 col = mix(oily_dark, oily_sheen, sheen_band * 0.6);

		float alpha = clamp(mask * pulse * (0.62 + 0.36 * taint_intensity), 0.0, 0.96);
		COLOR = vec4(col, alpha);
	}
}
