extends RefCounted
## Football clips authored for Recanto Sports (not taken from any library):
## shot, pass, slide tackle, being tackled, the keeper's side dives, catch and
## throw, and three goal celebrations. Each clip is a few key poses written as
## limb directions; the builder turns them into the same 16-joint frames as
## movimentos_recanto.res, so athlete_motion.gd plays them like any other clip.
##
## Axes: +Z is the athlete's front, +X their LEFT side. Joints (POINTS order):
## 0 spine, 1 head, 2-4 left arm (shoulder, elbow, hand), 5-7 right arm,
## 8-11 left leg (hip, knee, ankle, toe), 12-15 right leg.
##
## A key pose: {t: 0..1 in the clip, root: spine offset, spine: trunk
## direction, la/ra: [upper arm, forearm], ll/rl: [thigh, shin, foot],
## air: height above the floor (avatar units) for jumps and dives}. Missing
## fields keep the standing pose. Directions ease between keys.
##
## The right foot kicks and the right hand throws (the game's athletes are
## right-handed); the "_l" dive is the mirror of "_r".
## The imported rig uses the opposite suffix convention from these clip
## channels: the kicking leg (points 12–15) is played by Foot.L.

const FPS := 30.0

## When the foot meets the ball (fraction of the clip), for shot and pass;
## the throw's release. soccer.gd launches the ball then.
const CONTACT := {"fut_chute": 0.42, "fut_passe": 0.45, "fut_lancamento": 0.55, "fut_carrinho": 0.20}

## Clips that loop (the celebrations).
const LOOPING := ["fut_comemora_aviao", "fut_comemora_soco"]

static var _built := {}

static func _d(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z).normalized()

## Standing pose every key starts from.
static func _stand() -> Dictionary:
	return {
		"root": Vector3.ZERO, "spine": Vector3.UP, "air": 0.0,
		"la": [_d(0.25, -1, 0.02), _d(0.2, -1, 0.18)],
		"ra": [_d(-0.25, -1, 0.02), _d(-0.2, -1, 0.18)],
		"ll": [_d(0.02, -1, 0.01), _d(0, -1, -0.04), _d(0, -0.52, 0.86)],
		"rl": [_d(-0.02, -1, 0.01), _d(0, -1, -0.04), _d(0, -0.52, 0.86)],
	}

## Left/right mirror of a key (x flips, left and right limbs swap).
static func _mirror(key: Dictionary) -> Dictionary:
	var flip := func(v: Vector3) -> Vector3: return Vector3(-v.x, v.y, v.z)
	var out := key.duplicate()
	for field in ["root", "spine"]:
		if key.has(field):
			out[field] = flip.call(key[field])
	for pair in [["la", "ra"], ["ll", "rl"]]:
		out.erase(pair[0])
		out.erase(pair[1])
		for i in 2:
			var from: String = pair[i]
			var to: String = pair[1 - i]
			if key.has(from):
				out[to] = (key[from] as Array).map(func(v: Vector3) -> Vector3: return flip.call(v))
	return out

