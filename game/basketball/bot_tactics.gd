extends BeehaveTree
## A basketball bot's choices each frame (a Beehave selector: opening tip,
## loose ball, offense, defense, spacing). Roles shared by a team (who goes
## for the ball, who marks the carrier, who covers whom) are claimed through
## court.bot_roles with a margin for whoever has them (bot_roles.gd), so the
## bots play a match on their own whatever the player does: the player takes
## a role only when actually doing it (going for the ball, on the carrier).

const ROLES := preload("res://game/basketball/bot_roles.gd")

class TacticalAction extends ActionLeaf:
	var choose: Callable
	## The tactics this branch belongs to and its label, recorded in
	## tactics.doing when the branch is chosen.
	var tactics: Node
	var label := ""

	func tick(_actor: Node, _blackboard: Blackboard) -> int:
		if not choose.call():
			return FAILURE
		tactics.set("doing", label)
		return SUCCESS


var court: Node3D
var slot: int
var target := Vector3.ZERO
var facing := Vector3.ZERO
var speed := 3.45
var action: StringName
var pass_to := -1
## True while the bot runs onto the ball (a loose ball or a pass to it): no
## slowing down on arrival and less give to the bodies around it.
var chase := false
## The branch the bot followed last (diagnostics: "BolaLivre", "MarcarOuCobrir"...).
var doing := ""
var _drive_side := 1.0
var _lane_time := 0.0
## Which side of the court the bot spaces to (±1, 0 = not chosen yet) and how
## long it keeps cutting to the rim (s), so neither flips back and forth.
var _space_side := 0.0
var _cut_time := 0.0
## True while the ball handler, stopped under the rim, moves back out to
## reset (until reposicionar_ate from the rim), so it does not flip between
## attacking and resetting at one distance.
var _resetting := false
## Where the marker last read the ball handler (eased by marcacao_reacao_s)
## and whom it was reading; the frame's step, for that easing.
var _seen_threat := Vector3.ZERO
var _seen_carrier := -1
var _dt := 1.0 / 60.0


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
	branch.tactics = self
	branch.label = label
	selector.add_child(branch)


func plan(dt: float) -> void:
	_dt = dt
	action = &""
	pass_to = -1
	chase = false
	facing = Vector3.ZERO
	speed = 3.45
	_lane_time = maxf(_lane_time - dt, 0.0)
	_cut_time = maxf(_cut_time - dt, 0.0)
	tick()
	# Positions stay off the fence; running onto the ball goes wherever it is.
	var limit: Vector2 = court.reach_limit() if chase else Vector2(6.35, 10.9)
	target.x = clampf(target.x, -limit.x, limit.x)
	target.z = clampf(target.z, -limit.y, limit.y)


