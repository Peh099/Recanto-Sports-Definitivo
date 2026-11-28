extends RefCounted
## Instant replay of a spike point (design/gdd/volei-mecanicas.md §9): keeps
## the last seconds of the rally (ball and every athlete's pose) and plays a
## window of them back in slow motion. Pure data: the view draws the frames.

## Recorded frames, oldest first: {t, ball: Vector3, seats: Array of
## {pos: Vector3, facing: Vector3, clip: String, phase: float, grounded: bool,
## arms: per side {side, wrist, elbow, fingers, palm} (world, as posed),
## tilt: Vector2 (avatar pitch, roll), offset: drawn body − body (lunge)}}.
var frames: Array = []
## Seconds of history kept.
var keep := 5.0
var playing := false
var network_frame: Dictionary = {}
var network_progress := 0.0
## Where the attack was struck (the replay camera circles it).
var focus := Vector3.ZERO
var _clip: Array = []
var _time := 0.0
var _speed := 0.45
var _index := 0

## Adds one frame at rally clock [param t]; drops frames older than keep.
func record(t: float, ball: Vector3, seats: Array, extra := {}) -> void:
	frames.append({"t": t, "ball": ball, "seats": seats, "extra": extra})
	var drop := 0
	while drop < frames.size() - 1 and t - float(frames[drop].t) > keep:
		drop += 1
	if drop > 0:
		frames = frames.slice(drop)

func clear() -> void:
	frames.clear()
	playing = false

## Starts playing the frames between [param from_t] and [param to_t] at
## [param speed] × real time. False (and nothing plays) when fewer than two
## frames fall in the window.
func start(from_t: float, to_t: float, rate: float) -> bool:
	_clip = frames.filter(func(f): return float(f.t) >= from_t and float(f.t) <= to_t)
	if _clip.size() < 2:
		_clip = []
		return false
	_time = float(_clip[0].t)
	_speed = rate
	_index = 0
	playing = true
	return true

## Advances playback by [param dt] real seconds; stops at the last frame.
func advance(dt: float) -> void:
	if not playing:
		return
	_time += dt * _speed
	if _time >= float(_clip.back().t):
		_time = float(_clip.back().t)
		playing = false

func stop() -> void:
	playing = false

## Rally clock of the moment being played.
func time() -> float:
	return _time

## Playback speed (fraction of real time).
func speed() -> float:
	return _speed

## 0..1 through the clip being played.
func progress() -> float:
	if not network_frame.is_empty():
		return network_progress
	if _clip.size() < 2:
		return 1.0
	var a := float(_clip[0].t)
	var b := float(_clip.back().t)
	return clampf((_time - a) / maxf(b - a, 0.001), 0.0, 1.0)

## The frame at the playback time, positions interpolated between the two
## recorded frames around it. Clip changes stay at the recorded boundary.
func current() -> Dictionary:
	if not network_frame.is_empty():
		return network_frame
	if _clip.is_empty():
		return {}
	while _index < _clip.size() - 2 and float(_clip[_index + 1].t) <= _time:
		_index += 1
	var a: Dictionary = _clip[_index]
	var b: Dictionary = _clip[mini(_index + 1, _clip.size() - 1)]
	var span := float(b.t) - float(a.t)
	var w := clampf((_time - float(a.t)) / span, 0.0, 1.0) if span > 0.0 else 0.0
	if w >= 1.0:
		return b
	var seats: Array = []
	for i in a.seats.size():
		var sa: Dictionary = a.seats[i]
		var sb: Dictionary = b.seats[i] if i < b.seats.size() else sa
		var facing: Vector3 = sa.facing.lerp(sb.facing, w)
		var phase: float = sa.phase
		var support := float(sa.get("landing_support", 0.0))
		if sa.clip == sb.clip and sa.grounded == sb.grounded and phase >= 0.0 and float(sb.phase) >= phase:
			phase = lerpf(phase, float(sb.phase), w)
			support = lerpf(support, float(sb.get("landing_support", 0.0)), w)
		seats.append({"pos": sa.pos.lerp(sb.pos, w),
			"facing": facing.normalized() if facing.length() > 0.01 else sa.facing,
			"clip": sa.clip, "phase": phase, "grounded": sa.grounded,
			"landing_support": support,
			"arms": _interpolate_arms(sa.get("arms", []), sb.get("arms", []), w),
			"tilt": (sa.get("tilt", Vector2.ZERO) as Vector2).lerp(sb.get("tilt", Vector2.ZERO), w),
			"offset": (sa.get("offset", Vector3.ZERO) as Vector3).lerp(sb.get("offset", Vector3.ZERO), w)})
	return {"t": _time, "ball": (a.ball as Vector3).lerp(b.ball, w), "seats": seats, "extra": a.get("extra", {})}

func _interpolate_arms(a: Array, b: Array, weight: float) -> Array:
	if a.size() != b.size():
		return a
	var arms: Array = []
	for index in a.size():
		var first: Dictionary = a[index]
		var next: Dictionary = b[index]
		if first.side != next.side:
			return a
		arms.append({"side": first.side,
			"wrist": (first.wrist as Vector3).lerp(next.wrist, weight),
			"elbow": (first.elbow as Vector3).lerp(next.elbow, weight),
			"fingers": (first.fingers as Vector3).slerp(next.fingers, weight).normalized(),
			"palm": (first.palm as Vector3).slerp(next.palm, weight).normalized()})
	return arms
