shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// Wind-reactive vegetation.
//
// Replaces the asset materials on grass, bushes, shrubs and trees so their
// vertices bend in the weather's wind. The displacement is a pure vertex
// operation: no CPU animation, no skeleton, no per-frame script cost.
//
// Anchoring: `VERTEX.y` is measured from the model base, so the ground contact
// stays planted and the crown moves most. `sway_height` is set from the mesh
// AABB by the district builder, and `sway_amount` is a fraction of that height,
// so a 0.7 m grass clump and a 16 m pine share the same shader.
//
// WeatherSystem drives the globals: overcast is a light breeze, rain is steady
// and storm is the strongest. The slow gust term keeps motion from looking like
// a metronome without any scripting.

global uniform float wind_strength;
global uniform vec2 wind_direction;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform bool use_vertex_color = false;
uniform float sway_height = 1.0;
uniform float sway_amount = 0.05;
uniform float phase_offset = 0.0;

varying vec3 sway_color;

// One gust cycle every ~14 s, slightly different for each plant.
float gust(vec3 world_pos) {
	return 0.62 + 0.38 * sin(TIME * 0.45 + world_pos.x * 0.035 + world_pos.z * 0.026);
}

void vertex() {
	sway_color = COLOR.rgb;
	float height = clamp(VERTEX.y / max(sway_height, 0.001), 0.0, 1.15);
	float bend = height * height;
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wind = vec3(wind_direction.x, 0.0, wind_direction.y);
	float phase = TIME * 1.7 + world_pos.x * 0.4 + world_pos.z * 0.31 + phase_offset;
	float wave = sin(phase) * 0.75 + sin(phase * 1.9 + 1.7) * 0.25;
	// A small sideways flutter keeps grass from moving as one rigid sheet.
	vec3 flutter = vec3(-wind.z, 0.0, wind.x) * sin(phase * 2.6 + 0.9);
	float reach = bend * sway_amount * wind_strength * gust(world_pos);
	VERTEX += (wind * wave + flutter * 0.35) * reach;
}

void fragment() {
	ALBEDO = albedo.rgb * mix(vec3(1.0), sway_color, use_vertex_color ? 1.0 : 0.0);
	ROUGHNESS = roughness;
	METALLIC = metallic;
}
