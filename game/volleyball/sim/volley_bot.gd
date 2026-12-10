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
	## Block take-off: when the rival hitter's rise speed falls to this.
	var block_vy := 0.0
	var dive := false
	var sprint := false

var team := 0
var difficulty := "normal"
var persona := "equilibrado"
var plans := {}                   ## athlete id -> Plan
var receiver := -1
## Rival attack being read: rally clock until the bots react (-INF: none).
var _read_until := -INF
var _reading := false
## The receiver of the last think (bots.receptor_fica keeps it on the ball).
var receiver_was := -1
var attacker := -1
var _think_left := 0.0
var _last_touches := -1
## How the current attack is run, rolled once per set: distance behind the
## hit point the approach starts from, and whether to wait for the apex.
var run_back := 0.6
var wait_apex := true
## Rolled once per rival set (bots.dificuldades.*.bloqueio): whether the
## front bot goes up to block this attack, and its take-off (the hitter's
## rise speed, from bots.bloqueio_vy: a little early or late each time).
var _block_try := false
var _block_vy := 5.0
## The bot blocking this attack (-1: none), kept while it is in the air.
var _blocker_up := -1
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

## Clears stale plans and rally state between points so bots stay in formation
## until the next serve is struck into live play.
func reset() -> void:
	plans.clear()
	receiver = -1
	receiver_was = -1
	attacker = -1
	_read_until = -INF
	_reading = false
	_think_left = 0.0
	_last_touches = -1
	_block_try = false
	_blocker_up = -1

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
		if int(world.touch_team) != team:
			_block_try = rng.randf() < float(_diff.get("bloqueio", 0.0))
			var vy: Array = _bots.bloqueio_vy
			_block_vy = rng.randf_range(float(vy[0]), float(vy[1]))
	_last_touches = int(world.touches)
	_think_left = float(_bots.pensar) * float(_diff.pensar)
	_think(world)
	# Think again right when the read of a rival attack ends.
	if _reading and float(world.clock) < _read_until:
		_think_left = minf(_think_left, _read_until - float(world.clock) + 0.001)

