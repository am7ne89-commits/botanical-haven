shader_type spatial;
// Paintings for the picture frame, all drawn procedurally:
// 0 sunset mountains, 1 botanical leaf, 2 abstract shapes, 3 sea waves, 4 moon night.

uniform int art = 0;

float circle(vec2 uv, vec2 c, float r) {
	return smoothstep(r, r - 0.01, length(uv - c));
}

vec3 sunset(vec2 uv) {
	vec3 col = mix(vec3(0.98, 0.72, 0.5), vec3(0.95, 0.85, 0.7), uv.y);
	col = mix(col, vec3(1.0, 0.92, 0.75), circle(uv, vec2(0.62, 0.42), 0.12));
	float y = 1.0 - uv.y;
	if (y < 0.45 - abs(uv.x - 0.35) * 0.9) col = vec3(0.62, 0.45, 0.42);
	if (y < 0.32 - abs(uv.x - 0.75) * 0.7) col = vec3(0.5, 0.38, 0.38);
	if (y < 0.15 + 0.03 * sin(uv.x * 9.0)) col = vec3(0.4, 0.48, 0.4);
	return col;
}

vec3 leaf(vec2 uv) {
	vec3 col = vec3(0.95, 0.91, 0.84);
	vec2 p = (uv - vec2(0.5, 0.52)) * vec2(1.0, 1.4);
	p = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * p;
	float shape = length(p * vec2(2.4, 1.0));
	if (shape < 0.42) {
		col = vec3(0.3, 0.52, 0.35);
		if (abs(p.x) < 0.006) col = vec3(0.75, 0.85, 0.65);
		float vein = abs(fract(p.y * 9.0 + abs(p.x) * 6.0) - 0.5);
		if (vein < 0.04 && abs(p.x) < 0.15) col = vec3(0.45, 0.65, 0.45);
	}
	if (p.y > 0.4 && p.y < 0.6 && abs(p.x) < 0.008) col = vec3(0.35, 0.45, 0.3);
	return col;
}

vec3 abstract_shapes(vec2 uv) {
	vec3 col = vec3(0.96, 0.92, 0.85);
	col = mix(col, vec3(0.85, 0.52, 0.4), circle(uv, vec2(0.35, 0.4), 0.22));
	col = mix(col, vec3(0.5, 0.64, 0.55), step(0.55, uv.x) * step(0.45, uv.y) * step(uv.y, 0.85) * step(uv.x, 0.85));
	col = mix(col, vec3(0.92, 0.75, 0.4), circle(uv, vec2(0.68, 0.32), 0.1));
	col = mix(col, vec3(0.3, 0.35, 0.45), step(abs(uv.y - 0.75 + uv.x * 0.2), 0.012) * step(uv.x, 0.5));
	return col;
}

vec3 waves(vec2 uv) {
	vec3 col = mix(vec3(0.75, 0.86, 0.92), vec3(0.95, 0.93, 0.88), uv.y * 0.6);
	float y = 1.0 - uv.y;
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float h = 0.5 - fi * 0.11 + 0.04 * sin(uv.x * 10.0 + fi * 2.0);
		if (y < h) col = mix(vec3(0.35, 0.55, 0.65), vec3(0.2, 0.38, 0.52), fi / 3.0);
		if (abs(y - h) < 0.012) col = vec3(0.95, 0.97, 0.98);
	}
	return col;
}

vec3 moon(vec2 uv) {
	vec3 col = mix(vec3(0.08, 0.1, 0.22), vec3(0.2, 0.22, 0.4), uv.y);
	col = mix(col, vec3(0.98, 0.95, 0.82), circle(uv, vec2(0.66, 0.3), 0.13));
	col = mix(col, vec3(0.1, 0.12, 0.26), circle(uv, vec2(0.71, 0.27), 0.11));
	vec2 g = floor(uv * 30.0);
	if (fract(sin(dot(g, vec2(12.9, 78.2))) * 43758.5) > 0.97 && length(fract(uv * 30.0) - 0.5) < 0.2) col = vec3(1.0);
	if (1.0 - uv.y < 0.18 + 0.05 * sin(uv.x * 5.0)) col = vec3(0.12, 0.18, 0.2);
	return col;
}

void fragment() {
	vec3 col;
	if (art == 1) col = leaf(UV);
	else if (art == 2) col = abstract_shapes(UV);
	else if (art == 3) col = waves(UV);
	else if (art == 4) col = moon(UV);
	else col = sunset(UV);
	ALBEDO = col;
	ROUGHNESS = 0.85;
}
