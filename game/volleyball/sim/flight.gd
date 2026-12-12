extends RefCounted
## Volleyball ball state and physics (design/gdd/volei-mecanicas.md §2):
## gravity, floor bounces and rolling, side curve, float wobble, net pop/catch,
## antennas, and the launch solver that aims every touch at a target point.
## Pure data: the match owns the visible mesh and calls step() each tick.

const TUNING := preload("res://game/volleyball/sim/tuning.gd")

enum Kind { BUMP, SET, SPIKE, DUMP, BLOCK, CAROM }
## Trail color of the ball (ball_trail.gd, volei.json rastro.cores), set by
## the last touch: pass/underhand serve, set, tip, float serve, spike, hard
## spike (impacto.forte), very hard spike (impacto.muito_forte), block.
enum Trail { PASS, SET, DUMP, FLOAT, SPIKE, STRONG, HUGE, BLOCK }

var position := Vector3.ZERO
var velocity := Vector3.ZERO
## Lateral acceleration from in-air stick curve; decays over time.
var curve := 0.0
## Serve spin (match.gd _serve_spin): x = sideways acceleration (m/s², world
## x), y = extra fall (m/s²; > 0 topspin dips, < 0 backspin floats). Unlike
## curve it does not fade: it lasts until the next touch, bounce or net.
var spin := Vector2.ZERO
## Extra gravity for driven serves and tips (1 = normal).
var gravity_scale := 1.0
## Float serve wobble amplitude (0 = none) and its phase.
var float_amount := 0.0
var _float_phase := 0.0
## Seconds left in which airborne players cannot touch (after a spike).
var spike_lock := 0.0
## Frozen in the server's hands or during a chaos flight.
var frozen := true
var grounded := false
var rolling := false
## Set when the ball crossed the net plane outside the antennas.
var crossed_outside := false
## Side of the court (+1 home, -1 away) the ball is on.
var side := 1.0
## Beach venue: sideways drift once the ball has been hit.
var beach_wind := false
var touched_once := false
## Dead ball (after the point): bounces off the arena's invisible walls
## (bola.paredes: half width, half length, height) instead of leaving.
var walls := false
## Power of the last launch (block deflections read the attack's power).
var last_power := 0.0
## Trail style of the last touch (Trail); synced to LAN guests with the ball.
var trail: int = Trail.PASS
## Last net event this tick: "" | "pop" | "catch" | "antenna".
var net_event := ""
var net_event_x := 0.0
var net_event_y := 0.0
var net_event_speed := 0.0

var _ball: Dictionary
var _net: Dictionary
var _voo: Dictionary
var _court: Dictionary

func _init() -> void:
	_ball = TUNING.get_section("bola")
	_net = TUNING.get_section("rede")
	_voo = TUNING.get_section("voo")
	_court = TUNING.get_section("quadra")

func radius() -> float:
	return float(_ball.raio)

## Trail style for a touch of [param kind] at [param power] with the launch
## [param options] (finesse spike = tip, floater, driven serve = attack).
static func trail_for(kind: int, power: float, options := {}) -> int:
	var hit: Dictionary = TUNING.get_section("impacto")
	match kind:
		Kind.SET:
			return Trail.SET
		Kind.DUMP:
			return Trail.DUMP
		Kind.SPIKE:
			if options.get("floater", false):
				return Trail.FLOAT
			if options.get("finesse", false):
				return Trail.DUMP
			if power >= float(hit.get("muito_forte", 1.2)):
				return Trail.HUGE
			if power > float(hit.get("forte", 0.9)):
				return Trail.STRONG
			return Trail.SPIKE
		Kind.BLOCK:
			return Trail.BLOCK
	return Trail.PASS

func gravity() -> float:
	return float(_ball.gravidade) * gravity_scale

## Places the ball still at [param at] (serve toss start, reset).
func hold(at: Vector3) -> void:
	position = at
	velocity = Vector3.ZERO
	curve = 0.0
	gravity_scale = 1.0
	float_amount = 0.0
	spin = Vector2.ZERO
	spike_lock = 0.0
	frozen = true
	grounded = false
	rolling = false
	crossed_outside = false
	touched_once = false
	walls = false
	side = signf(at.z) if at.z != 0.0 else 1.0

## Releases a frozen ball with [param launch] velocity.
func release(launch: Vector3) -> void:
	frozen = false
	grounded = false
	rolling = false
	velocity = launch

