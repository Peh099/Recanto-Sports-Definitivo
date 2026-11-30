extends RefCounted
## Golf clips authored for Recanto Sports (not taken from any library): the
## address stance, the full swing, the putt and a celebration. Key poses as
## limb directions, built into frames by movimentos_futebol.gd's builder, so
## athlete_motion.gd plays them like any other clip.
##
## Axes: +Z is the athlete's front, +X their LEFT side. The athletes are
## right-handed: they stand with the LEFT side toward the target (+X), the
## ball in front of them; the club follows the hands (game/golf/golfe.gd).

const BUILDER := preload("res://game/avatar/movimentos_futebol.gd")

const RECOVERY_DELAY := 0.15
const RECOVERY_END := 0.6

## When the club meets the ball (fraction of the clip).
const CONTACT := {"golfe_swing": 0.55, "golfe_putt": 0.5}

static var _built := {}

static func _d(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z).normalized()

## Bent over the ball, arms hanging together in front, knees flexed.
static func _address() -> Dictionary:
	return {"spine": _d(0, 1, 0.42), "root": Vector3(0, -0.07, 0),
		"la": [_d(-0.28, -0.86, 0.42), _d(-0.12, -0.95, 0.28)],
		"ra": [_d(0.28, -0.86, 0.42), _d(0.12, -0.95, 0.28)],
		"ll": [_d(0.12, -1, 0.12), _d(0.02, -1, -0.12), _d(0, -0.5, 0.86)],
		"rl": [_d(-0.12, -1, 0.12), _d(-0.02, -1, -0.12), _d(0, -0.5, 0.86)]}

static func _stance() -> Array:
	return [_address().merged({"t": 0.0}), _address().merged({"t": 1.0})]

static func _swing() -> Array:
	var top := {"spine": _d(-0.1, 1, 0.34), "root": Vector3(0.02, -0.07, 0),
		"la": [_d(-0.9, 0.05, 0.42), _d(-0.55, 0.78, 0.2)],
		"ra": [_d(-0.55, 0.15, 0.05), _d(-0.25, 0.92, -0.2)],
		"ll": [_d(0.05, -1, 0.2), _d(-0.05, -1, -0.05), _d(0, -0.5, 0.86)],
		"rl": [_d(-0.12, -1, 0.08), _d(-0.02, -1, -0.12), _d(0, -0.5, 0.86)]}
	var impact := _address().merged({"spine": _d(0.05, 1, 0.38), "root": Vector3(0.02, -0.07, 0),
		"la": [_d(-0.2, -0.9, 0.38), _d(-0.05, -0.97, 0.22)],
		"ra": [_d(0.32, -0.84, 0.42), _d(0.16, -0.94, 0.3)]})
	var finish := {"spine": _d(0.12, 1, 0.08), "root": Vector3(-0.02, -0.02, 0),
		"la": [_d(0.62, 0.42, 0.3), _d(0.2, 0.95, -0.15)],
		"ra": [_d(0.85, 0.35, 0.38), _d(0.45, 0.85, 0.05)],
		"ll": [_d(0.08, -1, 0.02), _d(0, -1, -0.06), _d(0, -0.5, 0.86)],
		"rl": [_d(0.05, -1, -0.12), _d(0.1, -0.7, -0.7), _d(0.2, -0.95, -0.2)]}
	return [_address().merged({"t": 0.0}), top.merged({"t": 0.38}), impact.merged({"t": 0.55}),
		finish.merged({"t": 0.8}), finish.merged({"t": 1.0})]

static func _putt() -> Array:
	var back := _address().merged({"la": [_d(-0.42, -0.84, 0.36), _d(-0.25, -0.93, 0.26)],
		"ra": [_d(0.12, -0.9, 0.42), _d(-0.02, -0.96, 0.28)]}, true)
	var through := _address().merged({"la": [_d(-0.12, -0.88, 0.45), _d(0.02, -0.95, 0.3)],
		"ra": [_d(0.42, -0.82, 0.4), _d(0.26, -0.92, 0.28)]}, true)
	return [_address().merged({"t": 0.0}), back.merged({"t": 0.35}), _address().merged({"t": 0.5}),
		through.merged({"t": 0.7}), through.merged({"t": 1.0})]

static func _cheer() -> Array:
	var up := {"spine": _d(0, 1, -0.05), "air": 0.25,
		"la": [_d(0.3, 0.95, 0.1), _d(0.15, 1, 0.05)], "ra": [_d(-0.3, 0.95, 0.1), _d(-0.15, 1, 0.05)]}
	var down := {"spine": _d(0, 1, 0.1), "root": Vector3(0, -0.12, 0),
		"la": [_d(0.5, -0.4, 0.6), _d(0.1, 0.5, 0.85)], "ra": [_d(-0.5, -0.4, 0.6), _d(-0.1, 0.5, 0.85)]}
	return [down.merged({"t": 0.0}), up.merged({"t": 0.45}), down.merged({"t": 1.0})]

## Every golf clip: {name: {length, frames, air}}.
static func clips(rest: PackedVector3Array) -> Dictionary:
	if not _built.is_empty():
		return _built
	var swing := _swing()
	var putt := _putt()
	var authored := {
		"golfe_postura": [1.0, _stance()],
		"golfe_swing": [1.15, swing],
		"golfe_putt": [0.9, putt],
		"golfe_swing_recupera": [RECOVERY_END - RECOVERY_DELAY, [swing.back().merged({"t": 0.0}, true), _address().merged({"t": 1.0})]],
		"golfe_putt_recupera": [RECOVERY_END - RECOVERY_DELAY, [putt.back().merged({"t": 0.0}, true), _address().merged({"t": 1.0})]],
		"golfe_comemora": [0.9, _cheer()],
	}
	for name in authored:
		var entry: Array = authored[name]
		_built[name] = BUILDER.build(rest, float(entry[0]), entry[1])
	return _built
