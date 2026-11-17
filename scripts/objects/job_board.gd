extends StaticBody3D
## The cork job board on the wall. Its pinned notes follow the offers and
## contracts in progress; clicking it opens the board (JobBoardUI) through
## EventBus.interaction(self, "job_board"). When a contract is signed, its
## note pops onto the board and a holographic work zone glows on the floor
## in front of it for a few seconds.

const HOLOGRAM_SHADER := preload("res://shaders/hologram.gdshader")
## How long the floor glow lasts after a signature.
const GLOW_SECONDS := 4.0

var _notes: Array[MeshInstance3D] = []
var _shown := 0


func _ready() -> void:
	add_to_group("job_board")
	for child in get_children():
		if child is MeshInstance3D and String(child.name).begins_with("Note"):
			_notes.append(child)
	EventBus.contract_signed.connect(_on_contract_signed)
	EventBus.contract_delivered.connect(func(_c, _o): refresh())
	refresh.call_deferred()


func interact() -> void:
	EventBus.interaction.emit(self, "job_board")


## One note per offer or contract, up to the number pinned on the board.
func refresh() -> void:
	var visitors := get_tree().get_first_node_in_group("visitor_manager")
	var count := 3
	if visitors:
		count = visitors.board_offers.size() + visitors.contracts.size()
	for i in _notes.size():
		_notes[i].visible = i < count
	_shown = mini(count, _notes.size())


func _on_contract_signed(_contract: Dictionary) -> void:
	var before := _shown
	refresh()
	if not is_visible_in_tree():
		return
	# The newest note is pinned with a little pop.
	var index := clampi(maxi(before, _shown - 1), 0, _notes.size() - 1)
	if not _notes.is_empty() and _notes[index].visible:
		var note := _notes[index]
		note.scale = Vector3(0.1, 0.1, 0.1)
		var tween := note.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(note, "scale", Vector3.ONE, 0.45)
	_glow_floor()


## A short-lived holographic zone on the floor in front of the board.
func _glow_floor() -> void:
	var material := ShaderMaterial.new()
	material.shader = HOLOGRAM_SHADER
	var size := Vector2(2.2, 1.6)
	material.set_shader_parameter("size", size)
	material.set_shader_parameter("progress", 1.0)
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = material
	var glow := MeshInstance3D.new()
	glow.mesh = plane
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.top_level = true
	add_child(glow)
	# Flat on the floor, facing the same way as the board, just in front of it.
	var yaw := global_basis.get_euler().y
	glow.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(global_position.x, 0.03, global_position.z) + global_basis.z.normalized() * 1.0)
	glow.transparency = 1.0
	var tween := glow.create_tween()
	tween.tween_property(glow, "transparency", 0.0, 0.4)
	tween.tween_interval(GLOW_SECONDS)
	tween.tween_property(glow, "transparency", 1.0, 0.8)
	tween.tween_callback(glow.queue_free)
