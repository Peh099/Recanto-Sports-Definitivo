extends RefCounted
## Volleyball CPU brain (design/gdd/volei-mecanicas.md §8): who receives,
## where to stand, when to jump, block and dive, and what each touch aims at.
## One instance per team; think() runs every 0.18 s × difficulty and right
## away when the touch count changes. Decisions are read by the match.

const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind

enum Mode { IDLE, RECEIVE, SUPPORT, DEFEND, BLOCK, ATTACK }

## Per athlete decision.
class Plan:
	var mode := Mode.IDLE
	var spot := Vector3.ZERO      ## where to run
	var jump_at := INF            ## rally clock time to take off
	var block := false
	var dive := false
	var sprint := false

var team := 0
var difficulty := "normal"
var persona := "equilibrado"
var plans := {}                   ## athlete id -> Plan
var receiver := -1
var attacker := -1
var _think_left := 0.0
var _last_touches := -1
## How the current attack is run, rolled once per set: distance behind the
## hit point the approach starts from, and whether to wait for the apex.
var run_back := 0.6
var wait_apex := true
var _diff: Dictionary
var _bots: Dictionary
var rng := RandomNumberGenerator.new()

func _init(team_index: int, level: String, seed_value: int) -> void:
	team = team_index
	difficulty = level
	_bots = TUNING.get_section("bots")
	_diff = _bots.dificuldades.get(level, _bots.dificuldades.normal)
	rng.seed = seed_value
	persona = ["equilibrado", "agressivo", "muralha"][rng.randi() % 3]

func side() -> float:
	return 1.0 if team == 0 else -1.0

## Aim error radius grows with difficulty and shrinks as the rally gets long.
func aim_error(rally_time: float) -> float:
	var ramp: Array = _bots.agressividade
	var aggression := clampf(inverse_lerp(float(ramp[0]), float(ramp[1]), rally_time), 0.0, 1.0)
	return float(_bots.mira_erro) * (1.0 - 0.6 * aggression) * float(_diff.mira)

func jitter(rally_time: float) -> Vector3:
	var r := aim_error(rally_time)
	var angle := rng.randf_range(0.0, TAU)
	return Vector3(cos(angle), 0.0, sin(angle)) * rng.randf_range(0.0, r)

## Thinks when due. [param world] gives what the brain may read:
## members (Array of {id, body, traits}), opponents, ball (flight),
## touches, touch_team, last_toucher, half_width, half_length, net_height,
## clock, attackers (opponent ids that are airborne near the net).
func tick(dt: float, world: Dictionary) -> void:
	_think_left -= dt
	if _think_left > 0.0 and int(world.touches) == _last_touches:
		return
	if int(world.touches) != _last_touches and int(world.touches) == 2:
		var strong := rng.randf() < float(_diff.corrida_forte)
		run_back = float(_bots.corrida_atras[1]) if strong else float(_bots.corrida_atras[0])
		wait_apex = rng.randf() < float(_diff.ataque_apice)
	_last_touches = int(world.touches)
	_think_left = float(_bots.pensar) * float(_diff.pensar)
	_think(world)

