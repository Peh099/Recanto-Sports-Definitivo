extends GdUnitTestSuite
## Unit tests for game/basketball/bot_roles.gd: who takes a role (with a
## margin for whoever has it), how low a loose ball is met, and how bots
## judge and miss their shots.

const ROLES := preload("res://game/basketball/bot_roles.gd")

## Fixed values, so the tests do not depend on bots_basquete.json.
const VALUES := {
	"pegar_altura_min": 0.35,
	"pegar_altura_max": 0.88,
	"erro_base": 0.22,
	"erro_por_metro": 0.02,
	"erro_por_velocidade": 0.05,
	"erro_pressao": 0.15,
	"erro_pressao_ate": 1.5,
	"erro_max": 0.9,
	"arremesso_perto": 1.0,
	"arremesso_longe": 7.5,
	"arremesso_livre_de": 0.6,
	"arremesso_livre_ate": 1.8,
	"arremesso_peso_distancia": 0.6,
	"arremesso_linha_contestada": 0.5,
	"arremesso_contestado_perda": 0.1,
	"arremesso_exigencia": 0.55,
	"arremesso_exigencia_fim": 0.22,
	"arremesso_relogio_folga": 15.0,
	"arremesso_relogio_fim": 3.0,
}
const KEEP := 0.9
## Rim radius less the ball's (m): a miss closer than this still drops.
const RIM_ROOM := 0.2

func test_role_stays_with_holder_when_another_is_barely_closer() -> void:
	# Arrange: bots 2 and 3 about as far from the ball; 2 is going for it.
	var gaps := {2: 1.30, 3: 1.10}
	# Act / Assert: 3 being 0.2 m closer does not take the ball from 2 (the
	# flicking of two bots swapping who goes for the ball each frame).
	assert_int(ROLES.pick(gaps, 2, KEEP)).is_equal(2)

func test_role_changes_when_another_is_clearly_closer() -> void:
	var gaps := {2: 3.0, 3: 1.0}
	assert_int(ROLES.pick(gaps, 2, KEEP)).is_equal(3)

func test_role_goes_to_closest_when_nobody_has_it() -> void:
	assert_int(ROLES.pick({1: 2.0, 4: 0.5, 5: 1.0}, -1, KEEP)).is_equal(4)
	assert_int(ROLES.pick({}, -1, KEEP)).is_equal(-1)

func test_role_choice_is_the_same_whichever_bot_asks() -> void:
	# Every bot of a team runs the same choice; ties go to the lower slot.
	assert_int(ROLES.pick({4: 1.0, 2: 1.0}, -1, KEEP)).is_equal(2)
	assert_int(ROLES.pick({2: 1.0, 4: 1.0}, -1, KEEP)).is_equal(2)

func test_ball_on_floor_is_met_low() -> void:
	# A ball resting on the floor (center at its radius) is scooped low...
	assert_float(ROLES.receive_height(VALUES, 0.23)).is_equal(0.35)
	# ...one in the air at the chest, never higher.
	assert_float(ROLES.receive_height(VALUES, 1.5)).is_equal(0.88)

func test_close_open_shot_makes_more_than_half() -> void:
	# A miss lands uniformly in a disc of the spread: share inside the rim.
	var spread := ROLES.shot_spread(VALUES, 2.0, 0.0, 3.0)
	assert_float(pow(RIM_ROOM / spread, 2.0)).is_greater(0.5)

func test_long_contested_running_shot_misses_more() -> void:
	var easy := ROLES.shot_spread(VALUES, 2.0, 0.0, 3.0)
	var hard := ROLES.shot_spread(VALUES, 7.0, 4.0, 0.3)
	assert_float(hard).is_greater(easy * 1.8)
	assert_float(hard).is_less_equal(0.9)

func test_marked_close_shot_is_taken_early() -> void:
	# 2.5 m out, the marker 1.22 m away in the line: still a good look.
	var quality := ROLES.shot_quality(VALUES, 2.5, 1.22, 0.1)
	assert_float(quality).is_greater_equal(ROLES.shot_bar(VALUES, 24.0))

func test_long_marked_shot_waits_for_the_clock() -> void:
	var quality := ROLES.shot_quality(VALUES, 6.0, 1.22, 0.1)
	# Not with the whole possession left, but yes as the clock runs out.
	assert_float(quality).is_less(ROLES.shot_bar(VALUES, 24.0))
	assert_float(quality).is_greater_equal(ROLES.shot_bar(VALUES, 3.0))

func test_shot_waits_until_the_body_faces_the_rim() -> void:
	# Arrange: the rim straight ahead (-z); 17 degrees allowed.
	var rim := Vector2(0, -5)
	var limit := deg_to_rad(17.0)
	# Act / Assert: running away from the rim (facing back) never shoots...
	assert_bool(ROLES.faces(Vector2(0, 1), 0.0, rim, limit)).is_false()
	# ...facing it with the hips turned to run sideways neither...
	assert_bool(ROLES.faces(Vector2(0, -1), PI * 0.5, rim, limit)).is_false()
	# ...squared up, yes.
	assert_bool(ROLES.faces(Vector2(0, -1), 0.05, rim, limit)).is_true()

func test_pass_waits_until_the_body_faces_the_receiver() -> void:
	# Arrange: 0.3 rad (about 17 degrees) allowed, as in bots_basquete.json.
	var limit := 0.3
	# Act / Assert: a receiver off to the side (56 degrees) is not passed to yet...
	assert_bool(ROLES.faces(Vector2(0, -1), 0.0, Vector2(3, -2), limit)).is_false()
	# ...nor one behind...
	assert_bool(ROLES.faces(Vector2(0, -1), 0.0, Vector2(1, 3), limit)).is_false()
	# ...nor with the body facing them but the hips still turned...
	assert_bool(ROLES.faces(Vector2(0, -1), 0.6, Vector2(0.4, -3), limit)).is_false()
	# ...turned to them, squared up, yes.
	assert_bool(ROLES.faces(Vector2(0.55, -0.83).normalized(), 0.0, Vector2(2, -3), limit)).is_true()

func test_marker_takes_defensive_stance_even_far_from_the_ball() -> void:
	# Arrange: the bot marking the ball handler, 5 m off the ball.
	var values := {"postura_defesa_ate": 3.0}
	# Act / Assert
	assert_bool(ROLES.defensive_stance(values, true, 5.0)).is_true()

func test_defender_near_the_ball_takes_defensive_stance() -> void:
	var values := {"postura_defesa_ate": 3.0}
	assert_bool(ROLES.defensive_stance(values, false, 3.0)).is_true()

func test_defender_off_the_play_stays_relaxed() -> void:
	# Arrange: a helper defender 3.5 m from the ball, not marking it.
	var values := {"postura_defesa_ate": 3.0}
	# Act / Assert: no crouch, no arms wide.
	assert_bool(ROLES.defensive_stance(values, false, 3.5)).is_false()