func _think(world: Dictionary) -> void:
	var ball = world.ball
	var members: Array = world.members
	var half_l := float(world.half_length)
	var half_w := float(world.half_width)
	receiver_was = receiver
	receiver = -1
	attacker = -1
	plans.clear()
	for m in members:
		plans[m.id] = Plan.new()
	# Before the serve is struck (prep or toss in the air), every bot holds its
	# initial formation spot instead of chasing the toss or shifting early.
	if bool(world.get("serving", false)):
		_blocker_up = -1
		for m in members:
			var plan: Plan = plans[m.id]
			plan.mode = Mode.IDLE
			plan.spot = m.home
		return
	var on_our_side: bool = ball.side == side() or (ball.velocity.z * side() > 0.5 and absf(ball.position.z) < 4.0)
	var landing: Vector3 = ball.predict_at_height(0.9)
	# The rivals still own the ball (their first or second touch, on their
	# side): a set near the net drifting our way is not coming over yet.
	var rival_hold: bool = not ball.frozen and int(world.touch_team) != team \
		and int(world.touches) in [1, 2] and float(ball.position.z) * side() < 0.0
	var incoming: bool = not ball.frozen and on_our_side and not rival_hold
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
				gap *= 1.20
			# The player's attack: a bot does not run in for a ball the
			# player can get to too.
			if m.get("human", false) and human_on_ball(m.body, at):
				gap = maxf(gap - float(_bots.humano_margem), 0.0)
			if gap < best_gap:
				best_gap = gap
				attacker = m.id
				hit = at
	elif incoming:
		receiver = _pick_receiver(members, landing, world)
	# A rival attack is read for dificuldades.*.leitura s before the bots
	# move for it (rolled once per attack).
	var attack_in: bool = incoming and int(world.touch_team) != team and bool(world.get("rival_spike", false))
	if attack_in and not _reading:
		var read: Array = _diff.get("leitura", [0.0, 0.0])
		_read_until = float(world.clock) + rng.randf_range(float(read[0]), float(read[1]))
	_reading = attack_in or (_reading and incoming and int(world.touch_team) != team)
	var reading: bool = _reading and float(world.clock) < _read_until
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
	# The rivals are building an attack (their set in the air, or a hitter
	# up near the net): one front bot may block, the rest spread out to dig.
	var rival_attack: bool = not incoming and not ball.frozen and float(ball.position.z) * side() < 0.5 \
		and ((rival_hold and int(world.touches) >= 2) or world.attackers.size() > 0)
	var blocker := -1
	var lane := 0.0
	if rival_attack:
		lane = clampf(float(world.attackers[0].x) if world.attackers.size() > 0 else float(ball.position.x), -half_w + 0.6, half_w - 0.6)
		blocker = _pick_blocker(members, half_l, world)
	# A blocker already up keeps blocking until it lands: the spike that
	# makes the ball "incoming" must not drop its hands mid-air.
	for m in members:
		if m.id == _blocker_up and m.body.airborne:
			blocker = m.id
			lane = m.body.position.x
	_blocker_up = blocker if blocker >= 0 else -1
	var cover: Dictionary = _cover_spots(members, blocker, lane, world) if rival_attack else {}
	for m in members:
		var plan: Plan = plans[m.id]
		var traits: Dictionary = m.traits
		if m.id == blocker and m.body.airborne:
			# Up in the block: hands stay high until the landing.
			plan.mode = Mode.BLOCK
			plan.spot = m.body.position
			plan.block = true
			plan.block_vy = _block_vy
		elif m.id == receiver:
			plan.mode = Mode.RECEIVE
			plan.spot = Vector3(landing.x, 0.0, landing.z)
			var reach_time: float = ball.time_to_height(0.9)
			var gap: float = Vector2(landing.x - m.body.position.x, landing.z - m.body.position.z).length()
			var chase: bool = traits.get("chase", false)
			# A rival attack (a fast ball from their side) is dug with a dive
			# sooner: the back-row receiver does not wait to be beaten by it.
			var attack: bool = int(world.touch_team) != team and ball.velocity.length() >= float(_bots.mergulho_defesa.ataque_velocidade)
			if reading:
				# Still reading the attack: set, not running yet.
				plan.spot = m.body.position
				continue
			var run_reach: float = m.body.max_speed() * maxf(reach_time, 0.0)
			var skip := float(_diff.pular_mergulho) * 0.5 if (chase or attack) else float(_diff.pular_mergulho)
			plan.dive = should_dive(_bots.mergulho_defesa, gap, run_reach, attack, chase, m.body.stamina) and rng.randf() >= skip
			plan.sprint = chase or gap > float(_diff.disparar)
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
		elif m.id == blocker:
			# Square up on the hitter's lane at the net and take off a beat
			# after the hitter does (block_vy: the hitter's rise speed).
			plan.mode = Mode.BLOCK
			plan.spot = Vector3(lane, 0.0, side() * float(_bots.bloqueio_z))
			plan.block = true
			plan.block_vy = _block_vy
			plan.sprint = true
		elif cover.has(m.id):
			plan.mode = Mode.DEFEND
			plan.spot = cover[m.id]
			plan.sprint = Vector2(plan.spot.x - m.body.position.x, plan.spot.z - m.body.position.z).length() > 1.5
		else:
			plan.mode = Mode.DEFEND if not incoming else Mode.SUPPORT
			plan.spot = m.home
		if traits.get("hold_position", false) and plan.mode in [Mode.DEFEND, Mode.SUPPORT, Mode.IDLE]:
			if _flat(m.body.position, m.home) <= 1.2:
				plan.spot = m.body.position
			else:
				plan.spot = m.home
		if plan.mode in [Mode.DEFEND, Mode.SUPPORT, Mode.IDLE]:
			plan.spot = _clear_of_humans(plan.spot, m, members, half_w, half_l)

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
		# A bot still in the air (a blocker coming down) only starts to run
		# when it lands: the time left up there counts as distance run.
		if m.body.airborne and not m.get("human", false):
			d += landing_time(m.body) * m.body.max_speed()
		if m.traits.get("receiver", false) and touches <= 1:
			d *= 0.5
		if m.traits.get("hold_position", false):
			d *= 1.20
		if m.get("human", false) and m.body.airborne:
			d *= 0.2
		# A ball the player can reach about as soon is the player's, the bots
		# keep their places instead of running into them; but only while the
		# player is on it (near, or running at it): a ball the player leaves
		# is the bots' (bots.humano_vai).
		if m.get("human", false):
			if human_on_ball(m.body, landing):
				d = maxf(d - float(_bots.humano_margem), 0.0)
			else:
				d += float((_bots.get("humano_vai", [0, 0, 1.0]) as Array)[2])
		# The bot already on its way keeps the ball (no switching midway).
		if m.id == receiver_was and not m.get("human", false):
			d = maxf(d - float(_bots.get("receptor_fica", 0.0)), 0.0)
		if d < best:
			best = d
			chosen = m.id
	return chosen

