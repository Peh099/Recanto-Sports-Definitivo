extends Node3D
## The bar's caramel mutt: strolls round the room, sits, naps by the table and
## likes being petted. The host decides what it does (think); the guests only
## draw what the snapshot says (apply).

const T := preload("res://game/billiards/table.gd")
const STATE := preload("res://game/billiards/bar_state.gd")
enum { WALK, SIT, SLEEP, HAPPY }
## A ring round the pool table, clear of the furniture: it only ever walks
## from one spot to a neighbour, so it never crosses the table.
const PATH := [Vector2(-2.6, -4.5), Vector2(0.0, -3.7), Vector2(2.3, -4.2), Vector2(2.3, -1.2), Vector2(2.3, 1.6),
	Vector2(1.4, 3.9), Vector2(-0.9, 4.1), Vector2(-2.7, 3.6), Vector2(-3.0, 1.4), Vector2(-3.0, -1.4)]
const CARAMEL := Color("#c98446")
const LIGHT := Color("#ecc48f")
const DARK := Color("#3b2620")

var mode := SIT
var spot := 8
var at := Vector2(-3.0, 1.4)
var yaw := 0.6
var left := 3.0
var rng := RandomNumberGenerator.new()
var _goal := Vector2(-3.0, 1.4)
var _goal_yaw := 0.6
var _way := 1
var _time := 0.0
var _sit := 1.0
var _lie := 0.0
var _body: Node3D
var _head: Node3D
var _tail: Node3D
var _legs: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _zzz: Label3D

func _ready() -> void:
	name = "Caramelo"
	_body = Node3D.new()
	add_child(_body)
	_ball(_body, Vector3(0, 0, 0.12), Vector3(0.115, 0.115, 0.15), CARAMEL)
	_ball(_body, Vector3(0, 0.005, -0.10), Vector3(0.105, 0.10, 0.16), CARAMEL)
	_ball(_body, Vector3(0, -0.035, 0.17), Vector3(0.085, 0.085, 0.10), LIGHT)
	_head = Node3D.new()
	_body.add_child(_head)
	_head.position = Vector3(0, 0.15, 0.25)
	_ball(_head, Vector3.ZERO, Vector3(0.095, 0.09, 0.095), CARAMEL)
	_ball(_head, Vector3(0, -0.025, 0.09), Vector3(0.05, 0.042, 0.07), LIGHT)
	_ball(_head, Vector3(0, -0.008, 0.155), Vector3(0.018, 0.015, 0.014), DARK)
	for side in [-1.0, 1.0]:
		_eyes.append(_ball(_head, Vector3(side * 0.042, 0.022, 0.082), Vector3(0.013, 0.016, 0.010), DARK))
		var ear := _ball(_head, Vector3(side * 0.088, 0.02, -0.005), Vector3(0.022, 0.062, 0.042), Color("#8f5528"))
		ear.rotation.z = side * 0.35
	T.rod(_body, Vector3(0, 0.07, 0.19), Vector3(0, 0.095, 0.205), 0.082, Color("#d63d3d"))
	_tail = Node3D.new()
	_body.add_child(_tail)
	_tail.position = Vector3(0, 0.05, -0.24)
	T.rod(_tail, Vector3.ZERO, Vector3(0, 0.13, -0.08), 0.022, CARAMEL, 0.011)
	for z in [0.17, -0.17]:
		for side in [-1.0, 1.0]:
			var leg := Node3D.new()
			_body.add_child(leg)
			leg.position = Vector3(side * 0.065, -0.04, z)
			T.rod(leg, Vector3.ZERO, Vector3(0, -0.21, 0), 0.034, CARAMEL, 0.025)
			_ball(leg, Vector3(0, -0.215, 0.015), Vector3(0.032, 0.022, 0.044), LIGHT)
			_legs.append(leg)
	_zzz = Label3D.new()
	_zzz.text = "z z z"
	_zzz.pixel_size = 0.0016
	_zzz.font_size = 48
	_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_zzz)
	_pose(1.0)

