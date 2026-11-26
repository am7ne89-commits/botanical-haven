shader_type spatial;
// Procedural floor in world space with seven styles:
//   0 warm parquet, 1 light Scandinavian planks, 2 vintage tiles,
//   3 dark parquet, 4 polished concrete, 5 light marble, 6 retro tiles,
//   7 raked zen gravel, 8 tatami mats.
// "transition" blends from previous_pattern to pattern so a style change fades.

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

// Staggered planks laid along X. Returns colour in rgb, roughness in a.
vec4 planks(vec2 p, float width, float len, vec3 dark, vec3 light, vec3 seam_col, float contrast, float grain_amount) {
	float seam = 0.012;
	float row = floor(p.y / width);
	float shift = hash(vec2(row, 3.0)) * len;
	float col = floor((p.x + shift) / len);
	vec2 local = vec2(fract((p.x + shift) / len) * len, fract(p.y / width) * width);
	float tone = hash(vec2(row, col));
	vec3 base = mix(dark, light, 1.0 - contrast + tone * contrast);
	float grain = sin(local.y * 90.0 + sin(local.x * 3.0 + tone * 10.0) * 2.0) * 0.5 + 0.5;
	base *= 1.0 - grain_amount + grain * grain_amount;
	float edge = min(min(local.x, len - local.x), min(local.y, width - local.y));
	float s = smoothstep(seam * 0.5, seam, edge);
	return vec4(mix(seam_col, base, s), mix(0.9, 0.6, s));
}

// Checkerboard of cream and terracotta tiles with a small diamond motif.
vec4 tiles(vec2 p) {
	float size = 0.5;
	vec2 cell = floor(p / size);
	vec2 local = fract(p / size) - 0.5;
	bool odd = mod(cell.x + cell.y, 2.0) > 0.5;
	vec3 cream = vec3(0.93, 0.88, 0.78);
	vec3 terracotta = vec3(0.78, 0.47, 0.36);
	vec3 sage = vec3(0.55, 0.65, 0.55);
	vec3 base = odd ? terracotta : cream;
	float diamond = abs(local.x) + abs(local.y);
	if (!odd) {
		base = mix(base, sage, smoothstep(0.2, 0.18, diamond) * 0.85);
		base = mix(base, terracotta, smoothstep(0.08, 0.06, diamond));
	}
	// A little wear so it reads as old tiles.
	base *= 0.94 + hash(cell) * 0.08;
	float grout = smoothstep(0.485, 0.47, max(abs(local.x), abs(local.y)));
	return vec4(mix(vec3(0.85, 0.82, 0.76), base, grout), mix(0.6, 0.35, grout));
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * value_noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

// Smooth grey screed with soft clouding and a few trowel sweeps.
vec4 concrete(vec2 p) {
	float clouds = fbm(p * 1.3);
	float sweep = sin((p.x + p.y * 0.4) * 3.0 + fbm(p * 0.8) * 4.0) * 0.5 + 0.5;
	vec3 col = mix(vec3(0.6, 0.6, 0.58), vec3(0.74, 0.73, 0.7), clouds);
	col *= 0.97 + sweep * 0.05;
	col *= 0.97 + hash(floor(p * 120.0)) * 0.04;
	return vec4(col, 0.35 + clouds * 0.15);
}

// Large pale marble slabs with soft grey veins.
vec4 marble(vec2 p) {
	float size = 1.0;
	vec2 cell = floor(p / size);
	vec2 local = fract(p / size) - 0.5;
	vec2 q = p * 1.4 + cell * 3.7;
	float veins = abs(sin(q.x * 1.3 + q.y * 0.6 + fbm(q * 1.6) * 6.0));
	veins = smoothstep(0.0, 0.12, veins);
	vec3 col = mix(vec3(0.7, 0.7, 0.72), vec3(0.95, 0.94, 0.92), veins);
	col = mix(col, vec3(0.97, 0.96, 0.94), fbm(q * 3.0) * 0.4);
	float joint = smoothstep(0.497, 0.49, max(abs(local.x), abs(local.y)));
	return vec4(mix(vec3(0.8, 0.79, 0.77), col, joint), mix(0.5, 0.15, joint));
}

// Small 70s tiles: quarter-circle Truchet arcs in mustard and teal on cream.
vec4 retro_tiles(vec2 p) {
	float size = 0.25;
	vec2 cell = floor(p / size);
	vec2 local = fract(p / size);
	if (hash(cell + 7.0) > 0.5) local.x = 1.0 - local.x;
	float d = min(length(local), length(local - 1.0));
	float arc = smoothstep(0.06, 0.045, abs(d - 0.5));
	vec3 cream = vec3(0.95, 0.9, 0.8);
	vec3 accent = mod(cell.x + cell.y, 2.0) > 0.5 ? vec3(0.85, 0.62, 0.22) : vec3(0.22, 0.52, 0.52);
	vec3 col = mix(cream, accent, arc);
	vec2 g = fract(p / size);
	float grout = smoothstep(0.03, 0.045, min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y)));
	return vec4(mix(vec3(0.8, 0.77, 0.7), col, grout), mix(0.6, 0.3, grout));
}

// Pale gravel raked into gentle waves, with soft grain.
vec4 gravel(vec2 p) {
	float waves = sin((p.y + sin(p.x * 0.9) * 0.25) * 34.0) * 0.5 + 0.5;
	float grain = hash(floor(p * 90.0));
	vec3 col = mix(vec3(0.78, 0.77, 0.73), vec3(0.9, 0.89, 0.85), waves * 0.6 + grain * 0.4);
	return vec4(col, 0.95);
}

