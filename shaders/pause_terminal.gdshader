shader_type canvas_item;

uniform vec4 base_color : source_color = vec4(0.008, 0.018, 0.020, 1.0);
uniform vec4 accent_color : source_color = vec4(0.12, 0.78, 0.68, 1.0);
uniform vec4 warning_color : source_color = vec4(0.78, 0.20, 0.08, 1.0);
uniform float scanline_strength : hint_range(0.0, 0.2) = 0.045;
uniform float grain_strength : hint_range(0.0, 0.1) = 0.018;
uniform float glow_strength : hint_range(0.0, 1.0) = 0.32;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	float grain = hash21(floor(uv * vec2(260.0, 360.0)) + floor(t * 18.0));
	float row_noise = hash21(vec2(floor(uv.y * 150.0), floor(t * 9.0)));
	float scan = 0.5 + 0.5 * sin(uv.y * 620.0 + t * 2.7);
	float scanline = 1.0 - scanline_strength * scan;

	float sweep_y = fract(t * 0.055 + 0.17);
	float sweep = exp(-abs(uv.y - sweep_y) * 115.0);
	float grid_x = 1.0 - smoothstep(0.0, 0.018, abs(fract(uv.x * 14.0) - 0.5));
	float grid_y = 1.0 - smoothstep(0.0, 0.018, abs(fract(uv.y * 22.0) - 0.5));
	float grid = max(grid_x, grid_y) * 0.12;

	float glitch_gate = step(0.985, row_noise);
	float glitch = glitch_gate * step(0.25, fract(uv.y * 41.0 + t * 0.8));
	float edge = smoothstep(0.0, 0.055, min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)));
	float corner_ticks = step(0.94, uv.x) * step(0.88, uv.y) + step(0.06, uv.x) * step(0.88, uv.y);

	vec3 color = base_color.rgb;
	color += accent_color.rgb * (0.035 + sweep * glow_strength * 0.18 + grid);
	color += warning_color.rgb * (glitch * 0.12 + corner_ticks * 0.035);
	color += vec3((grain - 0.5) * grain_strength);
	color += vec3(glitch * 0.045);
	color *= scanline * (0.88 + 0.12 * edge);
	color += accent_color.rgb * (1.0 - edge) * 0.025;
	COLOR = vec4(clamp(color, vec3(0.0), vec3(1.0)), 1.0);
}
