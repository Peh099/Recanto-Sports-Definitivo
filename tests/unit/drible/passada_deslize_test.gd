extends GdUnitTestSuite
## Unit tests for the defensive slide of game/basketball/gait.gd: moving
## sideways slowly, the feet never cross nor meet, a planted foot stays put,
## the feet stay low and the stance never splits; faster than a slide, the
## stride takes over (the court turns the hips then).

const GAIT := preload("res://game/basketball/gait.gd")

## Fixed tuning, so the tests do not depend on movimento_basquete.json.
const TUNING := {
	"passada_cadencia": [[0.0, 2.2], [3.8, 3.6]],
	"passada_contato": [[0.0, 0.4], [3.8, 0.118]],
	"deslize_ate": 2.75,
	"deslize_cadencia": [[0.0, 2.8], [1.0, 3.8], [2.0, 5.4], [2.75, 6.4]],
	"deslize_contato": [[0.0, 0.55], [1.0, 0.45], [2.0, 0.36], [2.75, 0.3]],
	"deslize_meia_base_min": 0.09,
	"deslize_altura_pe": [[0.0, 0.02], [2.75, 0.035]],
	"deslize_quique": [[0.0, 0.004], [2.75, 0.008]],
	"recuo_cadencia": [[0.0, 2.6], [1.0, 3.6], [2.0, 5.2], [2.75, 6.4]],
	"recuo_contato": 0.45,
	"recuo_meia_largura": 0.11,
	"recuo_altura_pe": 0.035,
}
const ANKLE := 0.116
const RIGHT := Vector3(1, 0, 0)
const DT := 1.0 / 120.0
## Slide speeds checked (m/s): slow shuffle up to the guard's 2.65.
const SPEEDS := [1.0, 2.0, 2.65]

## Runs [param seconds] of a slide at [param velocity] and calls [param check]
## with (gait, body, feet) every step after the first cycle.
func _slide(velocity: Vector3, seconds: float, check: Callable) -> void:
	var gait := GAIT.new()
	var body := Vector3.ZERO
	var t := 0.0
	while t < seconds:
		gait.advance(TUNING, DT, velocity.length())
		body += velocity * DT
		var feet := gait.feet(TUNING, body, RIGHT, velocity, ANKLE)
		if t > 0.5:
			check.call(gait, body, feet)
		t += DT

func test_feet_never_cross_sliding_either_way() -> void:
	for speed in SPEEDS:
		for way in [1.0, -1.0]:
			var least := [INF]
			_slide(RIGHT * way * speed, 3.0, func(_g, body: Vector3, feet: Dictionary) -> void:
				for side in [1.0, -1.0]:
					# ".R" (side > 0) is on the -right side of the body.
					var out: float = ((feet[side].ankle as Vector3) - body).dot(RIGHT * -side)
					least[0] = minf(least[0], out))
			# Each foot stays out on its own side: never under the body nor past it.
			assert_float(least[0]).is_greater(0.07)

func test_stance_never_splits() -> void:
	for speed in SPEEDS:
		var widest := [0.0]
		_slide(RIGHT * speed, 3.0, func(_g, _body: Vector3, feet: Dictionary) -> void:
			widest[0] = maxf(widest[0], absf(((feet[1.0].ankle as Vector3) - (feet[-1.0].ankle as Vector3)).dot(RIGHT))))
		# A wide base, not a split: at most about the legs' length (0.47 m)
		# apart, each leg out about 20 degrees at the widest moment.
		assert_float(widest[0]).is_less(0.46)

func test_planted_feet_stay_put_and_low() -> void:
	for speed in SPEEDS:
		var slip := [0.0]
		var highest := [0.0]
		var last := {}
		_slide(RIGHT * speed, 3.0, func(_g, body: Vector3, feet: Dictionary) -> void:
			for side in [1.0, -1.0]:
				var ankle: Vector3 = feet[side].ankle
				highest[0] = maxf(highest[0], ankle.y - body.y - ANKLE)
				if last.has(side) and absf(ankle.y - body.y - ANKLE) < 0.0001 and absf((last[side] as Vector3).y - body.y - ANKLE) < 0.0001:
					slip[0] = maxf(slip[0], Vector2(ankle.x - last[side].x, ankle.z - last[side].z).length())
				last[side] = ankle)
		# A foot on the floor does not skate; feet skim the floor (a few cm).
		assert_float(slip[0]).is_less(0.03)
		assert_float(highest[0]).is_less(0.04)

func test_slide_only_when_sideways_and_slow() -> void:
	assert_float(GAIT.slide_share(TUNING, 2.65, 1.0)).is_greater(0.9)
	# Faster than a slide: the hips turn and the athlete runs.
	assert_float(GAIT.slide_share(TUNING, 3.8, 1.0)).is_equal(0.0)
	# Forward or backward: an ordinary stride.
	assert_float(GAIT.slide_share(TUNING, 2.0, 0.1)).is_equal(0.0)

func test_backpedal_takes_short_steps_on_the_balls_of_the_feet() -> void:
	# Arrange: straight back (the body faces -z, so back is +z) at the guard's speed.
	var velocity := Vector3(0, 0, 2.65)
	var flat_heel := [INF]
	# Act
	_slide(velocity, 3.0, func(gait, body: Vector3, feet: Dictionary) -> void:
		assert_float(gait.backpedal_weight).is_greater(0.9)
		for side in [1.0, -1.0]:
			var ankle: Vector3 = feet[side].ankle
			if ankle.y - body.y - ANKLE < 0.03:
				flat_heel[0] = minf(flat_heel[0], float(feet[side].pitch)))
	# Assert: no heel strike (toes stay down on the floor) and quick feet.
	assert_float(flat_heel[0]).is_greater(0.05)
	assert_float(GAIT.stride_cadence(TUNING, 2.65, 1.0)).is_greater(6.0)

func test_backpedal_only_when_slow() -> void:
	assert_float(GAIT.backpedal_share(TUNING, 2.65, 1.0)).is_greater(0.9)
	# Faster than a backpedal: the hips turn and the athlete runs back.
	assert_float(GAIT.backpedal_share(TUNING, 3.8, 1.0)).is_equal(0.0)
	assert_float(GAIT.backpedal_share(TUNING, 2.0, 0.2)).is_equal(0.0)