# ------------------------------------------------------------------ clips ---
static func _shot() -> Array:
	return [
		{"t": 0.0, "spine": _d(0, 1, 0.18), "root": Vector3(0, -0.05, 0),
			"ll": [_d(0.05, -1, 0.2), _d(0, -1, -0.05), _d(0, -0.5, 0.86)],
			"rl": [_d(-0.02, -0.95, -0.3), _d(0, -0.55, -0.83), _d(0, -0.9, -0.3)],
			"la": [_d(0.6, -0.6, 0.45), _d(0.7, -0.2, 0.6)], "ra": [_d(-0.35, -0.75, -0.5), _d(-0.3, -0.9, -0.1)]},
		{"t": 0.3, "spine": _d(0.06, 1, -0.02), "root": Vector3(0, -0.1, 0),
			"ll": [_d(0.06, -1, 0.12), _d(0, -1, -0.12), _d(0, -0.45, 0.9)],
			"rl": [_d(-0.05, -0.85, -0.52), _d(0, 0.15, -1), _d(0, -0.95, -0.25)],
			"la": [_d(0.92, 0.1, 0.35), _d(0.7, 0.35, 0.6)], "ra": [_d(-0.55, -0.45, -0.7), _d(-0.4, -0.6, -0.6)]},
		{"t": 0.42, "spine": _d(0, 1, -0.12), "root": Vector3(0, -0.08, 0),
			"ll": [_d(0.06, -1, 0.06), _d(0, -1, -0.1), _d(0, -0.45, 0.9)],
			"rl": [_d(-0.14, -0.72, 0.7), _d(-0.10, -0.82, 0.57), _d(0, -0.25, 0.97)],
			"la": [_d(0.95, 0.2, -0.05), _d(0.9, 0.35, 0.2)], "ra": [_d(-0.55, -0.35, 0.65), _d(-0.3, -0.3, 0.9)]},
		{"t": 0.6, "spine": _d(0, 1, -0.4), "root": Vector3(0, -0.02, 0), "air": 0.08,
			"ll": [_d(0.05, -1, -0.08), _d(0, -1, -0.2), _d(0, -0.7, 0.7)],
			"rl": [_d(-0.08, 0.35, 1), _d(-0.08, 0.42, 1), _d(0, 0.65, 0.76)],
			"la": [_d(0.9, 0.3, -0.35), _d(0.8, 0.45, -0.1)], "ra": [_d(-0.45, -0.5, 0.75), _d(0.1, -0.4, 0.9)]},
		{"t": 0.76, "spine": _d(0, 1, -0.3), "air": 0.03,
			"ll": [_d(0.05, -1, -0.08), _d(0, -1, -0.2), _d(0, -0.6, 0.8)],
			"rl": [_d(-0.06, 0.1, 1), _d(-0.04, -0.5, 0.86), _d(0, 0.1, 1)],
			"la": [_d(0.85, 0.1, -0.3), _d(0.75, 0.2, 0.1)], "ra": [_d(-0.4, -0.6, 0.7), _d(0.05, -0.5, 0.85)]},
		{"t": 1.0, "spine": _d(0, 1, 0.08),
			"ll": [_d(0.04, -1, -0.15), _d(0, -1, -0.2), _d(0, -0.5, 0.86)],
			"rl": [_d(-0.04, -0.92, 0.4), _d(0, -1, -0.05), _d(0, -0.5, 0.86)],
			"la": [_d(0.45, -0.85, 0.1), _d(0.3, -0.85, 0.4)], "ra": [_d(-0.35, -0.9, 0.2), _d(-0.2, -0.85, 0.45)]},
	]

static func _pass() -> Array:
	return [
		{"t": 0.0, "spine": _d(0, 1, 0.14),
			"rl": [_d(-0.05, -1, 0.05), _d(0, -1, -0.05), _d(-0.3, -0.5, 0.8)],
			"la": [_d(0.45, -0.85, 0.1), _d(0.4, -0.8, 0.4)]},
		{"t": 0.3, "spine": _d(0.05, 1, 0.12), "root": Vector3(0, -0.06, 0),
			"ll": [_d(0.05, -1, 0.1), _d(0, -1, -0.1), _d(0.1, -0.5, 0.86)],
			"rl": [_d(-0.2, -0.85, -0.5), _d(-0.12, -0.45, -0.88), _d(-0.75, -0.5, 0.4)],
			"la": [_d(0.75, -0.45, 0.4), _d(0.7, -0.1, 0.7)], "ra": [_d(-0.5, -0.7, -0.35), _d(-0.4, -0.8, 0.1)]},
		{"t": 0.45, "spine": _d(0, 1, 0.16), "root": Vector3(0, -0.07, 0),
			"ll": [_d(0.05, -1, 0.05), _d(0, -1, -0.12), _d(0.1, -0.5, 0.86)],
			"rl": [_d(0.02, -0.72, 0.7), _d(0.1, -0.9, 0.42), _d(-0.85, -0.2, 0.45)],
			"la": [_d(0.8, -0.35, 0.3), _d(0.75, -0.05, 0.6)], "ra": [_d(-0.55, -0.6, 0.1), _d(-0.4, -0.7, 0.5)]},
		{"t": 0.7, "spine": _d(0, 1, 0.1),
			"rl": [_d(0.12, -0.45, 0.88), _d(0.18, -0.7, 0.68), _d(-0.7, -0.1, 0.7)],
			"la": [_d(0.6, -0.65, 0.2), _d(0.5, -0.6, 0.6)], "ra": [_d(-0.45, -0.75, 0.3), _d(-0.3, -0.8, 0.5)]},
		{"t": 1.0},
	]

