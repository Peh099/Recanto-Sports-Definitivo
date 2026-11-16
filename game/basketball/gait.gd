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

## Sideways, steps are this share of a forward step; a foot stays at least
## this share of the half width on its own side of the body.
const SIDE_STEP_SHARE := 0.6
const OWN_SIDE_SHARE := 0.6
## Sliding sideways: the stance is this much wider, and each foot keeps at
## least this share of the (wider) half width on its own side.
const SLIDE_WIDTH := 1.7
const SLIDE_OWN_SIDE := 0.9

## Gait cycle (two steps): 0..1; the ".R" foot lands at 0, the ".L" at 0.5.
var phase := 0.0
## Per side: whether the foot is planted, where (world), and where it lifted.
var _feet := {1.0: {"planted": false, "at": Vector3.ZERO, "lift": Vector3.ZERO},
	-1.0: {"planted": false, "at": Vector3.ZERO, "lift": Vector3.ZERO}}

## Keeps a foot on its own side of the body ([param body] its floor point
## then): moving sideways the feet never cross, the leading foot opens and the
## other closes up to it, as a basketball player slides.
static func _own_side(point: Vector3, body: Vector3, right: Vector3, side: float, half_width: float, share := OWN_SIDE_SHARE) -> Vector3:
	var own := -side
	var across := (point - body).dot(right) * own
	var least := half_width * share
	if across < least:
		point += right * own * (least - across)
	return point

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

## Advances the cycle by [param dt] at [param speed].
func advance(tuning: Dictionary, dt: float, speed: float) -> void:
	phase = fposmod(phase + dt * cadence(tuning, speed) * 0.5, 1.0)

## Forgets where the feet are planted (e.g. after standing still, or a jump).
func release() -> void:
	for side in _feet:
		_feet[side].planted = false

## Ankle targets for both feet this frame. [param body] is the floor point
## under the athlete (world), [param right] the athlete's +x (world, flat),
## [param velocity] the athlete's (world, flat), [param ankle_height] the
## ankle's height above the floor when the foot is flat. Returns
## {side: {"ankle": Vector3, "pitch": float (radians, + = toes down)}, "bounce": hips' height offset (m)}.
func feet(tuning: Dictionary, body: Vector3, right: Vector3, velocity: Vector3, ankle_height: float) -> Dictionary:
	var speed := velocity.length()
	var cycle := cycle_time(tuning, speed)
	var stance := stance_share(tuning, speed)
	var heading := velocity / speed if speed > 0.05 else Vector3.ZERO
	# Each landing is half a stance's travel ahead of the hips, so the foot
	# passes under them at mid-stance.
	var reach := speed * stance * cycle * 0.5
	var half_width := float(tuning.get("passada_meia_largura", 0.085))
	# Moving sideways (0..1): a defensive slide. The feet go wider and each
	# stays on its own side of the body the whole time; a planted foot the
	# body would pass over slides along with it instead of crossing under it.
	var sideways := absf(heading.dot(right))
	half_width *= lerpf(1.0, SLIDE_WIDTH, sideways)
	var own_share := lerpf(OWN_SIDE_SHARE, SLIDE_OWN_SIDE, sideways)
	var lift_height := curve(tuning.get("passada_altura_pe", [[0.0, 0.08]]), speed)
	var heel_kick := curve(tuning.get("passada_calcanhar", [[0.0, 0.0]]), speed)
	var replant := float(tuning.get("passada_replantar", 1.2))
	var result := {}
	for side in [1.0, -1.0]:
		var state: Dictionary = _feet[side]
		var p := fposmod(phase + (0.0 if side > 0.0 else 0.5), 1.0)
		var lateral: Vector3 = body + right * (-side) * half_width
		var landing_in := (1.0 - p) * cycle
		# Sideways the steps are shorter (a slide, not a stride).
		var step := heading * reach
		step -= right * step.dot(right) * (1.0 - SIDE_STEP_SHARE)
		var landing: Vector3 = _own_side(lateral + velocity * landing_in + step, body + velocity * landing_in, right, side, half_width, own_share)
		landing.y = body.y + ankle_height
		var ankle: Vector3
		var pitch := 0.0
		if p < stance:
			# Planted: the foot does not move on the floor.
			if not state.planted or Vector2(state.at.x - lateral.x, state.at.z - lateral.z).length() > replant:
				state.planted = true
				state.at = _own_side(lateral + step, body, right, side, half_width, own_share)
				state.at.y = body.y + ankle_height
			if sideways > 0.0:
				state.at = _own_side(state.at, body, right, side, half_width, own_share * sideways)
			ankle = state.at
			var t := p / stance
			# Heel strike, flat foot, then up onto the toes to push off: the heel
			# rises about the ball of the foot, which stays on the floor.
			pitch = lerpf(-0.20, 0.0, smoothstep(0.0, 0.3, t)) + 0.50 * smoothstep(0.65, 1.0, t)
			# Turning the toes down about the ankle would sink the ball of the
			# foot and pull it back: raise and advance the ankle to keep it put.
			var roll := maxf(pitch, 0.0)
			ankle = ankle + Vector3.UP * (TOE_AHEAD * sin(roll) + TOE_BELOW * (cos(roll) - 1.0)) \
				+ heading * (TOE_AHEAD * (1.0 - cos(roll)) + TOE_BELOW * sin(roll))
		else:
			if state.planted:
				state.planted = false
				state.lift = state.at
			var s := (p - stance) / (1.0 - stance)
			var along := s * s * (3.0 - 2.0 * s)
			ankle = (state.lift as Vector3).lerp(landing, along)
			# The swing arcs up; running, the heel also kicks up toward the seat
			# early in the swing (the knee folds; the foot does not go back).
			if sideways > 0.0:
				ankle = _own_side(ankle, body, right, side, half_width, own_share * sideways)
			ankle.y = body.y + ankle_height + lift_height * sin(s * PI) + heel_kick * sin(minf(s * 1.6, 1.0) * PI)
			pitch = lerpf(0.50, -0.20, smoothstep(0.0, 1.0, s))
		result[side] = {"ankle": ankle, "pitch": pitch}
	# Lowest at mid-stance of each foot, highest between them (in the flight).
	var amplitude := curve(tuning.get("passada_quique", [[0.0, 0.01]]), speed)
	result["bounce"] = -0.5 * amplitude * cos(TAU * 2.0 * (phase - stance * 0.5))
	return result
