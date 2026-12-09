extends RefCounted
## One volleyball athlete's body (design/gdd/volei-mecanicas.md §4, §5, §7):
## running with plants, strafe and sprint, charged jump and BAM jump,
## stamina and burnout, dive, block window and lanes, knockdowns.
## Driven by an Intent each tick; pure data (the match moves the avatar).

const TUNING := preload("res://game/volleyball/sim/tuning.gd")

## What a human or a bot wants this tick.
class Intent:
	var move := Vector2.ZERO        ## world x/z, length ≤ 1
	var aim := Vector3.ZERO         ## ground point aimed at
	var jump_held := false
	var sprint := false
	var strafe := false
	var dive := false               ## edge: dive (on the ground)
	var block_held := false         ## block button held: arms up while in the air
	var lane := 0.0                 ## block lane: −1 left, 0 centre, +1 right (A/D)
	var stick := Vector2.ZERO       ## raw stick for curve / float / drive
	var dive_to := Vector3.INF      ## dive toward this point instead of the aim

var id := 0
var team := 0
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var facing := Vector3.FORWARD
## Bot/athlete modifiers (catalog traits).
var move_scale := 1.0
var reach_scale := 1.0
var jump_scale := 1.0
var endless_stamina := false
## Multiplier of the stamina spent sprinting and diving (athlete card fôlego,
## game/core/atributos_atleta.gd).
var stamina_scale := 1.0
var is_bot := false
var stamina := 100.0
var burned_out := false
var _burn_hold := 0.0
var _idle_time := 0.0
var _sprint_boost := 1.0
## Jump.
var jump_charge := 0.0
var _charge_time := 0.0
var _full_time := 0.0
var airborne := false
var used_touch_this_jump := false
var bam := false
## Plant (hard direction change).
var _plant_left := 0.0
var _plant_cooldown := 0.0
## Dive.
var diving := 0.0
var _dive_dir := Vector3.ZERO
var _dive_power := 1.0
## Lateral dive: 0 ahead, 1 to the right, 2 to the left (animation).
var dive_side := 0
var down := 0.0               ## knocked down / getting up, seconds left
## Spin (rad/s) of a body thrown by a tornado, for the animation.
var spin := 0.0
var on_back := false
## Block.
var blocking := false
var block_time := 0.0
## Block lane (base game): −1, 0 or +1 × bloqueio.faixa to the blocker's
## right, picked at take-off; one change allowed, sliding over bloqueio.troca
## (the block is not live while it slides).
var block_lane := 0
var _shift_from := 0
var _shift_progress := 1.0
var _lane_shifted := false
var block_cooldown := 0.0
## Last grounded z (foot faults) and lock after touching.
var last_ground_z := 0.0
var touch_lock := 0.0
var jump_cooldown := 0.0
var recovering := 0.0
## Hard receive "plant" multiplier on velocity.
var planted := 0.0
## Chaos states.
var chaos_out := 0.0
var chaos_trapped := 0.0
## Modo Caos: dashing to the ball on a super defense or counter (chaos_rules
## drives the body; it plays no other touch meanwhile).
var chaos_dash := false
var on_ice := false
var slow_accel := 1.0
var slow_speed := 1.0
## Ground speed along the run (for approach factors).
var approach_speed := 0.0
## Last landing produced a full-charge jump (for effects).
var launched_full := false

var _a: Dictionary
var _d: Dictionary

func _init() -> void:
	_a = TUNING.get_section("atleta")
	_d = TUNING.get_section("mergulho")

func max_speed() -> float:
	return float(_a.velocidade) * move_scale

## Brake before reaching a spot, avoiding repeated starts across the target.
func arrival_move(target: Vector3) -> Vector2:
	var offset := Vector2(target.x - position.x, target.z - position.z)
	var distance := offset.length()
	if distance <= 0.08:
		return Vector2.ZERO
	var brake := float(_a.acel[2]) * slow_accel * (0.32 if on_ice else 1.0)
	var desired := minf(max_speed(), sqrt(2.0 * brake * maxf(0.0, distance - 0.08)))
	desired = minf(desired, distance * 5.0)
	return offset.normalized() * clampf(desired / maxf(max_speed() * _sprint_boost * slow_speed, 0.01), 0.0, 1.0)

