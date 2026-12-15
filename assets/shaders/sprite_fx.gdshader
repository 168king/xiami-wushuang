shader_type canvas_item;

// Sprite FX: hit flash, lock outline, death dissolve. Optimized: skip work when idle.
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 10.0) = 0.0;
uniform vec4 outline_color : source_color = vec4(1.0, 0.35, 0.22, 1.0);
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D noise_tex : repeat_enable;

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	vec4 result = col;
	bool idle = flash <= 0.001 && outline_width <= 0.01 && dissolve <= 0.001;
	if (!idle) {
		if (outline_width > 0.01) {
			vec2 px = TEXTURE_PIXEL_SIZE * outline_width;
			float oa = 0.0;
			oa = max(oa, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
			oa = max(oa, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
			oa = max(oa, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
			oa = max(oa, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
			if (col.a < 0.5 && oa > 0.5) {
				result = outline_color;
			}
		}
		result.rgb = mix(result.rgb, flash_color.rgb, flash * col.a);
		if (dissolve > 0.001) {
			float n = texture(noise_tex, UV * 3.0).r;
			if (n < dissolve) {
				discard;
			}
			if (n < dissolve + 0.12) {
				result.rgb = mix(result.rgb, vec3(1.0, 0.85, 0.4), 0.8);
				result.a = col.a;
			}
		}
	}
	COLOR = result * COLOR;
}
