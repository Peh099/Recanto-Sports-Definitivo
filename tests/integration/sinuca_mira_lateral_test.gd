extends GdUnitTestSuite
## Third-person billiards: aims turned far to the side (diagonals across the
## table) still put both hands on the cue. The shooter leans in over the
## rail as at a real table (knees under the apron, hips outside it) instead
## of standing back where neither hand reaches; out of reach on foot he takes
## the rest and the cue's telescopic extension.

## A hand counts as on the cue within this distance (m) of its axis.
const ON_CUE := 0.03
## Most the cue hand's wrist bends (degrees) holding the cue: in the dart
## grip (with the rest, the hand in line with the forearm) and in the fist
## rolled toward the forearm, which still cocks the wrist along the cue
## where the low shoulder brings the grip in front of it (it was 87°).
const MAX_WRIST_BEND := 35.0
const MAX_FIST_BEND := 50.0
## The cue's length (m) from the tip, along which a hand may hold it.
const CUE_LENGTH := 1.45

var game: Node3D

func before() -> void:
	var config := get_tree().root.get_node("GameConfig")
	config.set_meta("sinuca_settings", {"size": 1, "hotseat": true, "test_third_person": true})
	game = auto_free(load("res://game/billiards/billiards.tscn").instantiate())
	add_child(game)
	game.set_physics_process(false)
	game.set_process(false)

func after() -> void:
	get_tree().root.get_node("GameConfig").remove_meta("sinuca_settings")

func _tick(frames: int) -> void:
	for i in frames:
		game.state = "aim"
		game._process(1.0 / 60)

func _off_cue(point: Vector3, cue: Node3D, length := CUE_LENGTH) -> float:
	var dir: Vector3 = cue.global_basis.z
	return Geometry3D.get_closest_point_to_segment(point, cue.global_position, cue.global_position - dir * length).distance_to(point)

## Aims from the white ball at [param white] (table units), turning the aim as
## the mouse does to [param degrees], and returns [grip, bridge] distances (m)
## once down in the stance: the cue hand from the cue (with its extension),
## and the bridge hand from the cue, or with the rest the worse of the cue
## off the rest's notch and the hand off the rest's butt.
func _hands_off_cue(white: Vector2, degrees: float) -> Array:
	var actor = game.actors[0]
	for other in game.actors.slice(1):
		other.root.position = Vector3(3.5, 0, 3.5)
	game.presenting = false
	game.test_third_person = true
	game.rules.turn = 0
	game.rules.ball_in_hand = false
	game.physics.balls[0].p = white
	game.angle = 0.0
	_tick(360)
	var target := deg_to_rad(degrees)
	for i in 30:
		game.angle = lerp_angle(game.angle, target, (i + 1) / 30.0)
		_tick(1)
	_tick(150)
	assert_float(actor.stance).is_greater(0.9)
	var length: float = CUE_LENGTH + actor.extension
	var grip: float = _off_cue(actor.hand_point(actor.CUE_HAND, actor.cue_hold_local), actor.cue, length)
	if actor.rest.visible:
		var notch: float = _off_cue(actor.rest_points[0], actor.cue, length)
		var hold: float = actor.hand_point(actor.FREE_HAND, actor.hands.grip_center()).distance_to(actor.rest_points[1])
		return [grip, maxf(notch, hold)]
	var bridge: float = _off_cue(actor.hand_point(actor.FREE_HAND, actor.HANDS.v_groove(actor.FREE_HAND)), actor.cue)
	return [grip, bridge]

func test_mira_diagonal_do_centro_mantem_as_duas_maos_no_taco() -> void:
	# Arrange + Act: the white on the spot, the aim turned 40° (the line leaves
	# the table at a corner, 1.9 m back from the white).
	var off := _hands_off_cue(Vector2.ZERO, 40.0)
	# Assert
	assert_float(off[0]).is_less(ON_CUE)
	assert_float(off[1]).is_less(ON_CUE)

func test_mira_quase_lateral_perto_da_tabela_mantem_as_duas_maos_no_taco() -> void:
	# Arrange + Act: the white near a long rail, the aim turned 40° into the
	# table (the line leaves it 2.2 m back, down the opposite side).
	var off := _hands_off_cue(Vector2(0.62, -0.3), 40.0)
	# Assert
	assert_float(off[0]).is_less(ON_CUE)
	assert_float(off[1]).is_less(ON_CUE)

func test_mira_fora_do_alcance_usa_descanso_e_extensao_com_as_maos_neles() -> void:
	# Arrange + Act: the white by a corner, the aim turned 60° (the line leaves
	# the table 2.9 m back: no stance on foot reaches the cue).
	var off := _hands_off_cue(Vector2(0.55, 1.15), 60.0)
	var actor = game.actors[0]
	# Assert: the rest and the extension out, the cue hand on the extended cue,
	# the cue in the rest's notch and the bridge hand on the rest's butt.
	assert_bool(actor.rest.visible).is_true()
	assert_float(actor.extension).is_greater(1.0)
	assert_float(off[0]).is_less(ON_CUE)
	assert_float(off[1]).is_less(ON_CUE)

## The cue hand's wrist bend (degrees) once down: between the forearm (elbow
## to wrist) and the hand's line from the wrist (hands_3p: +Y).
func _cue_wrist_bend() -> float:
	var actor = game.actors[0]
	var sk: Skeleton3D = actor.animator.experimental_skeleton
	var suffix := ".L" if actor.CUE_HAND < 0.0 else ".R"
	var elbow := sk.to_global(sk.get_bone_global_pose(sk.find_bone("Forearm" + suffix)).origin)
	var wrist := sk.to_global(sk.get_bone_global_pose(sk.find_bone("Hand" + suffix)).origin)
	var hand: Basis = actor._hand_basis[actor.CUE_HAND]
	return rad_to_deg((wrist - elbow).angle_to(hand.y))

func test_pulso_do_taco_fica_quase_reto_na_pegada_normal_e_com_extensao() -> void:
	# Arrange + Act: a straight shot from the spot, then a shot with the rest
	# and the extension; both down in the stance.
	_hands_off_cue(Vector2.ZERO, 0.0)
	var normal := _cue_wrist_bend()
	_hands_off_cue(Vector2(0.55, 1.15), 60.0)
	var extended := _cue_wrist_bend()
	# Assert: the hand follows the forearm round the cue (a held cue cocks the
	# wrist a little, never folds it square).
	assert_float(normal).is_less(MAX_FIST_BEND)
	assert_float(extended).is_less(MAX_WRIST_BEND)