## Whether the player [param body] is on the ball that comes down at
## [param at]: within humano_vai[0] m of it, or running at it at
## humano_vai[1] × top speed or more.
func human_on_ball(body, at: Vector3) -> bool:
	var go: Array = _bots.get("humano_vai", [1.6, 0.45])
	var to := Vector2(at.x - body.position.x, at.z - body.position.z)
	if to.length() <= float(go[0]):
		return true
	var run := Vector2(body.velocity.x, body.velocity.z).dot(to.normalized())
	return run >= float(go[1]) * body.max_speed()

## Seconds until an airborne [param body] is back on the floor.
static func landing_time(body) -> float:
	if not body.airborne:
		return 0.0
	var g := float(TUNING.get_section("atleta").gravidade)
	var vy: float = body.velocity.y
	return (vy + sqrt(maxf(vy * vy + 2.0 * g * maxf(body.position.y, 0.0), 0.0))) / g

## The bot that blocks this rival attack (-1: nobody): the free bot nearest
## the net, in the front half, when this attack's roll said to try.
func _pick_blocker(members: Array, half_l: float, _world: Dictionary) -> int:
	if not _block_try:
		return -1
	var best := INF
	var chosen := -1
	for m in members:
		if m.get("human", false) or not m.body.is_free():
			continue
		var depth: float = absf(m.body.position.z)
		if depth < half_l * 0.5 and depth < best:
			best = depth
			chosen = m.id
	return chosen

