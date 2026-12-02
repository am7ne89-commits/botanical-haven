extends Camera3D
## Isometric camera: mouse wheel zooms, middle-drag or Q / E turns the view a
## little around the room, and dragging up / down (or Page Up / Page Down)
## tilts it between a low, cinematic angle and a view from above. Home
## resets it. Movement is smoothed.
## Never through a wall or a piece of furniture: the point it looks at is
## kept inside the shop's floor (all modes, free view included), the pitch
## stays within its bounds, and a spring arm (a ray from the looked-at point
## back to the camera, on the walls-and-furniture layer) pulls the camera in
## front of anything in between: inside, it slides along the obstacle; in
## the isometric view the near clipping plane starts in front of it, so a
## wall, a post or a shelf never blocks the view.

@export var pivot := Vector3(0, 0.6, 0)
@export var distance := 17.0
## Default isometric angles, in degrees.
@export var base_yaw := 45.0
@export var pitch := 35.264
## How far the view may turn either way from the default, in degrees.
@export var max_turn := 25.0
## How low and how high the view may tilt, in degrees.
@export var min_pitch := 22.0
@export var max_pitch := 58.0
@export var min_size := 5.0
@export var max_size := 22.0
@export var zoom_step := 0.8
@export var smoothing := 10.0
## Full turns round the shop: right-drag or Q / E (45° steps).
@export var turn_step := 45.0
## Keyboard panning (arrows / WASD) with a little inertia.
@export var pan_speed := 7.0
@export var pan_damping := 6.0

var _yaw := 0.0
var _target_yaw := 0.0
var _pitch := 35.264
var _target_pitch := 35.264
var _target_size := 9.5
var _dragging := false
var _right_turning := false
var _right_moved := 0.0
var _pan_velocity := Vector2.ZERO
var _default_size := 9.5
var _target_pivot := Vector3(0, 0.6, 0)
var _room_center := Vector3(0, 0.6, 0)
var _focus_tween: Tween
## Cinematic cuts: 0 = the usual view, 1 = the close-up (blended smoothly).
var _cine := 0.0
const CINEMATIC_FOV := 46.0
## Free / orbital view: 360° turn with the right button, pan with the
## middle button or WASD, closer zoom.
var free_view := false
## Closed rooms: the camera is a perspective view from inside, always kept
## within the walls and under the roof (never seeing outside).
var interior := false
var interior_box := AABB()
const INTERIOR_MARGIN := 0.35
const INTERIOR_FOV := 75.0
## The lens indoors; a small room (the client's loft, ZoneDressing) widens it.
var interior_fov := INTERIOR_FOV
## The wheel's zoom indoors, on top of the lens: narrower (in) or wider (out).
var fov_zoom := 0.0
## The room's general view (Vue d'ensemble) indoors, blended in 0..1: from
## high up in a corner of the room, a wide lens over the whole floor, not
## centred on any one thing. On when a room opens and with the "Vue
## d'ensemble" button / Home; off as soon as the player pans, zooms in or
## focuses on something.
var wide := 0.0
var _wide_target := 1.0
const WIDE_FOV := 92.0
var _fov_zoom_target := 0.0
const FOV_ZOOM_STEP := 5.0
const FOV_ZOOM_MIN := -35.0
const FOV_ZOOM_MAX := 20.0

## Free flight (key V): move anywhere in the shop's space.
##   ZQSD / WASD / arrows  move (Shift: faster)    Space / X  up / down
##   right button held     look around             wheel      fly forward / back
##   V or Esc              back to the usual view
var flying := false
var _fly_yaw := 0.0
var _fly_pitch := -25.0
var _fly_looking := false
const FLY_SPEED := 3.5
const FLY_REACH := 22.0
## The camera stays under this height: under the rafters (2.85 m) and the
## ceiling (3.6 m), so neither ever crosses the view.
const INTERIOR_CEILING := 2.75
## Inside, the view looks down this much by default (degrees): from high
## in a corner, across the whole room.
## Higher than before (20): the camera no longer skims the floor among the
## furniture and the people.
const INTERIOR_PITCH := 32.0
## The camera never comes closer than this to what it looks at (zoom in,
## focus on a station or a person): it used to end up inside desks and heads.
const MIN_REACH := 2.4
const MIN_FOCUS_SIZE := 5.0
var _orbiting := false
var _panning := false
## The work spot the camera is framing ("" = the whole room).
var focus := ""
var _has_room := false
## Where the first view starts (the front door), for the arrival glide.
var intro_from := Vector3.INF
var _glide := 1.0
## Micro-vision: a close, slow orbit around one plant through a macro lens.
var inspecting := false
var _inspect_target: Node3D
var _inspect_angle := 0.0
var _inspect_distance := 1.2
var _inspect_hint: CanvasLayer


