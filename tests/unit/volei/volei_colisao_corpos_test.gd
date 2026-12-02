extends GdUnitTestSuite
## Unit tests for the solid athletes of volleyball (sim/athlete_body.gd
## separate: nobody runs through a teammate or a rival) and the drawn body
## turning toward the run off the ball (volley_animation.gd hip_angle).

const BODY := preload("res://game/volleyball/sim/athlete_body.gd")
const ANIMATOR := preload("res://game/volleyball/volley_animation.gd")
const DT := 1.0 / 120.0
## Body radius used by these tests (game/data/volei.json atleta.corpo_raio).
const RADIUS := 0.3

func _body(id: int, at: Vector3, velocity := Vector3.ZERO) -> RefCounted:
	var body := BODY.new()
	body.id = id
	body.position = at
	body.velocity = velocity
	return body

func _flat_distance(a: RefCounted, b: RefCounted) -> float:
	return Vector2(a.position.x - b.position.x, a.position.z - b.position.z).length()

func test_overlapping_bodies_are_pushed_to_touching_half_each() -> void:
	# Arrange: centres 0.2 m apart, 0.4 m of overlap with radius 0.3.
	var a := _body(0, Vector3(0.0, 0.0, 4.0))
	var b := _body(1, Vector3(0.2, 0.0, 4.0))
	# Act
	BODY.separate([a, b], RADIUS)
	# Assert: exactly touching, each moved 0.2 m along x.
	assert_float(_flat_distance(a, b)).is_equal_approx(RADIUS * 2.0, 0.0001)
	assert_float(a.position.x).is_equal_approx(-0.2, 0.0001)
	assert_float(b.position.x).is_equal_approx(0.4, 0.0001)

func test_bodies_apart_are_left_alone() -> void:
	# Arrange
	var a := _body(0, Vector3(0.0, 0.0, 4.0), Vector3(1.0, 0.0, 0.0))
	var b := _body(1, Vector3(0.7, 0.0, 4.0))
	# Act
	BODY.separate([a, b], RADIUS)
	# Assert
	assert_vector(a.position).is_equal(Vector3(0.0, 0.0, 4.0))
	assert_vector(a.velocity).is_equal(Vector3(1.0, 0.0, 0.0))
	assert_vector(b.position).is_equal(Vector3(0.7, 0.0, 4.0))

func test_running_into_a_standing_body_never_passes_through_it() -> void:
	# Arrange: one athlete runs at 4.8 m/s straight at another standing still.
	var runner := _body(0, Vector3(-2.0, 0.0, 4.0))
	var still := _body(1, Vector3(0.0, 0.0, 4.0))
	var intent := BODY.Intent.new()
	intent.move = Vector2(1.0, 0.0)
	var idle := BODY.Intent.new()
	# Act: two seconds of steps, as match.gd moves the bodies.
	var closest := INF
	for i in 240:
		runner.step(DT, intent, 22.0)
		still.step(DT, idle, 22.0)
		BODY.separate([runner, still], RADIUS)
		closest = minf(closest, _flat_distance(runner, still))
	# Assert: never closer than touching, and the runner stays behind.
	assert_float(closest).is_greater_equal(RADIUS * 2.0 - 0.0001)
	assert_float(runner.position.x).is_less(still.position.x)

func test_closing_speed_is_removed_on_contact() -> void:
	# Arrange: touching, the first moving into the second at 3 m/s.
	var a := _body(0, Vector3(0.0, 0.0, 4.0), Vector3(3.0, 0.0, 0.0))
	var b := _body(1, Vector3(0.55, 0.0, 4.0))
	# Act
	BODY.separate([a, b], RADIUS)
	# Assert: they move on together, none closing on the other.
	assert_float(a.velocity.x - b.velocity.x).is_less_equal(0.0001)
	assert_float(a.velocity.x).is_equal_approx(1.5, 0.0001)

func test_a_body_caught_by_the_spikes_does_not_move() -> void:
	# Arrange
	var trapped := _body(0, Vector3(0.0, 0.0, 4.0))
	trapped.chaos_trapped = 1.0
	var other := _body(1, Vector3(0.2, 0.0, 4.0))
	# Act
	BODY.separate([trapped, other], RADIUS)
	# Assert: the other one takes the whole push.
	assert_vector(trapped.position).is_equal(Vector3(0.0, 0.0, 4.0))
	assert_float(other.position.x).is_equal_approx(RADIUS * 2.0, 0.0001)

func test_a_body_out_of_play_is_ignored() -> void:
	# Arrange
	var fallen := _body(0, Vector3(0.0, 0.0, 4.0))
	fallen.chaos_out = 1.0
	var other := _body(1, Vector3(0.1, 0.0, 4.0))
	# Act
	BODY.separate([fallen, other], RADIUS)
	# Assert
	assert_vector(other.position).is_equal(Vector3(0.1, 0.0, 4.0))

