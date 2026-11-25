shader_type spatial;
// Greenhouse glass (Phase 2): the cathedral roof, the hybrid greenhouse,
// the director's glass office, the terrarium panes. Almost invisible seen
// straight on (alpha ~0.12), catching a warm golden sheen at grazing
// angles (a Fresnel rim, 1 - dot(NORMAL, VIEW)), with a crisp highlight.
// No reflections are rendered: the gold is a cheap tint.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(0.9, 0.96, 0.95, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.82, 0.5, 1.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.12;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.55;
uniform float rim_power : hint_range(1.0, 8.0) = 3.0;
// A faint glow of the gold rim (kept under the glow threshold).
uniform float rim_glow : hint_range(0.0, 1.0) = 0.18;

void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), rim_power);
	ALBEDO = mix(tint.rgb, rim_color.rgb, rim);
	ALPHA = mix(base_alpha, rim_alpha, rim);
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	EMISSION = rim_color.rgb * rim * rim_glow;
}
