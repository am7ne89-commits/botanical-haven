shader_type spatial;
// Soft additive sunbeam card. Fades along the beam (UV.x) and towards its
// edges (UV.y), with a slow shimmer so the light feels alive.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 shaft_color : source_color = vec4(1.0, 0.82, 0.55, 1.0);
uniform float intensity = 0.22;

void fragment() {
	float along = smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.55, UV.x);
	float across = 1.0 - pow(abs(UV.y * 2.0 - 1.0), 2.5);
	float shimmer = 0.85 + 0.15 * sin(UV.x * 7.0 + UV.y * 11.0 + TIME * 0.6);
	// Slowly drifting haze inside the beam, so it reads as dusty air.
	vec2 p = UV * vec2(6.0, 3.0) + vec2(TIME * 0.05, TIME * 0.02);
	float haze = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		haze += amp * (sin(p.x * 1.7 + sin(p.y * 2.3)) * 0.5 + 0.5);
		p = p * 2.1 + vec2(1.3, 0.7);
		amp *= 0.5;
	}
	ALBEDO = shaft_color.rgb * intensity * along * across * shimmer * (0.65 + haze * 0.7);
}