func chest() -> Vector3:
	return position + Vector3.UP * float(TUNING.get_section("toque").peito)

## Rise of a jump launched upward at [param speed]: x = seconds to the apex,
## y = height gained (gravity eases near the top, see atleta.apice).
func jump_rise(speed: float) -> Vector2:
	var g := float(_a.gravidade)
	var apex: Array = _a.apice
	var ease_from := minf(float(apex[0]), speed)
	var slow := g * float(apex[1])
	var time := (speed - ease_from) / g + ease_from / slow
	var height := (speed * speed - ease_from * ease_from) / (2.0 * g) + ease_from * ease_from / (2.0 * slow)
	return Vector2(time, height)

## Jump meter for the HUD: charging (Space held on the ground), charge 0..1,
## and whether releasing now gives the BAM jump (atleta.bam window).
func jump_meter() -> Dictionary:
	var window: Array = _a.bam
	var bam_now := not is_bot and jump_charge >= 1.0 and _full_time >= float(window[0]) and _full_time <= float(window[1])
	return {"charging": _charge_time > 0.0 and not airborne, "charge": jump_charge, "bam": bam_now}

func is_free() -> bool:
	return down <= 0.0 and diving <= 0.0 and chaos_out <= 0.0 and chaos_trapped <= 0.0 and not chaos_dash

## Advances the body by [param dt] with [param intent].
func step(dt: float, intent: Intent, gravity: float) -> void:
	launched_full = false
	touch_lock = maxf(0.0, touch_lock - dt)
	jump_cooldown = maxf(0.0, jump_cooldown - dt)
	recovering = maxf(0.0, recovering - dt)
	block_cooldown = maxf(0.0, block_cooldown - dt)
	_plant_cooldown = maxf(0.0, _plant_cooldown - dt)
	planted = maxf(0.0, planted - dt)
	if chaos_trapped > 0.0:
		chaos_trapped = maxf(0.0, chaos_trapped - dt)
		velocity = Vector3.ZERO
		return
	if chaos_out > 0.0:
		return
	if down > 0.0:
		down = maxf(0.0, down - dt)
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * dt)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * dt)
		_integrate(dt, gravity)
		return
	if diving > 0.0:
		_dive_step(dt, gravity)
		return
	_stamina_step(dt, intent)
	if airborne:
		_air_step(dt, intent)
	else:
		_ground_step(dt, intent)
	_integrate(dt, gravity)
	if not airborne:
		last_ground_z = position.z

func _stamina_step(dt: float, intent: Intent) -> void:
	var exhaust: Array = _a.esgotado
	var sprinting := intent.sprint and intent.move.length() > 0.2 and not burned_out and not airborne
	if endless_stamina:
		stamina = float(_a.estamina)
	elif sprinting:
		stamina = maxf(0.0, stamina - float(_a.disparada_gasto) * stamina_scale * dt)
		_idle_time = 0.0
	elif not airborne:
		_idle_time += dt
	if stamina <= 0.0 and not burned_out and not endless_stamina:
		burned_out = true
		_burn_hold = float(exhaust[0])
	if burned_out:
		_burn_hold -= dt
		if _burn_hold <= 0.0:
			var rate := float(_a.recupera) * (float(exhaust[1]) if intent.move.length() > 0.1 else 1.0)
			stamina = minf(float(_a.estamina), stamina + rate * dt)
			if stamina >= float(exhaust[2]):
				burned_out = false
	elif not sprinting and _idle_time >= float(_a.recupera_espera):
		stamina = minf(float(_a.estamina), stamina + float(_a.recupera) * dt)
	var boost: Array = _a.disparada
	var target := lerpf(float(boost[1]), float(boost[0]), stamina / float(_a.estamina)) if sprinting else 1.0
	_sprint_boost = move_toward(_sprint_boost, target, (float(boost[2]) if target > _sprint_boost else float(boost[3])) * dt)