func test_bodies_on_the_same_spot_part_the_same_way_every_time() -> void:
	# Arrange
	var a := _body(0, Vector3(1.0, 0.0, 4.0))
	var b := _body(1, Vector3(1.0, 0.0, 4.0))
	# Act
	BODY.separate([a, b], RADIUS)
	# Assert: the lower id goes to −x.
	assert_float(a.position.x).is_equal_approx(1.0 - RADIUS, 0.0001)
	assert_float(b.position.x).is_equal_approx(1.0 + RADIUS, 0.0001)

func test_hips_turn_toward_a_run_across_the_net() -> void:
	# Arrange: facing the net (−z), running to −x.
	var facing := Vector3(0.0, 0.0, -1.0)
	var run := Vector3(-3.5, 0.0, 0.0)
	# Act
	var angle := ANIMATOR.hip_angle(facing, run, 0.0)
	# Assert: a quarter turn that brings the facing onto the run.
	assert_float(absf(angle)).is_equal_approx(PI * 0.5, 0.0001)
	assert_vector(facing.rotated(Vector3.UP, angle)).is_equal_approx(run.normalized(), Vector3.ONE * 0.0001)

func test_hips_keep_their_side_running_straight_back() -> void:
	# Arrange: already turned well to the left (+), the run swings just past
	# straight back to the right side.
	var facing := Vector3(0.0, 0.0, -1.0)
	var run := Vector3(0.1, 0.0, 1.0)
	# Act
	var angle := ANIMATOR.hip_angle(facing, run, 2.9)
	# Assert: it keeps turning the way it went (no flick through the front).
	assert_float(angle).is_greater(PI)

## Knockdown time these tests expect (game/data/volei.json atleta.derrubado).
const KNOCK_TIME := 1.2

## A diver of [param team] sliding at 8 m/s toward +x at [param at].
func _diver(id: int, team: int, at: Vector3) -> RefCounted:
	var body := _body(id, at, Vector3(8.0, 0.0, 0.0))
	body.team = team
	body.diving = 0.2
	return body

func test_every_knockdown_lasts_the_same_time() -> void:
	# Act
	var seconds := BODY.knock_time()
	# Assert
	assert_float(seconds).is_equal_approx(KNOCK_TIME, 0.0001)

func test_a_dive_into_a_teammate_hits_it() -> void:
	# Arrange
	var diver := _diver(0, 0, Vector3(0.0, 0.0, 4.0))
	var mate := _body(1, Vector3(0.5, 0.0, 4.0))
	# Act
	var hits := BODY.dive_hits([diver, mate], RADIUS)
	# Assert
	assert_int(hits.size()).is_equal(1)
	assert_object(hits[0][0]).is_same(diver)
	assert_object(hits[0][1]).is_same(mate)

func test_a_dive_does_not_hit_a_rival_far_teammate_or_one_already_down() -> void:
	# Arrange
	var diver := _diver(0, 0, Vector3(0.0, 0.0, 4.0))
	var rival := _body(1, Vector3(0.3, 0.0, 4.0))
	rival.team = 1
	var far := _body(2, Vector3(1.5, 0.0, 4.0))
	var down := _body(3, Vector3(-0.3, 0.0, 4.0))
	down.down = 0.5
	# Act
	var hits := BODY.dive_hits([diver, rival, far, down], RADIUS)
	# Assert
	assert_array(hits).is_empty()

func test_a_dive_that_stopped_sliding_hits_nobody() -> void:
	# Arrange: the diver lies on its spot at the end of the dive.
	var diver := _diver(0, 0, Vector3(0.0, 0.0, 4.0))
	diver.velocity = Vector3.ZERO
	var mate := _body(1, Vector3(0.4, 0.0, 4.0))
	# Act
	var hits := BODY.dive_hits([diver, mate], RADIUS)
	# Assert
	assert_array(hits).is_empty()

func test_hit_from_the_front_falls_on_its_back_for_the_knockdown_time() -> void:
	# Arrange: the teammate faces −x, the dive comes along +x into its chest.
	var mate := _body(1, Vector3(0.4, 0.0, 4.0))
	mate.facing = Vector3(-1.0, 0.0, 0.0)
	# Act
	mate.knock_by_dive(Vector3(8.0, 0.0, 0.0))
	# Assert: down, thrown the dive's way, on its back.
	assert_float(mate.down).is_equal_approx(KNOCK_TIME, 0.0001)
	assert_bool(mate.on_back).is_true()
	assert_float(mate.velocity.x).is_greater(0.0)

func test_hit_from_behind_falls_face_down() -> void:
	# Arrange: the teammate faces +x, the dive comes along +x into its back.
	var mate := _body(1, Vector3(0.4, 0.0, 4.0))
	mate.facing = Vector3(1.0, 0.0, 0.0)
	# Act
	mate.knock_by_dive(Vector3(8.0, 0.0, 0.0))
	# Assert
	assert_bool(mate.on_back).is_false()
	assert_float(mate.down).is_equal_approx(KNOCK_TIME, 0.0001)
