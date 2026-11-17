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
	var dive := false               ## edge: dive (ground) / block (air)
	var lane := 0.0                 ## block lane, -1..1 (stick x)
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
var endless_stamina := false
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
var _air_presses := 0
var bam := false
## Plant (hard direction change).
var _plant_left := 0.0
var _plant_cooldown := 0.0
## Dive.
var diving := 0.0
var _dive_dir := Vector3.ZERO
var _dive_power := 1.0
var down := 0.0               ## knocked down / getting up, seconds left
var on_back := false
## Block.
var blocking := false
var block_time := 0.0
var block_lane := 0.0
var _lane_shift_left := 0.0
var _lane_shifted := false
var block_cooldown := 0.0
## Last grounded z (foot faults) and lock after touching.
var last_ground_z := 0.0
var touch_lock := 0.0
var recovering := 0.0
## Hard receive "plant" multiplier on velocity.
var planted := 0.0
## Chaos states.
var chaos_out := 0.0
var chaos_trapped := 0.0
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

func is_free() -> bool:
	return down <= 0.0 and diving <= 0.0 and chaos_out <= 0.0 and chaos_trapped <= 0.0

## Advances the body by [param dt] with [param intent].
func step(dt: float, intent: Intent, gravity: float) -> void:
	launched_full = false
	touch_lock = maxf(0.0, touch_lock - dt)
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

func _stamina_step(dt: float, intent: Intent) -> void:
	var exhaust: Array = _a.esgotado
	var sprinting := intent.sprint and intent.move.length() > 0.2 and not burned_out and not airborne
	if endless_stamina:
		stamina = float(_a.estamina)
	elif sprinting:
		stamina = maxf(0.0, stamina - float(_a.disparada_gasto) * dt)
		_idle_time = 0.0
	else:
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
	look.y = 0.0
	if look.length() > 0.3:
		var target_dir := look.normalized()
		var angle := facing.signed_angle_to(target_dir, Vector3.UP)
		facing = facing.rotated(Vector3.UP, clampf(angle, -float(_a.giro) * dt, float(_a.giro) * dt)).normalized()
	# Jump charge.
	if intent.jump_held and not burned_out:
		_charge_time += dt
		jump_charge = minf(1.0, _charge_time / float(_a.pulo_carga))
		if jump_charge >= 1.0:
			_full_time += dt
			if _full_time > 1.0:
				jump_charge = maxf(0.0, 1.0 - (_full_time - 1.0) * 1.2)
	elif _charge_time > 0.0:
		_take_off()
	if intent.dive and is_free():
		if intent.dive_to != Vector3.INF:
			# Toward the ball: stop on its spot instead of sliding past it.
			var to := intent.dive_to - position
			to.y = 0.0
			start_dive(to, maxf(0.0, to.length() - 0.3))
		else:
			start_dive(intent.aim - position)

func _take_off() -> void:
	var bam_window: Array = _a.bam
	var jump_pair: Array = _a.pulo
	var speed := TUNING.pick(jump_pair, jump_charge)
	bam = not is_bot and jump_charge >= 1.0 and _full_time >= float(bam_window[0]) and _full_time <= float(bam_window[1])
	if bam:
		speed = float(jump_pair[1]) * float(bam_window[2])
		stamina = 0.0
		burned_out = true
		_burn_hold = float(_a.esgotado[0])
	launched_full = jump_charge >= 1.0
	var carry: Array = _a.corrida_pulo
	var keep := float(carry[1]) if _sprint_boost > 1.05 else float(carry[0])
	velocity.x *= keep
	velocity.z *= keep
	velocity.y = speed
	airborne = true
	used_touch_this_jump = false
	_air_presses = 0
	_charge_time = 0.0
	_full_time = 0.0
	jump_charge = 0.0

func _air_step(dt: float, intent: Intent) -> void:
	if intent.jump_held and _charge_time == 0.0:
		pass
	if intent.dive:
		if not blocking and not used_touch_this_jump and touch_lock <= 0.0:
			blocking = true
			block_time = 0.0
			block_lane = clampf(intent.lane, -1.0, 1.0) * float(TUNING.get_section("bloqueio").faixa)
			_lane_shifted = false
		_air_presses += 1
		if _air_presses >= 3:
			knock(Vector3.ZERO, 0.55)
	if blocking:
		block_time += dt
		var wanted := clampf(intent.lane, -1.0, 1.0) * float(TUNING.get_section("bloqueio").faixa)
		if not _lane_shifted and absf(wanted - block_lane) > 0.4:
			_lane_shifted = true
			_lane_shift_left = float(TUNING.get_section("bloqueio").troca)
		if _lane_shift_left > 0.0:
			_lane_shift_left -= dt
			block_lane = move_toward(block_lane, wanted, absf(wanted - block_lane) * dt / maxf(_lane_shift_left + dt, 0.01))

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
	var cost := float(_d.custo)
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

## Knocked down by [param push] (velocity) for [param seconds].
func knock(push: Vector3, seconds: float, back := false) -> void:
	velocity = push
	if push.y > 0.0:
		airborne = true
	down = seconds
	on_back = back
	blocking = false
	diving = 0.0

## Centre of the block for contact tests.
func block_center(net_dir: float) -> Vector3:
	var b: Dictionary = TUNING.get_section("bloqueio")
	var right := Vector3(-facing.z, 0.0, facing.x)
	return position + right * block_lane + Vector3(0.0, float(b.altura), net_dir * float(b.frente))

## Block counts only after the activation delay.
func block_live() -> bool:
	return blocking and block_time >= float(TUNING.get_section("bloqueio").ativa)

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
