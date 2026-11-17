shader_type spatial;
// Wall finish in world space: 0 plain paint, 1 leafy wallpaper, 2 geometric
// wallpaper. Patterns are drawn in tones of wall_color. "transition" fades
// from previous_pattern to pattern.

uniform vec3 wall_color : source_color = vec3(0.94, 0.88, 0.78);
uniform int pattern = 0;
uniform int previous_pattern = 0;
uniform float transition : hint_range(0.0, 1.0) = 1.0;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float leaf_shape(vec2 p, float angle) {
	float c = cos(angle), s = sin(angle);
	p = mat2(vec2(c, -s), vec2(s, c)) * p;
	return length(p * vec2(2.6, 1.0));
}

// Painted cottage brick: staggered courses, each brick a slightly different
// cream / off-white (tinted by the wall colour), deeper mortar joints. Height (for relief) in alpha: mortar sits lower.
vec4 bricks(vec2 uv) {
	vec2 size = vec2(0.25, 0.085);
	vec2 g = uv / size;
	g.x += mod(floor(g.y), 2.0) * 0.5;
	vec2 id = floor(g);
	vec2 q = fract(g);
	float n = hash(id);
	vec3 brick = mix(vec3(0.88, 0.84, 0.76), vec3(0.97, 0.94, 0.88), n);
	brick = mix(brick, wall_color, 0.45);
	brick *= 0.92 + hash(floor(uv * 90.0)) * 0.1;
	vec2 edge = min(q, 1.0 - q) * size;
	float joint = smoothstep(0.004, 0.009, min(edge.x, edge.y));
	vec3 mortar = vec3(0.7, 0.64, 0.56);
	return vec4(mix(mortar, brick, joint), joint * (0.9 + n * 0.1));
}

vec3 finish(int style, vec2 uv) {
	vec3 base = wall_color;
	if (style == 1) {
		// Scattered leaves, two tones, on a staggered grid.
		vec2 cell_size = vec2(0.45, 0.45);
		vec2 g = uv / cell_size;
		g.x += floor(g.y) * 0.5;
		vec2 id = floor(g);
		vec2 q = (fract(g) - 0.5) * cell_size;
		float n = hash(id);
		float d = leaf_shape(q + (vec2(hash(id + 1.3), n) - 0.5) * 0.1, n * 6.28);
		vec3 leaf_col = mix(base * vec3(0.72, 0.85, 0.72), base * vec3(0.82, 0.92, 0.8), step(0.5, n));
		float l = smoothstep(0.15, 0.14, d);
		return mix(base, leaf_col, l * 0.85);
	}
	if (style == 2) {
		// Art deco fans: arcs repeated in rows.
		vec2 g = uv / vec2(0.4, 0.25);
		g.x += floor(g.y) * 0.5;
		vec2 q = fract(g) - vec2(0.5, 0.0);
		float r = length(q * vec2(1.0, 1.6));
		float rings = abs(fract(r * 5.0) - 0.5);
		float inside = step(r, 0.5);
		float line = smoothstep(0.08, 0.04, rings) * inside;
		return mix(base, base * 0.82, line);
	}
	if (style == 3) {
		return bricks(uv).rgb;
	}
	// Plain paint with a faint roller texture.
	return base * (0.98 + 0.03 * hash(floor(uv * 60.0)));
}

void fragment() {
	vec2 uv = vec2(world_pos.x + world_pos.z, world_pos.y);
	vec3 col = mix(finish(previous_pattern, uv), finish(pattern, uv), transition);
	ALBEDO = col;
	ROUGHNESS = 0.92;
	if (pattern == 3) {
		// Brick relief: bend the normal along the slope of the brick height.
		float e = 0.004;
		float h = bricks(uv).a;
		float hu = bricks(uv + vec2(e, 0.0)).a;
		float hv = bricks(uv + vec2(0.0, e)).a;
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		// Along-the-wall direction: X on the back wall, Z on the left wall.
		vec3 along = abs(n.z) > 0.5 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
		vec3 bent = normalize(n - along * (hu - h) / e * 0.012 - vec3(0.0, 1.0, 0.0) * (hv - h) / e * 0.012);
		NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
		ROUGHNESS = 0.97;
	}
}
