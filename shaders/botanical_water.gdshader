shader_type spatial;
// Botanical water (Phase 2): the indoor pond and the water basins.
//   - two scrolling NoiseTexture2D normal maps for animated ripples;
//   - a shallow-to-deep emerald-teal gradient read from the depth of what
//     lies under the surface (the pond bed, the stones);
//   - an animated foam line where the water meets the stones and the rim;
//   - crisp specular highlights, no planar or screen-space reflections.
// Transparent, unshaded by nothing heavier than one depth read.
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.38, 0.74, 0.66, 0.55);
uniform vec4 deep_color : source_color = vec4(0.06, 0.32, 0.34, 0.9);
// How many metres under the surface the water turns fully deep.
uniform float depth_range = 0.35;
uniform sampler2D ripples_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ripples_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float ripple_scale = 1.6;
uniform float ripple_speed = 0.06;
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.55;
uniform vec4 foam_color : source_color = vec4(0.92, 0.98, 0.95, 1.0);
// Width of the foam line (metres of water depth).
uniform float foam_width = 0.05;
// Extra emission in the evening (BotanicalPond drives it).
uniform float glow = 0.0;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_pos.xz * ripple_scale;
	float t = TIME * ripple_speed;
	vec3 n1 = texture(ripples_a, uv + vec2(t, t * 1.7)).rgb;
	vec3 n2 = texture(ripples_b, uv * 1.37 - vec2(t * 1.3, t * 0.6)).rgb;
	NORMAL_MAP = mix(n1, n2, 0.5);
	NORMAL_MAP_DEPTH = ripple_strength;

	// Water depth under this pixel: the scene behind it minus the surface.
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	behind.xyz /= behind.w;
	float water_depth = max(0.0, VERTEX.z - behind.z);
	float deep = clamp(water_depth / depth_range, 0.0, 1.0);
	vec4 c = mix(shallow_color, deep_color, deep);

	// The foam line, broken up by the ripples so it never looks drawn.
	float wobble = (n1.r - 0.5) * 0.04 + 0.01 * sin(TIME * 1.3 + world_pos.x * 9.0 + world_pos.z * 7.0);
	float foam = 1.0 - smoothstep(0.0, foam_width, water_depth + wobble);
	c.rgb = mix(c.rgb, foam_color.rgb, foam * 0.85);
	c.a = max(c.a, foam * 0.9);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = c.rgb;
	ALPHA = clamp(c.a + fresnel * 0.25, 0.0, 0.97);
	ROUGHNESS = mix(0.03, 0.4, foam);
	SPECULAR = 0.9;
	METALLIC = 0.0;
	EMISSION = vec3(0.2, 0.75, 0.68) * glow * (0.25 + 0.2 * sin(TIME * 1.7 + world_pos.x * 5.0));
}
