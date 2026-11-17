// Stylized PBR for characters and creatures (gl_compatibility friendly):
// the cozy toon light below plus the baked Blender textures (colour,
// normal map, roughness) and a subtle ink outline (next pass,
// shaders/stylized_outline.gdshader). Replaces cozy_character.gdshader.
//  - soft two-step toon light instead of a smooth Lambert ramp;
//  - shadows tinted warm plum/amber by the sun instead of muddy grey;
//  - a warm golden rim light on the silhouette;
//  - subsurface warmth on skin: a reddish glow where light meets shadow;
//  - optional sharp glossy highlight (eyes, brass).
// CharacterLook (scripts/character_look.gd) puts it on every character model,
// copying each material's colour/texture and choosing the settings by the
// material's name (Skin, Eye, Catchlight, Brass...).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal = false;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.8;
uniform sampler2D roughness_texture : hint_roughness_g, filter_linear_mipmap, repeat_enable;
uniform bool use_roughness = false;
uniform vec4 shadow_tint : source_color = vec4(0.62, 0.42, 0.58, 1.0);
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.28;
uniform vec4 rim_color : source_color = vec4(1.0, 0.78, 0.44, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.3;
uniform float rim_width : hint_range(0.05, 1.0) = 0.32;
uniform float skin_warmth : hint_range(0.0, 1.0) = 0.0;
uniform float softness : hint_range(0.01, 0.5) = 0.1;
uniform float gloss : hint_range(0.0, 1.0) = 0.0;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 8.0) = 0.0;

void fragment() {
	vec4 color = albedo;
	if (use_texture) {
		color *= texture(albedo_texture, UV);
	}
	ALBEDO = color.rgb;
	ROUGHNESS = 1.0;
	if (use_normal) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	// Golden rim on the silhouette, a little stronger on upward faces.
	float facing = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(1.0 - rim_width, 1.0, facing);
	vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float up = 0.6 + 0.4 * clamp(world_normal.y, 0.0, 1.0);
	EMISSION = rim_color.rgb * rim * rim_strength * up * mix(vec3(0.6), color.rgb + 0.4, 0.5)
		+ emission_color.rgb * emission_energy;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// Two soft toon steps: lit, and a brighter band facing the light (about
	// the energy of a plain Lambert, so scenes keep their brightness).
	float lit = smoothstep(-softness, softness, ndl - 0.02) * 0.55
		+ smoothstep(0.5 - softness, 0.5 + softness, ndl) * 0.3;
	lit *= ATTENUATION;
	// Lamps nearby light softly, so a face next to one never burns out.
	vec3 tone = vec3(lit * 0.65);
	if (LIGHT_IS_DIRECTIONAL) {
		// The sun's shadow side keeps a warm plum fill, never a dead grey.
		tone = mix(shadow_tint.rgb * shadow_strength, vec3(1.0), lit);
	}
	// Skin: warm light scattering just past the terminator.
	float scatter = skin_warmth * smoothstep(-0.45, 0.15, ndl) * (1.0 - smoothstep(0.15, 0.6, ndl));
	tone += vec3(0.9, 0.32, 0.22) * scatter * 0.35 * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION);
	vec3 added = LIGHT_COLOR / PI * tone;
	if (!LIGHT_IS_DIRECTIONAL) {
		// A strong lamp right beside a character adds only so much.
		added = min(added, vec3(0.35));
	}
	DIFFUSE_LIGHT += added;
	if (gloss > 0.0) {
		vec3 half_vector = normalize(VIEW + LIGHT);
		float spec = pow(max(dot(NORMAL, half_vector), 0.0), 60.0);
		SPECULAR_LIGHT += LIGHT_COLOR / PI * smoothstep(0.4, 0.55, spec) * gloss * ATTENUATION;
	}
}
