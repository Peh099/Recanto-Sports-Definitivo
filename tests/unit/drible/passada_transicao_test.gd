extends GdUnitTestSuite
## Unit tests for the stride's transitions in game/basketball/gait.gd:
## starting from standing, braking to a stop and cutting.

const GAIT := preload("res://game/basketball/gait.gd")

## Fixed tuning, so the tests do not depend on movimento_basquete.json.
const TUNING := {
	"passada_cadencia": [[0.0, 2.2], [3.8, 3.6]],
	"passada_contato": [[0.0, 0.4], [3.8, 0.118]],
	"passada_meia_largura": 0.085,
	"frenagem_passo": 0.16,
	"frenagem_afundar": 0.035,
	"corte_abertura": 0.12,
}
const ANKLE := 0.116
const RIGHT := Vector3(1, 0, 0)
const DT := 1.0 / 120.0

func test_defensive_slide_releases_the_idle_gait_after_fading() -> void:
	var gait := GAIT.new()
	var body := Vector3.ZERO
	for velocity in [Vector3.FORWARD * 3.0, Vector3.RIGHT * 2.0, Vector3.FORWARD * 3.0]:
		gait.defensive = velocity.x > 0.0
		for frame in 60:
			gait.advance(TUNING, DT, velocity.length())
			body += velocity * DT
			gait.feet(TUNING, body, RIGHT, velocity, ANKLE)
		assert_float(gait.slide_weight).is_equal(1.0 if gait.defensive else 0.0)

func test_released_foot_starts_its_swing_from_under_the_hip() -> void:
	# Arrange: the feet plant while running at one end, then the athlete
	# stands (feet released) and later starts again 6 m away mid-swing.
	var gait := GAIT.new()
	var run := Vector3(0, 0, -3.8)
	var body := Vector3.ZERO
	for i in 120:
		gait.advance(TUNING, DT, run.length())
		body += run * DT
		gait.feet(TUNING, body, RIGHT, run, ANKLE)
	gait.release()
	body = Vector3(0, 0, -12.0)
	# Act: the ".R" foot just past its stance (in the swing).
	gait.phase = 0.6
	var feet := gait.feet(TUNING, body, RIGHT, Vector3(0, 0, -0.5), ANKLE)
	# Assert: it swings from under the athlete, not from where it last stood.
	var ankle: Vector3 = feet[1.0].ankle
	assert_float(Vector2(ankle.x - body.x, ankle.z - body.z).length()).is_less(0.4)

func test_braking_plants_the_next_foot_ahead() -> void:
	# Arrange: a hard stop going -z (forward).
	var gait := GAIT.new()
	gait.brake = 1.0
	gait.brake_dir = Vector3(0, 0, -1)
	var body := Vector3.ZERO
	var ahead := [0.0]
	# Act: the stop's steps, the body still.
	for i in 90:
		gait.advance(TUNING, DT, 3.8)
		var feet := gait.feet(TUNING, body, RIGHT, Vector3.ZERO, ANKLE)
		for side in [1.0, -1.0]:
			var ankle: Vector3 = feet[side].ankle
			if absf(ankle.y - ANKLE) < 0.03:
				ahead[0] = maxf(ahead[0], -(ankle.z - body.z))
	# Assert: a foot lands well ahead of the hips to hold the body back, and
	# the hips sink to absorb it.
	assert_float(ahead[0]).is_greater(0.1)
	assert_float(float(gait.feet(TUNING, body, RIGHT, Vector3.ZERO, ANKLE).bounce)).is_less(-0.02)

func test_cut_plants_the_outside_foot_wide() -> void:
	# Arrange: running forward (-z), cutting left: the outside foot is the
	# right one (".L", side -1, on the +right side).
	var plain := GAIT.new()
	var cutting := GAIT.new()
	cutting.cut = 1.0
	var run := Vector3(0, 0, -3.8)
	var widest := {"plain": 0.0, "cut": 0.0}
	# Act
	for i in 120:
		for pair in [[plain, "plain"], [cutting, "cut"]]:
			var gait: GAIT = pair[0]
			gait.advance(TUNING, DT, run.length())
			var feet := gait.feet(TUNING, run * i * DT, RIGHT, run, ANKLE)
			var out: float = ((feet[-1.0].ankle as Vector3) - run * i * DT).dot(RIGHT)
			widest[pair[1]] = maxf(widest[pair[1]], out)
	# Assert: the outside foot goes clearly wider than in a straight run.
	assert_float(widest.cut - widest.plain).is_greater(0.08)
