extends Node
## Phase 5 atmosphere, every emitter a light GPUParticles3D (cast_shadow
## OFF, unshaded billboard quads with the shared soft dot of spell_fx.gd,
## 18 to 35 particles each, no turbulence):
##   - golden pollen (35) drifting slowly up inside each skylight sunbeam
##     (SkylightSunbeams), fading in and out; it follows the beams as the
##     sun turns, and fades with them in the rain and at night;
##   - fireflies (24), warm amber and emerald, circling the Mother Tree, the
##     resonance geodes and the indoor pond (the emitter turns slowly with
##     local coordinates, so the dots orbit; brighter after dark);
##   - steam (18), soft translucent wisps rising over the copper alembic and
##     the herbal tea cart / infusion station;
##   - charm burst (20, one shot): a ring of rising rune sparkles where a
##     charm lands on a plant (Spells.cast calls charm_burst()).
## Added by RoomBuilder with every room; scans the pieces every 2 s and
## gives each one its emitter once (a child: it moves and goes with it).

const SPELL_FX := preload("res://scripts/objects/spell_fx.gd")
const POLLEN := "AtmoPollen"
const FIREFLIES := "AtmoFireflies"
const STEAM := "AtmoSteam"
## Pieces that get fireflies: script file -> [orbit radius, height].
const FIREFLY_HOSTS := {
	"mother_tree.gd": [1.3, 1.6], "resonance_geode.gd": [0.55, 0.6], "botanical_pond.gd": [1.1, 0.45],
}
## Pieces that steam: script or scene file -> height of the spout.
const STEAM_HOSTS := {"copper_alembic.gd": 1.05, "tea_cart.gd": 0.95, "infusion_station.gd": 1.0, "potion_infusion.tscn": 1.0}
const AMBER := Color(1.0, 0.72, 0.3)
const EMERALD := Color(0.35, 1.0, 0.55)

var _scan := 0.5
var _pollen: Array[GPUParticles3D] = []
var _fireflies: Array[GPUParticles3D] = []
var _beam_tick := 0.0

static var _dot_material: StandardMaterial3D
static var _steam_material: StandardMaterial3D


func _process(delta: float) -> void:
	for fly in _fireflies:
		if is_instance_valid(fly):
			fly.rotate_y(delta * 0.35)
	_beam_tick -= delta
	if _beam_tick <= 0.0:
		_beam_tick = 0.5
		_follow_beams()
	_scan -= delta
	if _scan > 0.0:
		return
	_scan = 2.0
	_fireflies = _fireflies.filter(func(f): return is_instance_valid(f))
	for node in get_tree().get_nodes_in_group("draggable"):
		if not (node is Node3D) or node.is_queued_for_deletion():
			continue
		var script_file := str(node.get_script().resource_path.get_file()) if node.get_script() else ""
		var scene_file: String = node.scene_file_path.get_file()
		# (A rebuilt room's new manager takes over the fireflies already there.)
		var existing := node.get_node_or_null(FIREFLIES) as GPUParticles3D
		if existing and not _fireflies.has(existing):
			_fireflies.append(existing)
		if FIREFLY_HOSTS.has(script_file) and existing == null:
			var spec: Array = FIREFLY_HOSTS[script_file]
			var fly := _make_fireflies(float(spec[0]))
			fly.position.y = float(spec[1])
			node.add_child(fly)
			_fireflies.append(fly)
		for key in STEAM_HOSTS:
			if (key == script_file or key == scene_file) and not node.has_node(STEAM):
				var steam := _make_steam()
				steam.position.y = float(STEAM_HOSTS[key])
				node.add_child(steam)
	# Fireflies glow brighter after dark.
	var night := _is_night()
	for fly in _fireflies:
		fly.amount_ratio = 1.0 if night else 0.55


func _is_night() -> bool:
	var weather := get_tree().get_first_node_in_group("weather")
	if weather and weather.has_method("is_night_time"):
		return weather.is_night_time() or int(weather.get("mode")) == 2
	return false


