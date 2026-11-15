extends RefCounted

static func center(side: float, forward: Vector3) -> Vector3:
	return Vector3(side * 0.20, 0.64, 0.0) + forward * 0.34

static func normal(side: float, ball_side: float, forward: Vector3) -> Vector3:
	var height := -0.48 if side == ball_side else 0.46
	return (Vector3(side * 0.82, height, 0.0) - forward * 0.32).normalized()

static func palm_axis(surface_normal: Vector3) -> Vector3:
	return (Vector3.UP - surface_normal * surface_normal.y).normalized()