// Straw mats, 0.9 x 1.8 m, laid in a running pattern with dark cloth borders.
vec4 tatami(vec2 p) {
	vec2 size = vec2(1.8, 0.9);
	float row = floor(p.y / size.y);
	vec2 q = vec2(p.x + mod(row, 2.0) * 0.9, p.y);
	vec2 local = fract(q / size) * size;
	float weave = sin(local.y * 220.0) * 0.5 + 0.5;
	vec3 straw = mix(vec3(0.78, 0.75, 0.52), vec3(0.84, 0.81, 0.58), weave);
	straw *= 0.96 + hash(floor(q / size)) * 0.06;
	float border = step(local.y, 0.05) + step(size.y - 0.05, local.y);
	vec3 col = mix(straw, vec3(0.2, 0.24, 0.2), clamp(border, 0.0, 1.0));
	float seam = smoothstep(0.0, 0.01, min(local.x, size.x - local.x));
	return vec4(col * mix(0.7, 1.0, seam), 0.9);
}

vec4 floor_style(int style, vec2 p) {
	if (style == 9) {
		// Moonroot & Mortar light oak (#896860), long planks.
		return planks(p, 0.16, 1.3, vec3(0.42, 0.3, 0.24), vec3(0.62, 0.46, 0.37), vec3(0.36, 0.26, 0.2), 0.6, 0.1);
	}
	if (style == 7) {
		return gravel(p);
	}
	if (style == 8) {
		return tatami(p);
	}
	if (style == 3) {
		return planks(p, 0.18, 1.1, vec3(0.24, 0.15, 0.1), vec3(0.4, 0.26, 0.16), vec3(0.12, 0.08, 0.05), 0.6, 0.08);
	}
	if (style == 4) {
		return concrete(p);
	}
	if (style == 5) {
		return marble(p);
	}
	if (style == 6) {
		return retro_tiles(p);
	}
	if (style == 1) {
		return planks(p, 0.35, 2.4, vec3(0.82, 0.71, 0.56), vec3(0.93, 0.86, 0.74), vec3(0.66, 0.56, 0.44), 0.4, 0.04);
	}
	if (style == 2) {
		return tiles(p);
	}
	return planks(p, 0.25, 1.5, vec3(0.62, 0.42, 0.26), vec3(0.80, 0.60, 0.40), vec3(0.35, 0.22, 0.13), 0.65, 0.07);
}

uniform float relief = 0.9;
// Phase 4 PBR detail (RoomLook): a seamless NoiseTexture2D normal map and a
// roughness map, stretched along the planks, so the satin wood (about 0.34)
// shows fine grain and soft wear instead of a flat sheen. Unset = no detail.
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_roughness : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float detail_strength = 0.0;
uniform vec2 detail_scale = vec2(0.45, 2.2);
uniform float wood_roughness = -1.0;

void fragment() {
	vec4 a = floor_style(previous_pattern, world_pos.xz);
	vec4 b = floor_style(pattern, world_pos.xz);
	vec4 c = mix(a, b, transition);
	ALBEDO = c.rgb;
	ROUGHNESS = c.a;
	// Varnished wood floors catch soft highlights from the windows and lamps.
	bool wood = pattern == 0 || pattern == 1 || pattern == 3 || pattern == 9;
	// Glazed tiles (vintage, retro) and marble catch soft, smooth highlights.
	bool glazed = pattern == 2 || pattern == 5 || pattern == 6;
	CLEARCOAT = wood ? 0.45 : (glazed ? 0.6 : 0.12);
	CLEARCOAT_ROUGHNESS = glazed ? 0.2 : 0.35;
	SPECULAR = glazed ? 0.65 : 0.5;
	// The darker Moonroot oak: a satin finish, so the planks stay readable
	// instead of turning into a pale sheen of sky reflection.
	if (pattern == 9) {
		CLEARCOAT = 0.1;
		SPECULAR = 0.3;
	}
	float rough = glazed ? c.a * 0.7 : c.a;
	ROUGHNESS = rough;
	// Relief: darker parts (seams, grout, grain) sit lower. The slope of that
	// height across the floor bends the normal, so light catches every plank
	// edge and tile joint.
	float e = 0.006;
	float h = dot(b.rgb, vec3(0.333));
	float hx = dot(floor_style(pattern, world_pos.xz + vec2(e, 0.0)).rgb, vec3(0.333));
	float hz = dot(floor_style(pattern, world_pos.xz + vec2(0.0, e)).rgb, vec3(0.333));
	vec3 n = normalize(vec3(-(hx - h) / e * relief * 0.02, 1.0, -(hz - h) / e * relief * 0.02));
	if (detail_strength > 0.0) {
		vec2 uv = world_pos.xz * detail_scale;
		vec3 dn = texture(detail_normal, uv).rgb * 2.0 - 1.0;
		n = normalize(n + vec3(dn.x, 0.0, dn.y) * detail_strength);
		// RoomLook's roughness map spans 0.85-1.0: back to 0-1.
		float wear = clamp((texture(detail_roughness, uv * 0.5).r - 0.85) / 0.15, 0.0, 1.0);
		if (wood && wood_roughness >= 0.0) {
			// Satin varnish, a little duller between the boards' sheen.
			ROUGHNESS = clamp(wood_roughness * mix(0.85, 1.25, wear) + (c.a - 0.6) * 0.3, 0.2, 0.9);
		} else {
			ROUGHNESS = clamp(rough * mix(0.85, 1.15, wear), 0.05, 1.0);
		}
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