# ----------------------------------------------------------------- pollen --

## One pollen column per skylight beam, aligned with it (unscaled basis:
## the beam mesh is stretched along its Y axis to its length).
func _follow_beams() -> void:
	var builder := get_parent()
	var beams: Node = builder.get_node_or_null("SkylightSunbeams") if builder else null
	if beams == null:
		return
	var tubes := beams.find_children("*", "MeshInstance3D", false, false)
	while _pollen.size() < tubes.size():
		var p := _make_pollen()
		add_child(p)
		_pollen.append(p)
	for i in tubes.size():
		var tube := tubes[i] as MeshInstance3D
		var basis := tube.global_basis
		var length := basis.y.length()
		var radius := float((tube.mesh as CylinderMesh).bottom_radius) if tube.mesh is CylinderMesh else 0.8
		var up := basis.y.normalized()
		var side := basis.x.normalized()
		_pollen[i].global_transform = Transform3D(Basis(side, up, side.cross(up).normalized()), tube.global_position)
		var process := _pollen[i].process_material as ParticleProcessMaterial
		process.emission_box_extents = Vector3(radius * 0.45, length * 0.42, radius * 0.45)
		_pollen[i].visible = tube.visible
		# As many motes as the beam is bright (few in the rain, none at night).
		var shader: ShaderMaterial = null
		if tube.mesh is PrimitiveMesh:
			shader = (tube.mesh as PrimitiveMesh).material as ShaderMaterial
		var strength = shader.get_shader_parameter("intensity") if shader else null
		if strength != null:
			_pollen[i].amount_ratio = clampf(float(strength) / 0.14, 0.0, 1.0)


func _make_pollen() -> GPUParticles3D:
	var p := _emitter(35, 9.0)
	var process := p.process_material as ParticleProcessMaterial
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(0.4, 1.5, 0.4)
	process.direction = Vector3.UP
	process.spread = 25.0
	process.initial_velocity_min = 0.03
	process.initial_velocity_max = 0.08
	process.gravity = Vector3(0, 0.005, 0)
	process.damping_min = 0.01
	process.damping_max = 0.03
	process.scale_min = 0.6
	process.scale_max = 1.3
	process.color = Color(1.0, 0.85, 0.45)
	process.color_ramp = _fade(Color(1, 1, 1, 0.75))
	p.draw_pass_1 = _quad(0.022, _dot())
	p.visibility_aabb = AABB(Vector3(-2, -3, -2), Vector3(4, 6, 4))
	p.name = POLLEN
	return p


# -------------------------------------------------------------- fireflies --

static func _make_fireflies(radius: float) -> GPUParticles3D:
	var p := _emitter(24, 6.0)
	p.local_coords = true
	var process := p.process_material as ParticleProcessMaterial
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = radius
	process.emission_ring_inner_radius = radius * 0.6
	process.emission_ring_height = radius * 0.8
	process.direction = Vector3.UP
	process.spread = 180.0
	process.initial_velocity_min = 0.02
	process.initial_velocity_max = 0.07
	process.gravity = Vector3.ZERO
	process.damping_min = 0.02
	process.damping_max = 0.05
	process.scale_min = 0.7
	process.scale_max = 1.2
	# Each firefly amber or emerald (or in between), pulsing in and out.
	var tints := Gradient.new()
	tints.set_color(0, AMBER)
	tints.set_color(1, EMERALD)
	var initial := GradientTexture1D.new()
	initial.gradient = tints
	process.color_initial_ramp = initial
	var pulse := Gradient.new()
	pulse.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	pulse.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 1), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
	var fade := GradientTexture1D.new()
	fade.gradient = pulse
	process.color_ramp = fade
	p.draw_pass_1 = _quad(0.035, _dot())
	p.visibility_aabb = AABB(Vector3(-radius - 1, -1.5, -radius - 1), Vector3(radius * 2 + 2, 3, radius * 2 + 2))
	p.name = FIREFLIES
	return p