## A very light depth of field on the game view (the diorama look): the
## middle of the shop stays sharp, the far edge and the nearest corner melt
## softly. Follows the zoom; its blur quality is set by GraphicsQuality.
var _game_lens: CameraAttributesPractical
## The spring arm's current length (smoothed: it shortens at once, grows back
## gently).
var _arm := -1.0
## Furniture between the camera and what it looks at turns see-through
## (instead of the camera jumping in front of it, into the clutter).
var _faded: Array = []
const ARM_MASK := 1
const ARM_MARGIN := 0.25
## The game camera's depth of field (off: Phase 1 graphics budget).
const GAME_DOF := false


func _ready() -> void:
	_pitch = pitch
	_target_pitch = pitch
	_target_size = size
	_target_pivot = pivot
	_game_lens = CameraAttributesPractical.new()
	# Depth of field off in play (Phase 1 graphics: too costly on Intel UHD).
	_game_lens.dof_blur_far_enabled = GAME_DOF
	_game_lens.dof_blur_near_enabled = GAME_DOF
	_game_lens.dof_blur_amount = 0.05
	attributes = _game_lens
	_apply()


## Keeps the sharp zone on the room: from a little before the pivot to a
## little after, wider when zoomed out.
func _update_game_dof() -> void:
	if not GAME_DOF or _game_lens == null or attributes != _game_lens:
		return
	var to_pivot := global_position.distance_to(pivot)
	if interior:
		_game_lens.dof_blur_near_enabled = false
		_game_lens.dof_blur_far_distance = to_pivot + 4.0
		_game_lens.dof_blur_far_transition = 4.0
		return
	var depth := maxf(size, 4.0)
	_game_lens.dof_blur_near_enabled = true
	_game_lens.dof_blur_far_distance = to_pivot + depth * 0.5
	_game_lens.dof_blur_far_transition = depth * 0.6
	_game_lens.dof_blur_near_distance = maxf(0.5, to_pivot - depth * 0.55)
	_game_lens.dof_blur_near_transition = depth * 0.35


## Called by the room builder: centre on the room and fit it in view.
func set_room(center: Vector3, longest_side: float) -> void:
	_target_pivot = center
	_room_center = center
	focus = ""
	# Tight framing: the surroundings fill the edges of the screen.
	_default_size = longest_side * 1.0 + 3.4
	_target_size = _default_size
	# The first time: start close in by the front door and glide slowly out
	# to the whole room, as if stepping in. Afterwards, glide normally.
	if not _has_room:
		_has_room = true
		if intro_from != Vector3.INF:
			pivot = intro_from + Vector3(0, 0.9, 0)
			size = 2.6
			_glide = 0.16
			create_tween().tween_property(self, "_glide", 1.0, 3.0).set_delay(1.2)
		else:
			pivot = center
			size = _default_size
	# Every room opens on its general view.
	_wide_target = 1.0
	_fov_zoom_target = 0.0


## Emitted whenever the player zooms or turns the view.
signal moved
## Emitted when a focus starts or ends (name, or "" for the whole room).
signal focus_changed(name: String)
## The close-up inspection view was left (click, Esc).
signal inspection_ended


## Glides to a close-up of one spot (a tween on the targets; the usual
## smoothing in _process does the rest, no extra work per frame).
func focus_on(name: String, point: Vector3, zoom: float) -> void:
	focus = name
	_wide_target = 0.0
	_animate_to(point, maxf(zoom, MIN_FOCUS_SIZE), 0.0)
	focus_changed.emit(name)