static func _ball(parent: Node3D, where: Vector3, radii: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	node.mesh = mesh
	node.material_override = T.material(tint, 0.85)
	node.scale = radii
	node.position = where
	parent.add_child(node)
	return node

## Host: one step of what it does. [param people] are the athletes' floor
## spots: it waits for who stands in its way.
func think(dt: float, people: Array) -> void:
	left -= dt
	if mode == WALK:
		var goal: Vector2 = PATH[spot]
		var way := at.direction_to(goal)
		var blocked := false
		for person: Vector2 in people:
			if person.distance_to(at) < 0.75 and way.dot(at.direction_to(person)) > 0.45: blocked = true
		if blocked:
			if left < -2.5:
				# Nobody moves: back the way it came.
				_way = -_way
				spot = posmod(spot + _way, PATH.size())
				left = 0.0
			return
		left = maxf(left, 0.0)
		yaw = lerp_angle(yaw, atan2(way.x, way.y), 1.0 - exp(-dt * 6.0))
		at = at.move_toward(goal, dt * STATE.value("cachorro_velocidade", 0.75))
		if at.distance_to(goal) < 0.01:
			mode = SLEEP if rng.randf() < 0.25 else SIT
			left = _pause("cachorro_sono_s" if mode == SLEEP else "cachorro_pausa_s")
	elif left <= 0.0:
		if rng.randf() < 0.3: _way = -_way
		spot = posmod(spot + _way, PATH.size())
		mode = WALK
		left = 0.0

func _pause(key: String) -> float:
	var span: Array = STATE.tuning().get(key, [3.0, 8.0])
	return rng.randf_range(float(span[0]), float(span[1]))

## Someone at [param person] pets it.
func pet(person: Vector2) -> void:
	# Stopped halfway, it still goes to the same spot afterwards.
	if mode == WALK: spot = posmod(spot - _way, PATH.size())
	mode = HAPPY
	left = 2.6
	var way := at.direction_to(person)
	yaw = atan2(way.x, way.y)

func wake() -> void:
	if mode == SLEEP:
		mode = SIT
		left = 2.5

func snapshot() -> Array:
	return [at, yaw, mode]

func apply(data: Array) -> void:
	if data.size() != 3: return
	at = data[0]
	yaw = float(data[1])
	mode = int(data[2])

## Draws it; [param follow] eases toward the snapshots on a guest.
func draw(dt: float, follow: bool) -> void:
	_time += dt
	_goal = _goal.lerp(at, 1.0 - exp(-dt * 12.0)) if follow else at
	_goal_yaw = lerp_angle(_goal_yaw, yaw, 1.0 - exp(-dt * 8.0))
	_pose(1.0 - exp(-dt * 5.0))

func _pose(ease: float) -> void:
	position = Vector3(_goal.x, 0, _goal.y)
	rotation.y = _goal_yaw
	_sit = lerpf(_sit, 1.0 if mode == SIT else 0.0, ease)
	_lie = lerpf(_lie, 1.0 if mode == SLEEP else 0.0, ease)
	var walking := mode == WALK
	var stride := _time * 9.0
	_body.position = Vector3(0, lerpf(0.275 - 0.055 * _sit, 0.115, _lie) + (absf(sin(stride)) * 0.012 if walking else 0.0), 0)
	_body.rotation.x = -0.55 * _sit
	_head.rotation.x = 0.50 * _sit + 0.35 * _lie + (sin(_time * 10.0) * 0.08 if mode == HAPPY else 0.0)
	_head.rotation.z = sin(_time * 5.0) * 0.16 if mode == HAPPY else 0.0
	_head.position.y = lerpf(0.15, 0.06, _lie)
	_tail.rotation.z = sin(_time * (22.0 if mode == HAPPY else 7.0)) * (0.75 if mode == HAPPY else 0.28) * (1.0 - _lie)
	_tail.rotation.x = -1.1 * _lie
	for i in _legs.size():
		var front := i < 2
		var swing := sin(stride + (PI if i in [0, 3] else 0.0)) * 0.5 if walking else 0.0
		_legs[i].rotation.x = swing + _sit * (0.55 if front else -0.85) + _lie * (-1.45 if front else 1.45)
	for eye in _eyes: eye.scale.y = lerpf(0.016, 0.003, 1.0 if mode in [SLEEP, HAPPY] else 0.0)
	_zzz.visible = mode == SLEEP
	_zzz.position = Vector3(0.05, 0.42 + 0.05 * sin(_time * 1.6), 0.2)