## Advances the physics by [param dt].
func step(dt: float) -> void:
	net_event = ""
	if frozen:
		return
	spike_lock = maxf(0.0, spike_lock - dt)
	var previous := position
	if not rolling:
		velocity.y -= gravity() * dt
		# Side curve: scaled by horizontal speed, decays with a 0.5 s constant.
		var horizontal := Vector2(velocity.x, velocity.z).length()
		velocity.x += curve * (horizontal / float(_ball.curva_ref)) * dt
		curve *= exp(-dt / float(_ball.curva_tempo))
		velocity.x += spin.x * dt
		velocity.y -= spin.y * dt
		if float_amount > 0.0:
			_float_phase += dt * 7.0
			velocity.x += sin(_float_phase) * float_amount * 6.0 * dt
			velocity.y += cos(_float_phase * 1.3) * float_amount * 0.5 * dt
		if beach_wind and touched_once:
			velocity.x += (0.9 + 0.48 * sin(position.z * 0.34)) * dt
	position += velocity * dt
	_net_and_antennas(previous)
	_floor(dt)
	if walls:
		_walls()
	if position.z != 0.0:
		side = signf(position.z)

func _floor(dt: float) -> void:
	var r := radius()
	if rolling:
		var flat := Vector2(velocity.x, velocity.z)
		flat = flat.move_toward(Vector2.ZERO, float(_ball.freio_rolando) * dt)
		velocity = Vector3(flat.x, 0.0, flat.y)
		position.y = r
		return
	if position.y > r:
		return
	position.y = r
	if velocity.y < 0.0:
		grounded = true
		var bounce := -velocity.y * float(_ball.restituicao)
		velocity.x *= float(_ball.atrito)
		velocity.z *= float(_ball.atrito)
		if bounce < float(_ball.quique_minimo):
			velocity.y = 0.0
			rolling = true
		else:
			velocity.y = bounce
		curve = 0.0
		float_amount = 0.0
		spin = Vector2.ZERO
		gravity_scale = 1.0

## Bounces off the arena box (base game ball._bounce_walls).
func _walls() -> void:
	var box: Array = _ball.paredes
	var keep := float(_ball.parede_quique)
	var r := radius()
	var half_x := float(box[0]) - r
	var half_z := float(box[1]) - r
	if absf(position.x) > half_x:
		position.x = signf(position.x) * half_x
		velocity.x = -signf(position.x) * absf(velocity.x) * keep
	if absf(position.z) > half_z:
		position.z = signf(position.z) * half_z
		velocity.z = -signf(position.z) * absf(velocity.z) * keep
	if position.y > float(box[2]) - r:
		position.y = float(box[2]) - r
		velocity.y = -absf(velocity.y) * keep

## Net crossing between [param previous] and the new position.
func _net_and_antennas(previous: Vector3) -> void:
	if signf(previous.z) == signf(position.z) or previous.z == 0.0:
		return
	var t := previous.z / (previous.z - position.z)
	var cross := previous.lerp(position, t)
	var r := radius()
	var height := float(_net.altura)
	var antenna_x := float(_net.antena_x)
	var near_antenna := absf(absf(cross.x) - antenna_x) < float(_net.antena_raio) \
		and cross.y > height - 0.15 and cross.y < height + float(_net.antena_altura)
	if near_antenna:
		velocity.z = -velocity.z * 0.4
		velocity.x *= 0.5
		position = Vector3(cross.x, cross.y, signf(previous.z) * r)
		_mark_net("antenna", cross, velocity.length())
		return
	if absf(cross.x) > antenna_x:
		crossed_outside = true
		return
	if absf(cross.x) > float(_net.meia_extensao):
		return
	var bottom := cross.y - r
	if bottom >= height:
		return
	if cross.y < height - 1.0 - r:
		return
	var speed := velocity.length()
	_mark_net("pop" if bottom >= height - r - float(_net.pula_folga) else "catch", cross, speed)
	if net_event == "pop":
		# Tape pop: the ball hops over, keeping a bit of its sideways speed.
		velocity.y = clampf(2.6 + 0.14 * speed, 3.4, 5.6)
		velocity.z = signf(velocity.z) * 0.7
		velocity.x *= 0.15
		position = Vector3(cross.x, height + r + 0.02, signf(velocity.z) * (r + 0.02))
	else:
		# Caught by the mesh: drops back on the hitting side.
		velocity.x *= 0.25
		velocity.y *= 0.25
		velocity.z = -velocity.z * 0.07
		position = Vector3(cross.x, cross.y, signf(previous.z) * (r + 0.03))
	curve = 0.0
	float_amount = 0.0
	spin = Vector2.ZERO

func _mark_net(kind: String, at: Vector3, speed: float) -> void:
	net_event = kind
	net_event_x = at.x
	net_event_y = at.y
	net_event_speed = speed

