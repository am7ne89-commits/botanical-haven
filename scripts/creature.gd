extends Node3D
## One resident of the Magical Menagerie (Menagerie): its Blender model,
## wandering (walking with a little hop, or flying with a gentle bob), and
## every few seconds its job: it heads for a target, then works its magic
## there with a visible effect and a short floating word.
## Click it (layer 2) to see what it does. Built by Menagerie.

var kind := ""
var info := {}

var _model: Node3D
var _target := Vector3.ZERO
var _target_node: Node3D
var _job_timer := 6.0
var _wander_timer := 0.0
var _working := false
var _time := randf() * 10.0
var _wings: Node3D


func _ready() -> void:
	name = "Creature_" + kind
	add_to_group("menagerie_creature")
	var path := str(info.get("model", ""))
	if ResourceLoader.exists(path):
		_model = (load(path) as PackedScene).instantiate() as Node3D
		add_child(_model)
		var box := ModelLibrary._bounds(_model)
		var fit := float(info.get("height", 0.4)) / maxf(box.size.y, 0.001)
		_model.scale = Vector3.ONE * fit
		_model.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * fit
		_wings = _model.find_child("Wings", true, false) as Node3D
		for mesh in _model.find_children("*", "GeometryInstance3D", true, false):
			if float(info.get("height", 0.4)) < 0.5:
				(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Clickable (DragSnapController's pick ray, layer 2).
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	var h := float(info.get("height", 0.4))
	box_shape.size = Vector3(maxf(h * 0.8, 0.3), maxf(h, 0.3), maxf(h * 0.8, 0.3))
	shape.shape = box_shape
	shape.position.y = maxf(h, 0.3) * 0.5
	body.add_child(shape)
	body.set_script(preload("res://scripts/creature_click.gd"))
	add_child(body)
	if bool(info.get("flies", false)):
		var light := OmniLight3D.new()
		light.light_color = info.get("color", Color.WHITE)
		light.light_energy = 0.3
		light.omni_range = 1.2
		light.shadow_enabled = false
		light.position.y = 0.2
		add_child(light)
	global_position = _random_spot()
	_target = global_position
	_job_timer = randf_range(4.0, float(info.get("every", 20.0)))


func _manager() -> Node:
	return get_tree().get_first_node_in_group("plant_manager")


func _room() -> Node3D:
	return get_tree().get_first_node_in_group("room_builder") as Node3D


func _random_spot() -> Vector3:
	var builder := get_parent().get_parent() as Node3D
	var x0 := -3.0
	var z0 := -3.0
	var w := 6.0
	var d := 6.0
	if builder and builder.get("x_min") != null:
		x0 = float(builder.x_min)
		z0 = float(builder.z_min)
		w = float(builder.width)
		d = float(builder.depth)
	return Vector3(randf_range(x0 + 0.8, x0 + w - 0.8), 0.0, randf_range(z0 + 0.8, z0 + d - 0.8))


func _process(delta: float) -> void:
	_time += delta
	var flies := bool(info.get("flies", false))
	var here := Vector3(global_position.x, 0.0, global_position.z)
	var goal := Vector3(_target.x, 0.0, _target.z)
	var to := goal - here
	var speed := float(info.get("speed", 1.0))
	if to.length() > 0.08:
		var step := to.normalized() * minf(speed * delta, to.length())
		here += step
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), clampf(delta * 6.0, 0.0, 1.0))
	elif _working:
		_working = false
		_do_job()
	else:
		_wander_timer -= delta
		if _wander_timer <= 0.0:
			_wander_timer = randf_range(3.0, 7.0)
			_target = _random_spot()
	var height := 0.0
	if flies:
		height = (1.0 if to.length() > 0.08 else 0.85) + sin(_time * 2.2) * 0.08
	elif to.length() > 0.08 and float(info.get("height", 0.4)) < 0.5:
		height = absf(sin(_time * 9.0)) * 0.05  # little hops
	global_position = Vector3(here.x, lerpf(global_position.y, height, clampf(delta * 4.0, 0.0, 1.0)), here.z)
	if _wings:
		var beat := 0.5 + 0.5 * sin(_time * (14.0 if kind == "moth" else 5.0))
		_wings.scale = Vector3(lerpf(0.55 if kind == "moth" else 0.8, 1.0, beat), 1.0, 1.0)
	_job_timer -= delta
	if _job_timer <= 0.0 and not _working:
		_job_timer = float(info.get("every", 20.0))
		_start_job()


