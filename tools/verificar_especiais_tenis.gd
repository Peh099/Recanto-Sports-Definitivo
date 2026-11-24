extends Node
## Real match regressions: gold-circle timing and the defender's aiming lock,
## including CPU, local opponents, doubles and LAN interpolation.
var court: Node3D
var checks := 0
var failures: Array[String] = []

func _ready() -> void:
	preload("res://tools/janela_oculta.gd").hide_window()
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok and label not in failures:
		failures.append(label)

func _fresh(count := 2, attacker := 0) -> void:
	court._prepare_players(count)
	court.lan.started = false
	court.smoke = false
	court.local_primary_slot = attacker
	court.local_two = false
	court.simple = false
	court.pause = false
	court.state = "rally"
	court.time = 5.0
	court.zone_owner = -1
	court.zone_phase = "none"
	court.last_hit = 1 - court._team(attacker)
	court.crossed = true
	court.service_flight = false
	court.bounces = 0
	court.incoming_kind = 0
	court.incoming_power = 0.0
	court.points = [0, 0]
	court.games = [0, 0]
	court.sets = [0, 0]
	court.break_slot = -1
	court.chance_owner = court._team(attacker)
	court.chance_position = Vector3(0, 0.05, court._side(attacker) * 6.0)
	court.chance.position = court.chance_position
	court.chance.show()
	for actor in count:
		court.athletes[actor].position = Vector3(0, 0, court._side(actor) * 8.0)
		court.energy[actor] = 100.0
		court.durability[actor] = 3
		court.spare[actor] = 2
		court.charging[actor] = false
		court.held[actor] = false
		court.buffer[actor] = -10.0
		court.shot_kind[actor] = 0
		court.charge_value[actor] = 0.0
		court.stun[actor] = 0.0
		court.rackets[actor].show()
		court.motion[actor] = Vector2.ZERO
		court.recoil[actor] = Vector2.ZERO
		court.trick_left[actor] = 0.0
		court.trick_pending[actor] = false
		court.pressed_at[actor] = -10.0
	court.athletes[attacker].position = court.chance_position * Vector3(1, 0, 1)
	court.ball.position = court.chance_position + Vector3(0, 1, -court._side(attacker) * 0.2)
	court.velocity = Vector3(0, -1, court._side(attacker) * 6)

func _run() -> void:
	court = load("res://game/tennis/tennis.tscn").instantiate()
	add_child(court)
	court.set_physics_process(false)
	court.set_process_input(false)
	court._start_match()
	for attacker in [0, 1]:
		for invalid in ["player-outside", "ball-after", "ball-passed-player"]:
			_fresh(2, attacker)
			var center: Vector3 = court.chance_position
			match invalid:
				"player-outside": court.athletes[attacker].position.x += court.ZONE_AREA_RADIUS + 0.01
				"ball-after": court.ball.position.z = center.z + court._side(attacker) * (court.ZONE_AREA_RADIUS + 0.01)
				"ball-passed-player": court.ball.position.z = center.z + court._side(attacker) * (court.R + 0.03)
			court._press(attacker, 5)
			_check(court.zone_owner == -1 and court.energy[attacker] == 100.0, "Zone rejects %s on side %d without spending energy" % [invalid, attacker])
		for approaching in [Vector3(0, 2, court._side(attacker) * 3.0), Vector3(0, 2, -court._side(attacker) * 4.0)]:
			_fresh(2, attacker)
			court.ball.position = approaching
			court.crossed = approaching.z * court._side(attacker) > 0.0
			court._press(attacker, 5)
			_check(court.zone_owner == attacker and court.zone_base == 5, "Zone can start inside the circle before the ball arrives or crosses the net")
		_fresh(2, attacker)
		court.athletes[attacker].position.x = court.ZONE_AREA_RADIUS
		court.ball.position.y = court.R + 0.01
		court.bounces = 1
		court.energy[attacker] = court.ZONE_COST
		court._press(attacker, 5)
		_check(court.zone_owner == attacker and court.zone_base == 5, "Zone accepts a legal low ball inside the visible circle")
	var ring := court.chance.mesh as TorusMesh
	_check(absf((ring.inner_radius + ring.outer_radius) * 0.5 - court.ZONE_AREA_RADIUS) < 0.00001, "Zone rule uses the actual visible ring radius")
	for count in [2, 4]:
		for attacker in [0, 1]:
			for kind in [5, 6]:
				for bot in [true, false]:
					_verify_lock(count, attacker, kind, bot)
	for kind in [5, 6]:
		_fresh()
		court._press(0, kind)
		if kind == 6: court._tick_special_intro(court.SPECIAL_INTRO)
		var receiver: Vector3 = court.athletes[1].position
		court.aim = Vector2(1.25, -8.0)
		var timeout: float = court.SPECIAL_AIM_TIME if kind == 6 else 3.0
		court._physics_process(timeout - 0.01)
		_check(court.zone_phase == "aim" and court.athletes[1].position.is_equal_approx(receiver), "defender stays frozen until timeout")
		court._physics_process(0.02)
		_check(court.zone_phase == "windup" and court.zone_target.distance_to(Vector3(1.25, court.R, -8.0)) < 0.001, "timeout confirms the current target automatically")
	_verify_zone_defense()
	_verify_global_special()
	print("TENNIS_SPECIALS_VERIFY ", JSON.stringify({"checks": checks, "failures": failures}))
	get_tree().quit(0 if failures.is_empty() else 1)