func _tip() -> bool:
	if not court.opening_tip:
		return false
	var team: int = court._team(slot)
	var chaser := _claim("salto%d" % team, team, Vector3.ZERO, &"penalty")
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
	if court.ball.position.y < 0.6:
		# Rolling or bouncing low: meet it where it will be when the bot gets there.
		var values := ROLES.tuning()
		var roll := Vector3(court.ball_velocity.x, 0.0, court.ball_velocity.z)
		var reach_time := _distance(_at(slot), court.ball.position) / float(values.get("perseguir_velocidade", 4.2))
		rebound = court.ball.position + roll * minf(reach_time, float(values.get("bola_rolando_previsao_max", 0.8)))
	var limit: Vector2 = court.reach_limit()
	rebound.x = clampf(rebound.x, -limit.x, limit.x)
	rebound.z = clampf(rebound.z, -limit.y, limit.y)
	var intended: int = court.pass_target if court.flight_kind == "pass" else -1
	if intended == slot:
		target = rebound
		chase = true
		facing = court.ball.position - _at(slot)
		if court.aerial_target == slot and _distance(_at(slot), rebound) < 1.5:
			action = &"jump"
	elif intended >= 0 and court._team(intended) == team:
		target = _spacing(rim, rebound)
	elif _claim("bola%d" % team, team, rebound, &"going") == slot:
		target = rebound
		chase = true
		speed = float(ROLES.tuning().get("perseguir_velocidade", 4.2))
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
	var values := ROLES.tuning()
	if _lane_time <= 0.0:
		var lane_origin := at + ahead * 1.50
		var left := _opponent_gap(team, lane_origin + Vector3.LEFT * 1.45)
		var right := _opponent_gap(team, lane_origin + Vector3.RIGHT * 1.45)
		if absf(left - right) > float(values.get("infiltracao_diferenca", 0.5)):
			_drive_side = -1.0 if left > right else 1.0
		_lane_time = float(values.get("infiltracao_reavaliar", 0.9))
	target = at + ahead * 2.1 + Vector3.RIGHT * _drive_side * (1.5 if pressure < 1.9 else 0.48)
	if distance < float(values.get("reposicionar_de", 2.4)) or absf(at.z - rim.z) < 1.4:
		_resetting = true
	elif distance > float(values.get("reposicionar_ate", 3.6)):
		_resetting = false
	if _resetting:
		target = rim - ahead * 2.1 + Vector3.RIGHT * _drive_side * 1.45
	if court.decision > 0.0:
		return true
	var late: bool = court.clock < 2.4 or (court.timed_match and court.match_seconds < 2.4)
	var quality: float = ROLES.shot_quality(values, distance, pressure, _line_clearance(team, at, rim))
	var clean_shot: bool = quality >= ROLES.shot_bar(values, court.clock)
	pass_to = _open_teammate(rim, pressure)
	var human_open: bool = pass_to >= 0 and court._human_slot(pass_to)
	# Prefers the player when open, but a clean look close in is taken.
	var own_shot := distance < float(values.get("arremesso_livre_jogador_ate", 4.5))
	if (clean_shot and (not human_open or own_shot)) or (late and distance < 12.0) or court._can_dunk(slot):
		action = &"shoot"
		target = at
		facing = rim - at
		return true
	if pass_to >= 0:
		# Plants and squares up to the receiver before passing (basketball.gd
		# waits for passe_alinhamento_max), never passing over the shoulder.
		action = &"pass"
		target = at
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
	var tuning := ROLES.tuning()
	# The marker gives the ball handler room and reads them a moment late
	# (bots_basquete.json marcacao_*): a change of direction or a crossover
	# leaves it behind for an instant, so it can be dribbled past.
	if _seen_carrier != carrier:
		_seen_carrier = carrier
		_seen_threat = threat
	_seen_threat = _seen_threat.lerp(threat, 1.0 - exp(-_dt / maxf(float(tuning.get("marcacao_reacao_s", 0.3)), 0.01)))
	var cushion := float(tuning.get("marcacao_distancia", 1.9))
	var mark := _seen_threat.move_toward(Vector3(own_rim.x, _seen_threat.y, own_rim.z), cushion)
	var marker := _claim("marca%d" % team, team, mark, &"marking")
	if marker == slot:
		target = mark
		facing = threat - at
		speed = float(tuning.get("marcacao_velocidade", 3.9))
		if threat.y > 0.42 and _distance(at, threat) < 1.40 and court.ball_gathered:
			action = &"jump"
		elif not court.ball_gathered and court._can_reach_dribble(slot) \
				and randf() < float(tuning.get("roubo_tentativas_por_s", 0.35)) * _dt:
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
	if _cut_time > 0.0 or (_distance(at, rim) < 5.2 and _distance(origin, rim) > _distance(at, rim) + 1.5 and _opponent_gap(court._team(slot), cut) > 1.65):
		if _cut_time <= 0.0:
			_cut_time = float(ROLES.tuning().get("corte_manter", 1.0))
		target = cut
		if carrier == 0 and court.pass_charge >= 0.0 and _distance(at, cut) < 1.10:
			action = &"jump"
	return true


