class_name ModelLibrary
## Real 3D models (.glb / .gltf, or a .tscn wrapping one) replace the
## shapes built in code, without touching any scene. Each object has a
## model id; drop a file named after it in one of the folders and it is
## used the next time the object appears:
##   res://assets/models/furniture/   catalogue furniture and decor (by item id)
##   res://assets/models/props/       shop props (wizard_station, lounge...)
##   res://assets/models/potions/     potion items (potion_luck...)
##   res://assets/models/plants/      plants and magical flora (by item id)
##   res://assets/models/creatures/   customers (creature_cat, creature_goblin,
##                                    creature_dragon...) and staff (npc_seller,
##                                    npc_manager, npc_elite_wizard)
## Optional fine-tuning per id in res://assets/models/models.json:
##   {"wizard_station": {"scale": 1.0, "offset": [0, 0, 0], "yaw": 0, "fit": false}}
## Also: "hide": ["Node", ...] hides parts of the model (a knight's sword),
## "tint": [r, g, b] colours it (one bottle model for every potion colour),
## "glow": energy makes it shine, "keep": ["Pot", ...] leaves code-built
## parts visible, "fit_size": [x, z] fits it to that size,
## "anims": {"idle": "Idle", "walk": "Walking_A", "sit": "Sit_Chair_Idle"}
## picks the animations, "sit_offset" [x, y, z] (or one per seat kind:
## stool, desk, sofa, chair) moves a seated character's model onto the seat, "character_scale" sizes a character.
## By default a model is scaled to fit the object's footprint and set on the
## floor. Without a file, the code-built look stays: nothing breaks.

const ROOT := "res://assets/models/"
const FOLDERS := ["furniture", "props", "potions", "plants", "creatures", ""]
const EXTENSIONS := ["glb", "gltf", "tscn", "scn"]

static var _paths := {}
static var _config := {}
static var _config_loaded := false


## The model file for this id, or "" when there is none.
static func path_for(id: String) -> String:
	if id.is_empty():
		return ""
	if _paths.has(id):
		return _paths[id]
	# "model" in models.json: this item shows another model file (the Step 2
	# overhaul assets: the desk is the apothecary counter, and so on).
	var file_id := str(settings(id).get("model", id))
	var found := ""
	for folder in FOLDERS:
		for extension in EXTENSIONS:
			var candidate := "%s%s%s.%s" % [ROOT, (folder + "/") if folder != "" else "", file_id, extension]
			if ResourceLoader.exists(candidate):
				found = candidate
				break
		if found != "":
			break
	_paths[id] = found
	return found


static func has_model(id: String) -> bool:
	return path_for(id) != ""


static func settings(id: String) -> Dictionary:
	if not _config_loaded:
		_config_loaded = true
		var file := ROOT + "models.json"
		if FileAccess.file_exists(file):
			var data = JSON.parse_string(FileAccess.get_file_as_string(file))
			if data is Dictionary:
				_config = data
	return _config.get(id, {}) if _config.get(id) is Dictionary else {}


