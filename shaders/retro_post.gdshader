shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec2 pixel_resolution = vec2(800.0, 450.0);
uniform float contrast_strength : hint_range(0.5, 1.2) = 0.82;
uniform float saturation_strength : hint_range(0.0, 1.2) = 0.88;
uniform float quantize_strength : hint_range(0.0, 1.0) = 0.28;
uniform float color_steps = 24.0;
uniform float dither_amount = 0.035;
uniform float vignette_strength = 0.065;
uniform float scanline_strength = 0.006;
uniform float grain_strength = 0.007;

float pixel_hash(vec2 pixel) {
	return fract(sin(dot(pixel, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 pixel = floor(SCREEN_UV * pixel_resolution);
	vec2 snapped_uv = (pixel + vec2(0.5)) / pixel_resolution;
	vec3 source_color = texture(screen_texture, SCREEN_UV).rgb;
	vec3 pixel_color = texture(screen_texture, snapped_uv).rgb;
	vec3 color = mix(source_color, pixel_color, 0.34);

	float luminance = dot(color, vec3(0.2126, 0.7152, 0.0722));
	color = mix(vec3(luminance), color, saturation_strength);
	color = (color - vec3(0.5)) * contrast_strength + vec3(0.5);
	color += vec3(0.018, 0.022, 0.021);
	color *= vec3(0.985, 1.0, 0.995);

	float steps = max(color_steps - 1.0, 1.0);
	float dither = (pixel_hash(pixel) - 0.5) * dither_amount;
	vec3 quantized = floor(color * steps + 0.5 + dither) / steps;
	color = mix(color, quantized, quantize_strength);

	float grain = (pixel_hash(pixel + vec2(41.0, 17.0)) - 0.5) * grain_strength;
	color += vec3(grain);

	float radial_distance = length((SCREEN_UV - vec2(0.5)) * vec2(1.0, 0.82));
	float vignette = smoothstep(0.34, 0.82, radial_distance) * vignette_strength;
	color *= 1.0 - vignette;

	float scanline = 1.0 - scanline_strength * (0.5 + 0.5 * sin(pixel.y * 3.14159));
	color *= scanline;

	COLOR = vec4(clamp(color, vec3(0.0), vec3(1.0)), 1.0);
}
