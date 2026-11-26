class_name GraphicsQuality
extends Node
## The "Qualité graphique" setting: Basse, Moyenne or Haute. It turns the
## expensive effects on or off for the whole game. Moyenne keeps the look
## but drops what costs most on integrated graphics (ambient occlusion,
## screen-space reflections, indirect light, volumetric fog, MSAA); Basse
## also renders the 3D at a lower resolution and drops the glow and the
## tilt-shift; Haute turns everything on. Without a saved choice,
## integrated Intel graphics start on Basse, everything else on Moyenne.
## The "Next-Gen Cozy" look, on every level, tuned for Intel UHD (Phase 1
## lighting): ACES (exposure 1.03, white 6), a warm afternoon sun 38 degrees
## high with two-split soft shadows on a 1024 map, a subtle glow on
## emissive things only, a warm colour grade (blue-emerald shadows, golden
## highlights). Fake additive sunbeams under the glass roof
## (SkylightSunbeams) replace the volumetric fog; SSAO only in Haute, at
## its lowest quality; no SSR, SDFGI, volumetric fog or depth of field.

const LEVELS := ["low", "medium", "high"]
## The sun's height above the horizon (Phase 1 lighting).
const SUN_HEIGHT_DEGREES := 38.0
const NAMES := {"low": "Basse", "medium": "Moyenne", "high": "Haute"}

signal changed(level: String)

@export var environment: WorldEnvironment
## The tilt-shift overlay (screen blur, costly on weak GPUs).
@export var diorama_overlay: CanvasItem


static func level() -> String:
	var value := str(GameSettings.get_value("graphics_quality", _default_level()))
	return value if value in LEVELS else "medium"


## Until the player picks one: Basse on integrated Intel graphics (measured
## 60 FPS there, against about 30 in Moyenne and 18 in Haute), else Moyenne.
static func _default_level() -> String:
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	return "low" if adapter.contains("intel") else "medium"


## How much of the decorative grass and flowers to draw (Surroundings).
static func density() -> float:
	return {"low": 0.25, "medium": 0.5, "high": 1.0}[level()]


func _ready() -> void:
	add_to_group("graphics_quality")
	# Phase 5: only the sun casts shadows (ShadowAudit).
	var audit: Node = preload("res://scripts/shadow_audit.gd").new()
	audit.name = "ShadowAudit"
	add_child(audit)
	apply()
	print("✅ Refonte graphique activée sur la scène principale")
	print("   (%s · qualité %s · %s)" % [get_tree().current_scene.scene_file_path if get_tree().current_scene else "?", level(),
		RenderingServer.get_current_rendering_method()])


func cycle() -> void:
	var next: String = LEVELS[(LEVELS.find(level()) + 1) % LEVELS.size()]
	GameSettings.set_value("graphics_quality", next)
	apply()
	# The decor's grass density follows.
	get_tree().call_group("surroundings", "rebuild")


## The "Next-Gen Cozy" environment (ACES, warm grade, SSAO, sun rays in
## the volumetric fog, restrained glow) on any Environment: the shop's
## (apply) and the intro's own (IntroSequence), for the quality level given.
static func style_environment(env: Environment, current: String) -> void:
	var high := current == "high"
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	# Phase 1 (Intel UHD budget): no screen-space reflections, no SDFGI,
	# no volumetric fog (the sunbeams are fake additive meshes,
	# SkylightSunbeams), no bounce light.
	env.ssr_enabled = false
	env.sdfgi_enabled = false
	env.ssil_enabled = false
	# Ambient occlusion: off in Basse and Moyenne; in Haute only, at the
	# very lowest quality and half resolution (Forward+ only).
	env.ssao_enabled = forward and high
	if forward:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, true, 0.5, 2, 50.0, 300.0)
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.35
	env.ssao_power = 1.5
	env.ssao_detail = 0.5
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.98
	env.ssao_light_affect = 0.1
	env.ssao_ao_channel_affect = 0.0
	# ACES: deep, filmic contrast with gentle highlights.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.03
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.03
	env.adjustment_brightness = 1.0
	# The warm grade: blue-emerald in the shadows, golden in the lights.
	env.adjustment_color_correction = _grade()
	# A subtle glow that only what really shines reaches (emissive magic
	# plants, lanterns, bulbs: above 1.25 in HDR, no bloom of the rest).
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 0.8
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.volumetric_fog_enabled = false


## The colour grade: the screen's brightness mapped to a colour, from deep
## blue-emerald shadows to warm golden highlights.
static var _grade_texture: GradientTexture1D


