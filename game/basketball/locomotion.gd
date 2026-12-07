extends RefCounted
## Per-athlete transitions. Ball contact and planted feet remain authoritative.
const ACCELERATION := 22.0
const BRAKING := 28.0
var run := 0.0
var defense := 0.0
var landing := 0.0
var _grounded := true
var _fall_speed := 0.0

## [param braking_scale] below 1 is a slippery floor (Basquete Caos rain).
static func velocity(previous: Vector3, desired: Vector3, delta: float, braking_scale := 1.0) -> Vector3:
	# Braking and reversing need a planted push before accelerating again.
	var braking := desired.length_squared() < previous.length_squared() or previous.dot(desired) < 0.0
	return previous.move_toward(desired, (BRAKING * braking_scale if braking else ACCELERATION) * maxf(delta, 0.0))

func update(delta: float, speed: float, grounded: bool, vertical_speed: float, defending: bool) -> void:
	var dt := maxf(delta, 0.0)
	run = lerpf(run, smoothstep(2.0, 5.6, speed), 1.0 - exp(-12.0 * dt))
	defense = lerpf(defense, 1.0 if defending else 0.0, 1.0 - exp(-14.0 * dt))
	landing *= exp(-14.0 * dt)
	if grounded and not _grounded:
		landing = clampf(_fall_speed * 0.008, 0.0, 0.055)
	if not grounded:
		_fall_speed = maxf(0.0, -vertical_speed)
	else:
		_fall_speed = 0.0
	_grounded = grounded
