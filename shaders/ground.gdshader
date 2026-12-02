shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Ground surface for the industrial district.
// Cheap procedural noise (no textures) mixes gravel, dirt and asphalt so the
// large plane does not read as a flat colour. Kept to a few ALU ops for the
// GL Compatibility renderer.

uniform vec3 asphalt_color : source_color = vec3(0.16, 0.16, 0.155);
uniform vec3 dirt_color : source_color = vec3(0.235, 0.215, 0.18);
uniform vec3 moss_color : source_color = vec3(0.145, 0.165, 0.12);
uniform float noise_scale = 0.05;
uniform float detail_scale = 0.9;

// Driven by WeatherSystem (project shader global). 0 = dry, 1 = soaked.
global uniform float wetness;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float broad = value_noise(p * noise_scale);
	float medium = value_noise(p * noise_scale * 4.0);
	float fine = value_noise(p * detail_scale);

	vec3 base = mix(dirt_color, asphalt_color, smoothstep(0.35, 0.65, broad));
	float moss_mask = smoothstep(0.55, 0.8, medium) * (1.0 - smoothstep(0.6, 0.95, fine));
	base = mix(base, moss_color, moss_mask * 0.55);
	base *= 0.92 + fine * 0.16;

	float wet = clamp(wetness, 0.0, 1.0);
	// Sparse low patches pool first and darken. No mirror surface: the GL
	// Compatibility renderer has no reflection probes, so a glossy puddle only
	// picks up the sky and reads as a hole.
	float puddle = smoothstep(0.62, 0.9, medium) * wet;

	ALBEDO = mix(base, base * 0.5, wet * 0.5 + puddle * 0.25);
	ROUGHNESS = mix(0.96, 0.68, wet);
	METALLIC = 0.0;
	SPECULAR = mix(0.25, 0.34, wet);
}
