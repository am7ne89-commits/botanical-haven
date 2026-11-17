extends StaticBody3D
## The botanist's table (Table de Botaniste). Put two different plants on
## its top and click the table to cross them: a swirl of glowing particles
## and a flash, the two parents fade away, and a hybrid grows in their place
## with a colour neither parent had (see hybrid_plant.gd). Every hybrid is
## announced on EventBus.hybrid_created (achievements count them).

const HYBRID_SCENE := preload("res://scenes/plants/hybrid.tscn")
## Special pairings with their own name and look (either order). Every other
## pair gives a blended name and a colour of its own.
##   hue, sat, val: the foliage colour; glow: how much it shines.
const RECIPES := {
	"cactus+orchid": {"name": "Cactus doré", "hue": 0.12, "sat": 0.75, "val": 0.95, "glow": 1.2},
	"fern+orchid": {"name": "Fleur néon", "hue": 0.86, "sat": 0.9, "val": 1.0, "glow": 2.2},
	"monstera+palm": {"name": "Monstera royale", "hue": 0.4, "sat": 0.7, "val": 0.55, "glow": 0.4},
	"bonsai+string_of_hearts": {"name": "Bonsaï cœur", "hue": 0.95, "sat": 0.5, "val": 0.85, "glow": 0.6},
	"bamboo+fern": {"name": "Bambou de jade", "hue": 0.45, "sat": 0.6, "val": 0.8, "glow": 0.8},
	"cactus+mini_cactus": {"name": "Cactus lunaire", "hue": 0.6, "sat": 0.35, "val": 0.95, "glow": 1.0},
	"monstera+orchid": {"name": "Monstera aurore", "hue": 0.03, "sat": 0.6, "val": 0.9, "glow": 0.9},
}
## Half the table top, in its own space.
const TOP_HALF := Vector2(0.78, 0.43)
const TOP_HEIGHT := 0.8

var _busy := false
var _pestle: Node3D
var _mortar_fill: StandardMaterial3D


func _ready() -> void:
	_build_craft_props()


## Mortar and pestle, a rack of small glass vials along the back edge, and
## recipe cards on the lower shelf (decoration only, the top stays free).
func _build_craft_props() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.62, 0.6, 0.56)
	stone.roughness = 0.75
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.35, 0.22)
	wood.roughness = 0.45
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.9, 0.97, 1.0, 0.25)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.95, 0.9, 0.78)
	paper.roughness = 0.9
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.45, 0.55, 0.42)
	var top := TOP_HEIGHT
	# Mortar and pestle (back left).
	_prop(_cyl(0.07, 0.05, 0.07), stone, Vector3(-0.6, top + 0.035, -0.32))
	_mortar_fill = _tinted(Color(0.35, 0.5, 0.3))
	_mortar_fill.emission_enabled = true
	_mortar_fill.emission = Color(0.35, 0.5, 0.3)
	_mortar_fill.emission_energy_multiplier = 0.0
	_prop(_cyl(0.055, 0.055, 0.005), _mortar_fill, Vector3(-0.6, top + 0.068, -0.32))
	# The pestle swings around a pivot in the bowl when grinding.
	_pestle = Node3D.new()
	_pestle.position = Vector3(-0.6, top + 0.06, -0.32)
	add_child(_pestle)
	var pestle := _prop(_cyl(0.012, 0.018, 0.16), stone, Vector3(0.03, 0.05, 0))
	pestle.rotation.z = -0.5
	pestle.reparent(_pestle, false)
	# Vial rack with five little vials (back middle).
	_prop(_box_mesh(Vector3(0.3, 0.03, 0.06)), wood, Vector3(0.05, top + 0.015, -0.34))
	var liquids := [Color(0.61, 0.69, 0.57), Color(0.72, 0.64, 0.81), Color(0.95, 0.78, 0.38), Color(0.55, 0.78, 0.8), Color(0.9, 0.6, 0.7)]
	for i in liquids.size():
		var at := Vector3(-0.07 + i * 0.06, top + 0.03, -0.34)
		var liquid := StandardMaterial3D.new()
		liquid.albedo_color = liquids[i]
		liquid.emission_enabled = true
		liquid.emission = liquids[i]
		liquid.emission_energy_multiplier = 0.8
		_prop(_cyl(0.011, 0.011, 0.05), liquid, at + Vector3(0, 0.025, 0))
		var vial := _prop(_cyl(0.014, 0.014, 0.09), glass, at + Vector3(0, 0.045, 0))
		vial.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_prop(_cyl(0.012, 0.012, 0.015), wood, at + Vector3(0, 0.097, 0))
	add_child(MagicSparkles.make(Vector3(0.35, 0.2, 0.12), Vector3(0.05, top + 0.2, -0.34), 5))
	# Recipe cards and a small recipe book on the lower shelf.
	for i in 3:
		var card := _prop(_box_mesh(Vector3(0.18, 0.003, 0.13)), paper, Vector3(0.1 + i * 0.05, 0.245 + i * 0.004, 0.18 - i * 0.02))
		card.rotation.y = -0.2 + i * 0.15
		var line := _prop(_box_mesh(Vector3(0.12, 0.002, 0.015)), ink, Vector3(0, 0.003, -0.03))
		line.reparent(card, false)
	_prop(_box_mesh(Vector3(0.16, 0.05, 0.22)), _tinted(Color(0.42, 0.32, 0.52)), Vector3(0.45, 0.27, 0.2)).rotation.y = 0.3
	# The big recipe grimoire, open on a lectern at the back right.
	var lectern := Node3D.new()
	lectern.position = Vector3(0.55, top, -0.3)
	lectern.rotation.y = -0.25
	add_child(lectern)
	var stand := _prop(_box_mesh(Vector3(0.26, 0.05, 0.16)), wood, Vector3(0, 0.025, 0))
	stand.reparent(lectern, false)
	var cover_material := _tinted(Color(0.38, 0.16, 0.12))
	for side in [-1, 1]:
		var cover := _prop(_box_mesh(Vector3(0.18, 0.012, 0.25)), cover_material, Vector3(side * 0.09, 0.07, 0))
		cover.rotation.z = side * -0.16
		cover.reparent(lectern, false)
		var pages := _prop(_box_mesh(Vector3(0.165, 0.02, 0.23)), paper, Vector3(side * 0.085, 0.082, 0))
		pages.rotation.z = side * -0.16
		pages.reparent(lectern, false)
		for line in 4:
			var text := _prop(_box_mesh(Vector3(0.11, 0.002, 0.01)), ink, Vector3(side * 0.085, 0.094 + (0.006 if side < 0 else -0.006), -0.07 + line * 0.035))
			text.rotation.z = side * -0.16
			text.reparent(lectern, false)
	var ribbon := _prop(_box_mesh(Vector3(0.012, 0.002, 0.16)), _tinted(Color(0.7, 0.55, 0.2)), Vector3(0, 0.09, 0.12))
	ribbon.reparent(lectern, false)
	var glow := MagicSparkles.make(Vector3(0.3, 0.12, 0.2), Vector3(0, 0.16, 0), 5)
	lectern.add_child(glow)