func _think(world: Dictionary) -> void:
	var ball = world.ball
	var members: Array = world.members
	var half_l := float(world.half_length)
	var half_w := float(world.half_width)
	var on_our_side: bool = ball.side == side() or (ball.velocity.z * side() > 0.5 and absf(ball.position.z) < 4.0)
	var landing: Vector3 = ball.predict_at_height(0.9)
	var incoming: bool = not ball.frozen and on_our_side
	receiver = -1
	attacker = -1
	plans.clear()
	for m in members:
		plans[m.id] = Plan.new()
	var touches := int(world.touches) if int(world.touch_team) == team else 0
	# With the set in the air the third touch belongs to the attacker alone:
	# whoever (but the setter) is closest to where the set meets the hand.
	var hit := Vector3.INF
	if incoming and touches >= 2:
		var best_gap := INF
		for m in members:
			if m.id == int(world.last_toucher) or not m.body.is_free():
				continue
			var at: Vector3 = ball.predict_at_height(attack_height(m.body, ball))
			var gap: float = Vector2(at.x - m.body.position.x, at.z - m.body.position.z).length()
			if m.traits.get("hold_position", false):
				gap *= 1.6
			if gap < best_gap:
				best_gap = gap
				attacker = m.id
				hit = at
	elif incoming:
		receiver = _pick_receiver(members, landing, world)
	# Attacker for the next ball: the free member nearest the net who is not
	# taking this touch (the first passer may attack the third).
	if incoming and touches == 1:
		var best := INF
		for m in members:
			if m.id == receiver:
				continue
			var d: float = absf(m.body.position.z) - 1.5
			if d < best:
				best = d
				attacker = m.id
	for m in members:
		var plan: Plan = plans[m.id]
		var traits: Dictionary = m.traits
		if m.id == receiver:
			plan.mode = Mode.RECEIVE
			plan.spot = Vector3(landing.x, 0.0, landing.z)
			var reach_time: float = ball.time_to_height(0.9)
			var gap: float = Vector2(landing.x - m.body.position.x, landing.z - m.body.position.z).length()
			var can_run: bool = gap <= m.body.max_speed() * maxf(reach_time, 0.0) + 1.0
			var dive_gap := 0.85 if traits.get("chase", false) else 1.25
			var skip := 0.0 if traits.get("chase", false) else float(_diff.pular_mergulho)
			plan.dive = (not can_run or (traits.get("chase", false) and gap > dive_gap)) and gap >= dive_gap \
				and gap < 1.15 + dive_length() + 1.5 and m.body.stamina >= 45.0 and rng.randf() >= skip
			plan.sprint = traits.get("chase", false) or gap > float(_diff.disparar)
		elif m.id == attacker:
			plan.mode = Mode.ATTACK
			if touches >= 2 and hit != Vector3.INF:
				# Set in the air: wait behind the hit point (farther back on a
				# strong run-up) so the jump carries forward into the ball.
				plan.spot = Vector3(hit.x, 0.0, hit.z + side() * run_back)
				if side() * plan.spot.z > half_l - 0.3:
					plan.spot.z = side() * (half_l - 0.3)
				plan.sprint = true
			else:
				plan.spot = Vector3(0.0, 0.0, side() * 2.8)
		elif not incoming and not ball.frozen and world.attackers.size() > 0 and absf(m.body.position.z) < half_l * 0.5:
			# Block the most threatening attacker: stand at z = 1.1 on its lane.
			var threat: Vector3 = world.attackers[0]
			plan.mode = Mode.BLOCK
			plan.spot = Vector3(threat.x, 0.0, side() * float(_bots.bloqueio_z))
			plan.block = true
		else:
			plan.mode = Mode.DEFEND if not incoming else Mode.SUPPORT
			plan.spot = m.home
		if traits.get("hold_position", false) and plan.mode != Mode.RECEIVE:
			plan.spot = m.body.position

func _pick_receiver(members: Array, landing: Vector3, world: Dictionary) -> int:
	var best := INF
	var chosen := -1
	var touches := int(world.touches) if int(world.touch_team) == team else 0
	for m in members:
		if m.id == int(world.last_toucher) and int(world.touch_team) == team:
			continue
		if not m.body.is_free():
			continue
		var d: float = Vector2(landing.x - m.body.position.x, landing.z - m.body.position.z).length()
		if m.traits.get("receiver", false) and touches <= 1:
			d *= 0.5
		if m.traits.get("hold_position", false):
			d *= 1.6
		if m.get("human", false) and m.body.airborne:
			d *= 0.2
		if d < best:
			best = d
			chosen = m.id
	return chosen

## Target for the next touch (touch number 1..3) by a bot athlete.
## Returns {kind, target, power, options}.
func touch_choice(touch_number: int, me: Dictionary, world: Dictionary) -> Dictionary:
	var half_l := float(world.half_length)
	var half_w := float(world.half_width)
	var traits: Dictionary = me.traits
	var clock := float(world.clock)
	if touch_number == 1:
		var mate := _nearest_mate(me, world)
		var x := mate.x if mate != Vector3.INF else 0.0
		return {"kind": KIND.BUMP, "target": Vector3(x, 0, side() * 1.4) + jitter(clock) * 0.4, "power": 0.55}
	if touch_number == 2:
		var human := _human_mate(me, world)
		if not human.is_empty():
			return set_for_player(human.body, world)
		var x := rng.randf_range(-0.8, 0.8)
		var depth := 1.4 + rng.randf_range(0.0, 0.4)
		var quick := persona == "agressivo" and rng.randf() < 0.35
		return {"kind": KIND.SET, "target": Vector3(x, 0, side() * depth), "power": 0.5, "options": {"quick": quick}}
	# Third touch: attack the most open of 8 random spots.
	var target := _open_spot(world, half_w, half_l)
	var power := rng.randf_range(0.6, 1.0)
	if traits.has("attack_net_miss") and rng.randf() < float(traits.attack_net_miss):
		target = Vector3(target.x, 0, -side() * 0.4)
		return {"kind": KIND.SPIKE, "target": target, "power": 1.2, "options": {"net_miss": true}}
	return {"kind": KIND.SPIKE, "target": target + jitter(clock), "power": power}

