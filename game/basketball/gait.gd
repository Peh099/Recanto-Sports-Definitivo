extends RefCounted
## One athlete's stride on the court, as feet really move: a foot that lands
## stays planted on the floor (world space) until it lifts; then it swings in
## an arc, heel kicking up, to where it will land next (ahead of where the
## body will be by then). Cadence, ground contact, foot lift and the hips'
## bounce follow the speed (game/data/movimento_basquete.json, "passada_*"),
## so a jog has a short flight with both feet off the floor and a run a
## longer one, while a slow walk keeps a foot down.
##
## Feet are keyed by side as in athlete_motion (> 0 = ".R" bones, which are
## on the athlete's -x side, the rig being turned half a turn).

const DRIBBLE_PATH := preload("res://game/basketball/dribble_path.gd")
## The ball of the foot from the ankle (m, game scale: ahead and below): the
## push-off pivots there, not at the ankle.
const TOE_AHEAD := 0.21
const TOE_BELOW := 0.07

## Defensive slide feet (see _slide_feet): lead foot lands at 0 of the
## slide cycle, the trailing foot at 0.5.
const SLIDE_TRAIL_AT := 0.5
## Share of a stride's swing after which the foot's landing spot is locked.
const LAND_LOCK := 0.7

## Gait cycle (two steps): 0..1; the ".R" foot lands at 0, the ".L" at 0.5.
var phase := 0.0
## Per side: whether the foot is planted, where (world), and where it lifted.
var _feet := {1.0: {"planted": false, "at": Vector3.ZERO, "lift": Vector3.ZERO, "fresh": true},
	-1.0: {"planted": false, "at": Vector3.ZERO, "lift": Vector3.ZERO, "fresh": true}}
## The same for the defensive slide, and which side leads it (the foot on the
## side the athlete moves to; 0 = none yet).
var _slide := {1.0: {"planted": false, "at": Vector3.ZERO, "lift": Vector3.ZERO, "fresh": true},
	-1.0: {"planted": false, "at": Vector3.ZERO, "lift": Vector3.ZERO, "fresh": true}}
var _slide_lead := 0.0
## How much the last feet() was a defensive slide, and how much a backpedal
## (0..1 each); advance() uses them.
var slide_weight := 0.0
var backpedal_weight := 0.0
## Defending bots stay square to the ball instead of turning into a sprint.
var defensive := false
var _frequency := -1.0
var _delta := 1.0 / 60.0
var _has_weights := false
## Transitions, set by the court before feet() (movimento_basquete.json,
## frenagem_*, arranque_*, corte_*):
## braking (0..1, fading after a hard stop): the next foot plants ahead,
## toward [member brake_dir] (world, flat), and the hips sink to absorb it;
## starting (0..1, fading over the first steps): the steps reach further;
## cutting (signed, + = turning left): the foot outside the turn plants wide
## to push the body the new way.
var brake := 0.0
var brake_dir := Vector3.ZERO
## How far the body still goes before it stops (m, set by the court while
## braking): the braking foot lands there plus frenagem_passo, not a full
## stride ahead.
var brake_reach := 0.0
## Where the standing pose puts each foot (side -> world point; only x and z
## are used), and how much the steps head there (0..1, coming to a stop):
## then the feet land where the stance wants them, and when the steps fade
## out no foot drags over the floor. A start from standing steps off from
## those points too. [member settled] tells when both feet are down there.
var rest_feet := {}
var settle := 0.0
var settled := false
var start := 0.0
var cut := 0.0

## Piecewise linear value of [param points] ([[x, y], ...], x ascending) at [param x].
static func curve(points: Array, x: float) -> float:
	if points.is_empty():
		return 0.0
	if x <= float(points[0][0]):
		return float(points[0][1])
	for i in range(1, points.size()):
		var b: Array = points[i]
		if x <= float(b[0]):
			var a: Array = points[i - 1]
			return lerpf(float(a[1]), float(b[1]), (x - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001))
	return float(points[points.size() - 1][1])

## Steps per second at [param speed] (m/s).
static func cadence(tuning: Dictionary, speed: float) -> float:
	return curve(tuning.get("passada_cadencia", [[0.0, 3.0]]), speed)

