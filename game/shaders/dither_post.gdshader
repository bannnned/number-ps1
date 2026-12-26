shader_type canvas_item;
// Пост-обработка PS1: упорядоченный дизеринг (байер), сканлайны, виньетка.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float color_levels : hint_range(2.0, 32.0) = 12.0;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.25;
uniform float scanline_frequency = 120.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.25;
uniform bool scanlines_enabled = true;

float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x / 2.0 + a.y * a.y * 0.75);
}

void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;

	// 4x4 ordered dither
	float dither = bayer2(0.5 * FRAGCOORD.xy) * 0.25 + bayer2(FRAGCOORD.xy);
	vec3 quantized = floor(col * color_levels + dither) / color_levels;
	col = mix(col, quantized, 0.85);

	if (scanlines_enabled) {
		float line = step(0.5, fract(SCREEN_UV.y * scanline_frequency));
		col *= mix(1.0 - scanline_strength, 1.0, line);
	}

	float vig = 1.0 - vignette_strength * pow(length(SCREEN_UV - vec2(0.5)) * 1.4, 2.0);
	col *= clamp(vig, 0.0, 1.0);

	COLOR = vec4(col, 1.0);
}
