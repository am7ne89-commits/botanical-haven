shader_type spatial;
// Neighbouring buildings: a facade colour with rows of windows. At night
// some of the windows light up in warm colours.

uniform vec3 facade_color : source_color = vec3(0.82, 0.74, 0.66);
uniform vec3 window_color : source_color = vec3(0.32, 0.38, 0.45);
uniform float floor_height = 1.3;
uniform float window_spacing = 1.5;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Along the face: x on faces looking down z, z on faces looking down x.
	float along = abs(world_normal.x) > 0.5 ? world_pos.z : world_pos.x;
	vec2 cell = vec2(along / window_spacing, world_pos.y / floor_height);
	vec2 f = fract(cell);
	float is_window = step(0.28, f.x) * step(f.x, 0.72) * step(0.3, f.y) * step(f.y, 0.78);
	// No windows on roofs or at street level.
	is_window *= step(abs(world_normal.y), 0.5) * step(1.0, world_pos.y);
	float id = hash(floor(cell) + seed);
	vec3 color = mix(facade_color * (0.95 + id * 0.05), window_color, is_window);
	float lit = is_window * step(0.55, id) * night;
	ALBEDO = color * (1.0 - lit * 0.7);
	EMISSION = vec3(1.0, 0.78, 0.45) * lit * (1.6 + id);
	ROUGHNESS = mix(0.9, 0.2, is_window);
}
