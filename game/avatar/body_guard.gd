extends Node
## Runs the athlete's body physics (body_collider.gd) every frame, after the
## sports, the cutscenes and the menus have posed the athlete (high process
## priority): arms are kept out of the head, the trunk, the pelvis, the legs
## and the registered obstacles, and held objects (racket, club, cue) out of
## the body. Installed on every athlete by avatar_look.attach().
##
## A sport tells the guard about its objects:
##   var guard := BODY_GUARD.of(athlete)
##   guard.hold("raquete", COLLIDER.held(racket, [1.0], points, 0.012, "raquete"))
##   guard.set_obstacles("mesa", [COLLIDER.box(...), ...])
## Keys let each system replace or drop its own entries (release(key),
## clear_obstacles(key)).

const COLLIDER := preload("res://game/avatar/body_collider.gd")
const ARM_LENGTHEN := preload("res://game/avatar/arm_lengthen.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")
## Runs after everything that poses an athlete (sports run at 0).
const PRIORITY := 900
## Athletes farther than this from the camera are not checked (m).
const FAR := 40.0
## Frames between looks for wardrobe meshes shown since the last bake.
const BAKE_EVERY := 90

var motion: MOTION
var avatar: Node3D
## Off: the guard does nothing (e.g. a replay that must show what was recorded).
var enabled := true
## The last solve: {"fixes", "gap", "label"}.
var last_report := {}
var _items := {}
var _obstacles := {}
## Sides (+1 = ".R") whose hand must not move, by key (anchor()).
var _anchors := {}
var _frame := 0
## Optional athlete root pushed horizontally out of solid world obstacles (excluding peers).
var push_root: Node3D = null
var push_margin := 0.015

func set_push_root(node: Node3D, margin := 0.015) -> void:
	push_root = node
	push_margin = margin

## Adds the guard to [param target] (the SportsAvatar node) for [param with_motion].
static func install(target: Node3D, with_motion: RefCounted) -> Node:
	if target == null or with_motion == null:
		return null
	var existing: Node = target.get_meta("body_guard") if target.has_meta("body_guard") else null
	if is_instance_valid(existing):
		return existing
	var guard: Node = load("res://game/avatar/body_guard.gd").new()
	guard.name = "BodyGuard"
	guard.motion = with_motion
	guard.avatar = target
	guard.process_priority = PRIORITY
	target.add_child(guard)
	target.set_meta("body_guard", guard)
	return guard

## The guard of the athlete under (or at) [param node]: the SportsAvatar
## itself, its parent, or a rig holding it. Null when there is none.
static func of(node: Node) -> Node:
	if node == null:
		return null
	if node.has_meta("body_guard"):
		return node.get_meta("body_guard")
	var avatar := node.get_node_or_null("SportsAvatar")
	if avatar == null:
		for child in node.find_children("SportsAvatar", "", true, false):
			avatar = child
			break
	if avatar != null and avatar.has_meta("body_guard"):
		return avatar.get_meta("body_guard")
	return null

## Registers (or replaces) a held object under [param key] (COLLIDER.held()).
func hold(key: String, item: Dictionary) -> void:
	_items[key] = item

## Drops the held object registered under [param key].
func release(key: String) -> void:
	_items.erase(key)

## Registers (or replaces) world shapes (COLLIDER.sphere/capsule/box) under
## [param key]: the arms stay out of them.
func set_obstacles(key: String, shapes: Array) -> void:
	_obstacles[key] = shapes

func clear_obstacles(key: String) -> void:
	_obstacles.erase(key)

## Pins the hands of [param sides] in place under [param key] (e.g. a
## billiards bridge on the cloth): the guard turns those elbows, never moves
## the hands. An empty list drops the key.
func anchor(key: String, sides: Array) -> void:
	if sides.is_empty():
		_anchors.erase(key)
	else:
		_anchors[key] = sides

## Every anchored side.
func anchored() -> Array:
	var out: Array = []
	for key in _anchors:
		for side in _anchors[key]:
			if not out.has(float(side)):
				out.append(float(side))
	return out

## Every registered obstacle shape (world).
func obstacles() -> Array:
	var out: Array = []
	for key in _obstacles:
		out.append_array(_obstacles[key])
	return out

## Every registered held object still alive.
func items() -> Array:
	var out: Array = []
	for key in _items.keys():
		var item: Dictionary = _items[key]
		if not is_instance_valid(item.get("node")):
			_items.erase(key)
			continue
		out.append(item)
	return out

func _process(_delta: float) -> void:
	if motion == null or motion.experimental_skeleton == null or not is_instance_valid(avatar):
		return
	_frame += 1
	if _frame % BAKE_EVERY == 0:
		ARM_LENGTHEN.bake_meshes(avatar, motion.experimental_skeleton)
	if not enabled or not avatar.is_visible_in_tree():
		return
	var camera := get_viewport().get_camera_3d() if get_viewport() != null else null
	if camera != null and camera.global_position.distance_to(avatar.global_position) > FAR:
		return
	var world_obs := obstacles()
	if push_root != null and is_instance_valid(push_root) and not _obstacles.is_empty():
		var static_obs: Array = []
		for key in _obstacles:
			if key != "peers":
				static_obs.append_array(_obstacles[key])
		if not static_obs.is_empty():
			COLLIDER.push_out(motion, push_root, static_obs, push_margin)
	last_report = COLLIDER.solve(motion, world_obs, items(), anchored())