func _ground_step(dt: float, intent: Intent) -> void:
	last_ground_z = position.z
	var accel: Array = _a.acel
	var top := max_speed() * _sprint_boost * slow_speed
	if intent.strafe:
		var back := intent.move.dot(Vector2(facing.x, facing.z)) < -0.2
		top *= float(_a.lado[1]) if back else float(_a.lado[0])
	if recovering > 0.0:
		top *= float(_a.recuperando)
	var wish := Vector3(intent.move.x, 0.0, intent.move.y) * top
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	# Plant: hard reversal above 3.4 m/s holds the athlete briefly.
	var plant: Array = _a.planta
	if _plant_left <= 0.0 and _plant_cooldown <= 0.0 and flat.length() > float(plant[0]) \
			and wish.length() > 0.1 and flat.normalized().dot(wish.normalized()) < -0.2:
		_plant_left = float(plant[1])
		_plant_cooldown = float(plant[3])
	var rate := float(accel[0])
	if wish.length() < 0.1:
		rate = float(accel[2])
	elif flat.length() > 0.5 and flat.normalized().dot(wish.normalized()) < 0.7:
		rate = float(accel[1])
	if _plant_left > 0.0:
		_plant_left -= dt
		rate *= float(plant[2])
	rate *= slow_accel * (0.32 if on_ice else 1.0)
	flat = flat.move_toward(wish, rate * dt)
	velocity.x = flat.x
	velocity.z = flat.z
	approach_speed = flat.length()
	# Facing: toward the aim when strafing, else toward the run.
	var look := (intent.aim - position) if intent.strafe else flat
	# Short defensive steps keep the chest facing the net. A longer sprint
	# still turns into the run so recovery across court remains unrestricted.
	if not intent.strafe and not intent.sprint and flat.length() < 3.6 and _charge_time <= 0.0:
		look = Vector3(0.0, 0.0, -1.0 if team == 0 else 1.0)
	look.y = 0.0
	if look.length() > 0.3:
		var target_dir := look.normalized()
		var angle := facing.signed_angle_to(target_dir, Vector3.UP)
		facing = facing.rotated(Vector3.UP, clampf(angle, -float(_a.giro) * dt, float(_a.giro) * dt)).normalized()
	# Jump charge (a dive cancels an active jump charge immediately).
	if intent.dive and is_free():
		if _charge_time > 0.0:
			cancel_jump_charge()
		if intent.dive_to != Vector3.INF:
			# Toward the ball: stop on its spot instead of sliding past it.
			var to := intent.dive_to - position
			to.y = 0.0
			start_dive(to, maxf(0.0, to.length() - 0.3))
		else:
			start_dive(intent.aim - position)
		return
	if intent.jump_held and (can_jump(0.0) or (_charge_time > 0.0 and not burned_out)):
		_charge_time += dt
		jump_charge = minf(1.0, _charge_time / float(_a.pulo_carga))
		if jump_charge >= 1.0:
			_full_time += dt
			if _full_time > 1.0:
				jump_charge = maxf(0.0, 1.0 - (_full_time - 1.0) * 1.2)
	elif _charge_time > 0.0:
		_take_off()

## Stamina cost of a jump at [param charge] (0..1).
func jump_cost(charge: float) -> float:
	var pair: Array = _a.get("pulo_custo", [18.0, 28.0])
	return TUNING.pick(pair, clampf(charge, 0.0, 1.0)) * stamina_scale

## True when the athlete has enough stamina and is past the landing cooldown.
func can_jump(charge := 0.0) -> bool:
	if burned_out or jump_cooldown > 0.0:
		return false
	return endless_stamina or stamina >= jump_cost(charge)

## Deducts jump stamina; returns false when the athlete cannot jump right now.
func spend_jump(charge: float, extra := 0.0) -> bool:
	if not can_jump(charge):
		return false
	if not endless_stamina:
		stamina = maxf(0.0, stamina - jump_cost(charge) - extra * stamina_scale)
		_idle_time = 0.0
		if stamina <= 0.01:
			burned_out = true
			_burn_hold = float(_a.esgotado[0]) * 0.65
	return true

func cancel_jump_charge() -> void:
	_charge_time = 0.0
	_full_time = 0.0
	jump_charge = 0.0

