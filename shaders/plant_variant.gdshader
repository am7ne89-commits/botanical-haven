shader_type spatial;
render_mode cull_disabled;
// Rare leaf variants from the propagation table (PlantVariants):
//   variegate  cream patches over the green (Variegata)
//   glow       veins of soft light that breathe slowly (Lumineuse)
// The pattern comes from the model's own vertex positions: no texture.

uniform vec4 base_color : source_color = vec4(0.25, 0.5, 0.28, 1.0);
uniform float roughness = 0.5;
uniform float variegate = 0.0;
uniform vec4 cream : source_color = vec4(0.96, 0.95, 0.84, 1.0);
uniform float glow = 0.0;
uniform vec4 glow_color : source_color = vec4(0.5, 1.0, 0.85, 1.0);

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	float n = noise(local_pos * 30.0) * 0.6 + noise(local_pos * 9.0) * 0.4;
	float patch = smoothstep(0.5, 0.58, n) * variegate;
	ALBEDO = mix(base_color.rgb, cream.rgb, patch);
	ROUGHNESS = roughness;
	float veins = smoothstep(0.62, 0.7, noise(local_pos * 22.0)) + smoothstep(0.75, 0.8, noise(local_pos * 55.0));
	float breath = 0.6 + 0.4 * sin(TIME * 1.5 + local_pos.y * 7.0);
	EMISSION = glow_color.rgb * glow * (0.25 + veins) * breath;
}
