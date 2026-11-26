shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Dewburst Wave: a translucent emerald-blue ring of dew spreading over the
// floor. Drawn on a flat quad; NatureMagic animates "progress" from 0 to 1
// (the ring grows from the centre to the quad's edge and fades).

uniform vec4 color : source_color = vec4(0.25, 0.85, 0.8, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float width = 0.06;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float front = progress;
	float ring = smoothstep(width, 0.0, abs(r - front));
	// A faint wet sheen left inside the ring, and sparkling droplets.
	float trail = smoothstep(front, front - 0.35, r) * step(r, front) * 0.18;
	float sparkle = step(0.985, hash(floor(UV * 90.0) + floor(TIME * 6.0))) * step(r, front) * 0.6;
	float fade = 1.0 - smoothstep(0.75, 1.0, progress);
	float a = (ring + trail + sparkle) * fade * step(r, 1.0);
	ALBEDO = color.rgb * a;
	ALPHA = a;
}
