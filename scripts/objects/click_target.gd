extends StaticBody3D
## A small clickable prop that isn't part of the decor (the shop tablet on
## the counter, a delivery box): its look is built from `kind`, and a click
## emits `clicked`. The tablet has a beacon above it (a bobbing "Boutique"
## tag and a pulsing ring), animated by looping tweens, not every frame.

signal clicked(target: Node3D)

## "tablet" or "box".
@export var kind := "tablet"

var _stand: Node3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	match kind:
		"box":
			_build_box()
		_:
			_build_tablet()


func interact() -> void:
	clicked.emit(self)


func _build_tablet() -> void:
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.16, 0.17, 0.19)
	body.roughness = 0.35
	var screen := StandardMaterial3D.new()
	screen.albedo_color = Color(0.55, 0.9, 0.72)
	screen.emission_enabled = true
	screen.emission = Color(0.45, 0.9, 0.65)
	screen.emission_energy_multiplier = 1.6
	_box(Vector3(0.36, 0.025, 0.24), Vector3(0, 0.012, 0), body)
	var slate := _box(Vector3(0.38, 0.27, 0.015), Vector3(0, 0.15, -0.03), body)
	slate.rotation.x = -0.35
	var glow := _box(Vector3(0.34, 0.23, 0.003), Vector3(0, 0.152, -0.02), screen)
	glow.rotation.x = -0.35
	_shape(Vector3(0.42, 0.34, 0.3), 0.16)
	_build_beacon()
	# A small stand for rooms without a counter (hidden on a desk).
	_stand = Node3D.new()
	add_child(_stand)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.31, 0.2)
	wood.roughness = 0.6
	var leg := BoxMesh.new()
	leg.size = Vector3(0.1, 0.9, 0.1)
	var post := MeshInstance3D.new()
	post.mesh = leg
	post.material_override = wood
	post.position = Vector3(0, -0.45, 0)
	_stand.add_child(post)
	var foot := BoxMesh.new()
	foot.size = Vector3(0.4, 0.04, 0.4)
	var base := MeshInstance3D.new()
	base.mesh = foot
	base.material_override = wood
	base.position = Vector3(0, -0.88, 0)
	_stand.add_child(base)
	_stand.visible = false


## On a desk the tablet sits on the top; standing alone its post (which
## reaches 0.9 m below the tablet) shows, and the shop lifts it to match.
func set_on_stand(on: bool) -> void:
	if _stand:
		_stand.visible = on


## A floating "Boutique · Commander" tag and a glowing ring, so the shop is easy to spot.
func _build_beacon() -> void:
	var tag := Label3D.new()
	# Plain text: the game font has no emoji.
	tag.text = "Boutique · Commander"
	tag.font_size = 60
	tag.pixel_size = 0.005
	tag.outline_size = 10
	tag.modulate = Color(1, 0.97, 0.88)
	tag.outline_modulate = Color(0.2, 0.45, 0.32, 0.9)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.position = Vector3(0, 0.75, 0)
	add_child(tag)
	var bob := tag.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(tag, "position:y", 0.85, 0.9)
	bob.tween_property(tag, "position:y", 0.75, 0.9)
	var ring_material := StandardMaterial3D.new()
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_material.albedo_color = Color(0.5, 1.0, 0.7, 0.8)
	# Seen through beams and shelves from the isometric camera.
	ring_material.no_depth_test = true
	ring_material.render_priority = 1
	var torus := TorusMesh.new()
	torus.inner_radius = 0.24
	torus.outer_radius = 0.27
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = ring_material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(0, 0.01, 0)
	# No glowing hoop on the floor: its name shows when hovered.
	ring.visible = false
	add_child(ring)
	var pulse := ring.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(ring_material, "albedo_color:a", 0.15, 0.8)
	pulse.tween_property(ring_material, "albedo_color:a", 0.8, 0.8)


func _build_box() -> void:
	# The Phase 7 wooden supply crate (Blender), else the plain cardboard box.
	var crate_path := "res://assets/models/props/supply_crate.glb"
	if ResourceLoader.exists(crate_path):
		add_child((load(crate_path) as PackedScene).instantiate())
		var tag := Label3D.new()
		tag.text = "Livraison"
		tag.font_size = 48
		tag.pixel_size = 0.004
		tag.position = Vector3(0, 0.3, 0.24)
		add_child(tag)
		_shape(Vector3(0.62, 0.5, 0.48), 0.25)
		scale = Vector3.ONE * 0.2
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(self, "scale", Vector3.ONE, 0.5)
		return
	var cardboard := StandardMaterial3D.new()
	cardboard.albedo_color = Color(0.72, 0.55, 0.36)
	cardboard.roughness = 0.95
	var tape := StandardMaterial3D.new()
	tape.albedo_color = Color(0.88, 0.8, 0.6)
	tape.roughness = 0.4
	_box(Vector3(0.55, 0.4, 0.45), Vector3(0, 0.2, 0), cardboard)
	_box(Vector3(0.1, 0.405, 0.455), Vector3(0, 0.2, 0), tape)
	var label := Label3D.new()
	label.text = "Livraison"
	label.font_size = 48
	label.pixel_size = 0.004
	label.position = Vector3(0, 0.25, 0.23)
	add_child(label)
	_shape(Vector3(0.6, 0.45, 0.5), 0.22)
	# A little bounce so it gets noticed.
	scale = Vector3.ONE * 0.2
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(self, "scale", Vector3.ONE, 0.5)


func _box(size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
	return instance


func _shape(size: Vector3, height: float) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = height
	add_child(shape)