## Back to the whole room.
func reset_view() -> void:
	# The general view of the room (Vue d'ensemble).
	_wide_target = 1.0
	_fov_zoom_target = 0.0
	if focus.is_empty():
		return
	focus = ""
	_animate_to(_room_center, _default_size, 0.0)
	focus_changed.emit("")


func _animate_to(point: Vector3, zoom: float, yaw: float) -> void:
	if _focus_tween:
		_focus_tween.kill()
	_focus_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_focus_tween.tween_property(self, "_target_pivot", point, 0.9)
	_focus_tween.tween_property(self, "_target_size", zoom, 0.9)
	_focus_tween.tween_property(self, "_target_yaw", yaw, 0.9)


## A cinematic cut: glides and zooms from the room view down to a low,
## dramatic medium close-up on `point` (a customer and their creature at the
## counter). end_cinematic() pulls back to the room.
func cinematic(point: Vector3, zoom: float, tilt := 24.0, yaw := -8.0, seconds := 1.6) -> void:
	focus = "cinematic"
	_wide_target = 0.0
	if _focus_tween:
		_focus_tween.kill()
	_focus_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_focus_tween.tween_property(self, "_target_pivot", point, seconds)
	_focus_tween.tween_property(self, "_target_size", maxf(zoom, MIN_FOCUS_SIZE - 0.5), seconds)
	_focus_tween.tween_property(self, "_target_pitch", clampf(maxf(tilt, 28.0), min_pitch, max_pitch), seconds)
	_focus_tween.tween_property(self, "_target_yaw", yaw, seconds)
	_focus_tween.tween_property(self, "_cine", 1.0, seconds)
	focus_changed.emit(focus)


func end_cinematic(seconds := 1.4) -> void:
	if focus != "cinematic":
		return
	focus = ""
	if _focus_tween:
		_focus_tween.kill()
	_focus_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_focus_tween.tween_property(self, "_target_pivot", _room_center, seconds)
	_focus_tween.tween_property(self, "_target_size", _default_size, seconds)
	_focus_tween.tween_property(self, "_target_pitch", INTERIOR_PITCH if interior else pitch, seconds)
	_focus_tween.tween_property(self, "_target_yaw", 0.0, seconds)
	_focus_tween.tween_property(self, "_cine", 0.0, seconds)
	focus_changed.emit("")


## Emitted when the free / orbital view is switched on or off.
signal view_mode_changed(free: bool)


func set_interior(on: bool, box: AABB) -> void:
	if on and not interior:
		_target_pitch = INTERIOR_PITCH
	elif not on and interior:
		_target_pitch = pitch
	interior = on
	interior_box = box
	if not inspecting:
		projection = PROJECTION_PERSPECTIVE if on else PROJECTION_ORTHOGONAL
		near = 0.05 if on else 0.1


func set_free_view(on: bool) -> void:
	free_view = on
	view_mode_changed.emit(on)
	_orbiting = false
	_panning = false
	if not on:
		_target_yaw = wrapf(_target_yaw, -180.0, 180.0)
		_target_pitch = clampf(_target_pitch, min_pitch, max_pitch)