# --- Launch solver ---------------------------------------------------------

## Initial velocity so the ball goes from [param from] to [param target]
## (target.y is the arrival height) in [param time] under current gravity.
func ballistic(from: Vector3, target: Vector3, time: float) -> Vector3:
	time = maxf(time, 0.05)
	var g := gravity()
	var flat := Vector3(target.x - from.x, 0.0, target.z - from.z) / time
	var vy := (target.y - from.y + 0.5 * g * time * time) / time
	return Vector3(flat.x, vy, flat.z)

## Lengthens [param time] until the arc clears the net by [param margin]
## when [param target] is across the net (spec §2 "folga da rede").
func clear_net(from: Vector3, target: Vector3, time: float, margin: float) -> float:
	if from.z * target.z >= 0.0:
		return time
	# Height at the net on a ballistic arc: straight line between the ends
	# plus g/2 * T^2 * f(1 - f), f = fraction of the way at the net.
	var d := maxf(absf(from.z), 0.6)
	var f := d / (d + absf(target.z))
	if f >= 1.0:
		return time
	var need := float(_net.altura) + margin + radius() - (from.y * (1.0 - f) + target.y * f)
	var coef := 0.5 * gravity() * f * (1.0 - f)
	if coef > 0.0 and need > 0.0 and need / coef > time * time:
		return sqrt(need / coef)
	return time

## Pushes cross-net targets at least alem_rede past the net.
func past_net(from: Vector3, target: Vector3) -> Vector3:
	if signf(from.z) != signf(target.z) and from.z != 0.0:
		var minimum := float(_voo.alem_rede)
		if absf(target.z) < minimum:
			target.z = signf(target.z if target.z != 0.0 else -from.z) * minimum
	return target

## Launches a touch of [param kind] toward [param target] with [param power]
## (0..1, spikes up to ~1.45). Options: finesse, quick, tower, serve,
## driven (jump serve), floater, stick_y (-1..1 flight-time tilt), margin.
func launch(kind: int, from: Vector3, target: Vector3, power: float, options := {}) -> void:
	frozen = false
	grounded = false
	rolling = false
	float_amount = 0.0
	spin = Vector2.ZERO
	gravity_scale = 1.0
	touched_once = true
	last_power = power
	trail = trail_for(kind, power, options)
	position = from
	target = past_net(from, target)
	# The ball touches the floor when its centre is one radius up.
	target.y = radius()
	var time := 1.0
	var tilt := float(options.get("stick_y", 0.0))
	var tilt_scale := lerpf(1.0, float(_ball.voo_flutuar), clampf(-tilt, 0.0, 1.0)) if tilt < 0.0 \
		else lerpf(1.0, float(_ball.voo_acelerar), clampf(tilt, 0.0, 1.0))
	match kind:
		Kind.BUMP, Kind.CAROM:
			time = TUNING.pick(_voo.manchete_t, clampf(power, 0.0, 1.0))
			if options.get("serve", false):
				time = clear_net(from, target, time, TUNING.pick(_voo.folga_saque, clampf(power, 0.0, 1.0)))
			else:
				time = clear_net(from, target, time, float(_voo.folga_passe))
			time = _within_speed(from, target, time * tilt_scale, float(_voo.manchete_vmax))
			velocity = ballistic(from, target, time)
		Kind.SET:
			var arrive := TUNING.pick(_voo.levantamento_altura, clampf(power, 0.0, 1.0))
			if options.get("quick", false):
				time = float(_voo.rapido_t)
				arrive = float(_voo.rapido_altura)
			elif options.get("tower", false):
				time = TUNING.pick(_voo.torre_t, clampf(power, 0.0, 1.0))
			elif options.has("set_time"):
				# Set for the human attacker: a fixed, longer hang time.
				time = float(options.set_time)
				arrive = float(options.get("arrive", arrive))
			elif options.get("finesse", false):
				time = float(_voo.levantamento_leve_t)
			else:
				var p := clampf(power, 0.0, 1.0)
				time = 1.0 / lerpf(1.0 / float(_voo.levantamento_t[0]), 1.0 / float(_voo.levantamento_t[1]), p * p)
			target.y = arrive
			time = clear_net(from, target, time, float(_voo.folga_passe))
			if options.get("quick", false):
				time = _within_speed(from, target, time, float(_voo.rapido_vmax))
			velocity = ballistic(from, target, time)
		Kind.SPIKE:
			if options.get("finesse", false):
				_tip(from, target)
				return
			if options.get("driven", false):
				var serve: Dictionary = TUNING.get_section("saque")
				var p := inverse_lerp(0.35, 1.35, clampf(power, 0.35, 1.35))
				time = TUNING.pick(serve.viagem_t, p)
				gravity_scale = lerpf(1.0, float(serve.viagem_gravidade), p)
				time = clear_net(from, target, time, float(serve.viagem_folga))
				velocity = ballistic(from, target, time)
				return
			if options.get("floater", false):
				var serve: Dictionary = TUNING.get_section("saque")
				var p := clampf(power, 0.0, float(serve.flutuante_max)) / float(serve.flutuante_max)
				time = TUNING.pick(serve.flutuante_t, p)
				time = clear_net(from, target, time, TUNING.pick(_voo.folga_saque, p))
				velocity = ballistic(from, target, time)
				float_amount = float(serve.flutuante_lado)
				return
			# Power above 1 (perfect + combo) overdrives speed and shortens the
			# minimum flight by the same factor.
			var p := clampf(power, 0.0, 1.0)
			var over := clampf(power, 1.0, float(_voo.ataque_extra))
			var speed := TUNING.pick(_voo.ataque_v, p) * over / tilt_scale
			var min_time := TUNING.pick(_voo.ataque_tmin, p) / over
			var distance := Vector2(target.x - from.x, target.z - from.z).length()
			time = clampf(distance / maxf(speed, 1.0), min_time, 3.0)
			if distance > 0.05 and distance / time < float(_voo.ataque_vmin):
				time = maxf(minf(distance / float(_voo.ataque_vmin), 3.0), float(_voo.ataque_tmin[1]))
			# Only assisted spikes (bots, chaos) are lifted over the tape; a
			# player's spike flies flat and can find the net.
			if options.get("clear", false):
				time = clear_net(from, target, time, TUNING.pick(_voo.folga_ataque, p))
			velocity = ballistic(from, target, time)
			var lock: Array = _voo.trava_ataque
			spike_lock = maxf(float(lock[0]), clampf((velocity.length() - float(lock[1])) * float(lock[2]), 0.0, float(lock[3])))
		Kind.DUMP:
			time = TUNING.pick(_voo.segunda_t, clampf(power, 0.0, 1.0))
			var rise := 0.0
			for i in 20:
				velocity = ballistic(from, target, time)
				var t_cross := absf(from.z) / maxf(absf(velocity.z), 0.001)
				var y_cross := from.y + velocity.y * t_cross - 0.5 * gravity() * t_cross * t_cross
				if y_cross - radius() >= float(_net.altura) + 0.15:
					break
				rise += 0.15
				time += 0.05
			if Vector2(velocity.x, velocity.z).length() < float(_voo.segunda_vmin):
				var flat := Vector2(velocity.x, velocity.z).normalized() * float(_voo.segunda_vmin)
				velocity.x = flat.x
				velocity.z = flat.y
	if options.has("curve"):
		curve = float(options.curve)