func _take_off() -> void:
	var bam_window: Array = _a.bam
	var jump_pair: Array = _a.pulo
	var speed := TUNING.pick(jump_pair, jump_charge)
	bam = not is_bot and jump_charge >= 1.0 and _full_time >= float(bam_window[0]) and _full_time <= float(bam_window[1])
	var actual_charge := jump_charge
	if not spend_jump(actual_charge, 4.0 if bam else 0.0):
		# Fall back to a lighter jump if stamina covers the minimum cost.
		if not spend_jump(0.0):
			bam = false
			cancel_jump_charge()
			return
		bam = false
		actual_charge = 0.0
		speed = float(jump_pair[0])
	if bam:
		speed = float(jump_pair[1]) * float(bam_window[2])
	speed *= jump_scale
	launched_full = actual_charge >= 1.0
	var carry: Array = _a.corrida_pulo
	var keep := float(carry[1]) if _sprint_boost > 1.05 else float(carry[0])
	velocity.x *= keep
	velocity.z *= keep
	velocity.y = speed
	airborne = true
	used_touch_this_jump = false
	_charge_time = 0.0
	_full_time = 0.0
	jump_charge = 0.0

func _air_step(dt: float, intent: Intent) -> void:
	_face_attack(dt, intent)
	_air_control(dt, intent)
	var b: Dictionary = TUNING.get_section("bloqueio")
	# Block (base game, held): the arms go up while the button is held in the
	# air and come down when it is let go; it can start any time in the jump
	# (held already at take-off, too) until a block has touched the ball.
	if not intent.block_held:
		blocking = false
	elif not blocking and not used_touch_this_jump and touch_lock <= 0.0:
		blocking = true
		block_time = 0.0
		block_lane = _lane_of(intent.lane)
		_shift_from = block_lane
		_shift_progress = 1.0
		_lane_shifted = false
	if blocking:
		block_time += dt
		if _shift_progress < 1.0:
			_shift_progress = minf(1.0, _shift_progress + dt / float(b.troca))
		elif not _lane_shifted:
			var wanted := _lane_of(intent.lane)
			if wanted != 0 and wanted != block_lane:
				_shift_from = block_lane
				block_lane = wanted
				_lane_shifted = true
				_shift_progress = 0.0

## A person keeps steering in the air (atleta.ar: [acceleration m/s², top
## speed as a share of the run]): W/A/S/D bend the flight without braking a
## faster run-up; with no keys the jump keeps its momentum. Bots jump as
## before (their timing is planned for a fixed flight).
func _air_control(dt: float, intent: Intent) -> void:
	if is_bot or intent.move.length() < 0.1:
		return
	var air: Array = _a.get("ar", [9.0, 0.7])
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var wish := Vector3(intent.move.x, 0.0, intent.move.y) * max_speed() * float(air[1]) * slow_speed
	var target := wish.normalized() * maxf(wish.length(), flat.length())
	flat = flat.move_toward(target, float(air[0]) * slow_accel * dt)
	velocity.x = flat.x
	velocity.z = flat.z

## In the air the athlete turns to face the attack: toward the net, or for a
## human toward the aim when it is across the net (atleta.giro_ar rad/s).
func _face_attack(dt: float, intent: Intent) -> void:
	var net_dir := Vector3(0.0, 0.0, -1.0 if team == 0 else 1.0)
	var want := net_dir
	var to_aim := Vector3(intent.aim.x - position.x, 0.0, intent.aim.z - position.z)
	if not is_bot and to_aim.length() > 0.5 and to_aim.normalized().dot(net_dir) > 0.2:
		want = to_aim.normalized()
	var angle := facing.signed_angle_to(want, Vector3.UP)
	var step := float(_a.giro_ar) * dt
	facing = facing.rotated(Vector3.UP, clampf(angle, -step, step)).normalized()

## Faces [param target] (flat) at once: the moment of a spike.
func face_toward(target: Vector3) -> void:
	var flat := Vector3(target.x - position.x, 0.0, target.z - position.z)
	if flat.length() > 0.1:
		facing = flat.normalized()

static func _lane_of(value: float) -> int:
	return 1 if value > 0.4 else (-1 if value < -0.4 else 0)

## The block ends after it touched the ball: no second block in this jump.
func end_block() -> void:
	blocking = false
	used_touch_this_jump = true