func _unhandled_input(event: InputEvent) -> void:
	if inspecting or bool(Engine.get_meta("modal_open", false)):
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V \
			and not (get_viewport().gui_get_focus_owner() is LineEdit):
		set_flying(not flying)
		return
	if flying:
		_fly_input(event)
		return
	# The wheel indoors also narrows or widens the lens (zoom in / out).
	if interior and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_fov_zoom_target = clampf(_fov_zoom_target - FOV_ZOOM_STEP, FOV_ZOOM_MIN, FOV_ZOOM_MAX)
			_wide_target = 0.0
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_fov_zoom_target = clampf(_fov_zoom_target + FOV_ZOOM_STEP, FOV_ZOOM_MIN, FOV_ZOOM_MAX)
	# Double-click on the floor (or F over it): glide there and zoom in a
	# little, keeping the current angle.
	if (event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F):
		var spot := _floor_under(get_viewport().get_mouse_position())
		if spot != Vector3.INF:
			_animate_to(_clamp_to_room(Vector3(spot.x, _target_pivot.y, spot.z)), clampf(_target_size * 0.8, MIN_FOCUS_SIZE, max_size), _target_yaw)
			focus = "free"
			moved.emit()
			return
	if free_view and _free_input(event):
		_apply()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_MIDDLE]:
		moved.emit()
	elif event is InputEventMouseMotion and _dragging:
		moved.emit()
	elif event is InputEventKey and event.pressed and event.keycode in [KEY_Q, KEY_E, KEY_PAGEUP, KEY_PAGEDOWN]:
		moved.emit()
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_target_size = clampf(_target_size - zoom_step, min_size, max_size)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_target_size = clampf(_target_size + zoom_step, min_size, max_size)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			# Right button held (not on an object): turn round the shop.
			_right_turning = event.pressed
			_right_moved = 0.0
	elif event is InputEventMouseMotion and (_dragging or _right_turning):
		_target_yaw -= event.relative.x * 0.3
		_target_pitch = clampf(_target_pitch + event.relative.y * 0.15, min_pitch, max_pitch)
		moved.emit()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_Q:
				_target_yaw = snappedf(_target_yaw, turn_step) - turn_step
			KEY_E:
				_target_yaw = snappedf(_target_yaw, turn_step) + turn_step
			KEY_PAGEUP:
				_target_pitch = clampf(_target_pitch + 5.0, min_pitch, max_pitch)
			KEY_PAGEDOWN:
				_target_pitch = clampf(_target_pitch - 5.0, min_pitch, max_pitch)
			KEY_HOME:
				_fov_zoom_target = 0.0
				_wide_target = 1.0
				_target_yaw = 0.0
				_target_pitch = INTERIOR_PITCH if interior else pitch
				_target_size = _default_size


## Free flight on or off. On: from where the camera is, looking the same
## way, perspective lens; off: glides back to the usual view.
func set_flying(on: bool) -> void:
	if on == flying or inspecting:
		return
	flying = on
	_fly_looking = false
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	if on:
		var forward := -global_basis.z
		_fly_yaw = rad_to_deg(atan2(-forward.x, -forward.z))
		_fly_pitch = rad_to_deg(asin(clampf(forward.y, -1.0, 1.0)))
		projection = PROJECTION_PERSPECTIVE
		fov = 70.0
		near = 0.05
		if ui and ui.has_method("show_message"):
			ui.show_message(tr("Vue libre : ZQSD/flèches pour avancer, Espace/X pour monter/descendre, clic droit pour regarder, molette pour avancer/reculer, V pour revenir."))
	else:
		set_interior(interior, interior_box)
		if not interior:
			projection = PROJECTION_ORTHOGONAL
			near = 0.1
		_apply()


func _fly_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		set_flying(false)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_fly_looking = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step := 0.8 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.8
			global_position = _fly_clamp(global_position - global_basis.z * step)
			moved.emit()
	elif event is InputEventMouseMotion and _fly_looking:
		_fly_yaw -= event.relative.x * 0.25
		_fly_pitch = clampf(_fly_pitch - event.relative.y * 0.25, -85.0, 85.0)
		moved.emit()