## Puts the model under `node` (once) and hides the code-built meshes.
## Lights, particles, labels and collisions are kept. `footprint` (x, z in
## metres) fits the model to the object's size; Vector2.ZERO keeps its scale.
static func apply(node: Node3D, id: String, footprint := Vector2.ZERO) -> bool:
	if node == null or node.has_node("Model"):
		return node != null and node.has_node("Model")
	var path := path_for(id)
	if path == "":
		return false
	var scene := load(path) as PackedScene
	if scene == null:
		return false
	var model := scene.instantiate() as Node3D
	if model == null:
		return false
	model.name = "Model"
	model.set_meta("model_id", id)
	var options := settings(id)
	# "keep": code-built parts that stay visible (a magic plant's pot).
	var keep: Array = options.get("keep", [])
	for child in node.get_children():
		if child is GeometryInstance3D and not (child is GPUParticles3D or child is Label3D or child is Light3D) and not keep.has(String(child.name)):
			child.visible = false
	node.add_child(model)
	# Bounds as the model will stand once turned by "yaw", so a long table
	# turned a quarter is fitted along the right side.
	var yaw := deg_to_rad(float(options.get("yaw", 0.0)))
	var box := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO) * _bounds(model)
	var factor := float(options.get("scale", 1.0))
	# "fit_size" [x, z] fits the model to that size instead of the footprint.
	var size: Array = options.get("fit_size", [])
	if size.size() >= 2:
		footprint = Vector2(float(size[0]), float(size[1]))
	if footprint != Vector2.ZERO and bool(options.get("fit", true)) and box.size.x > 0.001 and box.size.z > 0.001:
		factor *= minf(footprint.x / box.size.x, footprint.y / box.size.z)
	model.scale = Vector3.ONE * factor
	model.rotation.y = yaw
	var offset: Array = options.get("offset", [0, 0, 0])
	# Fitted objects are centred and set on the floor; a character
	# (no footprint) keeps its own origin, its feet (or a dragon's hover).
	var centre := (box.position + box.size * 0.5) * factor
	var base := Vector3(-centre.x, -box.position.y * factor, -centre.z) if footprint != Vector2.ZERO else Vector3.ZERO
	# "keep_origin": modelled around the node's origin already (a garland's
	# middle, a chime's hook).
	if bool(options.get("keep_origin", false)):
		base = Vector3.ZERO
	model.position = base + Vector3(offset[0], offset[1], offset[2])
	model.set_meta("base_position", model.position)
	for part in options.get("hide", []):
		for hidden in model.find_children(str(part), "Node3D", true, false):
			hidden.visible = false
	var tint: Array = options.get("tint", [])
	var glow := float(options.get("glow", 0.0))
	for mesh in model.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if (tint.size() >= 3 or glow > 0.0) and mesh is MeshInstance3D:
			_tint(mesh, Color(float(tint[0]), float(tint[1]), float(tint[2])) if tint.size() >= 3 else Color.WHITE, glow)
	# Characters get the cozy storybook shading ("cozy": false opts out).
	if bool(options.get("cozy", options.has("character_scale"))):
		CharacterLook.stylize(model)
	_play(model, "idle")
	return true


## Starts a looping animation on the model: the name set in "anims" for
## this id, else an exact match ("Idle"), else any name containing it.
## Where one of the model's bones (the first of `names` it has) is, relative to `node` (pose applied now),
## as if the model stood at its base position; null without such a bone.
static func _bone_in_node(node: Node3D, model: Node3D, names: Array) -> Variant:
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return null
	var skeleton: Skeleton3D = skeletons[0]
	var bone := -1
	for bone_name in names:
		bone = skeleton.find_bone(bone_name)
		if bone >= 0:
			break
	if bone < 0:
		return null
	for player in model.find_children("*", "AnimationPlayer", true, false):
		player.seek(0.0, true)
	var base: Vector3 = model.get_meta("base_position", model.position)
	var saved := model.position
	model.position = base
	var world := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
	var local := node.global_transform.affine_inverse() * world
	model.position = saved
	return local


static func _play(model: Node, wanted: String, blend := 0.25) -> void:
	var anims: Dictionary = settings(str(model.get_meta("model_id", ""))).get("anims", {})
	var target := str(anims.get(wanted, wanted)).to_lower()
	for player in model.find_children("*", "AnimationPlayer", true, false):
		var chosen := ""
		for anim_name in player.get_animation_list():
			var lower := String(anim_name).to_lower()
			if lower == target or lower.ends_with("|" + target):
				chosen = anim_name
				break
			if chosen == "" and lower.contains(target):
				chosen = anim_name
		if chosen != "":
			var animation: Animation = player.get_animation(chosen)
			animation.loop_mode = Animation.LOOP_LINEAR
			if player.current_animation != chosen:
				player.play(chosen, blend)
			return


