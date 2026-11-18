class_name GrowthStages
## Dynamic Growth & Blooming for the star plants (Monstera, Fougère Étoilée,
## Arbre à Cristaux): three Blender models per plant
## (assets/models/plants/stages/<id>_0/1/2.glb: juvenile with rolled-up
## leaves, ample mature foliage, enchanted bloom with glowing petals and
## golden stamens). The plant's growth stage picks the model (Bébé and
## Croissance: juvenile, Adulte: mature, Floraison: bloom); a stage change
## plays the metamorphosis: the old model sinks away, the new one rises
## with its leaves unfurling ("Foliage") and its flowers opening ("Blooms"),
## a burst of golden sparkles and a botanical harp arpeggio.
## Watering one of them nudges it on (PlantManager).

const PLANTS := ["monstera", "star_fern", "crystal_tree"]
const MODEL_STAGE := [0, 0, 1, 2]
## The models are made at their real size: no extra stage scaling.
const STAGE_SCALE := [0.85, 1.0, 1.0, 1.0]
const HARP := "res://assets/audio/harp_bloom.wav"


static func is_staged(plant: Node) -> bool:
	return PLANTS.has(str(Catalog.by_scene(plant.scene_file_path).get("id", "")))


static func path(id: String, model_stage: int) -> String:
	return "res://assets/models/plants/stages/%s_%d.glb" % [id, model_stage]


## Shows the model of the plant's stage; animated when it changes in play.
## False when the plant has no staged models.
static func apply(plant: Node3D, stage: int, animate: bool) -> bool:
	var id := str(Catalog.by_scene(plant.scene_file_path).get("id", ""))
	if not PLANTS.has(id):
		return false
	var k: int = MODEL_STAGE[clampi(stage, 0, 3)]
	var file := path(id, k)
	if not ResourceLoader.exists(file):
		return false
	if int(plant.get_meta("_stage_model", -1)) == k and plant.has_node("Model"):
		return true
	var old := plant.get_node_or_null("Model") as Node3D
	var model := (load(file) as PackedScene).instantiate() as Node3D
	model.set_meta("model_id", id)
	model.set_meta("base_position", Vector3.ZERO)
	# The drawn stand-in (if any) stays hidden behind the model.
	for child in plant.get_children():
		if child is GeometryInstance3D and not (child is GPUParticles3D or child is CPUParticles3D or child is Label3D):
			child.visible = false
	if old:
		old.name = "ModelOld"
		if animate:
			var sink := old.create_tween().set_trans(Tween.TRANS_SINE)
			sink.tween_property(old, "scale", Vector3(1.05, 0.2, 1.05), 0.35)
			sink.tween_callback(old.queue_free)
		else:
			plant.remove_child(old)
			old.queue_free()
	model.name = "Model"
	plant.add_child(model)
	plant.set_meta("_stage_model", k)
	# Its variant colours, pot and charm on the new model too.
	PlantVariants.apply(plant)
	PotWorkshop.apply(plant)
	if animate:
		_metamorphosis(plant, model)
	return true


static func _metamorphosis(plant: Node3D, model: Node3D) -> void:
	model.scale = Vector3(0.6, 0.25, 0.6)
	var rise := model.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	rise.tween_interval(0.25)
	rise.tween_property(model, "scale", Vector3.ONE, 1.1)
	var foliage := model.find_child("Foliage", true, false) as Node3D
	if foliage:
		# The leaves unfurl: they start folded in and tilted, then open.
		foliage.scale = Vector3(0.4, 0.4, 0.4)
		foliage.rotation.x = -0.5
		var unfurl := foliage.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		unfurl.tween_property(foliage, "scale", Vector3.ONE, 1.3).set_delay(0.35)
		unfurl.tween_property(foliage, "rotation:x", 0.0, 1.3).set_delay(0.35)
	var blooms := model.find_child("Blooms", true, false) as Node3D
	if blooms:
		blooms.scale = Vector3.ONE * 0.01
		blooms.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(blooms, "scale", Vector3.ONE, 0.9).set_delay(1.1)
	_sparkles(plant)
	var tree := plant.get_tree()
	if tree and ResourceLoader.exists(HARP):
		var player := AudioStreamPlayer3D.new()
		player.stream = load(HARP)
		player.unit_size = 8.0
		player.volume_db = -4.0 + GameSettings.effects_db()
		plant.add_child(player)
		player.play()
		player.finished.connect(player.queue_free)


## A spiral of golden sparkles rising around the plant.
static func _sparkles(plant: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 40
	p.lifetime = 1.8
	p.explosiveness = 0.5
	p.position = Vector3(0, 0.25, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.35
	p.emission_ring_inner_radius = 0.25
	p.emission_ring_height = 0.05
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 0.8
	p.orbit_velocity_min = 0.3
	p.orbit_velocity_max = 0.6
	p.gravity = Vector3(0, -0.1, 0)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.2))
	curve.add_point(Vector2(0.3, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.85, 0.45)
	quad.material = m
	p.mesh = quad
	plant.add_child(p)
	p.emitting = true
	plant.get_tree().create_timer(2.5).timeout.connect(p.queue_free)
