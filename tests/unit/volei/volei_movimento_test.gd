extends GdUnitTestSuite
const BODY = preload("res://game/volleyball/sim/athlete_body.gd")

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