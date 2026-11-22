shader_type spatial;
// Frosted leaded stained glass for the shop's windows: diamond panes in
// warm gold and amber, a border of leafy greens, dark lead lines, glowing
// as if the afternoon sun stood right behind it. Opaque: no view outside.

uniform vec4 gold : source_color = vec4(1.0, 0.8, 0.45, 1.0);
uniform vec4 amber : source_color = vec4(0.98, 0.6, 0.3, 1.0);
uniform vec4 leaf : source_color = vec4(0.5, 0.74, 0.36, 1.0);
uniform vec4 rose : source_color = vec4(0.95, 0.66, 0.6, 1.0);
uniform vec4 lead : source_color = vec4(0.12, 0.09, 0.07, 1.0);
uniform vec2 panes = vec2(3.0, 4.5);
uniform float glow = 1.35;
// The day's event colours the glass (white: as usual).
uniform vec4 tint : source_color = vec4(1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV * panes;
	vec2 d = vec2(uv.x + uv.y, uv.x - uv.y);
	vec2 cell = floor(d);
	vec2 f = fract(d);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float came = 1.0 - smoothstep(0.03, 0.07, edge);
	// A green border of leaves, warm panes inside.
	float border = step(UV.x, 0.1) + step(0.9, UV.x) + step(UV.y, 0.07) + step(0.93, UV.y);
	float pick = hash(cell);
	vec3 pane = pick < 0.55 ? gold.rgb : (pick < 0.82 ? amber.rgb : rose.rgb);
	pane = mix(pane, leaf.rgb, clamp(border, 0.0, 1.0));
	// Frosted: a soft grain, brighter towards the top (the sun).
	float grain = hash(floor(UV * 180.0)) * 0.08;
	float sun = mix(0.8, 1.15, 1.0 - UV.y);
	vec3 lit = pane * (sun + grain) * tint.rgb;
	float frame_edge = step(UV.x, 0.012) + step(0.988, UV.x) + step(UV.y, 0.01) + step(0.99, UV.y);
	came = clamp(came + frame_edge, 0.0, 1.0);
	ALBEDO = mix(lit * 0.55, lead.rgb, came);
	EMISSION = lit * glow * (1.0 - came);
	// Real glass: crisp reflections on the panes and a clear coat that
	// shines more at grazing angles (Fresnel); the lead stays matte.
	ROUGHNESS = mix(0.06, 0.6, came);
	SPECULAR = mix(0.8, 0.3, came);
	CLEARCOAT = 1.0 - came;
	CLEARCOAT_ROUGHNESS = 0.04;
}