## Dig spots for the bots that neither block nor are people: spread so the
## farthest point of the attack zone is as near as can be to somebody
## (k-centre over a grid of the court). The players and the blocker stay
## where they are and count as cover. Returns {id: spot}.
func _cover_spots(members: Array, blocker: int, lane: float, world: Dictionary) -> Dictionary:
	var half_w := float(world.half_width)
	var half_l := float(world.half_length)
	var zone: Array = _bots.defesa_zona
	var points: Array[Vector3] = []
	for i in 7:
		for j in 6:
			var x := lerpf(-half_w + 0.5, half_w - 0.5, i / 6.0)
			var z := lerpf(float(zone[0]), half_l - float(zone[1]), j / 5.0)
			points.append(Vector3(x, 0.0, side() * z))
	var fixed: Array[Vector3] = []
	var free_ids: Array = []
	var spots := {}
	for m in members:
		if m.get("human", false) or not m.body.is_free():
			fixed.append(m.body.position)
		elif m.id == blocker:
			fixed.append(Vector3(lane, 0.0, side() * float(_bots.bloqueio_z)))
		else:
			free_ids.append(m.id)
	if free_ids.is_empty():
		return {}
	# Start spread across the width, each bot on the side its home is on
	# (left to right by home), mid-depth in the dig zone: coinciding homes
	# still split, and nobody crosses a teammate to get to its spot.
	var homes := {}
	for m in members:
		homes[m.id] = m.home
	free_ids.sort_custom(func(a, b): return float(homes[a].x) < float(homes[b].x))
	var mid_z := side() * lerpf(float(zone[0]), half_l - float(zone[1]), 0.55)
	for i in free_ids.size():
		var u := 0.5 if free_ids.size() == 1 else float(i) / float(free_ids.size() - 1)
		spots[free_ids[i]] = Vector3(lerpf(-half_w * 0.55, half_w * 0.55, u), 0.0, mid_z)
	for iteration in 8:
		# Each point goes to its nearest defender; a free defender moves to
		# the middle of the farthest points it covers.
		var lo := {}
		var hi := {}
		for p in points:
			var nearest_d := INF
			var nearest = null
			for f in fixed:
				var d := _flat(p, f)
				if d < nearest_d:
					nearest_d = d
					nearest = null
			for id in free_ids:
				var d := _flat(p, spots[id])
				if d < nearest_d:
					nearest_d = d
					nearest = id
			if nearest == null:
				continue
			if not lo.has(nearest):
				lo[nearest] = p
				hi[nearest] = p
			lo[nearest] = Vector3(minf(lo[nearest].x, p.x), 0.0, minf(lo[nearest].z, p.z))
			hi[nearest] = Vector3(maxf(hi[nearest].x, p.x), 0.0, maxf(hi[nearest].z, p.z))
		for id in free_ids:
			if lo.has(id):
				spots[id] = (spots[id] as Vector3).lerp((lo[id] + hi[id]) * 0.5, 0.6)
	return spots

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## [param spot] for bot [param me], moved out to bots.humano_espaco from any
## player on the team (a bot never parks in the player's way).
func _clear_of_humans(spot: Vector3, me: Dictionary, members: Array, half_w: float, half_l: float) -> Vector3:
	var room := float(_bots.humano_espaco)
	for m in members:
		if not m.get("human", false) or m.id == me.id:
			continue
		var away := Vector3(spot.x - m.body.position.x, 0.0, spot.z - m.body.position.z)
		if away.length() >= room:
			continue
		if away.length() < 0.05:
			# Right on the player: step to the roomier side of the court.
			away = Vector3(1.0 if m.body.position.x <= 0.0 else -1.0, 0.0, 0.0)
		spot = Vector3(m.body.position.x, 0.0, m.body.position.z) + away.normalized() * room
	spot.x = clampf(spot.x, -half_w + 0.4, half_w - 0.4)
	spot.z = side() * clampf(side() * spot.z, 0.6, half_l - 0.3)
	return spot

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

## Whether a receiver at [param gap] m from where the ball comes down dives
## for it (bots.mergulho_defesa): when running ([param run_reach] m before the
## ball gets there) leaves it short by more than the slack (smaller against a
## rival [param attack] or for a [param chase] trait), and the dive still
## reaches it, with stamina for it.
static func should_dive(values: Dictionary, gap: float, run_reach: float, attack: bool, chase: bool, stamina: float) -> bool:
	var slack: Array = values.folga
	var margin := float(slack[2]) if attack else (float(slack[1]) if chase else float(slack[0]))
	var min_gap := float(values.distancia_min[1 if attack or chase else 0])
	var max_gap := float(TUNING.get_section("mergulho").alcance[0]) + dive_length() + float(values.alem)
	return gap > run_reach + margin and gap >= min_gap and gap < max_gap \
		and stamina >= float(TUNING.get_section("mergulho").custo)

## Whether a bot that plans to dive takes off now: when the ball is about to
## reach the floor (it gets to dive height in [param ball_time] s) and the
## dive needs about that long to bring its reach to the ball [param gap] m
## away (bots.mergulho_defesa.antecipa: a beat early). Diving earlier leaves
## the bot on the floor before the ball arrives.
static func dive_now(values: Dictionary, gap: float, ball_time: float) -> bool:
	var d: Dictionary = TUNING.get_section("mergulho")
	var mean_speed := float(d.velocidade) * (1.0 + float(d.fim)) * 0.5
	var travel := maxf(0.0, gap - float(d.alcance[0]) * float(values.frente))
	var need := minf(travel / mean_speed, float(d.duracao))
	return ball_time <= need + float(values.antecipa)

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
