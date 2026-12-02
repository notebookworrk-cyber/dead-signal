shader_type spatial;
render_mode blend_mix, cull_back, unshaded;

uniform vec4 base_albedo : source_color = vec4(0.35, 0.30, 0.25, 1.0);
uniform vec3 rim_color : source_color = vec3(1.0, 0.85, 0.6);
uniform float rim_power : hint_range(1.0, 8.0) = 3.5;
uniform float rim_intensity : hint_range(0.0, 1.0) = 0.18;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.75;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.05;

void fragment() {
	ALBEDO = base_albedo.rgb;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	
	// Rim light for character silhouettes
	vec3 view_dir = normalize(VIEW);
	vec3 normal = normalize(NORMAL);
	float rim = pow(1.0 - max(dot(normal, view_dir), 0.0), rim_power);
	EMISSION = rim_color * rim * rim_intensity;
}

void light() {
	// Use standard Lambertian diffuse for light interaction
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * LIGHT_COLOR.rgb;
	// Specular highlight
	vec3 half_vec = normalize(LIGHT + VIEW);
	float spec = pow(max(dot(NORMAL, half_vec), 0.0), 32.0);
	SPECULAR += spec * 0.15 * LIGHT_COLOR.rgb;
}