class_name CustomerFSM
extends Node
## One customer's journey through the shop, as a clear state machine:
##   ENTERING            through the door, from the street to inside
##   BROWSING_PLANTS     to a plant on display, admiring it a moment
##   QUEUING_AT_COUNTER  to the line, then the service spot
##   WAITING_SEATED      to a seat in the waiting corner (glides onto it)
##   RECEIVING_ORDER     at the counter, served by the player
##   LEAVING             back out through the door, then gone
## Every walk follows the shop's waypoint network (CustomerWaypoints:
## Marker3D points and a furniture-free grid), so nobody gets stuck, walks
## through a sofa or stacks on another customer. The FSM moves the person
## itself (the visitor's own wandering is switched off) and calls back when
## each walk ends. A child of the customer's node.

enum State { ENTERING, BROWSING_PLANTS, QUEUING_AT_COUNTER, WAITING_SEATED, RECEIVING_ORDER, LEAVING }
const NAMES := ["ENTERING", "BROWSING_PLANTS", "QUEUING_AT_COUNTER", "WAITING_SEATED", "RECEIVING_ORDER", "LEAVING"]

signal state_changed(state: int)
signal walk_finished(state: int)

var state := State.ENTERING
var speed := 1.05
## Natural walking: it speeds up and slows down (m/s^2), turns on the spot
## before setting off in a new direction, slows in sharp turns, rounds the
## corners of its path, and the walk cycle follows its real pace.
const ACCEL := 1.8
const DECEL := 1.4
const TURN_RATE := 6.0
const CORNER := 0.35
var _speed := 0.0
var _time := 0.0
var _npc: Node3D
var _points: Array = []
var _done := Callable()
var _walking := false


static func attach(npc: Node3D) -> CustomerFSM:
	var existing := npc.get_node_or_null("CustomerFSM") as CustomerFSM
	if existing:
		return existing
	var fsm := CustomerFSM.new()
	fsm.name = "CustomerFSM"
	npc.add_child(fsm)
	return fsm


func _ready() -> void:
	_npc = get_parent() as Node3D
	_hold_still()


## The visitor's own behaviour off: it stays in a waiting idle until told.
func _hold_still() -> void:
	if _npc and _npc.get("state") != null:
		if _npc.state != _npc.State.SIT:
			_npc.state = _npc.State.WAIT
		_npc.set("_timer", INF)
		_npc.set("_route", [] as Array[Vector3])
		_npc.set("_seat", null)


func set_state(new_state: int) -> void:
	if new_state != state:
		state = new_state
		state_changed.emit(state)


## Walks to `goal` in `new_state` (around the furniture), then calls `done`.
## `via`: points to pass through first (the door).
func walk(new_state: int, goal: Vector3, done := Callable(), via: Array = []) -> void:
	set_state(new_state)
	_points.clear()
	var net := CustomerWaypoints.of(get_tree())
	var at := _npc.global_position
	for point in via + [goal]:
		if point == Vector3.INF:
			continue
		var leg: Array = net.path(at, point) if net else [point]
		_points.append_array(leg)
		at = point
	_done = done
	_walking = true
	_hold_still()
	if _npc.get("state") != null:
		_npc.state = _npc.State.WAIT
	_npc.set("scripted", true)
	_play("walk")


func stop() -> void:
	_walking = false
	_points.clear()
	if _npc:
		_npc.set("scripted", false)


func _process(delta: float) -> void:
	if not _walking or _npc == null:
		return
	# Keep the visitor from wandering off on its own while it walks.
	_npc.set("_timer", INF)
	if _points.is_empty():
		_finish()
		return
	_time += delta
	var target: Vector3 = _points[0]
	var to := Vector3(target.x - _npc.global_position.x, 0, target.z - _npc.global_position.z)
	# Round the corners: head for the next point a little before this one.
	if _points.size() > 1 and to.length() < CORNER:
		_points.pop_front()
		return
	# Distance still to walk (to slow down smoothly before the end).
	var left := to.length()
	for i in range(1, _points.size()):
		left += Vector2(_points[i].x - _points[i - 1].x, _points[i].z - _points[i - 1].z).length()
	var heading := atan2(to.x, to.z)
	var turn := absf(wrapf(heading - _npc.rotation.y, -PI, PI))
	_npc.rotation.y = lerp_angle(_npc.rotation.y, heading, clampf(delta * 8.0, 0.0, 1.0))
	# Facing away: turn on the spot first; in a bend, slow down.
	var wanted := 0.0 if turn > 1.4 else speed * clampf(1.0 - turn / PI * 1.3, 0.35, 1.0)
	wanted = minf(wanted, sqrt(2.0 * DECEL * left) + 0.15)
	_speed = move_toward(_speed, wanted, (ACCEL if wanted > _speed else DECEL * 2.0) * delta)
	var step := _speed * delta
	if to.length() <= step:
		_npc.global_position = Vector3(target.x, 0.0, target.z)
		_points.pop_front()
	else:
		_npc.global_position += to.normalized() * step
		_npc.global_position.y = 0.0
	if _npc.get("_has_model"):
		ModelLibrary.sync_walk(_npc, _speed, _time)


func _finish() -> void:
	_walking = false
	_speed = 0.0
	if _npc.get("_has_model"):
		ModelLibrary.sync_walk(_npc, 0.0, 0.0)
	_npc.set("scripted", false)
	_play("idle")
	walk_finished.emit(state)
	var done := _done
	_done = Callable()
	if done.is_valid():
		done.call()


## Faces a point (turning in place).
func face(point: Vector3) -> void:
	var to := point - _npc.global_position
	if Vector2(to.x, to.z).length() > 0.01:
		_npc.rotation.y = atan2(to.x, to.z)


func _play(anim: String) -> void:
	if _npc == null:
		return
	# Keeps the visitor's own animation switch in step with ours.
	_npc.set("_anim", anim)
	if _npc.get("_has_model"):
		ModelLibrary.play(_npc, anim)


func state_name() -> String:
	return NAMES[state]
