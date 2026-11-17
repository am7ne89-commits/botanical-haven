shader_type spatial;
// Grass blades for MultiMesh tufts: a tapered blade cut out of each quad,
// dark at the root and sunlit at the tip, bending in the wind.
render_mode cull_disabled;

uniform vec3 root_color : source_color = vec3(0.2, 0.32, 0.16);
uniform vec3 tip_color : source_color = vec3(0.6, 0.74, 0.36);
uniform float wind_strength = 0.08;
uniform float wind_speed = 1.6;

varying vec3 world_pos;
varying float tint;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	tint = hash(origin.xz);
	// UV.y is 0 at the top of the quad: only the top bends.
	float bend = pow(1.0 - UV.y, 1.6);
	float gust = sin(TIME * wind_speed + origin.x * 0.6 + origin.z * 0.4) * 0.7
		+ sin(TIME * wind_speed * 2.7 + origin.z * 2.1) * 0.3;
	VERTEX.x += gust * wind_strength * bend;
	VERTEX.z += gust * wind_strength * 0.5 * bend;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float height = 1.0 - UV.y;
	// Tapered blade: wide at the root, pointed at the tip.
	float half_width = mix(0.5, 0.04, height);
	if (abs(UV.x - 0.5) > half_width) {
		discard;
	}
	vec3 tip = mix(tip_color, tip_color * vec3(1.1, 1.0, 0.7), tint);
	ALBEDO = mix(root_color, tip, smoothstep(0.0, 1.0, height)) * (0.9 + tint * 0.2);
	ROUGHNESS = 0.7;
	SPECULAR = 0.3;
	BACKLIGHT = tip * 0.5 * height;
	// Light the blades like the ground beneath them, not edge-on.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