# ------------------------------------------------------------------ jobs ---

func _start_job() -> void:
	var manager := _manager()
	if manager == null:
		return
	var target: Node3D = null
	match kind:
		"dragon":
			target = _pick(manager, func(state: Dictionary): return float(state.get("shadow", 0.0)) * 2.0 + float(state.get("pests", 0.0)))
		"mandrake":
			target = _pick(manager, func(state: Dictionary): return 1.0 - float(state.get("health", 1.0)) + int(state.get("dead_leaves", 0)) * 0.15 - 0.25)
		"moth":
			target = _pick(manager, func(state: Dictionary): return 0.5 + float(state.get("growth", 0.0)) if int(state.get("stage", 3)) < 3 else -1.0)
		"golem":
			target = _pick(manager, func(state: Dictionary): return 0.5 - float(state.get("water", 1.0)))
		"owl":
			target = _owl_target(manager)
	if target == null:
		return
	_target_node = target
	var offset := Vector3(randf_range(-0.4, 0.4), 0.0, 0.55)
	_target = target.global_position + offset
	_working = true


## The plant scoring highest (score <= 0: nothing to do).
func _pick(manager: Node, score: Callable) -> Node3D:
	var best: Node3D = null
	var best_score := 0.0
	for plant in manager.plants():
		if not plant.is_inside_tree():
			continue
		var value: float = score.call(RoomState.plant(plant))
		if value > best_score:
			best_score = value
			best = plant
	return best


func _owl_target(manager: Node) -> Node3D:
	var counter := get_tree().get_first_node_in_group("counter_customers")
	if counter and counter.has_method("riddle_waiting") and counter.riddle_waiting():
		var wanted := str(counter.current.get("item", ""))
		for plant in manager.plants():
			if str(Catalog.by_scene(plant.scene_file_path).get("id", "")) == wanted:
				return plant
	if counter and not counter.current.is_empty() and is_instance_valid(counter.get("_npc")):
		return counter.get("_npc")
	return null


