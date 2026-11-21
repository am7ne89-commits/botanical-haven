shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Pots of the pot workshop (PotWorkshop), no texture:
//   pattern 0  plain (raw terracotta)
//   pattern 1  hand-painted ceramic: a painted band and little brush dots
//   pattern 2  woven rattan: criss-cross strands
//   pattern 3  enchanted floating glass: clear, with a soft inner glow
//   pattern 4  engraved terracotta: carved flutes between two incised rings
//   pattern 5  macrame over brass: a knotted cream net on a polished bowl
//   pattern 6  moon pot: midnight glaze, a glowing band and crescents

uniform vec4 base : source_color = vec4(0.8, 0.5, 0.38, 1.0);
uniform vec4 accent : source_color = vec4(0.3, 0.45, 0.7, 1.0);
uniform int pattern = 0;
uniform float roughness = 0.8;
uniform float glow = 0.0;
uniform float metallic = 0.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 color = base.rgb;
	float alpha = 1.0;
	float metal = metallic;
	float lit = 1.0;
	float angle = atan(local_pos.z, local_pos.x);
	float h = local_pos.y;
	if (pattern == 1) {
		float band = smoothstep(0.012, 0.0, abs(fract(h * 6.0) - 0.5) - 0.12);
		float dots = smoothstep(0.35, 0.2, length(vec2(fract(angle * 3.0) - 0.5, fract(h * 18.0) - 0.5)));
		color = mix(color, accent.rgb, max(band * 0.85, dots * 0.9));
	} else if (pattern == 2) {
		float a = sin(angle * 40.0 + h * 90.0);
		float b = sin(angle * 40.0 - h * 90.0);
		float weave = smoothstep(0.2, 0.9, max(a, b));
		color = mix(base.rgb * 0.7, base.rgb * 1.1, weave);
	} else if (pattern == 3) {
		float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
		color = mix(base.rgb, accent.rgb, rim);
		alpha = 0.35 + rim * 0.5;
	} else if (pattern == 4) {
		float flute = smoothstep(0.55, 0.9, sin(angle * 14.0)) * step(0.06, fract(h * 4.0)) * step(fract(h * 4.0), 0.85);
		float ring = smoothstep(0.03, 0.0, abs(fract(h * 4.0) - 0.04));
		color = mix(color, accent.rgb, max(flute * 0.8, ring));
	} else if (pattern == 5) {
		float a = abs(sin(angle * 6.0 + h * 45.0));
		float b = abs(sin(angle * 6.0 - h * 45.0));
		float net = smoothstep(0.93, 0.99, max(a, b));
		color = mix(color, accent.rgb, net);
		metal = metallic * (1.0 - net);
	} else if (pattern == 6) {
		float band = smoothstep(0.04, 0.0, abs(fract(h * 3.0) - 0.5) - 0.03);
		vec2 cell = vec2(fract(angle * 0.954) - 0.5, fract(h * 9.0) - 0.5);
		float moon = smoothstep(0.22, 0.18, length(cell)) * smoothstep(0.14, 0.2, length(cell - vec2(0.08, 0.05)));
		lit = max(band, moon);
		color = mix(color, accent.rgb, lit);
	}
	ALBEDO = color;
	ROUGHNESS = roughness;
	METALLIC = metal;
	ALPHA = alpha;
	EMISSION = accent.rgb * glow * lit * (0.6 + 0.4 * sin(TIME * 1.4));
}
