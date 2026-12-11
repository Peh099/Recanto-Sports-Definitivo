extends RefCounted
## Goal replays of the futebol: the last seconds of play are kept (bodies,
## bone poses, the ball) and, after a goal's celebration, played again
## slowed from another camera, with a REPLAY tag (pass or shoot skips).
## futebol.json replay. soccer.gd records (_replay_record) and plays
## (_replay_show); this file holds the recorder, the timing, the cameras and
## the overlay. tests/unit/futebol/futebol_replay_test.gd checks them.

const PLAYS := preload("res://game/soccer/jogadas_futebol.gd")
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")

static func section() -> Dictionary:
	return PLAYS.section("replay")

## Whether a goal gets a replay: replay.ativo, and in training when
## replay.treino is on; [param span] s must have been recorded.
static func wanted(training: bool, span: float) -> bool:
	var r := section()
	if not bool(r.get("ativo", true)) or (training and not bool(r.get("treino", true))):
		return false
	return span >= 0.5

## Record time (s on the recorder's clock) the replay starts at: from
## replay.antes_s before the scoring strike at [param mark] (or janela_s
## before the end when no strike is known, -INF), between minimo_s and
## maximo_s before [param last], never before [param first].
static func start_time(first: float, last: float, mark: float) -> float:
	var r := section()
	var from := last - float(r.get("janela_s", 4.0)) if not is_finite(mark) else mark - float(r.get("antes_s", 1.8))
	from = minf(from, last - float(r.get("minimo_s", 2.5)))
	from = maxf(from, last - float(r.get("maximo_s", 5.5)))
	return clampf(from, first, last)

## Real seconds a replay from [param from] to [param last] lasts (replay.ritmo).
static func duration(from: float, last: float) -> float:
	return maxf(0.0, last - from) / maxf(0.05, float(section().get("ritmo", 0.65)))

## Camera of the replay, style [param style] (0 behind the net, 1 low on the
## side), on [param ball] with the goal scored at x [param goal_x]:
## {from, at, fov}.
static func camera(style: int, ball: Vector3, goal_x: float) -> Dictionary:
	var side := signf(goal_x) if goal_x != 0.0 else 1.0
	var at := ball + Vector3.UP * 0.3
	if style % 2 == 0:
		# Behind the net, raised: the ball comes at the lens; zooms in far away.
		var from := Vector3(goal_x + side * 5.5, 3.4, clampf(ball.z * 0.35, -3.0, 3.0))
		var fov := clampf(remap(from.distance_to(ball), 6.0, 30.0, 50.0, 24.0), 24.0, 50.0)
		return {"from": from, "at": at, "fov": fov}
	# Low on the near touchline, a step behind the ball's run.
	var from_side := Vector3(ball.x - side * 3.5, 2.3, clampf(ball.z + 9.0, 4.0, 12.5))
	return {"from": from_side, "at": at, "fov": 40.0}


## The frames kept: {t (s on the recorder's clock), ball (Transform3D),
## bodies [Transform3D], bones [PackedFloat32Array: per bone qx qy qz qw
## px py pz]}, at most replay.guardar_s of them.
class Recorder extends RefCounted:
	var frames: Array = []
	var clock := 0.0
	## Clock time of the last strike at the goal (-INF: none).
	var mark := -INF

	func clear() -> void:
		frames.clear()
		mark = -INF

	## Adds [param frame] [param dt] real s after the last one.
	func add(dt: float, frame: Dictionary) -> void:
		clock += dt
		frame.t = clock
		frames.append(frame)
		var keep := float(PLAYS.section("replay").get("guardar_s", 7.0))
		while frames.size() > 2 and clock - float(frames[0].t) > keep:
			frames.pop_front()

	func first() -> float:
		return float(frames[0].t) if not frames.is_empty() else 0.0

	func last() -> float:
		return float(frames[-1].t) if not frames.is_empty() else 0.0

	func span() -> float:
		return last() - first()

	## [frame before, frame after, weight] around clock time [param t].
	func around(t: float) -> Array:
		if frames.is_empty():
			return []
		if t <= first():
			return [frames[0], frames[0], 0.0]
		if t >= last():
			return [frames[-1], frames[-1], 0.0]
		var lo := 0
		var hi := frames.size() - 1
		while hi - lo > 1:
			var mid := (lo + hi) / 2
			if float(frames[mid].t) <= t:
				lo = mid
			else:
				hi = mid
		var a: Dictionary = frames[lo]
		var b: Dictionary = frames[hi]
		var gap := float(b.t) - float(a.t)
		return [a, b, clampf((t - float(a.t)) / gap, 0.0, 1.0) if gap > 0.0 else 0.0]


## The REPLAY tag: thin bars, a blinking red dot, and how to skip.
class Overlay extends CanvasLayer:
	var _top: ColorRect
	var _bottom: ColorRect
	var _tag: Label
	var _dot: ColorRect
	var _hint: Label
	var _clock := 0.0
	var amount := 0.0

	func _init() -> void:
		layer = 6
		var root := Control.new()
		root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(root)
		_top = ColorRect.new()
		_top.color = Color(0, 0, 0, 0.85)
		_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		root.add_child(_top)
		_bottom = ColorRect.new()
		_bottom.color = Color(0, 0, 0, 0.85)
		_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		root.add_child(_bottom)
		_dot = ColorRect.new()
		_dot.color = Color("#ff3b3b")
		_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dot.position = Vector2(40, 74)
		_dot.size = Vector2(18, 18)
		root.add_child(_dot)
		_tag = VISUAL.label("REPLAY", 34, Color.WHITE, VISUAL.DISPLAY)
		_tag.position = Vector2(68, 62)
		_tag.add_theme_constant_override("outline_size", 10)
		_tag.add_theme_color_override("font_outline_color", Color.BLACK)
		root.add_child(_tag)
		_hint = VISUAL.label("", 20, VISUAL.CREAM)
		_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hint.offset_left = -500
		_hint.offset_right = 500
		_hint.offset_top = -48
		_hint.offset_bottom = -16
		root.add_child(_hint)
		visible = false

	## Starts the tag; [param title] next to REPLAY (the scorer), [param hint]
	## at the bottom (how to skip).
	func open(title: String, hint: String) -> void:
		_tag.text = "REPLAY" if title.is_empty() else "REPLAY · " + title
		_hint.text = hint
		_clock = 0.0
		visible = true

	## Moves the tag on by [param dt]; [param on] false fades it out.
	func step(dt: float, on: bool) -> void:
		amount = move_toward(amount, 1.0 if on else 0.0, dt * 4.0)
		visible = amount > 0.001
		_clock += dt
		var bar := 56.0 * amount
		_top.offset_bottom = bar
		_bottom.offset_top = -bar
		_tag.modulate.a = amount
		_hint.modulate.a = amount
		_dot.modulate.a = amount * (1.0 if fmod(_clock, 1.0) < 0.6 else 0.15)