func _do_job() -> void:
	var plant := _target_node
	if not is_instance_valid(plant):
		return
	var magic := get_node_or_null("/root/NatureMagic")
	var manager := _manager()
	var tint: Color = info.get("color", Color.WHITE)
	match kind:
		"dragon":
			var state := RoomState.plant(plant)
			var outbreak := get_tree().get_first_node_in_group("shadow_outbreak")
			if outbreak and float(state.get("shadow", 0.0)) > 0.0:
				outbreak.purify(plant)
			state.pests = 0.0
			if manager:
				manager._show_pests(plant)
				manager._update_icons(plant)
			_fire(plant)
			_say(tr("Brûlés !"), Color("#FFB43A"))
		"mandrake":
			var state := RoomState.plant(plant)
			state.health = minf(1.0, float(state.get("health", 1.0)) + 0.3)
			state.soil = 1.0
			if int(state.get("dead_leaves", 0)) > 0:
				state.dead_leaves = 0
			if manager:
				manager._update_icons(plant)
			if magic:
				magic._glow(plant, Color(0.6, 1.0, 0.5), 1.6)
				magic._ring(plant.global_position, Color(0.55, 1.0, 0.45), 0.9)
			Sfx.play("rustle", -6.0, 1.3)
			_say(tr("Aaah… guérie !"), Color("#C8FF9A"))
		"moth":
			var state := RoomState.plant(plant)
			state.growth = minf(0.99, float(state.get("growth", 0.0)) + 0.3)
			if magic:
				magic._spray(plant.global_position + Vector3(0, 0.6, 0), Color(0.8, 0.88, 1.0), 0.35)
				magic.add_energy(3.0)
			_say(tr("Pollinisée ✦"), Color("#DDE6FF"))
		"golem":
			if manager:
				var watered := 0
				var plants: Array = manager.plants()
				plants.sort_custom(func(a, b): return float(RoomState.plant(a).get("water", 1.0)) < float(RoomState.plant(b).get("water", 1.0)))
				for p in plants:
					if watered >= 3 or float(RoomState.plant(p).get("water", 1.0)) > 0.5:
						break
					manager.water(p)
					watered += 1
				var coins := manager.get_node_or_null("Coins")
				if coins:
					for coin in coins.get_children():
						if coin is Node3D and coin.is_processing() and coin.get("value") != null:
							manager.collect(coin)
							coin.queue_free()
			if magic:
				magic._ring(global_position, Color(0.5, 0.85, 1.0), 1.6)
			_say(tr("Arrosées."), Color("#BCE6FF"))
		"owl":
			if plant.is_in_group("people"):
				var counter := get_tree().get_first_node_in_group("counter_customers")
				if counter and not counter.current.is_empty():
					counter.current.left = int(counter.current.left) + 8
				_say(tr("Hou… patience ♪"), Color("#DDE6FF"))
			else:
				if magic:
					magic._glow(plant, Color(0.7, 0.8, 1.0), 3.0)
					magic._ring(plant.global_position, Color(0.65, 0.75, 1.0), 1.0)
				_say(tr("Hou ? Celle-ci !"), Color("#DDE6FF"))
			Sfx.play("hoot", -6.0, 1.1)


## A gout of ember fire from the dragon's jaws to the plant.
func _fire(plant: Node3D) -> void:
	var flames := CPUParticles3D.new()
	flames.amount = 40
	flames.lifetime = 0.7
	flames.one_shot = true
	flames.explosiveness = 0.3
	flames.local_coords = false
	var from := global_position + global_basis.z * 0.35 + Vector3(0, float(info.get("height", 0.8)) * 0.8, 0)
	var to := plant.global_position + Vector3(0, 0.35, 0)
	flames.direction = (to - from).normalized()
	flames.spread = 12.0
	flames.initial_velocity_min = from.distance_to(to) * 1.6
	flames.initial_velocity_max = from.distance_to(to) * 2.0
	flames.gravity = Vector3(0, 0.6, 0)
	flames.scale_amount_min = 0.8
	flames.scale_amount_max = 1.8
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.35, 1.0))
	ramp.set_color(1, Color(0.6, 0.1, 0.02, 0.0))
	flames.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = preload("res://scripts/objects/spell_fx.gd").soft_dot()
	quad.material = material
	flames.mesh = quad
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(flames)
	flames.global_position = from
	flames.emitting = true
	get_tree().create_timer(2.0).timeout.connect(flames.queue_free)
	Sfx.play("chord", -12.0, 0.6)


func _say(text: String, colour: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 40
	label.pixel_size = 0.004
	label.outline_size = 10
	label.modulate = colour
	label.outline_modulate = Color("#2B2620")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.set_meta("hud_keep", true)
	get_tree().current_scene.add_child(label)
	label.global_position = global_position + Vector3(0, float(info.get("height", 0.4)) + 0.35, 0)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "global_position:y", label.global_position.y + 0.4, 2.2)
	tween.tween_property(label, "modulate:a", 0.0, 2.2).set_delay(0.8)
	tween.chain().tween_callback(label.queue_free)


func describe() -> void:
	_say("%s\n%s" % [tr(str(info.get("name", ""))), tr(str(info.get("job", "")))], Color("#F6EFE2"))
	var juice := get_node_or_null("/root/Juice")
	if juice:
		juice.glow(self, info.get("color", Color.WHITE), 1.0)
