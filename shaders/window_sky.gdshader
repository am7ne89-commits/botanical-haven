shader_type spatial;
// The view behind the window: a soft sky gradient, with twinkling stars at night.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 sky_top : source_color = vec3(0.62, 0.8, 0.95);
uniform vec3 sky_bottom : source_color = vec3(0.98, 0.9, 0.78);
uniform float stars : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 color = mix(sky_top, sky_bottom, smoothstep(0.0, 1.0, UV.y));
	vec2 p = UV * vec2(60.0, 40.0);
	vec2 id = floor(p);
	float n = hash(id);
	float star = step(0.93, n) * smoothstep(0.3, 0.0, length(fract(p) - 0.5));
	star *= 0.6 + 0.4 * sin(TIME * (1.0 + n * 3.0) + n * 40.0);
	ALBEDO = color + vec3(star * stars * (1.0 - UV.y * 0.6));
}