# ------------------------------------------------------------------ steam --

func _make_steam() -> GPUParticles3D:
	var p := _emitter(18, 3.2)
	var process := p.process_material as ParticleProcessMaterial
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.05
	process.direction = Vector3.UP
	process.spread = 12.0
	process.initial_velocity_min = 0.12
	process.initial_velocity_max = 0.22
	process.gravity = Vector3(0.02, 0.03, 0)
	process.damping_min = 0.02
	process.damping_max = 0.04
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.angular_velocity_min = -20.0
	process.angular_velocity_max = 20.0
	# Wisps swell as they rise and thin out.
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	var size := CurveTexture.new()
	size.curve = grow
	process.scale_curve = size
	process.color_ramp = _fade(Color(1, 1, 1, 0.32))
	p.draw_pass_1 = _quad(0.22, _steam())
	p.visibility_aabb = AABB(Vector3(-0.8, -0.2, -0.8), Vector3(1.6, 1.6, 1.6))
	p.name = STEAM
	return p


# ------------------------------------------------------------ charm burst --

## A ring of rune sparkles rising round the plant, then gone (one shot).
static func charm_burst(plant: Node3D) -> void:
	if plant == null or not plant.is_inside_tree():
		return
	var p := _emitter(20, 1.6)
	p.one_shot = true
	p.preprocess = 0.0
	p.explosiveness = 0.85
	var process := p.process_material as ParticleProcessMaterial
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = 0.38
	process.emission_ring_inner_radius = 0.32
	process.emission_ring_height = 0.02
	process.direction = Vector3.UP
	process.spread = 10.0
	process.initial_velocity_min = 0.5
	process.initial_velocity_max = 0.9
	process.gravity = Vector3(0, -0.25, 0)
	process.damping_min = 0.3
	process.damping_max = 0.6
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.color = Color(0.75, 0.6, 1.0)
	var tints := Gradient.new()
	tints.set_color(0, Color(0.7, 0.55, 1.0))
	tints.set_color(1, EMERALD)
	var initial := GradientTexture1D.new()
	initial.gradient = tints
	process.color_initial_ramp = initial
	process.color_ramp = _fade(Color(1, 1, 1, 1))
	p.draw_pass_1 = _quad(0.05, _dot())
	p.visibility_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2, 2.5, 2))
	p.name = "CharmBurst"
	plant.add_child(p)
	p.position.y = 0.05
	p.emitting = true
	p.finished.connect(p.queue_free)


# ---------------------------------------------------------------- helpers --

static func _emitter(amount: int, lifetime: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime * 0.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	p.process_material = ParticleProcessMaterial.new()
	return p


## Alpha 0 -> peak -> 0 over the particle's life (smooth fade in and out).
static func _fade(peak: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	g.colors = PackedColorArray([Color(peak, 0.0), peak, peak, Color(peak, 0.0)])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func _quad(size: float, material: Material) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = material
	return quad


## Additive glowing dot, tinted by the particle colour.
static func _dot() -> StandardMaterial3D:
	if _dot_material == null:
		_dot_material = StandardMaterial3D.new()
		_dot_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dot_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_dot_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dot_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_dot_material.vertex_color_use_as_albedo = true
		_dot_material.albedo_texture = SPELL_FX.soft_dot()
		_dot_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_dot_material.disable_receive_shadows = true
	return _dot_material


## Soft translucent wisp (normal alpha blend, not additive).
static func _steam() -> StandardMaterial3D:
	if _steam_material == null:
		_steam_material = StandardMaterial3D.new()
		_steam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_steam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_steam_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_steam_material.billboard_keep_scale = true
		_steam_material.vertex_color_use_as_albedo = true
		_steam_material.albedo_color = Color(0.96, 0.95, 0.92)
		_steam_material.albedo_texture = SPELL_FX.soft_dot()
		_steam_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_steam_material.disable_receive_shadows = true
	return _steam_material
