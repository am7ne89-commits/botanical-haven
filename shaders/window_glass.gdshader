shader_type spatial;
// Window pane. With "rain" above 0, drops bead on the glass and slide down
// leaving faint trails. Each drop bends the view behind it a little, like a
// tiny lens, so the rain reads as translucent water rather than paint.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 glass_color : source_color = vec4(0.85, 0.94, 1.0, 0.16);
uniform float rain : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// One layer of sliding drops. UV.y grows downwards on the quad.
// Returns the drop mask in x and a lens offset in yz.
vec3 drop_layer(vec2 uv, vec2 cells, float speed) {
	vec2 p = uv * cells;
	vec2 id = floor(p);
	vec2 q = fract(p);
	float n = hash(id);
	float x = 0.25 + n * 0.5;
	float y = fract(TIME * speed * (0.4 + n) + n * 7.0);
	vec2 d = (q - vec2(x, y)) * vec2(1.0, cells.x / cells.y * 1.6);
	float drop = smoothstep(0.16, 0.08, length(d));
	float trail = smoothstep(0.035, 0.0, abs(q.x - x)) * step(q.y, y) * smoothstep(0.0, 0.8, q.y) * 0.5;
	trail *= 1.0 - (y - q.y);
	return vec3(max(drop, trail), d * drop * 0.6);
}

// Small static beads between the moving drops.
float beads(vec2 uv) {
	vec2 p = uv * vec2(28.0, 22.0);
	vec2 id = floor(p);
	vec2 q = fract(p) - 0.5;
	float n = hash(id + 3.1);
	return step(0.6, n) * smoothstep(0.18, 0.08, length(q + (vec2(hash(id), n) - 0.5) * 0.5));
}

void fragment() {
	vec3 a = drop_layer(UV, vec2(9.0, 3.0), 0.25);
	vec3 b = drop_layer(UV + 0.37, vec2(14.0, 4.0), 0.18);
	float wet = clamp(a.x + b.x * 0.7 + beads(UV) * 0.6, 0.0, 1.0) * rain;
	vec2 lens = (a.yz + b.yz * 0.7) * 0.04 * rain;
	// What's behind the glass, seen through the drop.
	vec3 behind = textureLod(screen_texture, SCREEN_UV - lens, 0.0).rgb;
	vec3 water = mix(behind * 1.08, vec3(0.95, 0.98, 1.0), 0.25);
	ALBEDO = mix(glass_color.rgb, water, wet);
	// A soft sheen at grazing angles, like real glass.
	float sheen = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALPHA = glass_color.a + wet * 0.7 + rain * 0.06 + sheen * 0.22;
	ROUGHNESS = mix(0.05, 0.02, wet);
	SPECULAR = 0.8;
}
