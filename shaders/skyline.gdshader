shader_type spatial;
// City skyline seen from the rooftop: two rows of building silhouettes in the
// haze, with lit windows that come on at night. The sky itself is left
// transparent so the ambience's background colour shows through.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform vec3 day_far : source_color = vec3(0.78, 0.8, 0.85);
uniform vec3 day_near : source_color = vec3(0.66, 0.69, 0.76);
uniform vec3 night_far : source_color = vec3(0.16, 0.18, 0.3);
uniform vec3 night_near : source_color = vec3(0.1, 0.11, 0.2);

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

// Height (0..1 of the quad, from the bottom) of the building at this column.
float building(float x, float columns, float seed, float base, float range) {
	float id = floor(x * columns);
	return base + hash(id + seed) * range;
}

void fragment() {
	float y = 1.0 - UV.y;
	float far_h = building(UV.x, 60.0, 3.0, 0.3, 0.3);
	float near_h = building(UV.x, 34.0, 11.0, 0.18, 0.28);
	vec3 col = vec3(0.0);
	float alpha = 0.0;
	if (y < far_h) {
		col = mix(day_far, night_far, night);
		alpha = 0.85;
	}
	if (y < near_h) {
		col = mix(day_near, night_near, night);
		alpha = 1.0;
		// Little windows, some of them lit at night.
		vec2 cell = vec2(UV.x * 34.0 * 6.0, y * 90.0);
		vec2 f = fract(cell);
		float lit = step(0.55, hash(floor(cell.x) * 7.0 + floor(cell.y) * 13.0));
		if (f.x > 0.3 && f.x < 0.7 && f.y > 0.3 && f.y < 0.7) {
			col = mix(col, vec3(1.0, 0.82, 0.5), lit * night * 0.9);
			col = mix(col, col * 1.1, (1.0 - night) * 0.3);
		}
	}
	ALBEDO = col;
	ALPHA = alpha;
}
