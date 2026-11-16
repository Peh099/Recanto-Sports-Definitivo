extends RefCounted
## The vertical path of one dribble, as a real bounce: the hand pushes the
## ball down from the release height, it falls under gravity, bounces off the
## floor (losing some speed) and rises into the hand, which rides it up and
## pushes it down again. One cycle runs from release (t = 0) to the next
## release (t = period): free flight first, then contact with the hand.
##
## Pure static functions, so they can be tested without the court. The
## horizontal path is the court's (game/basketball/basketball.gd): straight
## and at constant speed in the world, from the release point to where the
## hand will be at the catch.
##
## Tuning: res://game/data/movimento_basquete.json.

const TUNING_PATH := "res://game/data/movimento_basquete.json"
## Push speeds tried for a cycle (m/s, downward), and their step.
const PUSH_MIN := 0.2
const PUSH_MAX := 9.0
const PUSH_STEP := 0.02

static var _tuning := {}

## Tuning values from movimento_basquete.json (cached).
static func tuning() -> Dictionary:
	if _tuning.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TUNING_PATH))
		_tuning = parsed if parsed is Dictionary else {}
	return _tuning

## Plans one cycle of [param period] seconds, [param contact] of it with the
## ball in the hand. The ball leaves the hand at [param release_height]
## (center, meters) with a push straight down, bounces with
## [param restitution] off the floor (center at [param radius]) under
## [param gravity], and reaches the hand still rising at about
## [param catch_speed]. The push is the one that brings the catch closest to
## that speed with the catch height within [param catch_above] of the release
## height (min, max). Returns the cycle: period, contact, flight, fall (time to
## the floor), push, impact, bounce (speeds), catch_height, catch_speed,
## release_height, radius, gravity.
static func plan(period: float, contact: float, release_height: float, radius: float, gravity: float,
		restitution: float, catch_speed: float, catch_above: Vector2) -> Dictionary:
	var flight := period * (1.0 - contact)
	var drop := maxf(release_height - radius, 0.01)
	var best := {}
	var best_score := INF
	var push := PUSH_MIN
	while push <= PUSH_MAX:
		var fall := (-push + sqrt(push * push + 2.0 * gravity * drop)) / gravity
		var rise := flight - fall
		if rise > 0.0:
			var impact := push + gravity * fall
			var bounce := impact * restitution
			var catch_height := radius + bounce * rise - 0.5 * gravity * rise * rise
			var speed := bounce - gravity * rise
			var above := catch_height - release_height
			var score := absf(speed - catch_speed) \
				+ 10.0 * (maxf(catch_above.x - above, 0.0) + maxf(above - catch_above.y, 0.0))
			if score < best_score:
				best_score = score
				best = {"period": period, "contact": contact, "flight": flight, "fall": fall, "push": push,
					"impact": impact, "bounce": bounce, "catch_height": catch_height, "catch_speed": speed,
					"release_height": release_height, "radius": radius, "gravity": gravity}
		push += PUSH_STEP
	return best

## Height of the ball's center at [param t] seconds into [param cycle].
static func height(cycle: Dictionary, t: float) -> float:
	var flight: float = cycle.flight
	var fall: float = cycle.fall
	var gravity: float = cycle.gravity
	t = clampf(t, 0.0, cycle.period)
	if t <= fall:
		return float(cycle.release_height) - float(cycle.push) * t - 0.5 * gravity * t * t
	if t <= flight:
		var s := t - fall
		return float(cycle.radius) + float(cycle.bounce) * s - 0.5 * gravity * s * s
	# In the hand: from the catch (rising) up and back down to the release
	# (pushing down), a cubic with those heights and speeds at its ends.
	var span := float(cycle.period) - flight
	var u := (t - flight) / span
	var u2 := u * u
	var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * float(cycle.catch_height) \
		+ (u3 - 2.0 * u2 + u) * span * float(cycle.catch_speed) \
		+ (-2.0 * u3 + 3.0 * u2) * float(cycle.release_height) \
		+ (u3 - u2) * span * -float(cycle.push)

## True while the ball is in the hand at [param t] seconds into [param cycle].
static func in_hand(cycle: Dictionary, t: float) -> bool:
	return t >= float(cycle.flight)

## Share of the free flight done at [param t] (0 at release, 1 at the catch).
static func flight_progress(cycle: Dictionary, t: float) -> float:
	return clampf(t / float(cycle.flight), 0.0, 1.0)
