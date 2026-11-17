extends GdUnitTestSuite
## Unit tests for game/basketball/ball_indicator.gd placement(): a marker
## over a ball in view, otherwise an arrow on a ring around the middle of
## the screen pointing the way to turn.

const INDICATOR := preload("res://game/basketball/ball_indicator.gd")
const SCREEN := Vector2(1280, 720)
const CENTER := Vector2(640, 360)

func test_ball_in_view_gets_a_marker_over_it() -> void:
	# Arrange: 6 m ahead, a little right, drawn at (800, 400).
	var spot := INDICATOR.placement(SCREEN, Vector3(1.0, -0.5, -6.0), Vector2(800, 400))
	# Assert
	assert_str(spot.mode).is_equal("marker")
	assert_vector(spot.at).is_equal(Vector2(800, 400))

func test_ball_off_to_the_left_points_left_near_the_middle() -> void:
	# Ahead but far to the left: projected off the screen.
	var spot := INDICATOR.placement(SCREEN, Vector3(-8.0, 0.0, -3.0), Vector2(-900, 360))
	assert_str(spot.mode).is_equal("arrow")
	assert_float(spot.direction.x).is_less(-0.9)
	# On the ring around the middle, not at the screen edge.
	var reach: float = (spot.at as Vector2).distance_to(CENTER)
	assert_float(reach).is_greater(SCREEN.y * 0.15)
	assert_float(reach).is_less(SCREEN.y * 0.35)

func test_ball_behind_points_down_to_its_side() -> void:
	# Behind and to the right of the camera.
	var spot := INDICATOR.placement(SCREEN, Vector3(2.0, 0.0, 5.0), Vector2(-1, -1))
	assert_str(spot.mode).is_equal("arrow")
	assert_float(spot.direction.y).is_greater(0.5)
	assert_float(spot.direction.x).is_greater(0.0)

func test_ball_straight_behind_points_down() -> void:
	var spot := INDICATOR.placement(SCREEN, Vector3(0.0, 0.0, 5.0), Vector2(-1, -1))
	assert_vector(spot.direction).is_equal_approx(Vector2.DOWN, Vector2(0.01, 0.01))

func test_ball_high_above_points_up() -> void:
	# Stuck on the basket above the view: ahead, projected over the top edge.
	var spot := INDICATOR.placement(SCREEN, Vector3(0.0, 6.0, -2.0), Vector2(640, -300))
	assert_str(spot.mode).is_equal("arrow")
	assert_float(spot.direction.y).is_less(-0.9)