func _integrate(dt: float, gravity: float) -> void:
	if airborne or position.y > 0.0:
		var g := gravity
		var apex: Array = _a.apice
		if absf(velocity.y) < float(apex[0]):
			g *= float(apex[1])
		elif velocity.y < 0.0:
			g *= float(_a.queda)
		velocity.y -= g * dt
	position += velocity * dt
	if position.y <= 0.0:
		position.y = 0.0
		if airborne:
			airborne = false
			blocking = false
			jump_cooldown = float(_a.get("pulo_espera", 0.35))
		velocity.y = 0.0

## Starts a dive toward [param direction] (flat), sliding at most
## [param distance] metres (INF = the full dive).
var _dive_left := INF

func start_dive(direction: Vector3, distance := INF) -> void:
	direction.y = 0.0
	if direction.length() < 0.1:
		direction = facing
	direction = direction.normalized()
	var side := rad_to_deg(facing.angle_to(direction)) > float(_d.lateral_graus)
	dive_side = 0 if not side else (1 if direction.dot(facing.cross(Vector3.UP)) > 0.0 else 2)
	var cost := float(_d.custo) * stamina_scale
	if side and not endless_stamina and stamina - cost < float(_d.lateral_minima):
		return
	_dive_power = 1.0 if (endless_stamina or stamina >= cost) else lerpf(0.55, 1.0, stamina / cost)
	if not endless_stamina:
		stamina = maxf(0.0, stamina - cost)
	_dive_dir = direction
	_dive_left = distance
	diving = float(_d.duracao) * lerpf(0.78, 1.0, _dive_power)
	facing = direction

func _dive_step(dt: float, gravity: float) -> void:
	var total := float(_d.duracao)
	var t := clampf(1.0 - diving / total, 0.0, 1.0)
	var speed := float(_d.velocidade) * _dive_power * lerpf(1.0, float(_d.fim), t)
	if _dive_left <= 0.0:
		speed = 0.0
	else:
		_dive_left -= speed * dt
	velocity.x = _dive_dir.x * speed
	velocity.z = _dive_dir.z * speed
	diving -= dt
	_integrate(dt, gravity)
	# A dive never carries the athlete closer than mergulho.rede to the net.
	var own := 1.0 if team == 0 else -1.0
	if own * position.z < float(_d.rede):
		position.z = own * float(_d.rede)
	if diving <= 0.0:
		diving = 0.0
		down = float(_d.levantar[0])
		# The dive ends on the floor: no skid while getting up.
		velocity.x = 0.0
		velocity.z = 0.0

## Knocked down by [param push] (velocity) for [param seconds].
func knock(push: Vector3, seconds: float, back := false) -> void:
	velocity = push
	spin = 0.0
	if push.y > 0.0:
		airborne = true
	down = seconds
	on_back = back
	blocking = false
	diving = 0.0

## Seconds every knockdown keeps an athlete on the floor (atleta.derrubado):
## a teammate's dive, the wave, the tornado, a broken block, a hard ball.
static func knock_time() -> float:
	return float(TUNING.get_section("atleta").get("derrubado", 1.2))

## Teammates a dive runs into: [[diver, hit], ...] among [param bodies]
## (this script's instances) closer than twice [param radius] on the floor.
## The diver must still be sliding (faster than mergulho.derruba_velocidade);
## the one hit must be on its feet (not down, not diving, not out of play).
static func dive_hits(bodies: Array, radius: float) -> Array:
	var gap := radius * 2.0
	var least := float(TUNING.get_section("mergulho").get("derruba_velocidade", 1.0))
	var hits: Array = []
	for diver in bodies:
		if diver.diving <= 0.0 or diver.chaos_out > 0.0:
			continue
		if Vector2(diver.velocity.x, diver.velocity.z).length() <= least:
			continue
		for hit in bodies:
			if hit == diver or hit.team != diver.team:
				continue
			if hit.down > 0.0 or hit.diving > 0.0 or hit.chaos_out > 0.0:
				continue
			if Vector2(hit.position.x - diver.position.x, hit.position.z - diver.position.z).length() < gap:
				hits.append([diver, hit])
	return hits

