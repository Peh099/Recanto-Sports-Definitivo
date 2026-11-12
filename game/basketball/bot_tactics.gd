extends BeehaveTree

class TacticalAction extends ActionLeaf:
	var choose: Callable

	func tick(_actor: Node, _blackboard: Blackboard) -> int:
		return SUCCESS if choose.call() else FAILURE


var court: Node3D
var slot: int
var target := Vector3.ZERO
var facing := Vector3.ZERO
var speed := 3.45
var action: StringName
var pass_to := -1
var _drive_side := 1.0
var _lane_time := 0.0


func configure(match_court: Node3D, index: int) -> void:
	court = match_court
	slot = index
	name = "TaticaBot%d" % (slot + 1)
	process_thread = ProcessThread.MANUAL
	actor = court.roster[slot]
	var selector := SelectorComposite.new()
	selector.name = "LerQuadra"
	add_child(selector)
	_branch(selector, "DisputaInicial", _tip)
	_branch(selector, "BolaLivre", _loose_ball)
	_branch(selector, "ConduzirOuFinalizar", _offense)
	_branch(selector, "MarcarOuCobrir", _defend)
	_branch(selector, "AbrirEspaco", _support)


func dribble_hand() -> float:
	return _drive_side


func _branch(selector: Node, label: String, choose: Callable) -> void:
	var branch := TacticalAction.new()
	branch.name = label
	branch.choose = choose
	selector.add_child(branch)


func plan(dt: float) -> void:
	action = &""
	pass_to = -1
	facing = Vector3.ZERO
	speed = 3.45
	_lane_time = maxf(_lane_time - dt, 0.0)
	tick()
	target.x = clampf(target.x, -6.35, 6.35)
	target.z = clampf(target.z, -10.9, 10.9)


func _tip() -> bool:
	if not court.opening_tip:
		return false
	var team: int = court._team(slot)
	var chaser: int = _closest(team, Vector3.ZERO)
	target = Vector3.ZERO if slot == chaser else _spacing(court._hoop(team), Vector3.ZERO)
	facing = court.ball.position - _at(slot)
	if slot == chaser and court.ball_velocity.y < 0.0 and court.ball.position.y < 4.15 and _distance(_at(slot), target) < 1.10:
		action = &"jump"
	return true


func _loose_ball() -> bool:
	if court.owner_index >= 0:
		return false
	var team: int = court._team(slot)
	var rim: Vector3 = court._hoop(team)
	var vertical: float = court.ball_velocity.y
	var gravity: float = court._gravity()
	var height: float = court.ball.position.y - 0.88
	var intercept := clampf((vertical + sqrt(maxf(vertical * vertical + 2.0 * gravity * height, 0.0))) / gravity, 0.0, 0.48)
	var rebound: Vector3 = court.ball.position + court.ball_velocity * intercept
	rebound.x = clampf(rebound.x, -6.3, 6.3)
	rebound.z = clampf(rebound.z, -10.8, 10.8)
	var intended: int = court.pass_target if court.flight_kind == "pass" else -1
	if intended == slot:
		target = rebound
		facing = court.ball.position - _at(slot)
		if court.aerial_target == slot and _distance(_at(slot), rebound) < 1.5:
			action = &"jump"
	elif intended >= 0 and court._team(intended) == team:
		target = _spacing(rim, rebound)
	elif _closest(team, rebound) == slot:
		target = rebound
		speed = 4.20
		facing = court.ball.position - _at(slot)
		var shot_in_reach: bool = court.flight_kind in ["shot", "dunk_reach"] and court.shot_team != team 			and _at(slot).y > 0.15 and facing.length() < 2.65
		if shot_in_reach:
			action = &"steal"
		elif court.ball_velocity.y < 0.0 and court.ball.position.y > 1.60 and court.ball.position.y < 3.40 and _distance(_at(slot), rebound) < 1.2:
			action = &"jump"
	else:
		target = _spacing(rim, rebound)
	return true


func _offense() -> bool:
	if court.owner_index != slot:
		return false
	var at := _at(slot)
	var team: int = court._team(slot)
	var rim: Vector3 = court._hoop(team)
	var distance := _distance(at, rim)
	var pressure := _opponent_gap(team, at)
	var ahead := Vector3(0.0, 0.0, signf(rim.z))
	if _lane_time <= 0.0:
		var lane_origin := at + ahead * 1.50
		var left := _opponent_gap(team, lane_origin + Vector3.LEFT * 1.45)
		var right := _opponent_gap(team, lane_origin + Vector3.RIGHT * 1.45)
		if absf(left - right) > 0.28:
			_drive_side = -1.0 if left > right else 1.0
		_lane_time = 0.32
	target = at + ahead * 2.1 + Vector3.RIGHT * _drive_side * (1.5 if pressure < 1.9 else 0.48)
	if distance < 2.4 or absf(at.z - rim.z) < 1.4:
		target = rim - ahead * 2.1 + Vector3.RIGHT * _drive_side * 1.45
	if court.decision > 0.0:
		return true
	var late: bool = court.clock < 2.4 or (court.timed_match and court.match_seconds < 2.4)
	var clean_shot := distance < 6.1 and pressure > 1.35 and _line_clearance(team, at, rim) > 0.68
	pass_to = _open_teammate(rim, pressure)
	var human_open: bool = pass_to >= 0 and court._human_slot(pass_to)
	if (clean_shot and (not human_open or distance < 3.1)) or (late and distance < 12.0) or court._can_dunk(slot):
		action = &"shoot"
		target = at
		facing = rim - at
		return true
	if pass_to >= 0:
		action = &"pass"
		facing = _at(pass_to) - at
	return true


