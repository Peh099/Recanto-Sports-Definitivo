extends SceneTree
## Unit tests for game/basketball/vine_rope.gd (the bending jungle vine).
## Runs on its own (gdUnit4 is not installed):
##   godot --headless --path . -s res://tests/unit/cipo/cipo_corda_test.gd
## Every method named test_* is run; the exit code is the number of failures.

const ROPE := preload("res://game/basketball/vine_rope.gd")
const ANCHOR := Vector3(0, 6.3, 0)
const LENGTH := 4.15
const FRAME := 1.0 / 60.0

var _failures := 0
var _ran := 0
var _current := ""

func _initialize() -> void:
	for method in get_method_list():
		var name: String = method.name
		if name.begins_with("test_"):
			_current = name
			_ran += 1
			if call(name) != true:
				_failures += 1
				printerr("FALHOU %s — o teste parou com erro de script" % name)
	print("%s: %d teste(s), %d falha(s)" % [get_script().resource_path.get_file(), _ran, _failures])
	quit(_failures)

func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FALHOU %s — %s" % [_current, what])

func _rope() -> Node:
	var rope := ROPE.new()
	rope.setup(ANCHOR, LENGTH)
	return rope

## Pendulum tip for a swing angle (radians) in the x/y plane.
func _tip(angle: float) -> Vector3:
	return ANCHOR + Vector3(sin(angle), -cos(angle), 0) * LENGTH

func _worst_stretch(rope: Node) -> float:
	var points: PackedVector3Array = rope.points
	var rest: float = rope.get("_rest")
	var worst := 0.0
	for i in points.size() - 1:
		worst = maxf(worst, absf(points[i].distance_to(points[i + 1]) - rest) / rest)
	return worst

func test_setup_hangs_straight_with_grip_near_pendulum_tip() -> bool:
	var rope := _rope()
	_expect(rope.points[0] == ANCHOR, "ponta de cima fora da amarração")
	var drop: float = ANCHOR.y - rope.grip().y
	_expect(absf(drop - LENGTH * 1.025) < 0.25, "pegada a %.2f m da amarração" % drop)
	rope.free()
	return true

func test_held_grip_follows_the_hand_exactly() -> bool:
	var rope := _rope()
	for frame in 90:
		rope.step(FRAME, _tip(0.45 * sin(frame * FRAME * 2.2)), true)
	var tip := _tip(0.45 * sin(89 * FRAME * 2.2))
	_expect(rope.grip().distance_to(tip) < 0.001, "pegada a %.3f m da mão" % rope.grip().distance_to(tip))
	rope.free()
	return true

func test_rope_keeps_its_length_while_swinging() -> bool:
	var rope := _rope()
	for frame in 240:
		rope.step(FRAME, _tip(0.5 * sin(frame * FRAME * 2.6)), true)
	var stretch := _worst_stretch(rope)
	_expect(stretch < 0.03, "segmento esticado %.1f%%" % (stretch * 100.0))
	rope.free()
	return true

func test_fast_swing_bends_the_vine() -> bool:
	# Arrange: hanging still, then the hand sweeps to one side quickly.
	var rope := _rope()
	var bend := 0.0
	for frame in 30:
		var tip := _tip(lerpf(0.0, 0.5, frame / 29.0))
		rope.step(FRAME, tip, true)
		# Distance of the middle of the vine from the straight anchor→hand line.
		var middle: Vector3 = rope.points[rope.grip_index / 2]
		var line := (tip - ANCHOR).normalized()
		var offset := (middle - ANCHOR) - line * (middle - ANCHOR).dot(line)
		bend = maxf(bend, offset.length())
	_expect(bend > 0.08, "curvatura de só %.3f m" % bend)
	rope.free()
	return true

func test_released_vine_settles_back_under_the_pendulum() -> bool:
	var rope := _rope()
	for frame in 60:
		rope.step(FRAME, _tip(0.5), true)
	for frame in 480:
		rope.step(FRAME, _tip(0.0), false)
	var gap: float = rope.grip().distance_to(_tip(0.0))
	_expect(gap < 0.3, "pegada parou a %.2f m do pêndulo" % gap)
	var points: PackedVector3Array = rope.points
	_expect(points[points.size() - 1].y < rope.grip().y, "a ponta solta não ficou pendurada abaixo da pegada")
	rope.free()
	return true

func test_long_swinging_stays_finite() -> bool:
	var rope := _rope()
	for frame in 1800:
		var held := (frame / 200) % 2 == 0
		rope.step(FRAME, _tip(0.52 * sin(frame * FRAME * 3.1)), held)
	var finite := true
	for p in rope.points:
		finite = finite and is_finite(p.x) and is_finite(p.y) and is_finite(p.z)
	_expect(finite, "corda com valores inválidos")
	_expect(_worst_stretch(rope) < 0.05, "corda esticou depois de 30 s")
	rope.free()
	return true
