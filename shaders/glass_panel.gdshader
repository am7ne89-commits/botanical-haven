shader_type canvas_item;
// Frosted glass for UI panels: whatever is behind the panel shows through,
// blurred, under the panel's own (translucent) colour. The panel's rounded
// shape comes from its style box, so corners stay rounded.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur = 3.2;
uniform float tint_strength = 0.62;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 6.0;
	vec3 behind = textureLod(screen_texture, SCREEN_UV, blur).rgb * 0.4;
	behind += textureLod(screen_texture, SCREEN_UV + vec2(px.x, 0.0), blur).rgb * 0.15;
	behind += textureLod(screen_texture, SCREEN_UV - vec2(px.x, 0.0), blur).rgb * 0.15;
	behind += textureLod(screen_texture, SCREEN_UV + vec2(0.0, px.y), blur).rgb * 0.15;
	behind += textureLod(screen_texture, SCREEN_UV - vec2(0.0, px.y), blur).rgb * 0.15;
	// Lift and soften what's behind so text on top stays readable.
	behind = mix(behind, vec3(1.0), 0.18);
	vec4 panel = COLOR;
	float tint = clamp(panel.a + tint_strength * (1.0 - panel.a) * 0.5, 0.0, 1.0);
	// Only where the panel itself is drawn (its rounded box), fully opaque glass.
	COLOR = vec4(mix(behind, panel.rgb, tint * tint_strength + panel.a * (1.0 - tint_strength)), smoothstep(0.05, 0.25, panel.a));
}