func _defend() -> bool:
	var team: int = court._team(slot)
	var carrier: int = court.owner_index
	if carrier < 0 or court._team(carrier) == team:
		return false
	var own_rim: Vector3 = court._hoop(1 - team)
	var at := _at(slot)
	var threat := _at(carrier)
	var mark := threat.move_toward(Vector3(own_rim.x, threat.y, own_rim.z), 1.22)
	var marker := _closest(team, mark)
	if marker == slot:
		var carrier_motion: Vector3 = court.movement_velocity[carrier]
		target = mark + carrier_motion.limit_length(4.0) * 0.15
		facing = threat - at
		speed = 4.10
		if threat.y > 0.42 and _distance(at, threat) < 1.40 and court.ball_gathered:
			action = &"jump"
		elif not court.ball_gathered and court._can_reach_dribble(slot):
			action = &"steal"
	else:
		var threat_slot := _cover_assignment(team, carrier, marker, own_rim)
		if threat_slot >= 0:
			var receiver := _at(threat_slot)
			target = receiver.move_toward(threat, 0.85).lerp(own_rim, 0.17)
		else:
			target = own_rim.lerp(threat, 0.38)
		facing = threat - at
	return true


func _support() -> bool:
	var carrier: int = court.owner_index
	var rim: Vector3 = court._hoop(court._team(slot))
	var at := _at(slot)
	var origin := _at(carrier)
	target = _spacing(rim, origin)
	facing = origin - at
	var toward_rim := Vector3(0.0, 0.0, signf(rim.z))
	var cut := rim - toward_rim * 1.45 + Vector3.RIGHT * signf(target.x) * 0.78
	if _distance(at, rim) < 5.2 and _distance(origin, rim) > _distance(at, rim) + 1.5 and _opponent_gap(court._team(slot), cut) > 1.65:
		target = cut
		if carrier == 0 and court.pass_charge >= 0.0 and _distance(at, cut) < 1.10:
			action = &"jump"
	return true


func _spacing(rim: Vector3, origin: Vector3) -> Vector3:
	var side := -1.0 if origin.x >= 0.0 else 1.0
	var rank := 0
	for i in range(slot):
		if i != court.owner_index and court._team(i) == court._team(slot):
			rank += 1
	if rank % 2 == 1:
		side *= -1.0
	var progress := clampf(origin.z * signf(rim.z) + (2.8 if rank % 2 == 0 else 0.7), -1.0, 7.7)
	return Vector3(side * (4.15 if rank % 2 == 0 else 4.95), 0.0, progress * signf(rim.z))


func _closest(team: int, point: Vector3) -> int:
	var nearest := -1
	var best := INF
	for i in court.roster.size():
		if court._team(i) != team or court.knock_time[i] > 0.0:
			continue
		var gap := _distance(_at(i), point)
		if court._human_slot(i):
			gap += 1.5
		if gap < best:
			best = gap
			nearest = i
	return nearest


func _cover_assignment(team: int, carrier: int, marker: int, rim: Vector3) -> int:
	var defenders: Array[int] = []
	var threats: Array[int] = []
	for i in court.roster.size():
		if i == marker or i == carrier or court.knock_time[i] > 0.0:
			continue
		if court._team(i) == team:
			defenders.append(i)
		else:
			threats.append(i)
	threats.sort_custom(func(a: int, b: int) -> bool: return _distance(_at(a), rim) < _distance(_at(b), rim))
	for threat in threats:
		if defenders.is_empty():
			break
		var receiver := _at(threat)
		defenders.sort_custom(func(a: int, b: int) -> bool: return _distance(_at(a), receiver) < _distance(_at(b), receiver))
		if defenders.pop_front() == slot:
			return threat
	return -1


func _open_teammate(rim: Vector3, pressure: float) -> int:
	var team: int = court._team(slot)
	var at := _at(slot)
	var best := 0.42
	var choice := -1
	for i in court.roster.size():
		if i == slot or court._team(i) != team or court.knock_time[i] > 0.0:
			continue
		var receiver := _at(i)
		var gap := _distance(at, receiver)
		if gap < 1.5 or gap > 12.5 or _line_clearance(team, at, receiver) < 0.72:
			continue
		var advantage := _distance(at, rim) - _distance(receiver, rim)
		var openness := _opponent_gap(team, receiver)
		if openness < 1.30:
			continue
		var human_bonus := 1.8 if court._human_slot(i) else 0.0
		var quality := advantage * 0.24 + (openness - pressure) * 0.46 - gap * 0.09 + human_bonus
		if quality > best:
			best = quality
			choice = i
	return choice


func _opponent_gap(team: int, point: Vector3) -> float:
	var gap := 5.0
	for i in court.roster.size():
		if court._team(i) != team and court.knock_time[i] <= 0.0:
			gap = minf(gap, _distance(_at(i), point))
	return gap


func _line_clearance(team: int, from: Vector3, to: Vector3) -> float:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var gap := INF
	for i in court.roster.size():
		if court._team(i) == team or court.knock_time[i] > 0.0:
			continue
		var at := _at(i)
		var p := Vector2(at.x, at.z)
		gap = minf(gap, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return gap


func _at(index: int) -> Vector3:
	return court.roster[index].position


func _distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
