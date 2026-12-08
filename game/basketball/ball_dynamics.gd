extends RefCounted
## Court contact dissipates energy at impact; rolling friction acts per second.
## A real basketball on hardwood: a lively bounce (FIBA: from 1.8 m back to
## 1.2-1.4 m) and a long roll. Numbers:
## game/data/mecanicas_basquete.json "bola" (quique_chao, atrito_impacto,
## rolagem); the defaults below are used when a key is missing.
const MEC := preload("res://game/basketball/mecanicas_1p.gd")
const RESTITUTION := 0.78
const IMPACT_FRICTION := 0.12
const ROLL_DECELERATION := 0.4
const REST_SPEED := 0.32

## Share of the downward speed a floor bounce keeps.
static func restitution() -> float:
	return float(MEC.tuning().get("bola", {}).get("quique_chao", RESTITUTION))

static func impact_friction() -> float:
	return float(MEC.tuning().get("bola", {}).get("atrito_impacto", IMPACT_FRICTION))

## Rolling slowdown (m/s²).
static func roll_deceleration() -> float:
	return float(MEC.tuning().get("bola", {}).get("rolagem", ROLL_DECELERATION))

static func floor_velocity(velocity: Vector3) -> Vector3:
	var result := velocity
	var impact := maxf(0.0, -velocity.y)
	result.y = impact * restitution() if impact > REST_SPEED else 0.0
	var planar := Vector2(velocity.x, velocity.z)
	planar = planar.move_toward(Vector2.ZERO, impact * impact_friction())
	result.x = planar.x
	result.z = planar.y
	return result

static func rolling_velocity(velocity: Vector3, delta: float) -> Vector3:
	var planar := Vector2(velocity.x, velocity.z).move_toward(Vector2.ZERO, roll_deceleration() * delta)
	return Vector3(planar.x, velocity.y, planar.y)