## Seconds of one gait cycle (two steps) at [param speed].
static func cycle_time(tuning: Dictionary, speed: float) -> float:
	return 2.0 / maxf(cadence(tuning, speed), 0.5)

## Share of the gait cycle each foot spends on the floor at [param speed].
static func stance_share(tuning: Dictionary, speed: float) -> float:
	var contact := curve(tuning.get("passada_contato", [[0.0, 0.3]]), speed)
	return clampf(contact / cycle_time(tuning, speed), 0.2, 0.65)

## How much the stride drives the legs at [param speed] (0 standing, 1 moving).
static func weight(tuning: Dictionary, speed: float) -> float:
	return smoothstep(float(tuning.get("passada_peso_de", 0.25)), float(tuning.get("passada_peso_ate", 1.0)), speed)

## Slide cycles (lead step and trailing close) per second at [param speed].
static func slide_cadence(tuning: Dictionary, speed: float) -> float:
	return curve(tuning.get("deslize_cadencia", [[0.0, 2.5]]), speed)

## How much moving at [param speed] (m/s) with [param sideways] (0..1, the
## share of the motion across the body) is a defensive slide: mostly sideways
## and no faster than a real slide goes (deslize_ate); faster, the hips turn
## and the athlete runs (basketball.gd).
static func slide_share(tuning: Dictionary, speed: float, sideways: float) -> float:
	var top := float(tuning.get("deslize_ate", 2.75))
	return smoothstep(0.35, 0.7, sideways) * (1.0 - smoothstep(top, top + 0.5, speed)) * smoothstep(0.1, 0.3, speed)

## How much moving at [param speed] (m/s) with [param backward] (0..1, the
## share of the motion straight back) is a backpedal: short quick steps on the
## balls of the feet, no faster than a real backpedal goes (deslize_ate, as a
## slide); faster, the hips turn and the athlete runs back (basketball.gd).
static func backpedal_share(tuning: Dictionary, speed: float, backward: float) -> float:
	var top := float(tuning.get("deslize_ate", 2.75))
	return smoothstep(0.5, 0.85, backward) * (1.0 - smoothstep(top, top + 0.5, speed))

## Steps per second of the stride at [param speed], backpedalling by [param back] (0..1).
static func stride_cadence(tuning: Dictionary, speed: float, back: float) -> float:
	return lerpf(cadence(tuning, speed), curve(tuning.get("recuo_cadencia", [[0.0, 3.0]]), speed), back)

## Advances the cycle by [param dt] at [param speed].
func advance(tuning: Dictionary, dt: float, speed: float) -> void:
	_delta = maxf(dt, 0.0)
	var wanted := 1.0 / current_cycle(tuning, speed)
	_frequency = wanted if _frequency < 0.0 else lerpf(_frequency, wanted, 1.0 - exp(-12.0 * _delta))
	phase = fposmod(phase + _delta * _frequency, 1.0)

## Seconds of this athlete's cycle now (a stride's two steps or a slide's
## step and close), at [param speed].
func current_cycle(tuning: Dictionary, speed: float) -> float:
	return 1.0 / maxf(lerpf(stride_cadence(tuning, speed, backpedal_weight) * 0.5, slide_cadence(tuning, speed), slide_weight), 0.25)

## Forgets where the feet are planted (e.g. after standing still, or a jump).
func release() -> void:
	for side in _feet:
		_feet[side].planted = false
		_feet[side].fresh = true
		_slide[side].planted = false
		_slide[side].fresh = true
	slide_weight = 0.0
	backpedal_weight = 0.0
	_has_weights = false
	_frequency = -1.0

