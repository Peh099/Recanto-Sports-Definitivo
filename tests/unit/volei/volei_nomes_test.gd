extends GdUnitTestSuite

func test_six_clustered_names_remain_separate_on_small_and_large_screens() -> void:
	var view = load("res://game/volleyball/match_view.gd")
	for screen in [Vector2(1280, 720), Vector2(1920, 1080)]:
		for point in [Vector2(screen.x * 0.5, 145), Vector2(5, 400), screen - Vector2(5, 5)]:
			var occupied: Array[Rect2] = []
			var size := Vector2(112, 30)
			for player in 6:
				var at: Vector2 = view.card_position(point, size, occupied, screen)
				var rect := Rect2(at, size)
				assert_bool(Rect2(Vector2.ZERO, screen).encloses(rect)).is_true()
				assert_float(at.y).is_greater_equal(142)
				for other in occupied:
					assert_bool(rect.intersects(other)).is_false()
				occupied.append(rect)
