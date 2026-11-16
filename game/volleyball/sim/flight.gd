extends RefCounted
## Volleyball ball state and physics (design/gdd/volei-mecanicas.md §2):
## gravity, floor bounces and rolling, side curve, float wobble, net pop/catch,
## antennas, and the launch solver that aims every touch at a target point.
## Pure data: the match owns the visible mesh and calls step() each tick.

const TUNING := preload("res://game/volleyball/sim/tuning.gd")

enum Kind { BUMP, SET, SPIKE, DUMP, BLOCK, CAROM }

var position := Vector3.ZERO
var velocity := Vector3.ZERO
## Lateral acceleration from in-air stick curve; decays over time.
var curve := 0.0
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

func gravity() -> float:
	return float(_ball.gravidade) * gravity_scale

## Places the ball still at [param at] (serve toss start, reset).
func hold(at: Vector3) -> void:
	position = at
	velocity = Vector3.ZERO
	curve = 0.0
	gravity_scale = 1.0
	float_amount = 0.0
	spike_lock = 0.0
	frozen = true
	grounded = false
	rolling = false
	crossed_outside = false
	touched_once = false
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
		if float_amount > 0.0:
			_float_phase += dt * 7.0
			velocity.x += sin(_float_phase) * float_amount * 6.0 * dt
			velocity.y += cos(_float_phase * 1.3) * float_amount * 0.5 * dt
		if beach_wind and touched_once:
			velocity.x += (0.9 + 0.48 * sin(position.z * 0.34)) * dt
	position += velocity * dt
	_net_and_antennas(previous)
	_floor(dt)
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
		gravity_scale = 1.0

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
	if signf(from.z) == signf(target.z) or from.z == 0.0:
		return time
	var need := float(_net.altura) + margin + radius()
	for i in 40:
		var v := ballistic(from, target, time)
		var t_cross := absf(from.z) / maxf(absf(v.z), 0.001)
		var y_cross := from.y + v.y * t_cross - 0.5 * gravity() * t_cross * t_cross
		if y_cross >= need:
			break
		time *= 1.06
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
	gravity_scale = 1.0
	touched_once = true
	position = from
	target = past_net(from, target)
	target.y = 0.0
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
			velocity = ballistic(from, target, time * tilt_scale)
			_cap_horizontal(float(_voo.manchete_vmax))
		Kind.SET:
			var arrive := TUNING.pick(_voo.levantamento_altura, clampf(power, 0.0, 1.0))
			if options.get("quick", false):
				time = float(_voo.rapido_t)
				arrive = float(_voo.rapido_altura)
			elif options.get("tower", false):
				time = TUNING.pick(_voo.torre_t, clampf(power, 0.0, 1.0))
			elif options.get("finesse", false):
				time = float(_voo.levantamento_leve_t)
			else:
				var p := clampf(power, 0.0, 1.0)
				time = 1.0 / lerpf(1.0 / float(_voo.levantamento_t[0]), 1.0 / float(_voo.levantamento_t[1]), p * p)
			target.y = arrive
			time = clear_net(from, target, time, float(_voo.folga_passe))
			velocity = ballistic(from, target, time)
			if options.get("quick", false):
				_cap_horizontal(float(_voo.rapido_vmax))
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
			var extra := lerpf(1.0, float(_voo.ataque_extra), clampf(power - 1.0, 0.0, 1.0))
			var speed := TUNING.pick(_voo.ataque_v, clampf(power, 0.0, 1.0)) * extra
			speed = maxf(speed, float(_voo.ataque_vmin))
			var distance := Vector2(target.x - from.x, target.z - from.z).length()
			time = maxf(distance / speed, TUNING.pick(_voo.ataque_tmin, clampf(power, 0.0, 1.0)))
			time = clear_net(from, target, time, TUNING.pick(_voo.folga_ataque, clampf(power, 0.0, 1.0)))
			velocity = ballistic(from, target, time * tilt_scale)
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
	curve = 0.0
	float_amount = 0.0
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
