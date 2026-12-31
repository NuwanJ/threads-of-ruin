shader_type canvas_item;

uniform float outline_strength : hint_range(0.0, 1.0) = 0.0;
uniform float outline_width : hint_range(1.0, 6.0) = 2.5;
uniform vec4 outline_color : source_color = vec4(3.4, 3.0, 1.9, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(2.4, 0.85, 0.65, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec4 base_col = tex * COLOR;

	if (outline_strength > 0.01 && tex.a < 0.25) {
		vec2 px = TEXTURE_PIXEL_SIZE * outline_width;
		float a = 0.0;
		a = max(a, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
		a = max(a, texture(TEXTURE, UV + vec2(-px.x, 0.0)).a);
		a = max(a, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
		a = max(a, texture(TEXTURE, UV + vec2(0.0, -px.y)).a);
		a = max(a, texture(TEXTURE, UV + vec2(px.x, px.y) * 0.72).a);
		a = max(a, texture(TEXTURE, UV + vec2(-px.x, px.y) * 0.72).a);
		a = max(a, texture(TEXTURE, UV + vec2(px.x, -px.y) * 0.72).a);
		a = max(a, texture(TEXTURE, UV + vec2(-px.x, -px.y) * 0.72).a);
		if (a > 0.35) {
			float pulse = 0.88 + 0.12 * sin(TIME * 7.0);
			COLOR = vec4(outline_color.rgb * pulse, outline_strength * a);
		} else {
			COLOR = base_col;
		}
	} else {
		vec3 final_rgb = mix(base_col.rgb, flash_color.rgb, flash_amount);
		COLOR = vec4(final_rgb, base_col.a);
	}
}