## Grinding animation at the mortar: the pestle circles, the paste in the
## bowl takes the potion's colour and glows, then a puff of sparkles.
func grind(color: Color) -> void:
	if _pestle == null:
		return
	_mortar_fill.albedo_color = color
	_mortar_fill.emission = color
	var tween := create_tween()
	for i in 4:
		tween.tween_property(_pestle, "rotation:y", _pestle.rotation.y + TAU * (i + 1), 0.3)
	tween.parallel().tween_property(_mortar_fill, "emission_energy_multiplier", 1.6, 1.2)
	tween.tween_callback(func():
		var puff := MagicSparkles.make(Vector3(0.2, 0.25, 0.2), _pestle.position + Vector3(0, 0.15, 0), 14)
		add_child(puff)
		get_tree().create_timer(3.0).timeout.connect(puff.queue_free))
	tween.tween_property(_mortar_fill, "emission_energy_multiplier", 0.2, 1.5)


func _tinted(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	return material


func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	return mesh


func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _prop(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
	return instance


func interact() -> void:
	if _busy:
		return
	var parents := _plants_on_top()
	if parents.size() < 2:
		# No pair to cross: the workbench opens for brewing remedies.
		EventBus.interaction.emit(self, "workbench")
		return
	var a: Node3D = parents[0]
	var b: Node3D = null
	var a_id: String = Catalog.by_scene(a.scene_file_path).get("id", "")
	for other in parents.slice(1):
		if Catalog.by_scene(other.scene_file_path).get("id", "") != a_id:
			b = other
			break
	if b == null:
		_say("Il faut deux espèces différentes pour un croisement.")
		return
	_cross(a, b)


## Plants (not hybrids) standing on the table top.
func _plants_on_top() -> Array:
	var found := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if not (node is Node3D) or node == self or not Catalog.is_plant(node) or node.has_method("base_income"):
			continue
		var local: Vector3 = global_transform.affine_inverse() * node.global_position
		if absf(local.x) <= TOP_HALF.x and absf(local.z) <= TOP_HALF.y and absf(local.y - TOP_HEIGHT) < 0.25:
			found.append(node)
	return found


func _cross(a: Node3D, b: Node3D) -> void:
	_busy = true
	var a_item := Catalog.by_scene(a.scene_file_path)
	var b_item := Catalog.by_scene(b.scene_file_path)
	var plant_parent: Node = a.get_parent()
	var spot := (a.global_position + b.global_position) * 0.5
	spot.y = global_position.y + TOP_HEIGHT
	var hue := fposmod(hash(str(a_item.id) + str(b_item.id)) / 1000.0, 1.0)
	var info := {"a": a_item.id, "b": b_item.id, "hue": hue,
		"name": preload("res://scripts/objects/hybrid_plant.gd").blend_name(a_item.name, b_item.name)}
	var pair := [str(a_item.id), str(b_item.id)]
	pair.sort()
	var recipe: Dictionary = RECIPES.get("+".join(pair), {})
	for key in recipe:
		info[key] = recipe[key]
	_burst(spot + Vector3(0, 0.3, 0), Color.from_hsv(hue, 0.5, 1.0))
	# The parents shrink away into the light.
	for parent in [a, b]:
		var tween: Tween = parent.create_tween()
		tween.tween_property(parent, "scale", Vector3.ONE * 0.01, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tween.tween_callback(parent.queue_free)
	await get_tree().create_timer(0.9).timeout
	# The new hybrid shows on the table for a moment, then goes to the
	# inventory (Plantes tab) with its own colour and name.
	var hybrid := HYBRID_SCENE.instantiate() as Node3D
	hybrid.set_state(info)
	plant_parent.add_child(hybrid)
	hybrid.global_position = spot
	hybrid.remove_from_group("draggable")
	hybrid.scale = Vector3.ONE * 0.01
	var grow := hybrid.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	grow.tween_property(hybrid, "scale", Vector3.ONE, 1.1)
	grow.tween_interval(1.4)
	grow.tween_property(hybrid, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	grow.tween_callback(hybrid.queue_free)
	var economy := get_tree().get_first_node_in_group("economy")
	if economy:
		economy.add_hybrid(info)
	var known: bool = _is_known(str(info.name))
	_say(("Nouvelle recette : %s !" if not known else "Croisement réussi : %s !") % hybrid.display_name() + "\n(dans l'inventaire)")
	EventBus.hybrid_created.emit(hybrid, info)
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()
	_busy = false


## Whether this hybrid was made before (achievements keep the recipes).
func _is_known(hybrid_name: String) -> bool:
	var achievements := get_tree().get_first_node_in_group("achievements")
	if achievements == null:
		return false
	for entry in achievements.hybrids:
		if str(entry.get("name", "")) == hybrid_name:
			return true
	return false


## Glowing motes swirling up, and a soft flash.
func _burst(at: Vector3, color: Color) -> void:
	var particles := GPUParticles3D.new()
	particles.amount = 70
	particles.lifetime = 1.4
	particles.one_shot = true
	particles.explosiveness = 0.75
	particles.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.25
	process.direction = Vector3.UP
	process.spread = 80.0
	process.initial_velocity_min = 0.4
	process.initial_velocity_max = 1.2
	process.orbit_velocity_min = 0.4
	process.orbit_velocity_max = 0.8
	process.gravity = Vector3(0, 0.3, 0)
	process.damping_min = 0.8
	process.damping_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	particles.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.05, 0.05)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.vertex_color_use_as_albedo = true
	glow.albedo_color = color.lightened(0.3)
	glow.emission_enabled = true
	glow.emission = color
	glow.emission_energy_multiplier = 3.0
	quad.material = glow
	particles.draw_pass_1 = quad
	get_parent().add_child(particles)
	particles.global_position = at
	particles.emitting = true
	var flash := OmniLight3D.new()
	flash.light_color = color
	flash.omni_range = 2.5
	flash.light_energy = 0.0
	get_parent().add_child(flash)
	flash.global_position = at
	var tween := flash.create_tween()
	tween.tween_property(flash, "light_energy", 3.0, 0.25)
	tween.tween_property(flash, "light_energy", 0.0, 0.9)
	tween.tween_callback(flash.queue_free)
	get_tree().create_timer(2.5).timeout.connect(particles.queue_free)


## A floating line of text above the table.
func _say(text: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 40
	label.pixel_size = 0.005
	label.outline_size = 10
	label.modulate = Color(0.32, 0.25, 0.18)
	label.outline_modulate = Color(1, 0.97, 0.9)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.width = 900
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	label.position = Vector3(0, 1.7, 0)
	var tween := label.create_tween()
	tween.tween_interval(2.6)
	tween.tween_property(label, "modulate:a", 0.0, 0.5)
	tween.tween_callback(label.queue_free)
