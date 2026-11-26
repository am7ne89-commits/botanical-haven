shader_type spatial;
// Aged brick and terracotta wainscot in world space, soft emerald moss
// creeping up from the floor (strongest below moss_height, mostly in the
// mortar joints). Bricks run along the wall whatever its direction; the
// joints are recessed by bending the normal. Cheap: a few hashes and a
// three-octave value noise, no textures.

uniform vec3 brick_color : source_color = vec3(0.62, 0.36, 0.26);
uniform vec3 brick_alt : source_color = vec3(0.72, 0.47, 0.33);
uniform vec3 mortar_color : source_color = vec3(0.72, 0.66, 0.56);
uniform vec3 moss_color : source_color = vec3(0.20, 0.42, 0.20);
uniform vec3 moss_light : source_color = vec3(0.42, 0.58, 0.26);
uniform float moss_height = 0.45;
uniform vec2 brick_size = vec2(0.24, 0.075);
uniform float mortar = 0.012;
uniform float relief = 1.0;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return value_noise(p) * 0.55 + value_noise(p * 2.1) * 0.3 + value_noise(p * 4.3) * 0.15;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Running bond: x = brick (0 joint .. 1 face), y = brick id seed.
vec2 bricks(vec2 p) {
	float row = floor(p.y / brick_size.y);
	float x = p.x / brick_size.x + mod(row, 2.0) * 0.5;
	vec2 local = vec2(fract(x) * brick_size.x, fract(p.y / brick_size.y) * brick_size.y);
	float edge = min(min(local.x, brick_size.x - local.x), min(local.y, brick_size.y - local.y));
	return vec2(smoothstep(mortar * 0.4, mortar, edge), hash(vec2(floor(x), row)));
}

void fragment() {
	vec3 n = normalize(world_normal);
	// Along the wall (any direction); the cap on top uses X.
	vec3 along = abs(n.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 up = abs(n.y) > 0.9 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec2 p = vec2(dot(world_pos, along), dot(world_pos, up));
	vec2 b = bricks(p);
	vec3 brick = mix(brick_color, brick_alt, b.y) * (0.88 + 0.12 * value_noise(p * 40.0));
	vec3 col = mix(mortar_color, brick, b.x);
	// Moss: thick at the floor, thinning out above moss_height, patchy,
	// first in the joints.
	float patches = fbm(p * 3.0);
	float rise = smoothstep(moss_height + 0.25, moss_height - 0.3, world_pos.y + (patches - 0.5) * 0.35);
	float moss = clamp(rise * (0.55 + patches) * (1.25 - b.x * 0.55), 0.0, 1.0);
	moss = smoothstep(0.35, 0.75, moss);
	vec3 moss_col = mix(moss_color, moss_light, value_noise(p * 25.0));
	ALBEDO = mix(col, moss_col, moss);
	ROUGHNESS = mix(mix(0.95, 0.82, b.x), 0.95, moss);
	SPECULAR = 0.35;
	// Recessed joints: the brick mask's slope bends the normal; moss fills
	// the joints and softens the relief.
	float e = 0.004;
	float hx = bricks(p + vec2(e, 0.0)).x;
	float hy = bricks(p + vec2(0.0, e)).x;
	float k = relief * 0.012 * (1.0 - moss * 0.7) / e;
	vec3 bent = normalize(n - along * (hx - b.x) * k - up * (hy - b.x) * k);
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
}