## Block deflection (base game ball.block_deflect, spec §5): off the
## centre the ball is "tooled" (keeps some speed, smears sideways, pops up);
## otherwise it is stuffed toward [param aim], blended toward a dead drop by
## how soft the attack was (a tip, or a spike of power bloqueio.morta.potencia).
## [param late] (0..1) is how late the block was. [param incoming_kind] is the
## kind of the touch being blocked. Returns "tool", "soft" or "stuff".
func block_deflect(center: Vector3, aim: Vector3, late: float, incoming_kind: int) -> String:
	var b: Dictionary = TUNING.get_section("bloqueio")
	var tool: Dictionary = b.explorado
	var dead: Dictionary = b.morta
	var soft := 0.0
	if incoming_kind == Kind.SPIKE:
		var band: Array = dead.potencia
		soft = 1.0 - clampf((last_power - float(band[0])) / (float(band[1]) - float(band[0])), 0.0, 1.0)
	elif incoming_kind == Kind.DUMP:
		soft = 1.0
	spike_lock = 0.0
	trail = Trail.BLOCK
	var style := "stuff"
	var off := position - center
	if absf(off.x) > float(tool.limite_x) or off.y > float(tool.limite_y):
		var flat_in := Vector2(velocity.x, velocity.z)
		var speed_in := flat_in.length()
		var keep := clampf(float(tool.mantem) - speed_in * float(tool.perde), float(tool.minimo), float(tool.mantem))
		var dir := flat_in.normalized() if speed_in > 0.01 else Vector2(0.0, signf(velocity.z))
		var out := dir * (speed_in * keep) + Vector2(off.x * float(tool.espalha), 0.0)
		if out.length() > float(tool.max):
			out = out.normalized() * float(tool.max)
		velocity = Vector3(out.x, absf(velocity.y) * 0.35 + float(tool.sobe) + speed_in * float(tool.sobe_ganho), out.y)
		style = "tool"
	else:
		var speed_in := velocity.length()
		var toco_v: Array = b.toco_v
		var toco_t: Array = b.toco_t
		var speed := maxf(speed_in * float(toco_v[0]), float(toco_v[1]))
		var flat := Vector3(aim.x - position.x, 0.0, aim.z - position.z)
		var t := clampf(flat.length() / speed, float(toco_t[0]), float(toco_t[1]))
		var g := gravity()
		var stuff := flat / t
		stuff.y = (radius() - position.y + 0.5 * g * t * t) / t
		stuff.x += off.x * float(b.toco_lado)
		if soft > 0.0:
			var vy_pair: Array = dead.vy
			var vy := lerpf(float(vy_pair[0]), float(vy_pair[1]), clampf(late, 0.0, 1.0))
			var t_land := (vy + sqrt(vy * vy + 2.0 * g * maxf(position.y, 0.0))) / g
			var flat_speed := minf(flat.length() / maxf(t_land, 0.05), minf(speed_in * float(dead.mantem), float(dead.max)))
			var dir := flat.normalized() if flat.length() > 0.01 else Vector3(0.0, 0.0, -signf(velocity.z))
			var drop := dir * flat_speed
			drop.y = vy
			stuff = stuff.lerp(drop, soft)
			if soft >= 0.5:
				style = "soft"
		velocity = stuff
	curve = 0.0
	float_amount = 0.0
	spin = Vector2.ZERO
	gravity_scale = 1.0
	return style