## The free human teammate of [param me] (empty when there is none).
func _human_mate(me: Dictionary, world: Dictionary) -> Dictionary:
	for m in world.members:
		if m.id != me.id and m.get("human", false) and m.body.is_free():
			return m
	return {}

## Set for a human attacker: lands on where the player is going to be
## (position + velocity × levantamento_jogador.antecipa), kept on the own
## side between profundidade[0] and [1] from the net, arriving at altura
## after a fixed tempo so the player has time to charge and jump.
func set_for_player(body, world: Dictionary) -> Dictionary:
	var cfg: Dictionary = _bots.levantamento_jogador
	var depth: Array = cfg.profundidade
	var half_w := float(world.half_width)
	var spot: Vector3 = body.position + Vector3(body.velocity.x, 0.0, body.velocity.z) * float(cfg.antecipa)
	spot.x = clampf(spot.x, -half_w + 0.5, half_w - 0.5)
	spot.z = side() * clampf(side() * spot.z, float(depth[0]), float(depth[1]))
	spot.y = 0.0
	return {"kind": KIND.SET, "target": spot, "power": 0.5,
		"options": {"set_time": float(cfg.tempo), "arrive": float(cfg.altura)}}

func _nearest_mate(me: Dictionary, world: Dictionary) -> Vector3:
	var best := INF
	var at := Vector3.INF
	for m in world.members:
		if m.id == me.id:
			continue
		var d: float = m.body.position.distance_to(me.body.position)
		if d < best:
			best = d
			at = m.body.position
	return at

func _open_spot(world: Dictionary, half_w: float, half_l: float) -> Vector3:
	var best := -1.0
	var spot := Vector3(0, 0, -side() * half_l * 0.6)
	for i in 8:
		var candidate := Vector3(rng.randf_range(-half_w + 0.8, half_w - 0.8), 0.0, -side() * rng.randf_range(2.0, half_l - 1.0))
		var nearest := INF
		for o in world.opponents:
			nearest = minf(nearest, Vector2(candidate.x - o.body.position.x, candidate.z - o.body.position.z).length())
		if nearest > best:
			best = nearest
			spot = candidate
	return spot

## How a bot serves. Returns {jump, floater, target, power, toss}.
func serve_choice(me: Dictionary, world: Dictionary) -> Dictionary:
	var half_l := float(world.half_length)
	var half_w := float(world.half_width)
	var traits: Dictionary = me.traits
	if traits.get("safe_serve", false):
		return {"jump": false, "floater": false, "target": Vector3(0, 0, -side() * 0.52 * half_l), "power": 0.5, "toss": 7.0}
	if traits.has("jump_serve_miss"):
		var long := rng.randf() < float(traits.jump_serve_miss)
		var depth := half_l + 5.0 if long else 0.55 * half_l
		return {"jump": true, "floater": false, "target": Vector3(0, 0, -side() * depth), "power": 1.0, "toss": 14.0, "jump_scale": 1.35}
	var jump_chance := float(_bots.saque_viagem) + (0.15 if persona == "agressivo" else 0.0)
	var jump := rng.randf() < jump_chance
	var floater := not jump and rng.randf() < float(_bots.saque_flutuante) / (1.0 - float(_bots.saque_viagem))
	var target := Vector3(rng.randf_range(-(half_w - 0.8), half_w - 0.8), 0, -side() * rng.randf_range(2.5, half_l - 1.2))
	var toss: Array = _bots.lancamento
	return {"jump": jump, "floater": floater, "target": target + jitter(float(world.clock)) * 0.5, "power": rng.randf_range(0.7, 1.0), "toss": float(toss[1]) if jump else float(toss[0])}

## Distance a full-strength dive slides (speed falls linearly to mergulho.fim).
static func dive_length() -> float:
	var d: Dictionary = TUNING.get_section("mergulho")
	return float(d.velocidade) * float(d.duracao) * (1.0 + float(d.fim)) * 0.5

## Rise speed of a full bot jump at this difficulty.
func jump_speed() -> float:
	return TUNING.pick(TUNING.get_section("atleta").pulo, float(_diff.pulo))

## Ball height a bot attacker meets at the top of a full jump, never above
## the ball's own apex (a low set is met on its way down).
func attack_height(body, ball) -> float:
	var reach: float = body.jump_rise(jump_speed()).y + float(TUNING.get_section("toque").peito) + float(_bots.ataque_mao)
	var g: float = ball.gravity()
	var ball_top: float = ball.position.y + maxf(ball.velocity.y, 0.0) * maxf(ball.velocity.y, 0.0) / (2.0 * g)
	return minf(reach, ball_top - 0.05)
