extends GdUnitTestSuite
const BODY = preload("res://game/volleyball/sim/athlete_body.gd")
const ANIMATION = preload("res://game/volleyball/volley_animation.gd")

func test_short_defensive_steps_keep_facing_the_net() -> void:
	var body = BODY.new()
	body.facing = Vector3.FORWARD
	var intent = BODY.Intent.new()
	intent.move = Vector2.RIGHT * 0.4
	for frame in 120:
		body.step(1.0 / 120.0, intent, 22.0)
	assert_float(body.facing.dot(Vector3.FORWARD)).is_greater(0.99)
	assert_float(body.position.x).is_greater(1.0)

func test_volleyball_stride_does_not_modify_other_sports() -> void:
	var animator = ANIMATION.new()
	var base = load("res://game/basketball/dribble_path.gd").tuning()
	var width: float = base.passada_meia_largura
	var stride: Dictionary = animator.court_stride()
	assert_float(float(stride.passada_meia_largura)).is_greater(width)
	stride.passada_meia_largura = 0.5
	assert_float(float(base.passada_meia_largura)).is_equal(width)

func test_run_and_brake_remain_controlled_at_different_tick_rates() -> void:
	for hz in [30, 60, 120]:
		var body = BODY.new()
		var intent = BODY.Intent.new()
		intent.move = Vector2.RIGHT
		for i in hz:
			body.step(1.0 / hz, intent, 22.0)
		assert_float(body.velocity.x).is_equal_approx(4.8, 0.01)
		var start: float = body.position.x
		intent.move = Vector2.ZERO
		for i in hz:
			body.step(1.0 / hz, intent, 22.0)
		assert_float(body.velocity.length()).is_less(0.01)
		assert_float(body.position.x - start).is_less(0.4)

func test_arrival_settles_on_target_including_ice() -> void:
	for hz in [30, 60, 120]:
		for ice in [false, true]:
			var body = BODY.new()
			body.on_ice = ice
			var intent = BODY.Intent.new()
			var target := Vector3(3, 0, 2)
			for i in hz * 5:
				intent.move = body.arrival_move(target)
				body.step(1.0 / hz, intent, 22.0)
			assert_float(body.position.distance_to(target)).is_less(0.12)
			assert_float(body.velocity.length()).is_less(0.01)