func _verify_lock(count: int, attacker: int, kind: int, bot: bool) -> void:
	_fresh(count, attacker)
	court.local_two = not bot
	var receivers: Array[int] = []
	var frozen := {}
	for actor in count:
		if court._team(actor) != court._team(attacker):
			receivers.append(actor)
			frozen[actor] = court.athletes[actor].position
			court.motion[actor] = Vector2(4, 1)
			court.recoil[actor] = Vector2(2, 1)
	court._press(attacker, kind)
	_check(court.zone_owner == attacker, "special starts through the real input handler")
	for receiver in receivers:
		_check(court.motion[receiver] == Vector2.ZERO and court.recoil[receiver] == Vector2.ZERO, "activation clears defender inertia")
		court._press(receiver, 0)
		_check(court.pressed_at[receiver] == -10.0, "defender cannot buffer a shot before confirmation")
	if kind == 6:
		for frame in 30: court._physics_process(1.0 / 120.0)
		for receiver in receivers:
			_check(court.athletes[receiver].position.is_equal_approx(frozen[receiver]), "defender cannot move during special intro")
		court._tick_special_intro(court.SPECIAL_INTRO)
	court.aim = Vector2(2, -court._side(attacker) * 8.0)
	for frame in 30: court._physics_process(1.0 / 120.0)
	for receiver in receivers:
		_check(court.athletes[receiver].position.is_equal_approx(frozen[receiver]), "CPU and human defenders stay frozen while either special aims")
	court.lan.target_positions = court.athletes.map(func(player): return player.position)
	court.lan.target_ball = court.ball.position
	for receiver in receivers:
		court.athletes[receiver].position += Vector3(0.3, 0, 0.2)
	court.lan.render_client(1.0 / 60.0)
	for receiver in receivers:
		_check(court.athletes[receiver].position.is_equal_approx(frozen[receiver]), "LAN removes pre-aim predicted movement while locked")
	court._press(attacker, 0)
	_check(court.zone_phase == "windup" and not court._special_aim_locked(), "confirmation unlocks defense before the ball launches")
	for receiver in receivers: court.motion[receiver] = Vector2(3, 0)
	court._move_zone_receiver(1.0 / 120.0)
	for receiver in receivers:
		_check(not court.athletes[receiver].position.is_equal_approx(frozen[receiver]), "defender movement resumes after confirmation")