func _fly(delta: float) -> void:
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	var wish := Vector3.ZERO
	if not typing:
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_Z) or Input.is_key_pressed(KEY_UP):
			wish.z -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			wish.z += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_LEFT):
			wish.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			wish.x += 1.0
		if Input.is_key_pressed(KEY_SPACE):
			wish.y += 1.0
		if Input.is_key_pressed(KEY_X) or Input.is_key_pressed(KEY_CTRL):
			wish.y -= 1.0
	rotation = Vector3(deg_to_rad(_fly_pitch), deg_to_rad(_fly_yaw), 0.0)
	if wish != Vector3.ZERO:
		var speed := FLY_SPEED * (2.2 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		var flat := Basis(Vector3.UP, deg_to_rad(_fly_yaw))
		var move := flat * Vector3(wish.x, 0.0, wish.z)
		move = move.normalized() * speed * delta if move.length() > 0.0 else Vector3.ZERO
		move.y = wish.y * speed * delta
		global_position = _fly_clamp(global_position + move)
		moved.emit()


## Free flight stays around the shop: near its middle, above the floor.
func _fly_clamp(point: Vector3) -> Vector3:
	var offset := Vector3(point.x - _room_center.x, 0.0, point.z - _room_center.z)
	if offset.length() > FLY_REACH:
		offset = offset.normalized() * FLY_REACH
	return Vector3(_room_center.x + offset.x, clampf(point.y, 0.3, 12.0), _room_center.z + offset.z)


## Where the mouse points on the floor plane (INF when it points above).
func _floor_under(screen: Vector2) -> Vector3:
	var origin := project_ray_origin(screen)
	var direction := project_ray_normal(screen)
	if absf(direction.y) < 0.001:
		return Vector3.INF
	var t := -origin.y / direction.y
	return origin + direction * t if t > 0.0 else Vector3.INF


## Free-view controls; true when the event was used.
func _free_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_orbiting = event.pressed
			return true
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = event.pressed
			return true
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_size = clampf(_target_size - zoom_step, MIN_FOCUS_SIZE - 0.5, max_size)
			moved.emit()
			return true
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_size = clampf(_target_size + zoom_step, MIN_FOCUS_SIZE - 0.5, max_size)
			moved.emit()
			return true
	elif event is InputEventMouseMotion:
		if _orbiting:
			_target_yaw -= event.relative.x * 0.3
			_target_pitch = clampf(_target_pitch + event.relative.y * 0.2, 12.0, 80.0)
			moved.emit()
			return true
		if _panning:
			_pan(Vector2(-event.relative.x, -event.relative.y) * size * 0.0018)
			return true
	elif event is InputEventKey and event.pressed:
		var step := size * 0.06
		match event.keycode:
			KEY_W, KEY_UP:
				_pan(Vector2(0, -step))
				return true
			KEY_S, KEY_DOWN:
				_pan(Vector2(0, step))
				return true
			KEY_A, KEY_LEFT:
				_pan(Vector2(-step, 0))
				return true
			KEY_D, KEY_RIGHT:
				_pan(Vector2(step, 0))
				return true
	return false


## Arrows / WASD glide the view: it speeds up, then coasts to a stop.
func _keyboard_pan(delta: float) -> void:
	var wish := Vector2.ZERO
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	if not typing:
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			wish.x -= 1.0
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			wish.x += 1.0
		if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
			wish.y -= 1.0
		if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
			wish.y += 1.0
	# Accessibility: edge panning (the mouse at a screen edge) and the speed.
	var a11y := get_node_or_null("/root/Accessibility")
	if a11y and a11y.edge_pan() and not typing and get_viewport().gui_get_hovered_control() == null and not bool(Engine.get_meta("modal_open", false)):
		var mouse := get_viewport().get_mouse_position()
		var view := get_viewport().get_visible_rect().size
		var margin := 14.0
		if mouse.x <= margin:
			wish.x -= 1.0
		elif mouse.x >= view.x - margin:
			wish.x += 1.0
		if mouse.y <= margin:
			wish.y -= 1.0
		elif mouse.y >= view.y - margin:
			wish.y += 1.0
	var speed_factor: float = a11y.camera_speed() if a11y else 1.0
	var goal := wish.normalized() * pan_speed * speed_factor * (size / 10.0)
	_pan_velocity = _pan_velocity.lerp(goal, clampf((pan_damping if wish == Vector2.ZERO else pan_damping * 1.5) * delta, 0.0, 1.0))
	if wish != Vector2.ZERO:
		_wide_target = 0.0
	if _pan_velocity.length() < 0.01:
		_pan_velocity = Vector2.ZERO
		return
	var yaw := deg_to_rad(base_yaw + _yaw)
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var forward := Vector3(sin(yaw), 0, cos(yaw))
	var next := _target_pivot + (right * _pan_velocity.x + forward * _pan_velocity.y) * delta
	# Stay over the shop.
	var reach := maxf(_default_size * 0.6, 4.0)
	var offset := next - _room_center
	offset.y = 0.0
	if offset.length() > reach:
		offset = offset.normalized() * reach
	_target_pivot = Vector3(_room_center.x + offset.x, _target_pivot.y, _room_center.z + offset.z)
	moved.emit()


## Moves the point the camera looks at, along the ground, in screen terms.
func _pan(delta: Vector2) -> void:
	_wide_target = 0.0
	var yaw := deg_to_rad(base_yaw + _yaw)
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var forward := Vector3(sin(yaw), 0, cos(yaw))
	_target_pivot += right * delta.x + forward * delta.y
	focus = "free"
	moved.emit()


func _process(delta: float) -> void:
	if inspecting:
		_orbit_inspect(delta)
		return
	if flying:
		_fly(delta)
		return
	fov_zoom = lerpf(fov_zoom, _fov_zoom_target, clampf(delta * 10.0, 0.0, 1.0))
	wide = move_toward(wide, _wide_target, delta * 1.1)
	if not free_view:
		_keyboard_pan(delta)
	var t := clampf(smoothing * _glide * delta, 0.0, 1.0)
	_yaw = lerpf(_yaw, _target_yaw, t)
	_pitch = lerpf(_pitch, _target_pitch, t)
	size = lerpf(size, _target_size, t)
	_target_pivot = _clamp_to_room(_target_pivot)
	_target_pitch = clampf(_target_pitch, 12.0 if free_view else min_pitch, 80.0 if free_view else max_pitch)
	pivot = pivot.lerp(_target_pivot, t)
	_apply()
	_update_game_dof()


## The looked-at point never leaves the shop's floor.
func _clamp_to_room(point: Vector3) -> Vector3:
	if not _has_room:
		return point
	if interior and interior_box.size != Vector3.ZERO:
		return Vector3(clampf(point.x, interior_box.position.x + 0.5, interior_box.end.x - 0.5), point.y,
			clampf(point.z, interior_box.position.z + 0.5, interior_box.end.z - 0.5))
	var reach := maxf(_default_size * 0.6, 4.0)
	var offset := Vector3(point.x - _room_center.x, 0, point.z - _room_center.z)
	if offset.length() > reach:
		offset = offset.normalized() * reach
	return Vector3(_room_center.x + offset.x, point.y, _room_center.z + offset.z)


## The spring arm: how far the camera may stand from `target` along
## `direction` before something solid is in between (and the camera may
## have to stay under `limit`).
func _spring(target: Vector3, direction: Vector3, limit: float) -> float:
	var reach := limit
	if is_inside_tree():
		var query := PhysicsRayQueryParameters3D.create(target, target + direction * limit, ARM_MASK)
		var space := get_world_3d().direct_space_state
		var occluders: Array = []
		var skip: Array[RID] = []
		for attempt in 4:
			query.exclude = skip
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				break
			var piece := _furniture_of(hit.collider)
			# What the camera looks at (the Mother Tree in the middle) never fades.
			if piece != null and Vector2(piece.global_position.x - target.x, piece.global_position.z - target.z).length() < 2.0:
				piece = null
				skip.append(hit.rid)
				continue
			if piece != null or (hit.collider and hit.collider.is_in_group("people")):
				# Furniture and people in the way: seen through, not dodged.
				if piece != null:
					occluders.append(piece)
				skip.append(hit.rid)
				continue
			# A wall or the roof: the camera stays in front of it.
			reach = maxf(0.5, target.distance_to(hit.position) - ARM_MARGIN)
			break
		_fade_occluders(occluders)
	# Shorten at once (never clip into the obstacle), grow back smoothly.
	if _arm < 0.0 or reach < _arm:
		_arm = reach
	else:
		_arm = lerpf(_arm, reach, 0.12)
	return _arm


## The draggable piece of furniture a collider belongs to, or null.
func _furniture_of(node) -> Node3D:
	while node != null:
		if node is Node3D and node.is_in_group("draggable"):
			return node
		node = node.get_parent()
	return null


## Pieces between the camera and the view fade to 35 %; the others come back.
func _fade_occluders(occluders: Array) -> void:
	for piece in _faded.duplicate():
		if not is_instance_valid(piece):
			_faded.erase(piece)
		elif not occluders.has(piece):
			_set_see_through(piece, false)
			_faded.erase(piece)
	for piece in occluders:
		if not _faded.has(piece):
			_set_see_through(piece, true)
			_faded.append(piece)


func _set_see_through(piece: Node3D, on: bool) -> void:
	for mesh in piece.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).transparency = 0.65 if on else 0.0


