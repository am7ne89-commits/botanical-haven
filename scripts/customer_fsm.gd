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
## Step 1: with the baked NavigationMesh (ShopNavigation), each leg of the
## walk (door, shelf, queue...) is followed with a NavigationAgent3D
## (get_next_path_position) and RVO avoidance (radius 0.42 m, max speed
## 2.2 m/s), so customers walk around the furniture and around each other.
## Without it (room still baking), the waypoint grid path is followed.
const AGENT_RADIUS := 0.42
const AGENT_MAX_SPEED := 2.2
var _agent: NavigationAgent3D
var _use_agent := false
var _safe := Vector3.ZERO
var _lean := 0.0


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
	_agent = _npc.get_node_or_null("NavAgent") as NavigationAgent3D
	if _agent == null:
		_agent = NavigationAgent3D.new()
		_agent.name = "NavAgent"
		_agent.radius = AGENT_RADIUS
		_agent.height = 1.7
		_agent.max_speed = AGENT_MAX_SPEED
		_agent.neighbor_distance = 3.0
		_agent.max_neighbors = 6
		_agent.time_horizon_agents = 1.2
		_agent.path_desired_distance = 0.35
		_agent.target_desired_distance = 0.3
		_agent.avoidance_enabled = true
		_npc.add_child(_agent)
	_agent.velocity_computed.connect(func(safe: Vector3): _safe = safe)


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
	var nav := get_tree().get_first_node_in_group("shop_navigation")
	_use_agent = _agent != null and nav != null and nav.ready_for_paths()
	var at := _npc.global_position
	for point in via + [goal]:
		if point == Vector3.INF:
			continue
		if _use_agent:
			# One leg per stop: the agent finds the way around the furniture.
			_points.append(Vector3(point.x, 0.0, point.z))
		else:
			var leg: Array = net.path(at, point) if net else [point]
			_points.append_array(leg)
		at = point
	_safe = Vector3.ZERO
	if _use_agent and not _points.is_empty():
		_agent.target_position = _points[0]
	_done = done
	_walking = true
	_best_left = INF
	_anchor = Vector3.INF
	_stuck = 0.0
	_hold_still()
	if _npc.get("state") != null:
		_npc.state = _npc.State.WAIT
	_npc.set("scripted", true)
	_play("walk")


## True when furniture (layer 1) stands between the visitor and `goal`.
func _blocked(goal: Vector3) -> bool:
	var from := _npc.global_position + Vector3(0, 0.5, 0)
	var to := Vector3(goal.x, 0.5, goal.z)
	if from.distance_to(to) < 0.3:
		return false
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	if _npc is CollisionObject3D:
		query.exclude = [(_npc as CollisionObject3D).get_rid()]
	return not _npc.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Stuck detection: for how long the visitor has stayed within 20 cm of
## one spot while walking (pushed against a wall or someone by RVO).
var _best_left := INF
var _anchor := Vector3.INF
var _stuck := 0.0
const STUCK_PUSH := 2.0
const STUCK_SKIP := 4.5


func stop() -> void:
	_walking = false
	_points.clear()
	if _agent:
		_agent.velocity = Vector3.ZERO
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
	var leg_goal: Vector3 = _points[0]
	var to_leg := Vector3(leg_goal.x - _npc.global_position.x, 0, leg_goal.z - _npc.global_position.z)
	# Walking on the spot (against a wall, a doorway or someone else):
	# after STUCK_PUSH s the avoidance lets go and they step straight on;
	# after STUCK_SKIP s this stop is given up (on to the next, or done).
	var here := Vector3(_npc.global_position.x, 0.0, _npc.global_position.z)
	if _anchor == Vector3.INF or here.distance_to(_anchor) > 0.2:
		_anchor = here
		_stuck = 0.0
	else:
		_stuck += delta
	if _stuck > STUCK_SKIP:
		_stuck = 0.0
		_best_left = INF
		_points.pop_front()
		if _use_agent and not _points.is_empty():
			_agent.target_position = _points[0]
		return
	var target := leg_goal
	if _use_agent:
		# This stop reached (or the agent at the edge of the walkable area
		# and the stop just beyond, like the street): on to the next.
		if to_leg.length() < (0.3 if _points.size() > 1 else 0.12):
			_best_left = INF
			_stuck = 0.0
			_points.pop_front()
			if not _points.is_empty():
				_agent.target_position = _points[0]
			return
		if not _agent.is_navigation_finished():
			target = _agent.get_next_path_position()
		elif _blocked(leg_goal):
			# The path ends at the edge of the walkable area and the stop lies
			# inside a piece of furniture (the counter, a desk): stay at the
			# edge, in front of it, instead of walking straight through.
			_points.pop_front()
			if not _points.is_empty():
				_agent.target_position = _points[0]
			return
	var to := Vector3(target.x - _npc.global_position.x, 0, target.z - _npc.global_position.z)
	# Round the corners: head for the next point a little before this one.
	if not _use_agent and _points.size() > 1 and to.length() < CORNER:
		_points.pop_front()
		return
	# Distance still to walk (to slow down smoothly before the end).
	var left := to_leg.length() if _use_agent else to.length()
	for i in range(1, _points.size()):
		left += Vector2(_points[i].x - _points[i - 1].x, _points[i].z - _points[i - 1].z).length()
	var heading := atan2(to.x, to.z)
	var signed_turn := wrapf(heading - _npc.rotation.y, -PI, PI)
	var turn := absf(signed_turn)
	_npc.rotation.y = lerp_angle(_npc.rotation.y, heading, clampf(delta * 8.0, 0.0, 1.0))
	# A slight lean into the turn, as people do.
	_lean = lerpf(_lean, clampf(-signed_turn * 0.12, -0.08, 0.08), clampf(delta * 6.0, 0.0, 1.0))
	# Facing away: turn on the spot first; in a bend, slow down.
	var wanted := 0.0 if turn > 1.4 else speed * clampf(1.0 - turn / PI * 1.3, 0.35, 1.0)
	wanted = minf(wanted, sqrt(2.0 * DECEL * left) + 0.15)
	_speed = move_toward(_speed, wanted, (ACCEL if wanted > _speed else DECEL * 2.0) * delta)
	var step := _speed * delta
	if _use_agent:
		# RVO: the agent turns the wished velocity into one that keeps clear
		# of the other people (applied from its last computed answer).
		var wish := to.normalized() * _speed if to.length() > 0.001 else Vector3.ZERO
		_agent.velocity = wish
		var move := _safe if _safe.length() > 0.001 or wish.length() < 0.001 else wish
		if _stuck > STUCK_PUSH:
			move = wish
		move.y = 0.0
		if move.length() * delta > to.length() and to.length() < 0.2:
			move = to / maxf(delta, 0.0001)
		_npc.global_position += move * delta
		_npc.global_position.y = 0.0
	elif to.length() <= step:
		_npc.global_position = Vector3(target.x, 0.0, target.z)
		_points.pop_front()
	else:
		_npc.global_position += to.normalized() * step
		_npc.global_position.y = 0.0
	if _npc.get("_has_model"):
		ModelLibrary.sync_walk(_npc, _speed, _time, _lean)
	elif _npc.has_method("stride"):
		_npc.stride(_speed)


func _finish() -> void:
	_walking = false
	_speed = 0.0
	_lean = 0.0
	_safe = Vector3.ZERO
	if _agent:
		_agent.velocity = Vector3.ZERO
	if _npc.get("_has_model"):
		ModelLibrary.sync_walk(_npc, 0.0, 0.0)
	elif _npc.has_method("stride"):
		_npc.stride(0.0)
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
