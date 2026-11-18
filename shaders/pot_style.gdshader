shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Pots of the pot workshop (PotWorkshop), no texture:
//   pattern 0  plain (raw terracotta)
//   pattern 1  hand-painted ceramic: a painted band and little brush dots
//   pattern 2  woven rattan: criss-cross strands
//   pattern 3  enchanted floating glass: clear, with a soft inner glow

uniform vec4 base : source_color = vec4(0.8, 0.5, 0.38, 1.0);
uniform vec4 accent : source_color = vec4(0.3, 0.45, 0.7, 1.0);
uniform int pattern = 0;
uniform float roughness = 0.8;
uniform float glow = 0.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 color = base.rgb;
	float alpha = 1.0;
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
	}
	ALBEDO = color;
	ROUGHNESS = roughness;
	ALPHA = alpha;
	EMISSION = accent.rgb * glow * (0.6 + 0.4 * sin(TIME * 1.4));
}
