shader_type spatial;
// The glowing floor zone of a job site: a soft fill with a bright,
// shimmering border and slow scan lines drifting across.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.35, 0.95, 0.8, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 size = vec2(4.0, 4.0);

void fragment() {
	vec2 metres = UV * size;
	float edge = min(min(metres.x, size.x - metres.x), min(metres.y, size.y - metres.y));
	float border = smoothstep(0.08, 0.0, edge) + smoothstep(0.35, 0.0, edge) * 0.35;
	float scan = smoothstep(0.92, 1.0, fract(metres.y * 0.6 - TIME * 0.35)) * 0.35;
	float grid = (step(0.97, fract(metres.x * 2.0)) + step(0.97, fract(metres.y * 2.0))) * 0.08;
	float pulse = 0.75 + 0.25 * sin(TIME * 2.0);
	// Turns from aqua to gold as the requirements are met.
	vec3 tint = mix(color.rgb, vec3(1.0, 0.82, 0.35), progress);
	ALBEDO = tint * (border * pulse + scan + grid + 0.05);
}
