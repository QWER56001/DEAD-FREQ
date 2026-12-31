shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec2 pixel_resolution = vec2(640.0, 360.0);
uniform float color_steps = 11.0;
uniform float dither_amount = 0.24;
uniform float vignette_strength = 0.09;
uniform float scanline_strength = 0.012;

float pixel_hash(vec2 pixel) {
	return fract(sin(dot(pixel, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 pixel = floor(SCREEN_UV * pixel_resolution);
	vec2 snapped_uv = (pixel + vec2(0.5)) / pixel_resolution;
	vec3 color = texture(screen_texture, snapped_uv).rgb;

	float dither = (pixel_hash(pixel) - 0.5) * dither_amount;
	float steps = max(color_steps - 1.0, 1.0);
	color = floor(color * steps + 0.5 + dither) / steps;

	float radial_distance = length((SCREEN_UV - vec2(0.5)) * vec2(1.0, 0.82));
	float vignette = smoothstep(0.34, 0.8, radial_distance) * vignette_strength;
	color *= 1.0 - vignette;

	float scanline = 1.0 - scanline_strength * (0.5 + 0.5 * sin(pixel.y * 3.14159));
	color *= scanline;

	COLOR = vec4(clamp(color, vec3(0.0), vec3(1.0)), 1.0);
}
