shader_type spatial;
// Painted brick for the shop's walls (RoomLook): sage-green limewashed
// bricks in running bond with recessed mortar joints, a little wear showing
// the terracotta underneath, and a warm plaster band near the ceiling.
// World space (any wall, any UVs); the relief bends the normal so the
// joints catch the light.

uniform vec4 paint : source_color = vec4(0.56, 0.66, 0.53, 1.0);
uniform vec4 paint_light : source_color = vec4(0.66, 0.75, 0.62, 1.0);
uniform vec4 clay : source_color = vec4(0.72, 0.42, 0.3, 1.0);
uniform vec4 mortar : source_color = vec4(0.86, 0.83, 0.75, 1.0);
uniform vec4 plaster : source_color = vec4(0.93, 0.86, 0.74, 1.0);
uniform float plaster_from = 2.35;
uniform float relief = 1.0;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Brick height field: 1 on a brick face, 0 in the joints. Returns the
// brick's id in yz.
vec3 bricks(vec2 p) {
	vec2 size = vec2(0.24, 0.075);
	float row = floor(p.y / size.y);
	vec2 q = vec2(p.x / size.x + mod(row, 2.0) * 0.5, p.y / size.y);
	vec2 cell = floor(q);
	vec2 f = fract(q);
	float jx = 0.045;
	float jy = 0.14;
	float face = smoothstep(0.0, jx, f.x) * smoothstep(0.0, jx, 1.0 - f.x) * smoothstep(0.0, jy, f.y) * smoothstep(0.0, jy, 1.0 - f.y);
	return vec3(face, cell);
}

void fragment() {
	// Along the wall: x on walls facing Z, z on walls facing X.
	float along = abs(world_normal.z) > abs(world_normal.x) ? world_pos.x : world_pos.z;
	vec2 p = vec2(along, world_pos.y);
	vec3 b = bricks(p);
	float tone = hash(b.yz);
	vec3 col = mix(paint.rgb, paint_light.rgb, tone * 0.6 + noise(p * 6.0) * 0.4);
	// Worn limewash: the clay shows on a few bricks' edges.
	float wear = smoothstep(0.72, 0.9, noise(p * 3.0 + tone * 7.0)) * (1.0 - b.x * 0.6);
	col = mix(col, clay.rgb, wear * 0.55);
	col = mix(mortar.rgb, col, b.x);
	// The plaster band up high.
	float band = smoothstep(plaster_from, plaster_from + 0.03, world_pos.y);
	vec3 plaster_col = plaster.rgb * (0.94 + noise(p * 4.0) * 0.08);
	col = mix(col, plaster_col, band);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.95, 0.82, b.x), 0.9, band);
	SPECULAR = 0.35;
	// Relief from the brick height field.
	float e = 0.004;
	float h = b.x * (1.0 - band);
	float hx = bricks(p + vec2(e, 0.0)).x * (1.0 - band);
	float hy = bricks(p + vec2(0.0, e)).x * (1.0 - band);
	vec3 n = normalize(vec3(-(hx - h) / e * relief * 0.01, -(hy - h) / e * relief * 0.01, 1.0));
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
}
