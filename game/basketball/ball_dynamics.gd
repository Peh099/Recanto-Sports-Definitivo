extends RefCounted
## Court contact dissipates energy at impact; rolling friction acts per second.
const RESTITUTION := 0.76
const IMPACT_FRICTION := 0.10
const ROLL_DECELERATION := 0.65
const REST_SPEED := 0.32

static func floor_velocity(velocity: Vector3) -> Vector3:
	var result := velocity
	var impact := maxf(0.0, -velocity.y)
	result.y = impact * RESTITUTION if impact > REST_SPEED else 0.0
	var planar := Vector2(velocity.x, velocity.z)
	planar = planar.move_toward(Vector2.ZERO, impact * IMPACT_FRICTION)
	result.x = planar.x
	result.z = planar.y
	return result

static func rolling_velocity(velocity: Vector3, delta: float) -> Vector3:
	var planar := Vector2(velocity.x, velocity.z).move_toward(Vector2.ZERO, ROLL_DECELERATION * delta)
	return Vector3(planar.x, velocity.y, planar.y)
