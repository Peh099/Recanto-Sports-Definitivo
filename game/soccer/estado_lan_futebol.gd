extends RefCounted
## Futebol on LAN: what the host sends (a snapshot of the match about 30
## times a second) and what a guest sends (its buttons). The host plays the
## match (game/soccer/soccer.gd); guests draw the snapshots.

const BUTTONS := ["pass", "shoot", "tackle", "switch", "sprint", "power1", "power2", "special"]

## A guest's input as the host accepts it: a move of length up to 1 and
## the buttons held; anything else is dropped.
static func clean_input(data: Variant) -> Dictionary:
	var raw: Dictionary = data if data is Dictionary else {}
	var x := _number(raw.get("x", 0.0))
	var z := _number(raw.get("z", 0.0))
	var move := Vector2(x, z).limit_length(1.0)
	var clean := {"x": move.x, "z": move.y}
	for button in BUTTONS:
		clean[button] = raw.get(button, false) is bool and bool(raw.get(button, false))
	return clean

static func _number(value: Variant) -> float:
	if not (value is float or value is int):
		return 0.0
	var number := float(value)
	return clampf(number, -1.0, 1.0) if is_finite(number) else 0.0

## Snapshot of [param court] (soccer.gd): athletes, ball, score, clock,
## state and who controls whom.
static func pack(court: Node) -> Dictionary:
	var bodies: Array = []
	var parries := {}
	for a in court.athletes:
		var p: Vector3 = a.node.position
		var mood := 1 if a.attr.on_fire() else (2 if a.attr.comeback() else 0)
		bodies.append([p.x, p.z, a.velocity.x, a.velocity.z, a.facing.x, a.facing.z,
			a.anim, a.anim_t, a.anim_len, a.celebration_left, a.celebrate_clip, a.stamina, mood])
		if a.anim_t > 0.0 and a.parry_point.is_finite():
			parries[a.index] = a.parry_point
	var b: Vector3 = court.ball.position
	var v: Vector3 = court.ball_velocity
	return {
		"a": bodies,
		"parry": parries,
		"b": [b.x, b.y, b.z, v.x, v.y, v.z],
		"s": [int(court.score[0]), int(court.score[1])],
		"t": float(court.match_seconds),
		"g": bool(court.golden_goal),
		"st": String(court.state),
		"o": int(court.owner_index),
		"dc": float(court.athletes[court.owner_index].touch) if court.owner_index >= 0 else 0.0,
		"c": court.controllers.duplicate(),
		"ch": court.charges.duplicate(),
		"ph": court.pass_holds.duplicate(),
		"cn": court.cinema_pack(),
		# Futebol Caos: boxes, powers, meters and effects (soccer.gd chaos_pack).
		"cx": court.chaos_pack(),
	}

## Puts snapshot [param data] on [param court]; returns false when it does
## not fit this match (other team size, damaged data).
static func apply(court: Node, data: Dictionary) -> bool:
	var bodies: Variant = data.get("a", [])
	var ball: Variant = data.get("b", [])
	if not bodies is Array or (bodies as Array).size() != court.athletes.size() or not ball is Array or (ball as Array).size() != 6:
		return false
	var parries: Variant = data.get("parry", {})
	for i in court.athletes.size():
		var row: Variant = bodies[i]
		if not row is Array or (row as Array).size() != 13:
			return false
		var a = court.athletes[i]
		a.node.position = Vector3(float(row[0]), 0.0, float(row[1]))
		a.velocity = Vector3(float(row[2]), 0.0, float(row[3]))
		var facing := Vector3(float(row[4]), 0.0, float(row[5]))
		if facing.length() > 0.01:
			a.facing = facing.normalized()
		a.anim = String(row[6])
		a.anim_t = float(row[7])
		a.anim_len = float(row[8])
		var parry: Variant = parries.get(i) if parries is Dictionary else null
		a.parry_point = parry if parry is Vector3 and parry.is_finite() else Vector3.INF
		a.celebration_left = float(row[9])
		a.celebrate_clip = String(row[10])
		a.stamina = float(row[11])
		a.mood = int(row[12])
	court.ball.position = Vector3(float(ball[0]), float(ball[1]), float(ball[2]))
	court.ball_velocity = Vector3(float(ball[3]), float(ball[4]), float(ball[5]))
	var score: Variant = data.get("s", [0, 0])
	if score is Array and (score as Array).size() == 2:
		court.score = [int(score[0]), int(score[1])]
	court.match_seconds = float(data.get("t", court.match_seconds))
	court.golden_goal = bool(data.get("g", false))
	court.state = String(data.get("st", court.state))
	court.owner_index = int(data.get("o", -1))
	if court.owner_index >= 0 and court.owner_index < court.athletes.size() and data.has("dc"):
		court.athletes[court.owner_index].touch = float(data.dc)
	var controllers: Variant = data.get("c", {})
	if controllers is Dictionary:
		court.controllers = controllers
	var charges: Variant = data.get("ch", {})
	if charges is Dictionary:
		court.charges = charges
	var film: Variant = data.get("cn", {})
	if film is Dictionary:
		court.cinema_apply(film)
	var holds: Variant = data.get("ph", {})
	if holds is Dictionary:
		court.pass_holds = holds
	var chaos: Variant = data.get("cx", {})
	if chaos is Dictionary:
		court.chaos_apply(chaos)
	return true