func _apply() -> void:
	var yaw := deg_to_rad(base_yaw + _yaw)
	var tilt := deg_to_rad(_pitch)
	var direction := Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt))
	if interior and not inspecting:
		_apply_interior(direction)
		return
	# Isometric view: the camera (and its near clipping plane) moves in front
	# of the first wall, post or shelf between it and the shop, so nothing
	# outside or in front ever blocks the view. The framing does not change.
	var arm := distance
	if _has_room:
		arm = _spring(pivot, direction, distance)
		if arm < 2.5:
			arm = distance
	look_at_from_position(pivot + direction * arm, pivot, Vector3.UP)


## From inside: the look-at point is kept in the room, and the camera backs
## away from it (the zoom) only as far as the walls and the roof allow.
func _apply_interior(direction: Vector3) -> void:
	var box := interior_box.grow(-INTERIOR_MARGIN)
	# Stay under the ceiling: the camera never leaves the room.
	box.size.y = minf(box.size.y, INTERIOR_CEILING - box.position.y)
	var target := Vector3(clampf(pivot.x, box.position.x + 0.5, box.end.x - 0.5), 0.6, clampf(pivot.z, box.position.z + 0.5, box.end.z - 0.5))
	# Aim a little past the point, towards the far corner: more of the room.
	var across := Vector3(-direction.x, 0, -direction.z).normalized() * 1.2
	target = Vector3(clampf(target.x + across.x, box.position.x + 0.5, box.end.x - 0.5), 0.6, clampf(target.z + across.z, box.position.z + 0.5, box.end.z - 0.5))
	var reach := size * 0.55
	for axis in 3:
		var d := direction[axis]
		if absf(d) < 0.0001:
			continue
		var bound: float = box.end[axis] if d > 0.0 else box.position[axis]
		reach = minf(reach, (bound - target[axis]) / d)
	reach = maxf(reach, MIN_REACH)
	# The spring arm: in front of any post, shelf or wall in between, sliding
	# along it as the view turns.
	reach = minf(reach, _spring(target, direction, reach))
	var from := target + direction * reach
	projection = PROJECTION_PERSPECTIVE
	fov = clampf(interior_fov + fov_zoom, 35.0, 110.0)
	near = 0.05
	if _cine > 0.001:
		# The cinematic close-up: aimed right at the point, from inside the
		# room, with a longer lens; blended with the usual view.
		var aim := pivot
		var close := aim + direction * maxf(size * 0.5, 0.7)
		close = Vector3(clampf(close.x, box.position.x, box.end.x), clampf(close.y, 0.4, box.end.y), clampf(close.z, box.position.z, box.end.z))
		var w := smoothstep(0.0, 1.0, _cine)
		from = from.lerp(close, w)
		target = target.lerp(aim, w)
		fov = lerpf(clampf(interior_fov + fov_zoom, 35.0, 110.0), CINEMATIC_FOV, w)
	# The general view: from high up in the room's corner on the camera's
	# side, a wide lens over the whole floor.
	if wide > 0.001 and _cine <= 0.001:
		var w := smoothstep(0.0, 1.0, wide)
		var centre := box.get_center()
		var sx := 1.0 if direction.x >= 0.0 else -1.0
		var sz := 1.0 if direction.z >= 0.0 else -1.0
		var corner := Vector3(centre.x + sx * (box.size.x * 0.5 - 0.25), box.end.y - 0.08, centre.z + sz * (box.size.z * 0.5 - 0.25))
		var floor_aim := Vector3(centre.x - sx * box.size.x * 0.12, 0.0, centre.z - sz * box.size.z * 0.12)
		from = from.lerp(corner, w)
		target = target.lerp(floor_aim, w)
		fov = lerpf(fov, WIDE_FOV + fov_zoom, w)
	look_at_from_position(from, target, Vector3.UP)


