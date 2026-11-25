shader_type spatial;
// A fake, artistic sunbeam (not volumetric fog): drawn on an open, tapered
// tube whose axis points at the sun. Additive, unshaded, never writes
// depth. Soft everywhere: it fades out at the top and the floor (UV.y), and
// towards its silhouette (the faces seen edge-on), so no plane edge ever
// shows. A faint drift of dusty haze runs down it. Reusable: tint,
// intensity and softness are uniforms (SkylightSunbeams sets them from the
// weather's own shaft colour, so beams dim at dusk and at night).
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.5, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.12;
// How quickly the beam fades towards its silhouette (higher = thinner core).
uniform float edge_softness : hint_range(0.5, 6.0) = 2.2;
// Fades at the top (under the glass) and at the bottom (the floor).
uniform float top_fade : hint_range(0.0, 0.5) = 0.18;
uniform float bottom_fade : hint_range(0.0, 0.8) = 0.35;
// Slow drift of the dusty haze (0 = still).
uniform float drift = 0.04;

void fragment() {
	// UV.y runs from the top of the tube (0) to its bottom (1).
	float along = smoothstep(0.0, top_fade, UV.y) * (1.0 - smoothstep(1.0 - bottom_fade, 1.0, UV.y));
	// Faces seen head-on are the beam's core, faces seen edge-on its rim.
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float core = pow(facing, edge_softness);
	// Two cheap sine layers of haze sliding down the beam.
	float t = TIME * drift;
	float haze = 0.75 + 0.25 * sin(UV.x * 18.85 + UV.y * 5.0 - t * 9.0) * sin(UV.x * 6.28 - UV.y * 3.0 + t * 5.0);
	ALBEDO = tint.rgb * intensity * along * core * haze;
}