## Knocked down by a teammate diving into it at [param dive_velocity]: thrown
## the dive's way (mergulho.derruba: [flat, up] m/s) for knock_time(), onto
## the back when hit from the front, face down when hit from behind.
func knock_by_dive(dive_velocity: Vector3) -> void:
	var push: Array = _d.get("derruba", [3.0, 1.8])
	var way := Vector3(dive_velocity.x, 0.0, dive_velocity.z).normalized()
	knock(way * float(push[0]) + Vector3.UP * float(push[1]), knock_time(), facing.dot(way) < 0.0)

## Keeps athletes from passing through each other: any two [param bodies]
## (this script's instances) closer than twice [param radius] on the floor
## plane are pushed apart along the line between them, half the overlap each,
## and lose the part of their velocity that closes on the other. A body caught
## by the spikes (chaos_trapped) does not move: the other takes the whole
## push. A body fallen into a hole (chaos_out) is out of play and ignored.
## Order-stable: the same bodies always resolve the same way.
static func separate(bodies: Array, radius: float) -> void:
	var gap := radius * 2.0
	for i in bodies.size():
		var a = bodies[i]
		if a.chaos_out > 0.0:
			continue
		for j in range(i + 1, bodies.size()):
			var b = bodies[j]
			if b.chaos_out > 0.0:
				continue
			# 3D check: allow an athlete jumping high to pass over a diving player on the floor.
			if a.position.y >= b.position.y + 1.55 or b.position.y >= a.position.y + 1.55:
				continue
			var offset := Vector2(b.position.x - a.position.x, b.position.z - a.position.z)
			var distance := offset.length()
			if distance >= gap:
				continue
			# On the same spot: part them along x, the lower id to −x.
			var normal := offset / distance if distance > 0.0001 else Vector2(1.0 if a.id < b.id else -1.0, 0.0)
			var a_moves := 0.0 if a.chaos_trapped > 0.0 else 1.0
			var b_moves := 0.0 if b.chaos_trapped > 0.0 else 1.0
			if a_moves + b_moves <= 0.0:
				continue
			var a_share := a_moves / (a_moves + b_moves)
			var b_share := b_moves / (a_moves + b_moves)
			var overlap := gap - distance
			a.position.x -= normal.x * overlap * a_share
			a.position.z -= normal.y * overlap * a_share
			b.position.x += normal.x * overlap * b_share
			b.position.z += normal.y * overlap * b_share
			var closing := Vector2(a.velocity.x - b.velocity.x, a.velocity.z - b.velocity.z).dot(normal)
			if closing > 0.0:
				a.velocity.x -= normal.x * closing * a_share
				a.velocity.z -= normal.y * closing * a_share
				b.velocity.x += normal.x * closing * b_share
				b.velocity.z += normal.y * closing * b_share

## Centre of the block for contact tests.
func block_center(net_dir: float) -> Vector3:
	var b: Dictionary = TUNING.get_section("bloqueio")
	# The blocker faces the net: its right is +x at home, −x away.
	var lane := lerpf(float(_shift_from), float(block_lane), _shift_progress) * float(b.faixa)
	return position + Vector3(-net_dir * lane, float(b.altura), net_dir * float(b.frente))

## Block counts only after the activation delay.
func block_live() -> bool:
	return blocking and block_time >= float(TUNING.get_section("bloqueio").ativa) and _shift_progress >= 1.0

## Reach test: can the ball at [param ball_pos] be played now?
func can_reach(ball_pos: Vector3, attacking: bool, setting: bool) -> bool:
	if not is_free() or touch_lock > 0.0:
		return false
	var t: Dictionary = TUNING.get_section("toque")
	var reach := float(t.alcance) * reach_scale
	if airborne and attacking:
		reach += float(t.ataque_extra)
	var to_ball := ball_pos - chest()
	if to_ball.length() <= reach:
		return true
	if not airborne:
		var arm: Array = t.antebraco
		var forearm := position + Vector3.UP * 0.75 + facing * float(arm[1])
		if ball_pos.y <= float(arm[2]) and (ball_pos - forearm).length() <= reach + float(arm[0]):
			return true
	if setting and airborne:
		var low := chest() - Vector3.UP * float(t.levantamento_baixo)
		if (ball_pos - low).length() <= reach:
			return true
	return false
