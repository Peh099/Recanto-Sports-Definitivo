extends GdUnitTestSuite
## Very hard spike vs a block (match.gd _block_contact, volei.json impacto):
## at impacto.muito_forte the block always breaks and the blocker goes down,
## even inside the perfect block window; a normal spike on the same block is
## stuffed and the blocker stays up. Both hold the match for a hit-stop.

const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
const TUNING := preload("res://game/volleyball/sim/tuning.gd")

var court: Node3D

func before_test() -> void:
	court = auto_free(load("res://game/volleyball/volleyball.tscn").instantiate())
	add_child(court)
	court.set_process(false)
	court.set_physics_process(false)

## A blocker of team [param team] in the air, block live inside the perfect
## window, and a spike of [param power] by the other team arriving at it.
func _arrange(power: float) -> Array:
	var blocker = null
	var attacker = null
	for s in court.seats:
		if blocker == null and s.team == 0:
			blocker = s
		elif attacker == null and s.team == 1:
			attacker = s
	blocker.body.airborne = true
	blocker.body.position = Vector3(0.0, 1.0, 0.6)
	blocker.body.down = 0.0
	blocker.body.blocking = true
	blocker.body.block_time = float(TUNING.get_section("bloqueio").ativa) + 0.05
	court.ball.launch(KIND.SPIKE, Vector3(0.0, 3.2, -1.0), Vector3(0.0, 0.0, 6.0), power)
	court.ball.position = Vector3(0.0, 2.9, 0.1)
	court.referee.last_kind = KIND.SPIKE
	court.referee.last_team = attacker.team
	court.referee.last_toucher = attacker.id
	court._hitstop = 0.0
	return [blocker, attacker]

func test_very_hard_spike_knocks_the_blocker_down_inside_the_perfect_window() -> void:
	# Arrange
	var seats := _arrange(float(TUNING.get_section("impacto").muito_forte) + 0.05)
	var blocker = seats[0]
	# Act
	court._block_contact(blocker, Vector3.ZERO)
	# Assert: down, ball still going to the blocker's side, hit-stop held.
	assert_float(blocker.body.down).is_greater(0.0)
	assert_float(court.ball.velocity.z).is_greater(0.0)
	assert_float(court._hitstop).is_greater(0.0)

func test_normal_spike_on_the_same_block_leaves_the_blocker_standing() -> void:
	# Arrange
	var seats := _arrange(0.7)
	var blocker = seats[0]
	# Act
	court._block_contact(blocker, Vector3.ZERO)
	# Assert: stuffed back, nobody down.
	assert_float(blocker.body.down).is_equal(0.0)
	assert_float(court.ball.velocity.z).is_less(0.0)
