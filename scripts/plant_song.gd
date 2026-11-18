class_name PlantSong
## Musical Plant Care: the botanical hand chime (hand_chime, model_prop
## action "sing"). A click plays a few soft notes; the plants within reach
## sway in rhythm, a green-and-gold musical halo rises from them, and they
## grow 25 % faster for the rest of the day ("sung_day" in their stats).

const REACH := 2.6
const NOTES := [1.0, 1.26, 1.5, 1.68, 2.0]
const BOOST := 1.25


static func _today(tree: SceneTree) -> int:
	var calendar := tree.get_first_node_in_group("event_manager")
	return int(calendar.day) if calendar else 0


static func growth_factor(plant: Node, state: Dictionary) -> float:
	return BOOST if int(state.get("sung_day", -1)) == _today(plant.get_tree()) else 1.0


## Plays the chime at `source`; returns how many plants listened.
static func play(source: Node3D) -> int:
	var tree := source.get_tree()
	for i in NOTES.size():
		tree.create_timer(i * 0.28).timeout.connect(func(): Sfx.play("sparkle", -8.0, float(NOTES[i]) * 0.9))
	var today := _today(tree)
	var count := 0
	for node in tree.get_nodes_in_group("draggable"):
		if not (node is Node3D) or not Catalog.is_plant(node) or not node.is_inside_tree():
			continue
		if node.global_position.distance_to(source.global_position) > REACH:
			continue
		count += 1
		RoomState.plant(node).sung_day = today
		_sway(node)
		_halo(node)
	return count


static func _sway(plant: Node3D) -> void:
	var base := plant.rotation
	var tween := plant.create_tween()
	for i in 4:
		tween.tween_property(plant, "rotation:z", base.z + 0.07, 0.14).set_trans(Tween.TRANS_SINE)
		tween.tween_property(plant, "rotation:z", base.z - 0.07, 0.14).set_trans(Tween.TRANS_SINE)
	tween.tween_property(plant, "rotation:z", base.z, 0.14)


## Little notes and a soft glow rising from the plant.
static func _halo(plant: Node3D) -> void:
	for i in 3:
		var note := Label3D.new()
		note.text = ["♪", "♫", "♬"][i]
		note.font_size = 64
		note.pixel_size = 0.004
		note.outline_size = 10
		note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		note.no_depth_test = true
		note.modulate = Color(0.55, 1.0, 0.55) if i % 2 == 0 else Color(1.0, 0.85, 0.4)
		note.position = Vector3(randf_range(-0.2, 0.2), 0.5, randf_range(-0.2, 0.2))
		plant.add_child(note)
		var tween := note.create_tween().set_parallel()
		tween.tween_property(note, "position:y", 1.3, 1.6).set_delay(i * 0.25)
		tween.tween_property(note, "modulate:a", 0.0, 1.6).set_delay(i * 0.25)
		tween.chain().tween_callback(note.queue_free)
	var light := OmniLight3D.new()
	light.light_color = Color(0.7, 1.0, 0.55)
	light.light_energy = 0.0
	light.omni_range = 1.2
	light.shadow_enabled = false
	light.position.y = 0.5
	plant.add_child(light)
	var glow := light.create_tween()
	glow.tween_property(light, "light_energy", 0.9, 0.4)
	glow.tween_property(light, "light_energy", 0.0, 1.2)
	glow.tween_callback(light.queue_free)
