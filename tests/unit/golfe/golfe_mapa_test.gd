extends GdUnitTestSuite
## The golf mini map (game/golf/mapa_golfe.gd): what crosses a hole (the
## avenue's cars on the city course) runs far past the map; its track and the
## aim line are cut at the panel's inner edge instead of spilling over the
## screen.

const MAP := preload("res://game/golf/mapa_golfe.gd")
const COURSE := preload("res://game/golf/campo_golfe.gd")
## The HUD's map box (golfe.gd) and the centre course (the third).
const BOX := Vector2(240, 420)
const CENTRO := 2

func after_test() -> void:
	COURSE.use(0)

func _inner() -> Rect2:
	return Rect2(Vector2.ONE * MAP.PADDING, BOX - Vector2.ONE * MAP.PADDING * 2.0)

func test_city_hole_mover_tracks_are_cut_inside_the_map() -> void:
	# Arrange: the first hole of the centre course, its avenue crossing it.
	COURSE.use(CENTRO)
	var h := COURSE.hole(0)
	var f := MAP.frame(h, BOX)
	var inner := _inner()
	var spilled := 0
	# Act / Assert
	for mover in h.get("movers", []):
		var a := MAP.to_map(f, Vector3(mover[0].x, 0, mover[0].y))
		var b := MAP.to_map(f, Vector3(mover[1].x, 0, mover[1].y))
		if not inner.has_point(a) or not inner.has_point(b):
			spilled += 1
		var cut := MAP.clip_segment(a, b, inner)
		for p in cut:
			assert_bool(inner.grow(0.01).has_point(p)).is_true()
	# The fixture really has a track that ran off the map (the bug).
	assert_int(spilled).is_greater(0)

func test_a_segment_through_the_box_is_cut_at_both_edges() -> void:
	# Arrange
	var rect := Rect2(0, 0, 100, 50)
	# Act
	var cut := MAP.clip_segment(Vector2(-50, 25), Vector2(150, 25), rect)
	# Assert
	assert_vector(cut[0]).is_equal_approx(Vector2(0, 25), Vector2.ONE * 0.001)
	assert_vector(cut[1]).is_equal_approx(Vector2(100, 25), Vector2.ONE * 0.001)

func test_a_segment_outside_the_box_draws_nothing() -> void:
	# Arrange
	var rect := Rect2(0, 0, 100, 50)
	# Act
	var cut := MAP.clip_segment(Vector2(-50, -10), Vector2(150, -10), rect)
	# Assert
	assert_array(cut).is_empty()
