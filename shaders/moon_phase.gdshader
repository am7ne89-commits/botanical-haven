shader_type spatial;
// The moon through the glass roof (LunarCycle): lit by a virtual sun whose
// direction gives the phase (0 new moon, 0.5 full moon, 1 new again), with
// a soft silver rim. Applied on the Blender moon (moon_orb.glb).
render_mode unshaded, cull_back;

uniform float phase : hint_range(0.0, 1.0) = 0.5;
uniform vec4 lit_color : source_color = vec4(0.96, 0.95, 0.88, 1.0);
uniform vec4 dark_color : source_color = vec4(0.07, 0.09, 0.16, 1.0);
uniform vec4 rim_color : source_color = vec4(0.6, 0.9, 1.0, 1.0);

void fragment() {
	float t = phase * TAU;
	vec3 sun = normalize(vec3(sin(t), 0.0, -cos(t)));
	float lit = smoothstep(-0.07, 0.07, dot(NORMAL, sun));
	// Slight mottling so the lit part does not look flat.
	float mottle = 0.9 + 0.1 * sin(NORMAL.x * 9.0) * sin(NORMAL.y * 7.0 + 1.3);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(dark_color.rgb, lit_color.rgb * mottle, lit) + rim_color.rgb * rim * (0.25 + 0.5 * lit);
}
