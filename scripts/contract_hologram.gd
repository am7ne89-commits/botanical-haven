extends Node3D
## The job site made visible: in a room with a signed contract, a glowing
## zone lights up on the floor with the requirements floating above it
## (✓ / ○, live). The zone turns gold as the room gets closer; once every
## requirement is met, the client comes in person to inspect and pay.

const SHADER := preload("res://shaders/hologram.gdshader")

@export var room_builder: Node3D
@export var room_save: Node
@export var visitors: Node
@export var weather: Node
@export var style: Node

var _zone: MeshInstance3D
var _material: ShaderMaterial
var _label: Label3D
var _contract := {}
var _timer := 0.0


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	if room_save:
		room_save.zone_changed.connect(func(_z): _rebuild.call_deferred())
	if room_builder:
		room_builder.room_changed.connect(func(): _rebuild.call_deferred())
	EventBus.contract_signed.connect(func(_c): _rebuild.call_deferred())
	EventBus.contract_delivered.connect(func(_c, _o): _rebuild.call_deferred())
	_rebuild.call_deferred()


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	_zone = null
	_label = null
	_contract = visitors.contract_for_zone(room_save.current_zone) if visitors and room_save else {}
	if _contract.is_empty() or room_builder == null:
		return
	var size := Vector2(maxf(room_builder.width - 1.2, 1.0), maxf(room_builder.depth - 1.2, 1.0))
	var plane := PlaneMesh.new()
	plane.size = size
	_material.set_shader_parameter("size", size)
	plane.material = _material
	_zone = MeshInstance3D.new()
	_zone.mesh = plane
	_zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_zone.position = Vector3(room_builder.x_min + room_builder.width * 0.5, 0.02, room_builder.z_min + room_builder.depth * 0.5)
	add_child(_zone)
	_label = Label3D.new()
	_label.font_size = 30
	_label.pixel_size = 0.005
	_label.outline_size = 10
	_label.modulate = Color(0.85, 1.0, 0.95)
	_label.outline_modulate = Color(0.05, 0.25, 0.22, 0.85)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label.position = _zone.position + Vector3(0, 2.6, 0)
	add_child(_label)
	_refresh()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.5
		_refresh()


func _refresh() -> void:
	if _contract.is_empty() or _label == null:
		return
	var result := OrderManager.evaluate(OrderManager.as_order(_contract), get_tree(), weather, style)
	_material.set_shader_parameter("progress", result.accuracy)
	var lines := [tr("Chantier de %s · %s") % [_contract.person.get("name", "?"), OrderManager.percent(result.accuracy)]]
	for line in result.lines:
		lines.append(("✓ " if line.done else "○ ") + line.label)
	_label.text = "\n".join(lines)
	# All done: the client comes to see it.
	if result.accuracy >= 0.999 and visitors and not _contract.get("inspecting", false):
		_contract.inspecting = true
		visitors.client_inspection(_contract)