static func _slide() -> Array:
	var tucked := [_d(0.25, -0.6, 0.6), _d(0.2, -0.25, -0.95), _d(0.3, -0.85, -0.4)]
	var lead := [_d(-0.06, -0.3, 0.95), _d(-0.06, -0.18, 0.98), _d(0, 0.35, 0.94)]
	var ground_hand := [_d(0.55, -0.6, -0.55), _d(0.3, -0.9, -0.3)]
	var balance := [_d(-0.6, 0.55, 0.35), _d(-0.3, 0.85, 0.3)]
	return [
		{"t": 0.0, "spine": _d(0, 1, 0.25), "root": Vector3(0, -0.1, 0),
			"ll": [_d(0.05, -0.85, 0.5), _d(0, -1, -0.1), _d(0, -0.5, 0.86)],
			"rl": [_d(-0.05, -0.9, -0.4), _d(0, -0.5, -0.86), _d(0, -0.9, -0.3)],
			"la": [_d(0.4, -0.5, -0.6), _d(0.3, -0.2, 0.9)], "ra": [_d(-0.3, -0.5, 0.7), _d(-0.2, -0.1, 0.95)]},
		{"t": 0.2, "spine": _d(0, 1, -0.55), "root": Vector3(0, -0.5, 0), "ll": tucked, "rl": lead, "la": ground_hand, "ra": balance},
		{"t": 0.66, "spine": _d(0.05, 1, -0.8), "root": Vector3(0, -0.6, 0), "ll": tucked, "rl": lead, "la": ground_hand,
			"ra": [_d(-0.7, 0.45, 0.4), _d(-0.4, 0.8, 0.4)]},
		{"t": 1.0, "spine": _d(0, 1, 0.15), "root": Vector3(0, -0.35, 0),
			"ll": [_d(0.15, -0.45, 0.88), _d(0.1, -0.9, -0.4), _d(0, -0.5, 0.86)],
			"rl": [_d(-0.1, -0.85, 0.5), _d(0, -1, -0.15), _d(0, -0.5, 0.86)],
			"la": [_d(0.6, -0.75, 0.2), _d(0.4, -0.8, 0.45)], "ra": [_d(-0.6, -0.65, 0.3), _d(-0.4, -0.7, 0.55)]},
	]

static func _tackled() -> Array:
	var knees := [_d(0.08, -0.95, 0.3), _d(0, -0.1, -1), _d(0, -0.3, -0.95)]
	return [
		{"t": 0.0, "spine": _d(0, 1, 0.1)},
		{"t": 0.18, "spine": _d(-0.15, 0.75, 0.65), "root": Vector3(0, -0.15, 0),
			"ll": [_d(0.1, -0.6, -0.8), _d(0, 0.3, -0.95), _d(0, -0.9, -0.3)],
			"rl": [_d(-0.05, -0.95, 0.3), _d(0, -1, 0), _d(0, -0.5, 0.86)],
			"la": [_d(0.6, -0.1, 0.8), _d(0.4, -0.5, 0.75)], "ra": [_d(-0.6, -0.1, 0.8), _d(-0.4, -0.5, 0.75)]},
		{"t": 0.42, "spine": _d(0, 0.3, 1), "root": Vector3(0, -0.55, 0),
			"ll": knees, "rl": [_d(-0.08, -0.95, 0.3), _d(0, -0.1, -1), _d(0, -0.3, -0.95)],
			"la": [_d(0.3, -0.8, 0.5), _d(0.1, -1, 0.1)], "ra": [_d(-0.3, -0.8, 0.5), _d(-0.1, -1, 0.1)]},
		{"t": 0.72, "spine": _d(0, 1, 0.45), "root": Vector3(0, -0.35, 0),
			"ll": knees, "rl": [_d(-0.08, -0.4, 0.92), _d(0, -1, -0.05), _d(0, -0.5, 0.86)],
			"la": [_d(0.4, -0.85, 0.35), _d(0.2, -0.9, 0.35)], "ra": [_d(-0.3, -0.9, 0.3), _d(-0.1, -0.95, 0.3)]},
		{"t": 1.0, "spine": _d(0, 1, 0.05)},
	]