## Ankle targets for both feet this frame. [param body] is the floor point
## under the athlete (world), [param right] the athlete's +x (world, flat),
## [param velocity] the athlete's (world, flat), [param ankle_height] the
## ankle's height above the floor when the foot is flat. Returns
## {side: {"ankle": Vector3, "pitch": float (radians, + = toes down)}, "bounce": hips' height offset (m)}.
func feet(tuning: Dictionary, body: Vector3, right: Vector3, velocity: Vector3, ankle_height: float) -> Dictionary:
	settled = false
	var speed := velocity.length()
	var sideways := absf(velocity.dot(right)) / speed if speed > 0.05 else 0.0
	var share := slide_share(tuning, speed, sideways)
	if defensive:
		share = smoothstep(0.35, 0.7, sideways) * smoothstep(0.1, 0.3, speed)
	var previous_slide := slide_weight
	var previous_back := backpedal_weight
	var forward := Vector3.UP.cross(right)
	backpedal_weight = backpedal_share(tuning, speed, -velocity.dot(forward) / speed if speed > 0.05 else 0.0)
	if defensive and speed > 0.05:
		backpedal_weight = smoothstep(0.5, 0.85, -velocity.dot(forward) / speed)
	if _has_weights:
		var blend := 1.0 - exp(-16.0 * _delta)
		share = lerpf(previous_slide, share, blend)
		backpedal_weight = lerpf(previous_back, backpedal_weight, blend)
	# Finish the fade so the inactive gait releases its foot anchors.
	# An exponential blend alone can leave both gait solvers active.
	if share < 0.001:
		share = 0.0
	elif share > 0.999:
		share = 1.0
	slide_weight = share
	_has_weights = true
	if share <= 0.0:
		for side in _slide:
			_slide[side].planted = false
		return _stride_feet(tuning, body, right, velocity, ankle_height)
	var slide := _slide_feet(tuning, body, right, velocity, ankle_height)
	if share >= 1.0:
		for side in _feet:
			_feet[side].planted = false
		return slide
	var stride := _stride_feet(tuning, body, right, velocity, ankle_height)
	var result := {"bounce": lerpf(float(stride.bounce), float(slide.bounce), share)}
	for side in [1.0, -1.0]:
		result[side] = {"ankle": (stride[side].ankle as Vector3).lerp(slide[side].ankle, share),
			"pitch": lerpf(float(stride[side].pitch), float(slide[side].pitch), share)}
	return result

