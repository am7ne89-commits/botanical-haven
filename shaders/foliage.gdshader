shader_type spatial;
// Outdoor foliage (tree canopies, bushes, hedges, bamboo, grass): leaves
// stir in the wind, each clump gets its own shade of green with lighter
// tips, a fine leafy relief catches the light, and sunlight glows through
// the leaves from behind (translucency).

uniform vec3 base_color : source_color = vec3(0.36, 0.55, 0.3);
uniform vec3 tip_color : source_color = vec3(0.62, 0.74, 0.36);
// 0..1: how much the colour varies from one clump to the next.
uniform float variation = 0.35;
// Metres of sway at the top of the mesh.
uniform float wind_strength = 0.04;
uniform float wind_speed = 1.2;
// Height (in the mesh's own space) below which nothing moves.
uniform float anchor_height = -0.4;
uniform float leaf_scale = 9.0;

varying vec3 world_pos;
varying float clump;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n = i.x + i.y * 57.0 + i.z * 113.0;
	float a = fract(sin(n) * 43758.5453);
	float b = fract(sin(n + 1.0) * 43758.5453);
	float c = fract(sin(n + 57.0) * 43758.5453);
	float d = fract(sin(n + 58.0) * 43758.5453);
	float e = fract(sin(n + 113.0) * 43758.5453);
	float g = fract(sin(n + 114.0) * 43758.5453);
	float h = fract(sin(n + 170.0) * 43758.5453);
	float k = fract(sin(n + 171.0) * 43758.5453);
	return mix(mix(mix(a, b, f.x), mix(c, d, f.x), f.y), mix(mix(e, g, f.x), mix(h, k, f.x), f.y), f.z);
}

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	clump = hash(origin.xz + origin.y);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Sway grows with height, gusts roll across the garden.
	float lift = clamp(VERTEX.y - anchor_height, 0.0, 2.0);
	float gust = sin(TIME * wind_speed + origin.x * 0.35 + origin.z * 0.25) * 0.7
		+ sin(TIME * wind_speed * 2.3 + origin.x * 1.7) * 0.3;
	VERTEX.x += gust * wind_strength * lift;
	VERTEX.z += gust * wind_strength * 0.6 * lift;
	// Little leaf flutter.
	VERTEX += NORMAL * sin(TIME * 4.0 + world_pos.x * 13.0 + world_pos.y * 7.0) * 0.006 * lift;
}

void fragment() {
	float leaves = noise(world_pos * leaf_scale);
	float tips = smoothstep(0.35, 1.0, NORMAL.y * 0.5 + 0.5 + (leaves - 0.5) * 0.6);
	vec3 shade = mix(base_color, base_color * vec3(0.8, 1.05, 0.75), clump * variation * 2.0 - variation * 0.5);
	vec3 color = mix(shade, tip_color, tips * 0.55);
	// Darker in the gaps between leaves.
	color *= 0.78 + leaves * 0.32;
	ALBEDO = color;
	ROUGHNESS = 0.62 - leaves * 0.2;
	SPECULAR = 0.35;
	// Leafy relief: bend the normal with the noise.
	float e = 0.03;
	float nx = noise((world_pos + vec3(e, 0.0, 0.0)) * leaf_scale) - leaves;
	float nz = noise((world_pos + vec3(0.0, 0.0, e)) * leaf_scale) - leaves;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nx * 4.0, 0.0, nz * 4.0, 0.0)).xyz);
	BACKLIGHT = color * 0.55;
	SSS_STRENGTH = 0.25;
}