## Keeper dive to the athlete's right (-X): push off the left foot, fly
## sideways with both hands to the ball, land on the side and gather.
static func _dive_right() -> Array:
	var reach := [_d(-1, 0.18, 0.2), _d(-1, 0.1, 0.25)]
	return [
		{"t": 0.0, "spine": _d(-0.38, 0.92, 0.19), "root": Vector3(0.08, -0.04, 0),
			"ll": [_d(0.3, -0.92, 0.25), _d(0.15, -0.95, -0.25), _d(0.1, -0.5, 0.86)],
			"rl": [_d(-0.3, -0.92, 0.25), _d(-0.15, -0.95, -0.25), _d(-0.1, -0.5, 0.86)],
			"la": [_d(0.35, -0.45, 0.8), _d(0.15, 0, 1)], "ra": [_d(-0.35, -0.45, 0.8), _d(-0.15, 0, 1)]},
		{"t": 0.16, "spine": _d(-0.55, 0.83, 0.1), "root": Vector3(-0.1, -0.1, 0), "air": 0.08,
			"ll": [_d(0.45, -0.9, 0.0), _d(0.4, -0.92, 0.0), _d(0.2, -0.9, 0.4)],
			"rl": [_d(-0.55, -0.6, 0.35), _d(-0.2, -0.95, -0.2), _d(-0.1, -0.5, 0.86)],
			"la": [_d(-0.3, 0.8, 0.5), _d(-0.6, 0.6, 0.5)], "ra": [_d(-0.85, 0.35, 0.4), _d(-0.9, 0.2, 0.4)]},
		{"t": 0.42, "spine": _d(-0.97, 0.2, 0.12), "root": Vector3(-0.2, 0, 0), "air": 0.5,
			"ll": [_d(0.95, -0.28, 0.05), _d(0.95, -0.3, -0.05), _d(0.6, -0.6, 0.5)],
			"rl": [_d(0.75, -0.55, 0.3), _d(0.7, -0.7, -0.1), _d(0.4, -0.6, 0.7)],
			"la": reach, "ra": [_d(-1, 0.05, 0.3), _d(-1, 0, 0.3)]},
		{"t": 0.62, "spine": _d(-0.98, 0.08, 0.2), "root": Vector3(-0.2, -0.3, 0), "air": 0.0,
			"ll": [_d(0.95, -0.25, 0.15), _d(0.85, -0.5, -0.1), _d(0.5, -0.6, 0.6)],
			"rl": [_d(0.8, -0.45, 0.4), _d(0.7, -0.7, -0.15), _d(0.4, -0.6, 0.7)],
			"la": reach, "ra": [_d(-1, 0.05, 0.3), _d(-1, 0, 0.3)]},
		{"t": 0.72, "spine": _d(-0.95, 0.15, 0.3), "root": Vector3(-0.2, -0.3, 0),
			"ll": [_d(0.8, -0.35, 0.5), _d(0.6, -0.7, -0.35), _d(0.4, -0.6, 0.7)],
			"rl": [_d(0.75, -0.4, 0.55), _d(0.6, -0.75, -0.3), _d(0.4, -0.6, 0.7)],
			"la": [_d(-0.6, -0.2, 0.75), _d(0.3, 0.1, 0.95)], "ra": [_d(-0.8, -0.3, 0.5), _d(0.1, -0.1, 1)]},
		{"t": 0.86, "spine": _d(-0.38, 0.88, 0.3), "root": Vector3(-0.08, -0.22, 0),
			"ll": [_d(0.4, -0.87, 0.28), _d(0.05, -0.86, -0.5), _d(0, -0.5, 0.86)],
			"rl": [_d(-0.25, -0.91, 0.33), _d(-0.1, -0.94, -0.34), _d(0, -0.5, 0.86)],
			"la": [_d(0.34, -0.65, 0.67), _d(0.12, 0.1, 0.99)],
			"ra": [_d(-0.38, -0.72, 0.58), _d(-0.12, 0.1, 0.99)]},
		{"t": 1.0},
	]