## The ordinary stride (forward, backward, diagonal): planted feet, swing arcs.
func _stride_feet(tuning: Dictionary, body: Vector3, right: Vector3, velocity: Vector3, ankle_height: float) -> Dictionary:
	var speed := velocity.length()
	# Backpedalling (0..1): short quick steps, feet under the shoulders, low,
	# landing and staying on the balls of the feet (the heels barely touch).
	var back := backpedal_weight
	var cycle := 2.0 / maxf(stride_cadence(tuning, speed, back), 0.5)
	var stance := lerpf(stance_share(tuning, speed), float(tuning.get("recuo_contato", 0.45)), back)
	var heading := velocity / speed if speed > 0.05 else Vector3.ZERO
	# The toes point the way the body faces (pushing off, the ball of the foot
	# stays put ahead of the ankle that way).
	var toes := Vector3.UP.cross(right)
	# Each landing is half a stance's travel ahead of the hips, so the foot
	# passes under them at mid-stance.
	var reach := speed * stance * cycle * 0.5
	var half_width := lerpf(float(tuning.get("passada_meia_largura", 0.085)), float(tuning.get("recuo_meia_largura", 0.11)), back)
	var lift_height := lerpf(curve(tuning.get("passada_altura_pe", [[0.0, 0.08]]), speed), float(tuning.get("recuo_altura_pe", 0.04)), back)
	var heel_kick := curve(tuning.get("passada_calcanhar", [[0.0, 0.0]]), speed) * (1.0 - back)
	var replant := float(tuning.get("passada_replantar", 1.2))
	var result := {}
	for side in [1.0, -1.0]:
		var state: Dictionary = _feet[side]
		var p := fposmod(phase + (0.0 if side > 0.0 else 0.5), 1.0)
		var lateral: Vector3 = body + right * (-side) * half_width
		var landing_in := (1.0 - p) * cycle
		var step := heading * reach
		var landing: Vector3 = lateral + velocity * landing_in + step \
			+ heading * start * float(tuning.get("arranque_passo_extra", 0.1))
		if brake > 0.0:
			landing = landing.lerp(lateral + brake_dir * (brake_reach + float(tuning.get("frenagem_passo", 0.16))), brake)
		if cut != 0.0 and side == -signf(cut):
			landing += right * -side * absf(cut) * float(tuning.get("corte_abertura", 0.12))
		var rest := _rest(side, body.y + ankle_height)
		if settle > 0.0 and rest != Vector3.INF:
			landing = landing.lerp(rest, settle)
		landing.y = body.y + ankle_height
		var ankle: Vector3
		var pitch := 0.0
		if p < stance:
			# Planted: the foot does not move on the floor.
			if not state.planted or Vector2(state.at.x - lateral.x, state.at.z - lateral.z).length() > replant:
				state.planted = true
				# Starting from standing, the foot is where the stance left it.
				if state.has("aim"):
					state.at = state.aim
				else:
					state.at = rest if state.fresh and rest != Vector3.INF else lateral + step
				state.at.y = body.y + ankle_height
			state.erase("aim")
			state.fresh = false
			ankle = state.at
			var t := p / stance
			# Heel strike, flat foot, then up onto the toes to push off: the heel
			# rises about the ball of the foot, which stays on the floor.
			pitch = lerpf(-0.20, 0.0, smoothstep(0.0, 0.3, t)) + 0.50 * smoothstep(0.65, 1.0, t)
			# Backpedalling: down on the ball of the foot, the heel just kissing
			# the floor at mid-stance, up on the toes again to push.
			pitch = lerpf(pitch, 0.30 - 0.22 * sin(t * PI), back)
			# Turning the toes down about the ankle would sink the ball of the
			# foot and pull it back: raise and advance the ankle to keep it put.
			var roll := maxf(pitch, 0.0)
			ankle = ankle + Vector3.UP * (TOE_AHEAD * sin(roll) + TOE_BELOW * (cos(roll) - 1.0)) \
				+ toes * (TOE_AHEAD * (1.0 - cos(roll)) + TOE_BELOW * sin(roll))
		else:
			if state.planted:
				state.planted = false
				state.lift = state.at
			elif state.fresh:
				# Released and starting mid-swing: it lifts from where the stance
				# left it (or from under its hip).
				state.lift = rest if rest != Vector3.INF else lateral
				state.lift.y = body.y + ankle_height
				state.fresh = false
			var s := (p - stance) / (1.0 - stance)
			# Coming down, the foot keeps the spot it aimed at (the body braking or
			# turning would otherwise drag it over the floor as it lands).
			if s < LAND_LOCK:
				state.erase("aim")
			elif state.has("aim"):
				landing = state.aim
			else:
				state.aim = landing
			# Across the floor the foot arrives just before touchdown, avoiding
			# premature over-reaching in front of the hips with a locked knee.
			var u := minf(s / 0.93, 1.0)
			var along := u * u * (3.0 - 2.0 * u)
			ankle = (state.lift as Vector3).lerp(landing, along)
			# The swing arcs up; running, the heel also kicks up toward the seat
			# early in the swing (the knee folds; the foot does not go back).
			ankle.y = body.y + ankle_height + lift_height * sin(s * PI) + heel_kick * sin(minf(s * 1.6, 1.0) * PI)
			pitch = lerpf(lerpf(0.50, -0.20, smoothstep(0.0, 1.0, s)), 0.30, back)
		result[side] = {"ankle": ankle, "pitch": pitch}
	# Lowest at mid-stance of each foot, highest between them (in the flight).
	settled = true
	for side in [1.0, -1.0]:
		var rest := _rest(side, 0.0)
		var state: Dictionary = _feet[side]
		if not state.planted or (rest != Vector3.INF and Vector2(state.at.x - rest.x, state.at.z - rest.z).length() > 0.04):
			settled = false
	var amplitude := curve(tuning.get("passada_quique", [[0.0, 0.01]]), speed) * lerpf(1.0, 0.35, back)
	result["bounce"] = -0.5 * amplitude * cos(TAU * 2.0 * (phase - stance * 0.5)) \
		- float(tuning.get("frenagem_afundar", 0.035)) * sin(minf(brake, 1.0) * PI * 0.5)
	return result

