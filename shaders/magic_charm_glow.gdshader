shader_type spatial;
// Magic Charm glow (Phase 2): runes, enchanted crystals, elixirs and the
// Mother Tree's blossoms. Their emission pulses softly between
// energy_min and energy_max (sinusoidal), each piece with its own phase
// (from its world position) so the shop breathes rather than blinks.
// MaterialTuner adds "#define CHARM_TRANSPARENT" for see-through pieces
// (elixirs, crystals): the opaque ones stay in the opaque pass.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(1.0, 0.85, 0.5, 1.0);
uniform vec4 emission_color : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform float energy_min = 1.2;
uniform float energy_max = 2.2;
// Pulses per second (about one every three seconds).
uniform float pulse_speed = 0.35;
uniform float roughness : hint_range(0.0, 1.0) = 0.3;
// Scaled by the pieces that breathe with the game (vitality, charge).
uniform float strength = 1.0;

varying float phase;

void vertex() {
	phase = dot(NODE_POSITION_WORLD.xz, vec2(1.7, 2.3));
}

void fragment() {
	float pulse = 0.5 + 0.5 * sin(TIME * pulse_speed * 6.2831 + phase);
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness;
	SPECULAR = 0.6;
	EMISSION = emission_color.rgb * mix(energy_min, energy_max, pulse) * strength;
#ifdef CHARM_TRANSPARENT
	ALPHA = albedo.a;
#endif
}
