extends CanvasLayer
## A wand at the mouse: a little burst of golden sparkles on every click,
## and a fine trail while dragging. 2D particles on their own layer, a few
## at a time (cheap on gl_compatibility). Created by economy_ui.

const TRAIL_EVERY := 0.035

var _held := false
var _trail_timer := 0.0
var _texture: Texture2D


func _ready() -> void:
	layer = 90
	_texture = _make_texture()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_held = event.pressed
		if event.pressed:
			_burst(event.position, 14, 1.0)
	elif event is InputEventMouseMotion and _held:
		_trail_timer -= event.relative.length() * 0.002 + 0.01
		if _trail_timer <= 0.0:
			_trail_timer = TRAIL_EVERY
			_burst(event.position, 3, 0.5)


func _burst(at: Vector2, amount: int, power: float) -> void:
	var sparks := CPUParticles2D.new()
	sparks.position = at
	sparks.amount = amount
	sparks.one_shot = true
	sparks.explosiveness = 0.9
	sparks.lifetime = 0.55 * power + 0.25
	sparks.texture = _texture
	sparks.spread = 180.0
	sparks.direction = Vector2.UP
	sparks.initial_velocity_min = 30.0 * power
	sparks.initial_velocity_max = 110.0 * power
	sparks.gravity = Vector2(0, 90)
	sparks.scale_amount_min = 0.35
	sparks.scale_amount_max = 0.9
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.95, 0.6, 1.0))
	fade.set_color(1, Color(1.0, 0.7, 0.25, 0.0))
	sparks.color_ramp = fade
	add_child(sparks)
	sparks.emitting = true
	get_tree().create_timer(sparks.lifetime + 0.2).timeout.connect(sparks.queue_free)


## A soft round glow, drawn once.
func _make_texture() -> Texture2D:
	var size := 16
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x - size * 0.5 + 0.5, y - size * 0.5 + 0.5).length() / (size * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(image)