func _verify_zone_defense() -> void:
	for receiver in [0, 1]:
		var side: float = court._side(receiver)
		for hz in [60.0, 120.0]:
			for lateral in [0.0, 3.0]:
				_fresh(2, receiver)
				court.incoming_kind = 5
				court.incoming_power = 1.0
				court.ball.position = court.athletes[receiver].position + Vector3(lateral, 1.1, -side * 0.1)
				court.velocity = Vector3(0, 0, side * 34.0)
				court._step_ball(1.0 / hz)
				_check(court.state == "rally" and court.last_hit == court._team(receiver), "missed Zone returns even without a swing or racket contact")
				_check(court.durability[receiver] == 2 and court.spare[receiver] == 2, "missed Zone costs exactly one durability bar")
				_check(court.velocity.z * side < 0.0 and court.velocity.is_finite(), "assisted Zone defense returns toward the opposite court")
				_check(court.recoil[receiver] == Vector2.ZERO and court.stun[receiver] == 0.0, "one-bar Zone defense has no additional knockback")
				court._step_ball(1.0 / hz)
				_check(court.durability[receiver] == 2, "one missed Zone cannot damage the racket twice")
		_fresh(2, receiver)
		court.incoming_kind = 5
		court.incoming_power = 1.0
		court.charging[receiver] = true
		court.pressed_at[receiver] = court.time - 0.12
		court.buffer[receiver] = court.time - 0.12
		court.ball.position = court.athletes[receiver].position + Vector3(0, 1.1, -side * 1.9)
		court._try_hit(receiver)
		_check(court.last_hit == court._team(receiver) and court.durability[receiver] == 3, "Zone has a more forgiving perfect-block reach and timing")
		_fresh(2, receiver)
		court.incoming_kind = 5
		court.incoming_power = 1.0
		court.charging[receiver] = true
		court.pressed_at[receiver] = court.time - 0.30
		court.ball.position = court.athletes[receiver].position + Vector3(0, 1.1, -side * 0.5)
		court._try_hit(receiver)
		_check(court.last_hit == court._team(receiver) and court.durability[receiver] == 2, "mistimed manual Zone defense also returns for one bar")
		_fresh(2, receiver)
		court.incoming_kind = 5
		court.bounces = 1
		court.ball.position = court.athletes[receiver].position + Vector3(0, court.R + 0.01, -side * 3.0)
		court.velocity = Vector3(0, -1, side * 2)
		court._step_ball(0.02)
		_check(court.state == "rally" and court.last_hit == court._team(receiver) and court.durability[receiver] == 2, "short missed Zone is rescued instead of losing the point on its second bounce")
		_check(absf(court.ball.position.y - court.R) < 0.0001, "low assisted return does not teleport the ball upward")
		for frame in 240:
			if court.ball.position.z * side <= 0.0 or court.state != "rally": break
			court._step_ball(1.0 / 120.0)
		_check(court.state == "rally" and court.ball.position.z * side <= 0.0, "assisted return clears the net through real ball physics")
		_fresh(2, receiver)
		court.incoming_kind = 6
		court.charging[receiver] = true
		court.pressed_at[receiver] = court.time - 0.3
		court.ball.position = court.athletes[receiver].position + Vector3(0, 1.1, -side * 0.5)
		court._try_hit(receiver)
		_check(court.spare[receiver] == 1 and court.state == "point", "full special retains its existing three-bar racket damage")
		_fresh(2, receiver)
		court.incoming_kind = 5
		court.durability[receiver] = 1
		court.ball.position = court.athletes[receiver].position + Vector3(3, 1.1, -side * 0.1)
		court.velocity = Vector3(0, 0, side * 34)
		court._step_ball(1.0 / 60.0)
		_check(court.spare[receiver] == 1 and court.state == "point", "Zone assistance preserves the existing broken-racket rule")
	_fresh(4, 0)
	court.incoming_kind = 5
	court.athletes[0].position = Vector3(-2, 0, 6)
	court.athletes[2].position = Vector3(2, 0, 8)
	court.ball.position = Vector3(2, 1.1, 7.9)
	court.velocity = Vector3(0, 0, 34)
	court._step_ball(1.0 / 60.0)
	_check(court.last_hit == 0 and court.durability[2] == 2 and court.durability[0] == 3, "doubles penalizes the nearest defender only once after the team misses")

func _verify_global_special() -> void:
	for attacker in [0, 1]:
		var side: float = court._side(attacker)
		for at in [Vector3(5.5, 1.0, side * 0.01), Vector3(-3, 8.0, side * 9), Vector3(10, 1.2, side * 18)]:
			_fresh(2, attacker)
			court.athletes[attacker].position = Vector3(-4, 0, side * 12)
			court.ball.position = at
			court.crossed = false # The ball's actual side is authoritative.
			court._press(attacker, 6)
			_check(court.zone_owner == attacker and court.zone_base == 6 and court.zone_phase == "intro", "full special accepts distant, high and edge-of-net incoming balls on both ends")
			court._tick_special_intro(court.SPECIAL_INTRO)
			_check(court.zone_phase == "aim" and court.athletes[attacker].position.is_finite(), "global full special reaches its existing aiming sequence")
		_fresh(2, attacker)
		court.service_flight = true
		court.bounces = 0
		court._press(attacker, 6)
		_check(court.zone_owner == attacker, "full special can intercept a serve on its own side before the bounce")
		for invalid in ["opposite-side", "on-net", "own-shot", "low-energy"]:
			_fresh(2, attacker)
			match invalid:
				"opposite-side": court.ball.position.z = -side * 0.01
				"on-net": court.ball.position.z = 0.0
				"own-shot": court.last_hit = court._team(attacker)
				"low-energy": court.energy[attacker] = 99.0
			court._press(attacker, 6)
			_check(court.zone_owner == -1, "global full special retains %s restriction" % invalid)
		_fresh(2, attacker)
		court.local_primary_slot = 1 - attacker
		court.athletes[attacker].position = Vector3(-4, 0, side * 12)
		court.ball.position = Vector3(4, 1, side * 0.1)
		court._cpu(attacker, 1.0 / 120.0)
		_check(court.zone_owner == attacker and court.zone_base == 6, "CPU uses the same unrestricted full-special reach")
	for teammate in [2, 3]:
		_fresh(4, teammate)
		court.server = 1 if court._team(teammate) == 0 else 0
		court.service_flight = true
		court.ball.position = Vector3(3, 2, court._side(teammate) * 0.1)
		court._press(teammate, 6)
		_check(court.zone_owner == teammate, "any doubles teammate can use full special from their half regardless of receiving position")