## Natural walking: the walk cycle plays at the pace the person really
## moves (speed / the model's "stride" in models.json, 1.0 m/s by default),
## so the feet no longer slide while starting, slowing or turning. A model
## with no walk cycle of its own ("walk": "Idle") gets only a gentle side
## sway and a stride lift of at most 1.5 cm (no hopping).
static func sync_walk(node: Node, speed: float, time: float, lean := 0.0) -> void:
	var model := node.get_node_or_null("Model") as Node3D
	if model == null:
		return
	# Leaning into the turns (CustomerFSM), the model only, the body stays upright.
	model.rotation.x = 0.0
	model.rotation.z = lean
	var config := settings(str(model.get_meta("model_id", "")))
	var anims: Dictionary = config.get("anims", {})
	var cycle := str(anims.get("walk", "walk")).to_lower()
	var moving := speed > 0.05
	for player in model.find_children("*", "AnimationPlayer", true, false):
		(player as AnimationPlayer).speed_scale = clampf(speed / float(config.get("stride", 1.0)), 0.45, 1.5) if moving and cycle != "idle" else 1.0
	if cycle == "idle":
		var base: Vector3 = model.get_meta("base_position", model.position)
		var amount := clampf(speed, 0.0, 1.0)
		# A smooth sine (never an abs() bounce): up to 1.5 cm, and a slight sway.
		model.position.y = base.y + (0.5 - 0.5 * cos(time * 9.0)) * 0.015 * amount
		model.rotation.z = lean + sin(time * 4.5) * 0.03 * amount


## Recolours a node's model (one model for many variants of a creature).
## `hue`: the coloured parts take the colour's hue and saturation (a green
## gargoyle turns to grey stone) while eyes and teeth stay as they are;
## otherwise the colour multiplies the original.
static func tint_model(node: Node, color: Color, glow := 0.0, hue := false) -> void:
	var model := node.get_node_or_null("Model")
	if model == null:
		return
	# "tint_parts": only the materials named so are recoloured (an outfit,
	# not the face).
	var parts: Array = settings(str(model.get_meta("model_id", ""))).get("tint_parts", [])
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		if hue:
			_shift_hue(mesh, color, glow, parts)
		else:
			_tint(mesh, color, glow, parts)


static func _wanted(material: Material, parts: Array) -> bool:
	if parts.is_empty():
		return true
	var name := String(material.resource_name) if material else ""
	for wanted in parts:
		if name.begins_with(str(wanted)):
			return true
	return false


static func _shift_hue(mesh: MeshInstance3D, color: Color, glow: float, parts: Array = []) -> void:
	if mesh.mesh == null:
		return
	for i in mesh.mesh.get_surface_count():
		var source := mesh.get_active_material(i)
		if not _wanted(source, parts):
			continue
		if source is ShaderMaterial:
			mesh.set_surface_override_material(i, CharacterLook.tinted(source, color, glow, true))
			continue
		var material: StandardMaterial3D = source.duplicate() if source is StandardMaterial3D else StandardMaterial3D.new()
		var original := material.albedo_color
		if original.s > 0.25:
			material.albedo_color = Color.from_hsv(color.h, minf(original.s, color.s), lerpf(original.v, color.v, 0.5), original.a)
			if glow > 0.0:
				material.emission_enabled = true
				material.emission = material.albedo_color
				material.emission_energy_multiplier = glow
		mesh.set_surface_override_material(i, material)


## Each surface gets a tinted copy of its material (the texture is kept);
## "glow" makes it shine in that colour too.
static func _tint(mesh: MeshInstance3D, color: Color, glow := 0.0, parts: Array = []) -> void:
	if mesh.mesh == null:
		return
	for i in mesh.mesh.get_surface_count():
		var source := mesh.get_active_material(i)
		if not _wanted(source, parts):
			continue
		if source is ShaderMaterial:
			mesh.set_surface_override_material(i, CharacterLook.tinted(source, color, glow))
			continue
		var material: StandardMaterial3D = source.duplicate() if source is StandardMaterial3D else StandardMaterial3D.new()
		material.albedo_color = material.albedo_color * color
		if glow > 0.0:
			material.emission_enabled = true
			material.emission = color
			material.emission_texture = material.albedo_texture
			material.emission_energy_multiplier = glow
		mesh.set_surface_override_material(i, material)