static func _catch(height := 0.0) -> Array:
	var bent := [_d(0.2, -0.9, 0.35), _d(0.1, -0.95, -0.3), _d(0.05, -0.5, 0.86)]
	var hug_l := [_d(0.35, -0.35, 0.87), _d(-0.55, 0.25, 0.8)]
	var reach_l := [_d(0.3, -0.1 + height * 0.65, 0.95), _d(0.1, 0.2 + height * 0.55, 1)]
	return [
		{"t": 0.0, "spine": _d(0, 1, 0.15 - height * 0.18), "root": Vector3(0, -0.1 + height * 0.07, 0), "ll": bent, "rl": _mirror({"ll": bent}).rl,
			"la": reach_l, "ra": _mirror({"la": reach_l}).ra},
		{"t": 0.3, "spine": _d(0, 1, 0.42 - height * 0.17), "root": Vector3(0, -0.2 + height * 0.11, 0), "ll": bent, "rl": _mirror({"ll": bent}).rl,
			"la": hug_l, "ra": _mirror({"la": hug_l}).ra},
		{"t": 1.0, "spine": _d(0, 1, 0.2), "root": Vector3(0, -0.06, 0),
			"la": [_d(0.4, -0.5, 0.75), _d(-0.6, 0.15, 0.75)], "ra": [_d(-0.4, -0.5, 0.75), _d(0.6, 0.15, 0.75)]},
	]

static func _throw() -> Array:
	var step := [_d(0.05, -0.88, 0.45), _d(0, -1, 0.05), _d(0, -0.5, 0.86)]
	return [
		{"t": 0.0, "spine": _d(0, 1, 0.1),
			"la": [_d(0.4, -0.5, 0.75), _d(-0.6, 0.15, 0.75)], "ra": [_d(-0.4, -0.5, 0.75), _d(0.6, 0.15, 0.75)]},
		{"t": 0.38, "spine": _d(0.12, 1, -0.22), "root": Vector3(0, -0.05, 0),
			"ll": [_d(0.05, -0.92, 0.35), _d(0, -1, 0), _d(0, -0.5, 0.86)],
			"rl": [_d(-0.08, -0.95, -0.3), _d(0, -0.85, -0.5), _d(0, -0.8, 0.5)],
			"la": [_d(0.35, 0.35, 0.87), _d(0.2, 0.3, 0.93)], "ra": [_d(-0.65, 0.45, -0.6), _d(-0.1, 1, -0.2)]},
		{"t": 0.55, "spine": _d(0, 1, 0.3), "ll": step,
			"rl": [_d(-0.05, -0.85, -0.5), _d(0, -0.6, -0.8), _d(0, -0.9, 0.3)],
			"la": [_d(0.55, -0.4, 0.75), _d(0.4, -0.7, 0.6)], "ra": [_d(-0.3, 0.65, 0.7), _d(-0.15, 0.3, 0.95)]},
		{"t": 0.78, "spine": _d(0, 1, 0.35), "ll": step,
			"la": [_d(0.5, -0.8, 0.3), _d(0.3, -0.9, 0.3)], "ra": [_d(0.05, -0.5, 0.86), _d(0.3, -0.6, 0.75)]},
		{"t": 1.0, "spine": _d(0, 1, 0.05)},
	]

## Arms out like wings, banking from one side to the other.
static func _airplane() -> Array:
	var tilt := func(side: float) -> Dictionary:
		return {"spine": _d(side * 0.22, 1, 0.12), "root": Vector3(0, -0.04, 0),
			"la": [_d(1, 0.08 + side * 0.35, 0.05), _d(1, 0.06 + side * 0.35, 0.1)],
			"ra": [_d(-1, 0.08 - side * 0.35, 0.05), _d(-1, 0.06 - side * 0.35, 0.1)],
			"ll": [_d(0.05, -1, 0.2 * side), _d(0, -1, -0.1), _d(0, -0.5, 0.86)],
			"rl": [_d(-0.05, -1, -0.2 * side), _d(0, -1, -0.1), _d(0, -0.5, 0.86)]}
	return [tilt.call(1.0).merged({"t": 0.0}), tilt.call(-1.0).merged({"t": 0.5}), tilt.call(1.0).merged({"t": 1.0})]