# ------------------------------------------------------------ micro-vision --

## Flies in close to a plant: perspective lens, shallow depth of field, a
## slow orbit. Mouse wheel moves closer or further; Esc, a click or the
## right button comes back.
func inspect(target: Node3D) -> void:
	if inspecting or not is_instance_valid(target):
		return
	inspecting = true
	# The room's speech bubbles and badges hide behind the magnifier (Visitor).
	Engine.set_meta("inspecting", true)
	_inspect_target = target
	_inspect_angle = deg_to_rad(base_yaw + _yaw)
	_inspect_distance = clampf(_plant_height(target) * 1.4, 0.7, 2.2)
	_set_game_input(false)
	_show_ui(false)
	projection = PROJECTION_PERSPECTIVE
	fov = 30.0
	near = 0.02
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = false  # TEMP perf: disabled (was true)
	lens.dof_blur_near_enabled = false  # TEMP perf: disabled (was true)
	lens.dof_blur_amount = 0.18
	attributes = lens
	# Start further out and glide in.
	var final_distance := _inspect_distance
	_inspect_distance = final_distance * 3.0
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT) \
		.tween_property(self, "_inspect_distance", final_distance, 1.4)


func stop_inspecting() -> void:
	if not inspecting:
		return
	inspecting = false
	Engine.set_meta("inspecting", false)
	inspection_ended.emit.call_deferred()
	_inspect_target = null
	projection = PROJECTION_PERSPECTIVE if interior else PROJECTION_ORTHOGONAL
	near = 0.1
	attributes = _game_lens
	_set_game_input(true)
	_show_ui(true)
	_apply()