## Plays one animation once (by its exact name, e.g. "Spellcasting"), then
## goes back to the idle loop after `seconds`.
static func play_once(node: Node, animation: String, seconds: float) -> void:
	var model := node.get_node_or_null("Model") as Node3D
	if model == null:
		return
	for player in model.find_children("*", "AnimationPlayer", true, false):
		if player.has_animation(animation):
			player.play(animation, 0.25)
			break
	var tree := node.get_tree()
	if tree:
		# A weak reference: the model may be gone (room changed) by then.
		var ref: WeakRef = weakref(model)
		tree.create_timer(seconds).timeout.connect(func():
			var still: Node = ref.get_ref()
			if still:
				_play(still, "idle"))


const HIPS_BONES := ["Hips", "hips", "Hip", "Pelvis", "pelvis", "mixamorig:Hips"]


static func play(node: Node, wanted: String) -> void:
	var model := node.get_node_or_null("Model") as Node3D
	if model == null:
		return
	# A sitter placed on a seat anchor (the seat's surface, see
	# Visitor.place_on_seat): the model is moved so its pelvis bone, measured in its
	# own sitting pose, rests exactly on the seat, whatever its size.
	if wanted == "sit" and node.get_meta("seat_anchor", false):
		_play(model, wanted, 0.0)
		var hips = _bone_in_node(node as Node3D, model, HIPS_BONES)
		if hips != null:
			var config := settings(str(model.get_meta("model_id", "")))
			var lift := float(config.get("sit_lift", 0.07))
			var base: Vector3 = model.get_meta("base_position", model.position)
			var shift := Vector3(-hips.x, lift - hips.y, -hips.z)
			# The feet: flat on the floor. What is left (a seat higher or lower
			# than the knees) is taken by the cushion, a few centimetres at most.
			var foot = _bone_in_node(node as Node3D, model, ["Foot.L", "foot.l", "LeftFoot"])
			if foot != null:
				var floor_y: float = -(node as Node3D).global_position.y
				var sole: float = foot.y + shift.y - float(config.get("sole", 0.07))
				shift.y -= clampf(sole - floor_y, -0.03, 0.05)
			model.position = base + shift
			return
	_play(model, wanted)
	# A seated model is moved onto the seat: "sit_offset" is [x, y, z] for
	# every seat, or one per kind of seat, the kind the sitter's code sets
	# as its "seat" meta: {"stool": [...], "desk": [...], "sofa": [...],
	# "chair": [...], "default": [...]}.
	var shift := Vector3.ZERO
	var offset = settings(str(model.get_meta("model_id", ""))).get("sit_offset", [])
	if offset is Dictionary:
		offset = offset.get(str(node.get_meta("seat", "default")), offset.get("default", []))
	if wanted == "sit" and offset is Array and offset.size() >= 3:
		shift = Vector3(float(offset[0]), float(offset[1]), float(offset[2]))
	model.position = model.get_meta("base_position", model.position) + shift


static func _bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh in root.find_children("*", "VisualInstance3D", true, false):
		if not (mesh is GeometryInstance3D):
			continue
		var local: AABB = (root.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb() if root.is_inside_tree() else _local_transform(root, mesh) * mesh.get_aabb()
		box = local if first else box.merge(local)
		first = false
	return box


static func _local_transform(root: Node3D, node: Node3D) -> Transform3D:
	var transform := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		if current is Node3D:
			transform = current.transform * transform
		current = current.get_parent()
	return transform
