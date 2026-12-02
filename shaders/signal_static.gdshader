shader_type canvas_item;

// Drone signal degradation overlay.
// Cheap procedural static + scanlines + vignette. `intensity` is driven by the
// drone's distance from the player, so the image degrades as the link weakens.
// No textures, no screen reads: safe for the GL Compatibility baseline.

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.55, 0.86, 0.82);
uniform float grain = 0.9;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float noise = hash(uv * vec2(1920.0, 1080.0) + vec2(TIME * 61.0, TIME * 37.0));
	float band = 0.5 + 0.5 * sin(uv.y * 780.0 + TIME * 9.0);
	float vignette = 1.0 - smoothstep(0.28, 0.78, distance(uv, vec2(0.5)));
	float alpha = intensity * (0.08 + noise * 0.24 * grain + band * 0.04) * (0.35 + vignette);
	COLOR = vec4(tint, clamp(alpha, 0.0, 0.65));
}
