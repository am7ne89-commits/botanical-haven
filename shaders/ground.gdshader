shader_type spatial;
// The ground around the room: paving slabs, gravel or lawn, with soft
// patches of grass and moss so it never looks like a flat colour. Wet in
// the rain.

uniform vec3 paving_color : source_color = vec3(0.72, 0.68, 0.62);
uniform vec3 joint_color : source_color = vec3(0.55, 0.52, 0.48);
uniform vec3 grass_color : source_color = vec3(0.45, 0.58, 0.36);
// 0: slabs, 1: gravel, 2: lawn.
uniform int pattern = 0;
uniform float slab_size = 1.0;
// How much of the ground is covered in grass patches (0..1).
uniform float grass_amount : hint_range(0.0, 1.0) = 0.35;
uniform float wet : hint_range(0.0, 1.0) = 0.0;
// The ground darkens a little away from the room, to keep the eye on it.
uniform vec3 room_center = vec3(0.0);
uniform float focus_radius = 7.0;
// Half the room's size: the ground darkens softly right against its base.
uniform vec2 room_half = vec2(4.0, 4.0);
// Soft cloud shadows drifting across the ground (0: clear sky).
uniform float clouds = 0.7;
// A layer of snow (0..1), thinner in the joints and patches.
uniform float snow : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec3 base;
	if (pattern == 0) {
		vec2 cell = p / slab_size;
		// Every other row is offset, like laid stone.
		cell.x += step(1.0, mod(floor(cell.y), 2.0)) * 0.5;
		vec2 f = fract(cell);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float joint = 1.0 - smoothstep(0.015, 0.045, edge);
		float tone = hash(floor(cell)) * 0.12 - 0.06;
		base = mix(paving_color + tone, joint_color, joint);
	} else if (pattern == 1) {
		float grain = hash(floor(p * 28.0)) * 0.5 + noise(p * 6.0) * 0.5;
		base = paving_color * (0.85 + grain * 0.3);
		// Raked lines.
		base *= 0.94 + 0.06 * sin(p.x * 9.0 + noise(p * 0.5) * 3.0);
	} else {
		base = grass_color * (0.85 + fbm(p * 1.3) * 0.3);
	}
	float patches = smoothstep(0.66 - grass_amount * 0.4, 0.72 - grass_amount * 0.4, fbm(p * 0.22 + 3.1));
	base = mix(base, grass_color * (0.85 + noise(p * 3.0) * 0.25), patches * (pattern == 2 ? 0.0 : 1.0));
	float away = smoothstep(focus_radius, focus_radius * 3.0, distance(world_pos.xz, room_center.xz));
	// Contact shading hugging the stone base.
	vec2 outside = max(abs(world_pos.xz - room_center.xz) - room_half - vec2(0.25), vec2(0.0));
	float contact = 1.0 - smoothstep(0.0, 0.9, length(outside));
	// Slow clouds passing over the sun.
	float cloud = fbm(world_pos.xz * 0.045 + TIME * vec2(0.018, 0.009));
	float shadow = smoothstep(0.48, 0.66, cloud) * clouds;
	ALBEDO = base * (1.0 - wet * 0.25) * mix(1.0, 0.78, away) * (1.0 - contact * 0.28) * (1.0 - shadow * 0.22);
	float cover = snow * smoothstep(0.25, 0.6, fbm(p * 0.8 + 7.0) + 0.35);
	ALBEDO = mix(ALBEDO, vec3(0.93, 0.95, 0.98), cover * 0.9);
	ROUGHNESS = mix(0.92, 0.25, wet);
	SPECULAR = mix(0.3, 0.6, wet);
}