static func _fist_pump() -> Array:
	var crouch := {"spine": _d(0, 1, 0.25), "root": Vector3(0, -0.22, 0),
		"ll": [_d(0.12, -0.75, 0.65), _d(0.05, -0.95, -0.3), _d(0, -0.5, 0.86)],
		"rl": [_d(-0.12, -0.75, 0.65), _d(-0.05, -0.95, -0.3), _d(0, -0.5, 0.86)],
		"la": [_d(0.45, -0.7, 0.4), _d(0.1, 0.2, 1)], "ra": [_d(-0.4, -0.8, -0.3), _d(-0.2, -0.3, 0.9)]}
	var peak := {"spine": _d(0, 1, -0.08), "air": 0.42,
		"ll": [_d(0.05, -1, 0.2), _d(0, -0.85, -0.5), _d(0, -0.9, 0.4)],
		"rl": [_d(-0.05, -1, -0.05), _d(0, -1, -0.1), _d(0, -0.8, 0.6)],
		"la": [_d(0.65, -0.55, 0.3), _d(-0.1, 0.9, 0.3)], "ra": [_d(-0.2, 1, 0.1), _d(-0.08, 1, 0.05)]}
	return [crouch.merged({"t": 0.0}), peak.merged({"t": 0.45}), crouch.merged({"t": 1.0})]

static func _knee_slide() -> Array:
	var kneel_l := [_d(0.1, -1, 0.15), _d(0, -0.05, -1), _d(0, -0.25, -0.97)]
	var kneel_r := [_d(-0.1, -1, 0.15), _d(0, -0.05, -1), _d(0, -0.25, -0.97)]
	var shout := func(spread: float, back: float) -> Dictionary:
		return {"spine": _d(0, 1, -back), "root": Vector3(0, -0.5, 0), "ll": kneel_l, "rl": kneel_r,
			"la": [_d(spread, 0.8, -0.1), _d(spread * 0.8, 0.95, -0.05)],
			"ra": [_d(-spread, 0.8, -0.1), _d(-spread * 0.8, 0.95, -0.05)]}
	var stand := {"t": 0.0}
	return [stand, shout.call(0.7, 0.22).merged({"t": 0.22}),
		shout.call(0.4, 0.48).merged({"t": 0.48}),
		shout.call(0.72, 0.18).merged({"t": 0.65}), {"t": 1.0}]

# ---------------------------------------------------------------- builder ---
## Every football clip: {name: {length, frames, air}}, frames in the joint
## layout of [param rest] (movimentos_recanto.res "rest").
static func clips(rest: PackedVector3Array) -> Dictionary:
	if not _built.is_empty():
		return _built
	var dive := _dive_right()
	var authored := {
		"fut_chute": [0.62, _shot()],
		"fut_passe": [0.46, _pass()],
		"fut_carrinho": [0.72, _slide()],
		"fut_derrubado": [0.9, _tackled()],
		"fut_defesa_centro": [0.82, _catch()],
		"fut_defesa_r": [0.82, dive],
		"fut_defesa_l": [0.82, dive.map(func(key: Dictionary) -> Dictionary: return _mirror(key))],
		"fut_encaixe": [0.5, _catch()],
		"fut_encaixe_baixo": [0.5, _catch(-1.0)],
		"fut_encaixe_alto": [0.5, _catch(1.0)],
		"fut_lancamento": [0.7, _throw()],
		"fut_comemora_aviao": [1.6, _airplane()],
		"fut_comemora_soco": [0.8, _fist_pump()],
		"fut_comemora_joelho": [1.8, _knee_slide()],
	}
	for name in authored:
		var entry: Array = authored[name]
		var plant_until := 0.52 if name == "fut_chute" else (0.58 if name == "fut_passe" else 0.0)
		_built[name] = build(rest, float(entry[0]), entry[1], plant_until)
	return _built

