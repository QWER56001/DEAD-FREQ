shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.13, 0.18, 0.17, 1.0);
uniform vec4 vein_color : source_color = vec4(0.32, 0.12, 0.08, 1.0);
uniform float surface_scale = 3.2;
uniform float metalness = 0.12;
uniform float roughness = 0.78;

varying vec3 local_position;

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float value_noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash3(cell + vec3(0.0, 0.0, 0.0));
	float b = hash3(cell + vec3(1.0, 0.0, 0.0));
	float c = hash3(cell + vec3(0.0, 1.0, 0.0));
	float d = hash3(cell + vec3(1.0, 1.0, 0.0));
	float e = hash3(cell + vec3(0.0, 0.0, 1.0));
	float f2 = hash3(cell + vec3(1.0, 0.0, 1.0));
	float g = hash3(cell + vec3(0.0, 1.0, 1.0));
	float h = hash3(cell + vec3(1.0, 1.0, 1.0));
	float x1 = mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
	float x2 = mix(mix(e, f2, f.x), mix(g, h, f.x), f.y);
	return mix(x1, x2, f.z);
}

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec3 p = local_position * surface_scale;
	float broad = value_noise(p * 1.8);
	float pores = value_noise(p * 15.0);
	float fibers = abs(sin((p.x * 0.8 + p.y * 1.3 + p.z * 0.55) * 13.0 + broad * 5.0));
	float vein_mask = 1.0 - smoothstep(0.055, 0.22, fibers);
	float pits = smoothstep(0.72, 0.91, pores);
	float mottling = 0.86 + broad * 0.16 + pores * 0.045;
	vec3 surface = mix(base_color.rgb, vein_color.rgb, vein_mask * 0.40);
	surface *= mottling * (1.0 - pits * 0.09);
	ALBEDO = mix(surface, base_color.rgb, 0.10);
	METALLIC = metalness * 0.7;
	ROUGHNESS = clamp(roughness + pits * 0.06, 0.0, 1.0);
	SPECULAR = 0.24;
}