func _spacing(rim: Vector3, origin: Vector3) -> Vector3:
	# Away from the ball's side; it changes only once the ball is well across.
	var away := -1.0 if origin.x >= 0.0 else 1.0
	if _space_side == 0.0 or (away != _space_side and absf(origin.x) > float(ROLES.tuning().get("espaco_trocar_lado", 1.2))):
		_space_side = away
	var side := _space_side
	var rank := 0
	for i in range(slot):
		if i != court.owner_index and court._team(i) == court._team(slot):
			rank += 1
	if rank % 2 == 1:
		side *= -1.0
	var progress := clampf(origin.z * signf(rim.z) + (2.8 if rank % 2 == 0 else 0.7), -1.0, 7.7)
	return Vector3(side * (4.15 if rank % 2 == 0 else 4.95), 0.0, progress * signf(rim.z))


## Who of [param team] takes [param role] (a court.bot_roles key) toward
## [param point], the one who has it keeping it unless another is clearly
## closer. A player: [param human_rule] &"penalty" counts them farther,
## &"going" only while running at the point (or reaching to catch),
## &"marking" only when already on it (then before any bot).
func _claim(role: String, team: int, point: Vector3, human_rule: StringName) -> int:
	var values := ROLES.tuning()
	var gaps := {}
	for i in court.roster.size():
		if court._team(i) != team or court.knock_time[i] > 0.0:
			continue
		var gap := _distance(_at(i), point)
		if court._human_slot(i):
			if human_rule == &"penalty":
				gap += float(values.get("jogador_penalidade", 1.5))
			elif human_rule == &"going":
				if not _human_going(i, point):
					continue
			elif human_rule == &"marking":
				if gap > float(values.get("jogador_marcando", 1.2)):
					continue
				gap = 0.0
		gaps[i] = gap
	var chosen: int = ROLES.pick(gaps, int(court.bot_roles.get(role, -1)), float(values.get("papel_manter", 0.9)))
	court.bot_roles[role] = chosen
	return chosen


## True when player [param index] is going for [param point]: running at it
## or reaching to catch.
func _human_going(index: int, point: Vector3) -> bool:
	if court.catch_attempts.has(index):
		return true
	var to_point := point - _at(index)
	to_point.y = 0.0
	if to_point.length() < 0.6:
		return true
	var motion: Vector3 = court.movement_velocity[index]
	return Vector3(motion.x, 0.0, motion.z).dot(to_point.normalized()) > float(ROLES.tuning().get("jogador_indo_velocidade", 1.0))


## The receiver bot [param slot] covers (or -1): the threats nearest the
## rim first, each to the closest bot still free, a bot keeping the receiver
## it covered unless another bot is clearly closer. Only bots cover: the
## player is never counted on.
func _cover_assignment(team: int, carrier: int, marker: int, rim: Vector3) -> int:
	var defenders: Array[int] = []
	var threats: Array[int] = []
	for i in court.roster.size():
		if i == marker or i == carrier or court.knock_time[i] > 0.0:
			continue
		if court._team(i) == team:
			if not court._human_slot(i):
				defenders.append(i)
		else:
			threats.append(i)
	threats.sort_custom(func(a: int, b: int) -> bool: return _distance(_at(a), rim) < _distance(_at(b), rim))
	var keep := float(ROLES.tuning().get("cobertura_manter", 0.8))
	var result := -1
	for threat in threats:
		if defenders.is_empty():
			break
		var receiver := _at(threat)
		var gaps := {}
		var holder := -1
		for defender in defenders:
			gaps[defender] = _distance(_at(defender), receiver)
			if int(court.bot_roles.get("cobre%d" % defender, -1)) == threat:
				holder = defender
		var chosen: int = ROLES.pick(gaps, holder, keep)
		defenders.erase(chosen)
		if chosen == slot:
			result = threat
	court.bot_roles["cobre%d" % slot] = result
	return result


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
		var human_bonus := float(ROLES.tuning().get("passe_bonus_jogador", 0.9)) if court._human_slot(i) else 0.0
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