func _input(event: InputEvent) -> void:
	if not inspecting:
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_inspect_distance = maxf(0.35, _inspect_distance * 0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				_inspect_distance = minf(4.0, _inspect_distance * 1.1)
			MOUSE_BUTTON_LEFT:
				# The inspection lens: a click on a symptom of the creature
				# reveals it (instead of leaving the close-up).
				if not (is_instance_valid(_inspect_target) and _inspect_target.has_method("inspect_click") and _inspect_target.inspect_click(event.position)):
					stop_inspecting()
			_:
				stop_inspecting()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		stop_inspecting()
		get_viewport().set_input_as_handled()


func _orbit_inspect(delta: float) -> void:
	if not is_instance_valid(_inspect_target):
		stop_inspecting()
		return
	_inspect_angle += delta * 0.18
	var focus := _inspect_target.global_position + Vector3(0, _plant_height(_inspect_target) * 0.65, 0)
	var offset := Vector3(sin(_inspect_angle), 0.45, cos(_inspect_angle)).normalized() * _inspect_distance
	look_at_from_position(focus + offset, focus, Vector3.UP)
	# Sharp on the plant, soft before and behind it.
	var lens := attributes as CameraAttributesPractical
	if lens:
		lens.dof_blur_far_distance = _inspect_distance + 0.25
		lens.dof_blur_far_transition = maxf(0.4, _inspect_distance * 0.8)
		lens.dof_blur_near_distance = maxf(0.05, _inspect_distance - 0.35)
		lens.dof_blur_near_transition = 0.2


func _plant_height(target: Node3D) -> float:
	if target.has_method("inspect_height"):
		return target.inspect_height()
	var top := 0.5
	for child in target.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = child.global_transform * child.get_aabb()
		top = maxf(top, box.end.y - target.global_position.y)
	return minf(top, 2.5)


## The room's own controls (picking, dragging) pause while inspecting.
func _set_game_input(on: bool) -> void:
	var game := get_parent()
	if game:
		game.set_process_unhandled_input(on)
		game.set_process_input(on)


func _show_ui(on: bool) -> void:
	for path in ["../UI", "../PostFX"]:
		var layer := get_node_or_null(path) as CanvasLayer
		if layer:
			layer.visible = on
	if _inspect_hint == null:
		_inspect_hint = CanvasLayer.new()
		var label := Label.new()
		label.text = "Micro-vision  ·  molette : approcher  ·  clic ou Échap : revenir"
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", Color(1, 0.98, 0.94))
		label.add_theme_color_override("font_outline_color", Color(0.2, 0.15, 0.1, 0.8))
		label.add_theme_constant_override("outline_size", 6)
		label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
		label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		label.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_inspect_hint.add_child(label)
		add_child(_inspect_hint)
	_inspect_hint.visible = not on