## Where the standing pose puts foot [param side] (world, at [param height]),
## or Vector3.INF when unknown.
func _rest(side: float, height: float) -> Vector3:
	if not rest_feet.has(side):
		return Vector3.INF
	var at: Vector3 = rest_feet[side]
	return Vector3(at.x, height, at.z)

## The defensive slide, as basketball players move sideways: low, the feet
## never cross nor meet. The lead foot (on the side the athlete moves to)
## steps out and lands wide; the trailing foot pushes, lifts and closes in,
## landing near the body, never past it. Each foot stays planted while the
## body slides over it (a lead foot from wide to near, a trailing one from
## near to wide), so a foot is at least deslize_meia_base_min out on its own
## side the whole time. The feet stay low (deslize_altura_pe) and quick
## (deslize_cadencia), and the hips barely bob.
func _slide_feet(tuning: Dictionary, body: Vector3, right: Vector3, velocity: Vector3, ankle_height: float) -> Dictionary:
	var speed := velocity.length()
	var cycle := 1.0 / maxf(slide_cadence(tuning, speed), 0.5)
	var contact := clampf(curve(tuning.get("deslize_contato", [[0.0, 0.6]]), speed), 0.2, 0.8)
	var across := velocity.dot(right)
	# ".R" feet (side > 0) are on the -right side: moving toward +right, ".L" leads.
	var lead := -signf(across) if absf(across) > 0.01 else (_slide_lead if _slide_lead != 0.0 else 1.0)
	if lead != _slide_lead:
		_slide_lead = lead
		# Keep the foot already planted on the new lead side anchored during rapid A<->D reversals.
		var trail_side := -lead
		if _slide.has(trail_side):
			_slide[trail_side].planted = false
	var travel := absf(across) * cycle
	var along := velocity - right * across
	var near := float(tuning.get("deslize_meia_base_min", 0.095))
	var lift_height := curve(tuning.get("deslize_altura_pe", [[0.0, 0.03]]), speed)
	var result := {}
	for side in [1.0, -1.0]:
		var state: Dictionary = _slide[side]
		var leads: bool = side == lead
		var p := fposmod(phase - (0.0 if leads else SLIDE_TRAIL_AT), 1.0)
		var out: Vector3 = right * -side
		# Out from the body on its own side when the foot lands: the lead foot
		# far (the body then slides toward it), the trailing one near.
		var landing_out := near + contact * travel if leads else near
		var ahead := along * contact * cycle * 0.5
		var landing := body + velocity * ((1.0 - p) * cycle) + out * landing_out + ahead
		landing.y = body.y + ankle_height
		var ankle: Vector3
		var pitch := 0.0
		if p < contact:
			var landed := body - velocity * (p * cycle) + out * landing_out + ahead
			landed.y = body.y + ankle_height
			if not state.planted or Vector2(state.at.x - landed.x, state.at.z - landed.z).length() > 0.25:
				state.planted = true
				state.at = landed
			state.fresh = false
			ankle = state.at
			# Flat on the floor; the trailing foot rolls onto the ball to push.
			pitch = 0.0 if leads else 0.25 * smoothstep(0.6, 1.0, p / contact)
		else:
			if state.planted:
				state.planted = false
				state.lift = state.at
			elif state.fresh:
				state.lift = body + out * near
				state.lift.y = body.y + ankle_height
				state.fresh = false
			var s := (p - contact) / (1.0 - contact)
			ankle = (state.lift as Vector3).lerp(landing, lerpf(s, s * s * (3.0 - 2.0 * s), 0.5))
			ankle.y = body.y + ankle_height + lift_height * sin(s * PI)
			pitch = 0.12 * sin(s * PI)
		result[side] = {"ankle": ankle, "pitch": pitch}
	# Lowest as each foot lands, a touch higher between: hardly any bob.
	var amplitude := curve(tuning.get("deslize_quique", [[0.0, 0.006]]), speed)
	result["bounce"] = -0.5 * amplitude * cos(TAU * 2.0 * phase)
	return result