## A spike through a broken block keeps 82% of its flat speed and dives
## (base game ball.power_through).
func power_through() -> void:
	var b: Dictionary = TUNING.get_section("bloqueio")
	velocity.x *= float(b.quebra_mantem)
	velocity.z *= float(b.quebra_mantem)
	velocity.y = minf(velocity.y, 0.0) + float(b.quebra_desce)

## Finesse spike: rises a little, then drops quickly onto the target.
func _tip(from: Vector3, target: Vector3) -> void:
	gravity_scale = float(_voo.largada_gravidade)
	var apex := maxf(from.y + float(_voo.largada_subida), float(_net.altura) + radius() + 0.2)
	var g := gravity()
	var up := sqrt(2.0 * g * maxf(apex - from.y, 0.05))
	var t_up := up / g
	var t_down := sqrt(2.0 * apex / g)
	var flat := Vector3(target.x - from.x, 0.0, target.z - from.z) / (t_up + t_down)
	velocity = Vector3(flat.x, up, flat.z)

## Flight time no shorter than needed to keep horizontal speed under
## [param limit]: the ball still reaches the target, just on a longer arc.
func _within_speed(from: Vector3, target: Vector3, time: float, limit: float) -> float:
	var distance := Vector2(target.x - from.x, target.z - from.z).length()
	return maxf(time, distance / maxf(limit, 0.1))

func _cap_horizontal(limit: float) -> void:
	var flat := Vector2(velocity.x, velocity.z)
	if flat.length() > limit:
		var scale := limit / flat.length()
		velocity.x *= scale
		velocity.z *= scale

## Random shank (slip, flub, personality error).
func shank(rng: RandomNumberGenerator) -> void:
	frozen = false
	var angle := rng.randf_range(0.0, TAU)
	var flat := rng.randf_range(5.0, 9.0)
	velocity = Vector3(cos(angle) * flat, rng.randf_range(2.0, 4.5), sin(angle) * flat)
	trail = Trail.PASS
	curve = 0.0
	float_amount = 0.0
	spin = Vector2.ZERO
	touched_once = true

## Where the ball reaches [param height] on its way down (no net/floor), or
## its current position if it never gets there.
func predict_at_height(height: float) -> Vector3:
	if frozen:
		return position
	var g := gravity()
	var a := -0.5 * g
	var b := velocity.y
	var c := position.y - height
	var disc := b * b - 4.0 * a * c
	if disc < 0.0:
		return position
	var t := (-b - sqrt(disc)) / (2.0 * a)
	if t < 0.0:
		return position
	return position + Vector3(velocity.x, 0.0, velocity.z) * t + Vector3(0, height - position.y, 0)

## Seconds until the ball falls to [param height] (INF if never).
func time_to_height(height: float) -> float:
	var g := gravity()
	var a := -0.5 * g
	var b := velocity.y
	var c := position.y - height
	var disc := b * b - 4.0 * a * c
	if disc < 0.0:
		return INF
	var t := (-b - sqrt(disc)) / (2.0 * a)
	return t if t >= 0.0 else INF