## Frames of one clip from its key poses.
static func build(rest: PackedVector3Array, length: float, keys: Array, plant_until := 0.0) -> Dictionary:
	var stand := _stand()
	var full: Array[Dictionary] = []
	for key: Dictionary in keys:
		var pose := stand.duplicate()
		for field in key:
			pose[field] = key[field]
		full.append(pose)
	var count := maxi(2, ceili(length * FPS) + 1)
	var frames := PackedVector3Array()
	var air := PackedFloat32Array()
	const SUPPORT_ANKLE := 10
	var planted_at := Vector3.ZERO
	if plant_until > 0.0:
		planted_at = _joints(rest, _sample(full, 0.30))[SUPPORT_ANKLE]
	for frame in count:
		var t := float(frame) / float(count - 1)
		var pose := _sample(full, t)
		var joints := _joints(rest, pose)
		if plant_until > 0.0:
			# Transfer the body over the stationary support ankle, then
			# release it as the kicking leg follows through.
			var weight := smoothstep(0.0, 0.30, t) * (1.0 - smoothstep(plant_until, 0.70, t))
			var correction := (planted_at - joints[SUPPORT_ANKLE]) * weight
			for joint in joints.size():
				joints[joint] += correction
		frames.append_array(joints)
		air.append(float(pose.air))
	return {"length": length, "frames": frames, "air": air}

static func _sample(keys: Array[Dictionary], t: float) -> Dictionary:
	if t <= float(keys[0].t):
		return keys[0]
	for i in range(1, keys.size()):
		var a: Dictionary = keys[i - 1]
		var b: Dictionary = keys[i]
		if t <= float(b.t):
			var u := smoothstep(0.0, 1.0, (t - float(a.t)) / maxf(float(b.t) - float(a.t), 0.0001))
			var pose := {"root": (a.root as Vector3).lerp(b.root, u), "spine": _turn(a.spine, b.spine, u),
				"air": lerpf(float(a.air), float(b.air), u)}
			for limb in ["la", "ra", "ll", "rl"]:
				var from: Array = a[limb]
				var to: Array = b[limb]
				var mixed: Array = []
				for k in from.size():
					mixed.append(_turn(from[k], to[k], u))
				pose[limb] = mixed
			return pose
	return keys[keys.size() - 1]

static func _turn(a: Vector3, b: Vector3, u: float) -> Vector3:
	var from := a.normalized()
	var to := b.normalized()
	if from.dot(to) < -0.999:
		return from.lerp(to, u).normalized()
	return from.slerp(to, u).normalized()

static func _joints(rest: PackedVector3Array, pose: Dictionary) -> PackedVector3Array:
	var root: Vector3 = rest[0] + (pose.root as Vector3)
	var spine: Vector3 = pose.spine
	var trunk := Basis(Quaternion(Vector3.UP, spine))
	var pelvis := Basis(Quaternion(Vector3.UP, Vector3.UP.slerp(spine, 0.5).normalized()))
	var out := PackedVector3Array()
	out.resize(16)
	out[0] = root
	out[1] = root + spine * rest[0].distance_to(rest[1])
	for arm in [[2, "la"], [5, "ra"]]:
		var i: int = arm[0]
		var dirs: Array = pose[arm[1]]
		out[i] = root + trunk * (rest[i] - rest[0])
		out[i + 1] = out[i] + (dirs[0] as Vector3) * rest[i].distance_to(rest[i + 1])
		out[i + 2] = out[i + 1] + (dirs[1] as Vector3) * rest[i + 1].distance_to(rest[i + 2])
	for leg in [[8, "ll"], [12, "rl"]]:
		var i: int = leg[0]
		var dirs: Array = pose[leg[1]]
		out[i] = root + pelvis * (rest[i] - rest[0])
		for k in 3:
			out[i + k + 1] = out[i + k] + (dirs[k] as Vector3) * rest[i + k].distance_to(rest[i + k + 1])
	return out