static func _grade() -> GradientTexture1D:
	if _grade_texture == null:
		var g := Gradient.new()
		g.set_color(0, Color(0.0, 0.015, 0.025))
		g.set_color(1, Color(1.0, 0.97, 0.9))
		g.add_point(0.18, Color(0.13, 0.19, 0.2))
		g.add_point(0.45, Color(0.45, 0.47, 0.45))
		g.add_point(0.75, Color(0.8, 0.75, 0.64))
		_grade_texture = GradientTexture1D.new()
		_grade_texture.gradient = g
		_grade_texture.width = 256
	return _grade_texture


## A soft warm rim light from behind the scene (towards the camera), so
## characters and creatures get a bright edge and real depth. No shadows.
func _ensure_rim_light() -> void:
	if environment == null or environment.get_parent() == null:
		return
	var parent := environment.get_parent()
	if parent.has_node("RimLight"):
		return
	var rim := DirectionalLight3D.new()
	rim.name = "RimLight"
	rim.light_color = Color(1.0, 0.8, 0.55)
	rim.light_energy = 0.35
	rim.light_specular = 0.6
	rim.shadow_enabled = false
	rim.light_volumetric_fog_energy = 0.0
	# Shines from the far side of the room towards the isometric camera.
	rim.transform = Transform3D(Basis.looking_at(Vector3(8, -6, 8).normalized(), Vector3.UP), Vector3(-4, 6, -4))
	parent.add_child.call_deferred(rim)


func apply() -> void:
	var current := level()
	var high := current == "high"
	var low := current == "low"
	var viewport := get_viewport()
	# Light FXAA everywhere (MSAA is too heavy for integrated graphics).
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	# FXAA exists only in Forward+ / Mobile (not in the Compatibility renderer).
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	# Forward+: AMD FSR upscaling renders the 3D a little smaller and sharpens
	# it back (Basse 75 %, Moyenne 85 %, Haute full size).
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		viewport.scaling_3d_scale = 0.75 if low else (1.0 if high else 0.85)
	else:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		viewport.scaling_3d_scale = 0.75 if low else 1.0
	# Soft Medium (PCF) shadows in Haute, Soft Low in Moyenne, hard in Basse.
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if high else (RenderingServer.SHADOW_QUALITY_HARD if low else RenderingServer.SHADOW_QUALITY_SOFT_LOW))
	RenderingServer.positional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if high else RenderingServer.SHADOW_QUALITY_HARD)
	# Sun shadow map about 1024 (2048 in Haute), two PSSM splits.
	RenderingServer.directional_shadow_atlas_set_size(2048 if high else 1024, true)
	# Crisp, economical sun shadows: only as far as the shop reaches.
	var sun := get_tree().current_scene.find_child("SunLight", true, false) as DirectionalLight3D if get_tree().current_scene else null
	if sun:
		sun.directional_shadow_max_distance = 26.0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		# Golden sun through the glass: crisp near the objects, soft edges,
		# no acne nor peter-panning (bias tuned for the shop's scale).
		sun.light_color = Color(1.0, 0.82, 0.58)
		sun.shadow_enabled = true
		sun.shadow_bias = 0.02
		sun.shadow_normal_bias = 1.0
		sun.shadow_blur = 1.6 if not low else 1.2
		sun.shadow_opacity = 0.85
		sun.light_volumetric_fog_energy = 0.0
		# Warm afternoon sun about 38 degrees high through the glass roof
		# (the weather only turns its heading through the day).
		sun.rotation.x = deg_to_rad(-SUN_HEIGHT_DEGREES)
	# The fill light brightens the shade but stays out of the fog.
	var fill := get_tree().current_scene.find_child("FillLight", true, false) as DirectionalLight3D if get_tree().current_scene else null
	if fill:
		fill.light_volumetric_fog_energy = 0.0
		fill.light_color = Color(0.82, 0.9, 1.0)
	if environment and environment.environment:
		var env := environment.environment
		style_environment(env, current)
		get_tree().call_group("window_fog", "refresh_fog")
	# The game camera's light depth of field (CameraRig): a cheap, small
	# blur in Basse, smoother above.
	RenderingServer.camera_attributes_set_dof_blur_quality(
		RenderingServer.DOF_BLUR_QUALITY_MEDIUM if high else (RenderingServer.DOF_BLUR_QUALITY_VERY_LOW if low else RenderingServer.DOF_BLUR_QUALITY_LOW), not low)
	RenderingServer.camera_attributes_set_dof_blur_bokeh_shape(RenderingServer.DOF_BOKEH_CIRCLE)
	_ensure_rim_light()
	if diorama_overlay:
		diorama_overlay.visible = GameSettings.diorama_effect() and not low
	changed.emit(current)
