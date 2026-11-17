shader_type spatial;
// A small glowing screen. content 0: a calm nature film (TV),
// content 1: a desktop with windows and text (computer). power fades it on/off.
render_mode unshaded, shadows_disabled;

uniform int content = 0;
uniform float power : hint_range(0.0, 1.0) = 1.0;

float hills(float x, float offset, float height) {
	return height + 0.06 * sin(x * 6.0 + offset) + 0.03 * sin(x * 13.0 + offset * 1.7);
}

vec3 nature(vec2 uv) {
	float t = TIME * 0.05;
	vec3 sky = mix(vec3(0.98, 0.8, 0.6), vec3(0.5, 0.72, 0.92), 1.0 - uv.y);
	float sun = smoothstep(0.1, 0.08, length((uv - vec2(0.7, 0.35)) * vec2(1.8, 1.0)));
	vec3 col = mix(sky, vec3(1.0, 0.92, 0.7), sun);
	float y = 1.0 - uv.y;
	if (y < hills(uv.x + t, 1.0, 0.42)) col = vec3(0.45, 0.62, 0.45);
	if (y < hills(uv.x + t * 2.0, 4.0, 0.3)) col = vec3(0.32, 0.5, 0.35);
	if (y < hills(uv.x + t * 3.5, 9.0, 0.16)) col = vec3(0.22, 0.38, 0.27);
	return col;
}

vec3 desktop(vec2 uv) {
	vec3 col = mix(vec3(0.62, 0.78, 0.7), vec3(0.85, 0.9, 0.82), uv.y);
	// Two windows with lines of "text".
	vec4 win[2] = vec4[](vec4(0.08, 0.12, 0.55, 0.75), vec4(0.5, 0.3, 0.92, 0.85));
	for (int i = 0; i < 2; i++) {
		vec4 w = win[i];
		if (uv.x > w.x && uv.x < w.z && uv.y > w.y && uv.y < w.w) {
			col = vec3(0.97, 0.96, 0.92);
			if (uv.y < w.y + 0.08) col = vec3(0.45, 0.6, 0.5);
			float line = fract((uv.y - w.y) * 18.0);
			float len = fract(sin(floor((uv.y - w.y) * 18.0) * 12.9 + float(i)) * 437.5) * 0.7 + 0.2;
			if (uv.y > w.y + 0.12 && line < 0.35 && (uv.x - w.x) / (w.z - w.x) < len) col = vec3(0.55, 0.55, 0.6);
		}
	}
	// Blinking cursor.
	if (abs(uv.x - 0.6) < 0.008 && abs(uv.y - 0.55) < 0.03 && fract(TIME) < 0.5) col = vec3(0.2);
	return col;
}

void fragment() {
	vec3 col = content == 1 ? desktop(UV) : nature(UV);
	col *= 0.95 + 0.05 * sin(UV.y * 300.0);
	vec3 off_color = vec3(0.04, 0.045, 0.05) + vec3(0.05) * (1.0 - UV.y);
	ALBEDO = mix(off_color, col, power);
}
