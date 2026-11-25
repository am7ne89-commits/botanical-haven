shader_type spatial;
// Stylized living foliage (Phase 2, Intel UHD budget):
//   - a gentle wind sway in the vertex shader, weighted towards the upper
//     vertices so the base of the plant stays anchored, phase-shifted per
//     plant by its world position;
//   - fake leaf translucency through BACKLIGHT (a warm lime-emerald glow
//     when a light is behind the leaf), no subsurface scattering;
//   - a subtle tonal variation from the plant's world position, so two
//     copies of the same plant never look identical.
// Used by MaterialTuner (plants, furniture greenery) and RoomLook (the
// Blender room's own leaves).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(0.3, 0.6, 0.3, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
// Light through the leaf (warm lime-emerald).
uniform vec4 backlight_color : source_color = vec4(0.5, 0.72, 0.22, 1.0);
// The wind: speed of the sway and its strength (0 = still).
uniform float wind_speed = 1.6;
uniform float breeze = 1.0;
// How far the colour drifts from plant to plant (0 = none).
uniform float variation : hint_range(0.0, 0.3) = 0.1;
uniform float roughness : hint_range(0.0, 1.0) = 0.45;
// The Phase 3 hero plants carry their own sway weights in the vertex
// colour (R: 0 at the stem, 1 at the leaf tips; G: base-to-tip), so even a
// hanging vine sways from its tips: use_vertex_weights switches to them.
uniform bool use_vertex_weights = false;
uniform float vertex_weight_scale = 1.2;

varying float tone;

void vertex() {
	vec3 root = NODE_POSITION_WORLD;
	float world_phase = root.x * 1.7 + root.z * 1.3;
	// Only above the base, and more the higher the vertex.
	float h = max(VERTEX.y, 0.0);
	float weight = min(h * h * 0.8 + h * 0.2, 3.0);
	if (use_vertex_weights) {
		weight = COLOR.r * vertex_weight_scale * (0.7 + 0.3 * COLOR.g);
	}
	float t = TIME * wind_speed + world_phase;
	VERTEX.x += sin(t + VERTEX.y * 2.0) * 0.014 * weight * breeze;
	VERTEX.z += sin(t * 0.83 + VERTEX.x * 2.5 + 1.3) * 0.010 * weight * breeze;
	// A per-plant tone in [-1, 1], from its position (cheap hash).
	tone = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453) * 2.0 - 1.0;
}

void fragment() {
	vec4 c = albedo;
	if (use_tex) {
		c *= texture(albedo_tex, UV);
	}
	// Warmer and lighter on one side of the range, deeper and bluer on the other.
	vec3 warm = c.rgb * vec3(1.08, 1.06, 0.88);
	vec3 deep = c.rgb * vec3(0.88, 0.96, 1.02);
	ALBEDO = mix(c.rgb, tone > 0.0 ? warm : deep, abs(tone) * variation * 3.0);
	ROUGHNESS = roughness;
	SPECULAR = 0.5;
	BACKLIGHT = backlight_color.rgb;
}
