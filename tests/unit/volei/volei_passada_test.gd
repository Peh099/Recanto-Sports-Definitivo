extends GdUnitTestSuite
## Unit tests for the volleyball court stride (volley_animation.gd
## court_stride): its steps must fit the athlete's leg, or the feet land out
## in front of the hips and the athlete runs seated.

const ANIMATOR := preload("res://game/volleyball/volley_animation.gd")
const GAIT := preload("res://game/basketball/gait.gd")
## Longest step (m) and stance travel (m) the leg can take: hip joint 0.46 m
## off the floor, leg 0.44 m, a planted foot reaches ~0.25 m each way.
const MAX_STEP := 0.6
const MAX_STANCE_TRAVEL := 0.5
## Running speeds of the volleyball athletes (m/s): jog, base run
## (atleta.velocidade 4.8), sprint (× disparada 1.25).
const SPEEDS := [1.5, 3.0, 4.8, 6.0]

func test_every_step_fits_the_leg() -> void:
	# Arrange
	var tuning: Dictionary = ANIMATOR.new().court_stride()
	for speed in SPEEDS:
		# Act
		var step: float = speed / GAIT.cadence(tuning, speed)
		# Assert
		assert_float(step).override_failure_message("step %.2f m at %.1f m/s" % [step, speed]).is_less_equal(MAX_STEP)

func test_planted_foot_travel_fits_the_leg() -> void:
	# Arrange
	var tuning: Dictionary = ANIMATOR.new().court_stride()
	for speed in SPEEDS:
		# Act
		var travel: float = speed * GAIT.curve(tuning.passada_contato, speed)
		# Assert
		assert_float(travel).override_failure_message("stance travel %.2f m at %.1f m/s" % [travel, speed]).is_less_equal(MAX_STANCE_TRAVEL)
